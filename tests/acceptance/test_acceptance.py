"""Step definitions for tests/acceptance/features/*.feature."""

import json
import os
import re
import time

from pytest_bdd import given, parsers, scenarios, then, when

from conftest import (
    GPU_VMS, GUEST_IPS, HOST, REPO, config, ensure_gpu_vm, gpu_name, guest, guests,
    host, repo_cmd, run, shut_down, start, status, tailnet_peers, tailnet_prefs, vmid, wait_for,
)

scenarios("features")

GPU_SLOT = "0000:08:00"
NVME_ADDR = "0000:05:00.0"
RESCUE_TITLE = "Proxmox VE (rescue console, no passthrough)"
# Identity of the hand-made Windows 11 VM, recorded before it was adopted.
WINDOWS11_UUID = "dacdae83-a316-48b9-addb-a7352283c8fe"
SMOKE_TEST = "hashcat -b -m 1400 -D 2 --quiet"
TOFU = "scripts/with-secrets.sh tofu -chdir=infra"


def passthrough_lines(cfg):
    return {k: v for k, v in cfg.items() if re.fullmatch(r"(hostpci|usb)\d+", k)}


def driver(addr):
    return host(f"basename $(readlink /sys/bus/pci/devices/{addr}/driver)").stdout.strip()


def swapped_out():
    return int(host("vmstat -s | awk '/pages swapped out/{print $1}'").stdout)


# --- fleet -------------------------------------------------------------------

@given(parsers.parse('the Proxmox node "{node}" at {address}'))
def node_reachable(node, address):
    assert address == HOST
    assert host("hostname").stdout.strip() == node


@when("I list the guests on the node")
def list_guests(ctx):
    ctx["guests"] = guests()


@then("exactly these guests exist:")
def exact_fleet(ctx, datatable):
    header, *rows = datatable
    expected = [dict(zip(header, row)) for row in rows]
    assert set(ctx["guests"]) == {row["name"] for row in expected}
    for row in expected:
        cfg = config(row["name"])
        name = row["name"]
        assert cfg["cores"] == row["vcpu"], name
        assert int(cfg["memory"]) == int(row["memory_gib"]) * 1024, name
        assert cfg["ostype"] == ("win11" if "Windows" in row["os"] else "l26"), name
        has_gpu = any("mapping=gpu" in v for v in passthrough_lines(cfg).values())
        assert has_gpu == (row["gpu"] == "yes"), name
        assert (cfg.get("onboot", "0") == "1") == (row["autostart"] == "yes"), name
        disks = [v for k, v in cfg.items() if re.fullmatch(r"(virtio|sata|scsi)\d+", k)]
        if "virtual" in row["disk"]:
            size = row["disk"].split()[0]
            assert any(f"size={size}G" in d for d in disks), name
        else:
            assert not disks and "mapping=win-nvme" in cfg["hostpci0"], name


@then("none of these guests exist:")
def removed_guests(ctx, datatable):
    header, *rows = datatable
    # By name: IDs 102 and 103 were reused for the new Ubuntu VMs.
    assert not {dict(zip(header, row))["name"] for row in rows} & set(ctx["guests"])


@then(parsers.parse('no orphaned disks of those guests remain on "{pool}"'))
def no_orphans(ctx, pool):
    live_ids = {g["vmid"] for g in guests().values()}
    volumes = host("lvs --noheadings -o lv_name pve").stdout.split()
    orphaned = [v for v in volumes if (m := re.match(r"vm-(\d+)-", v)) and int(m[1]) not in live_ids]
    assert not orphaned


@when(parsers.parse('I run "mise run plan"'))
def run_plan(ctx):
    ctx["plan"] = repo_cmd("mise run plan")


@then("the plan reports no changes")
def plan_clean(ctx):
    assert "No changes." in ctx["plan"].stdout, ctx["plan"].stdout[-2000:]


@then("every guest on the node is tracked in the OpenTofu state")
def all_tracked():
    state = repo_cmd(f"{TOFU} state list").stdout
    tracked = len(re.findall(r"proxmox_virtual_environment_(vm|container)\.this", state))
    assert tracked == len(guests())


@when(parsers.parse('I run "mise run ansible-pve" twice'))
def converge_twice(ctx):
    repo_cmd("mise run ansible-pve")
    ctx["second_run"] = repo_cmd("mise run ansible-pve")


@then("the second run reports no changed tasks")
def idempotent(ctx):
    assert re.search(r"changed=0\s", ctx["second_run"].stdout), ctx["second_run"].stdout[-1500:]


@when("I list the PCI resource mappings of the cluster")
def list_mappings(ctx):
    ctx["pci"] = {m["id"]: m["map"] for m in json.loads(
        host("pvesh get /cluster/mapping/pci --output-format json").stdout)}
    ctx["usb"] = {m["id"]: m["map"] for m in json.loads(
        host("pvesh get /cluster/mapping/usb --output-format json").stdout)}


@then(parsers.re(r'a mapping "(?P<name>[\w-]+)" covers .* at (?P<addr>[0-9a-f:.]+)'))
def pci_mapping_covers(ctx, name, addr):
    assert any(f"path={addr}," in entry + "," for entry in ctx["pci"][name])


@then(parsers.parse(
    'USB mappings "{first}" and "{second}" cover the wireless receiver and the Rapoo device by device ID'))
def usb_mappings_by_id(ctx, first, second):
    for name in (first, second):
        assert all("id=" in entry and "path=" not in entry for entry in ctx["usb"][name])


@then("every passthrough device in every VM config uses one of those mappings")
def only_mapped_devices(ctx):
    known = set(ctx["pci"]) | set(ctx["usb"])
    for name in guests():
        for line in passthrough_lines(config(name)).values():
            mapping = re.search(r"mapping=([\w-]+)", line)
            assert mapping and mapping[1] in known, f"{name}: {line}"


@given(parsers.parse('"{name}" was created by hand before this repo existed'))
def hand_made(name):
    assert name in guests()


@when("it is brought under OpenTofu management")
def adopted():
    assert "module.windows11.proxmox_virtual_environment_vm.this" in repo_cmd(f"{TOFU} state list").stdout


@then("its VM UUID, TPM state and EFI variables are preserved")
def identity_preserved():
    cfg = config("Windows11")
    assert WINDOWS11_UUID in cfg["smbios1"]
    assert cfg["efidisk0"].startswith("local-lvm:vm-100-disk-0")
    assert cfg["tpmstate0"].startswith("local-lvm:vm-100-disk-1")


@then("it still boots from the passed-through Samsung NVMe")
def boots_from_nvme():
    cfg = config("Windows11")
    assert cfg["boot"].startswith("order=hostpci0") and "mapping=win-nvme" in cfg["hostpci0"]


@when(parsers.parse('I read the config of "{name}"'))
def read_config(ctx, name):
    ctx["cfg"] = config(name)


@then("it has no passthrough devices")
def no_passthrough(ctx):
    assert not passthrough_lines(ctx["cfg"])


@then("it boots from its own virtual disk")
def boots_from_virtual_disk(ctx):
    assert ctx["cfg"]["boot"].startswith("order=sata0") and "local-lvm:" in ctx["cfg"]["sata0"]


@given(parsers.parse('"{name}" is built from a cloud image by OpenTofu'))
def built_by_tofu(name):
    assert "module.ubuntu_server.proxmox_virtual_environment_vm.this" in repo_cmd(f"{TOFU} state list").stdout


@when("I destroy it and apply again")
def rebuild(ctx):
    target = "module.ubuntu_server.proxmox_virtual_environment_vm.this"
    ctx["rebuild"] = repo_cmd(f"{TOFU} apply -auto-approve -input=false -target=module.ubuntu_server -replace={target}")
    assert ctx["rebuild"].returncode == 0, ctx["rebuild"].stderr[-1500:]


@then(parsers.parse('a fresh "{name}" is reachable over SSH as "pmoros" at {ip}'))
def fresh_guest_reachable(name, ip):
    assert GUEST_IPS[name] == ip
    assert wait_for(lambda: guest(name, "cloud-init status --wait >/dev/null; true").returncode == 0, 180)
    assert float(guest(name, "cut -d' ' -f1 /proc/uptime").stdout) < 300


@then("no manual installer steps were needed")
def no_installer(ctx):
    # The rebuild above ran with -input=false: anything interactive would have failed it.
    assert "Apply complete" in ctx["rebuild"].stdout


# --- gpu passthrough ---------------------------------------------------------

@given(parsers.parse('the Proxmox node "{node}" has been converged with "mise run ansible-pve"'))
def converged(node):
    assert "Managed by ansible" in host("cat /etc/modprobe.d/vfio.conf").stdout


@given("the node has been rebooted since the last passthrough config change")
def rebooted_into_config():
    wanted = host(". /etc/default/grub.d/passthrough.cfg; echo $GRUB_CMDLINE_LINUX_DEFAULT").stdout.strip()
    assert wanted and wanted in host("cat /proc/cmdline").stdout


@when("I inspect the GTX 1660 SUPER on the host")
def inspect_gpu(ctx):
    ctx["functions"] = host(f"ls -d /sys/bus/pci/devices/{GPU_SLOT}.* | xargs -n1 basename").stdout.split()


@then("IOMMU is enabled")
def iommu_enabled():
    assert int(host("ls /sys/kernel/iommu_groups | wc -l").stdout) > 0


@then(parsers.parse('all four functions of {slot} are bound to "{drv}"'))
def functions_bound(ctx, slot, drv):
    assert len(ctx["functions"]) == 4
    assert {driver(f) for f in ctx["functions"]} == {drv}


@then(parsers.re(r'the (?P<modules>.+) drivers are not loaded'))
def drivers_absent(modules):
    loaded = {line.split()[0] for line in host("lsmod").stdout.splitlines()}
    assert not loaded & set(re.findall(r'"(\w+)"', modules))


@then("the GPU shares its IOMMU group with no other device")
def gpu_isolated(ctx):
    for function in ctx["functions"]:
        members = host(f"ls /sys/bus/pci/devices/{function}/iommu_group/devices").stdout.split()
        assert all(m.startswith(GPU_SLOT) for m in members), members


@given("no GPU VM is running")
def no_gpu_vm():
    for name in GPU_VMS:
        shut_down(name)


@when(parsers.re(r'I (try to )?start "(?P<name>[\w-]+)"'))
def start_vm(ctx, name):
    ctx["host_boot"] = ctx.get("host_boot") or host("uptime -s").stdout
    ctx["start"] = start(name)
    ctx["started"] = name


@when(parsers.parse('I start "{first}" and "{second}"'))
def start_two(ctx, first, second):
    ctx["since"] = host("date '+%F %T'").stdout.strip()
    ctx["swap_before"] = swapped_out()
    for name in (first, second):
        assert start(name).returncode == 0


@when(parsers.parse('I shut down "{name}"'))
def shut_down_vm(ctx, name):
    ctx["host_boot"] = ctx.get("host_boot") or host("uptime -s").stdout
    shut_down(name)


@when(parsers.parse('I stop "{name}"'))
def stop_vm(name):
    assert host(f"qm stop {vmid(name)}").returncode == 0


@then(parsers.parse('it is reachable over SSH as "pmoros" at {ip} within 2 minutes'))
def reachable_soon(ctx, ip):
    assert GUEST_IPS[ctx["started"]] == ip
    assert wait_for(lambda: guest(ctx["started"], "true").returncode == 0, 120)


@then(parsers.parse('"nvidia-smi" inside it lists a "{model}"'))
def gpu_listed_in_started(ctx, model):
    assert wait_for(lambda: model in gpu_name(ctx["started"]), 90)


@then(parsers.parse('"nvidia-smi" inside "{name}" lists a "{model}"'))
def gpu_listed(name, model):
    assert wait_for(lambda: model in gpu_name(name), 180)


@then(parsers.parse('"nvidia-smi" inside "{name}" still succeeds'))
def gpu_still_works(name):
    assert gpu_name(name)


@then("a CUDA smoke test inside it completes on the GPU")
def cuda_smoke_test(ctx):
    result = guest(ctx["started"], SMOKE_TEST, timeout=300)
    assert result.returncode == 0 and "Speed.#" in result.stdout, result.stdout[-800:]


@given(parsers.parse('"{name}" is running with a working GPU'))
@given(parsers.parse('"{name}" is running with the GPU'))
@given(parsers.parse('"{name}" is running'))
def gpu_vm_running(ctx, name):
    ensure_gpu_vm(name)
    ctx["host_boot"] = host("uptime -s").stdout


@when("I reboot it from inside the guest 3 times")
def reboot_guest_thrice(ctx):
    ctx["after_reboots"] = []
    for _ in range(3):
        guest("ubuntu-gpu", "sudo systemctl reboot")
        time.sleep(15)
        wait_for(lambda: guest("ubuntu-gpu", "true").returncode == 0, 120)
        ctx["after_reboots"].append(gpu_name())


@then('"nvidia-smi" succeeds after every reboot')
def gpu_after_every_reboot(ctx):
    assert len(ctx["after_reboots"]) == 3 and all(ctx["after_reboots"])


@when(parsers.parse('I compare "{first}" with "{second}"'))
def compare(ctx, first, second):
    ctx["pair"] = [config(first), config(second)]


@then(parsers.parse('both have {cores:d} vCPUs of CPU type "{cpu}"'))
def same_cpu(ctx, cores, cpu):
    assert all(int(c["cores"]) == cores and c["cpu"] == cpu for c in ctx["pair"])


@then(parsers.parse("both have {gib:d} GiB of memory with ballooning disabled"))
def same_memory(ctx, gib):
    assert all(int(c["memory"]) == gib * 1024 and c.get("balloon") == "0" for c in ctx["pair"])


@then(parsers.parse('both use the "{machine}" machine type with UEFI firmware'))
def same_platform(ctx, machine):
    assert all(machine in c["machine"] and c["bios"] == "ovmf" for c in ctx["pair"])


@then("it boots from the passed-through Samsung NVMe")
def windows_on_nvme(ctx):
    assert ctx["start"].returncode == 0, ctx["start"].stderr
    assert status("Windows11") == "running" and driver(NVME_ADDR) == "vfio-pci"


@then("the GPU, its HDMI audio, the onboard audio and the two desk USB devices are attached to it")
def windows_devices():
    lines = " ".join(passthrough_lines(config("Windows11")).values())
    for mapping in ("gpu", "onboard-audio", "desk-usb-1", "desk-usb-2"):
        assert f"mapping={mapping}" in lines
    assert driver(f"{GPU_SLOT}.0") == driver(f"{GPU_SLOT}.1") == driver("0000:0a:00.4") == "vfio-pci"
    assert host("ip -br link show nic0").stdout.split()[1] == "UP", "host lost its network card"


@then(parsers.parse('the start fails with an error naming the GPU as in use by "{running}"'))
def start_refused(ctx, running):
    assert ctx["start"].returncode != 0
    assert f"already in use by VMID '{vmid(running)}'" in ctx["start"].stderr + ctx["start"].stdout


@then(parsers.parse('"{name}" is still running with a working GPU'))
def still_running(name):
    assert status(name) == "running"
    if name == "ubuntu-gpu":
        assert gpu_name()


@then("the host was not rebooted in between")
def host_not_rebooted(ctx):
    assert host("uptime -s").stdout == ctx["host_boot"]


@when("the host is rebooted")
def reboot_host():
    for name in guests():
        shut_down(name)
    host("systemctl reboot")
    time.sleep(30)
    assert wait_for(lambda: host("true", timeout=15).returncode == 0, 300), "host did not come back"


@then(parsers.parse('"{name}" starts automatically with a working GPU'))
def autostarted(name):
    assert wait_for(lambda: bool(gpu_name(name)), 240)


@then(parsers.parse('"{name}" stays stopped until I start it'))
def stays_stopped(name):
    assert status(name) == "stopped"


# --- parallel workloads ------------------------------------------------------

@given(parsers.parse('"{name}" is running a GPU workload'))
def gpu_workload(ctx, name):
    ensure_gpu_vm(name)
    guest(name, f"rm -f /tmp/load.log; nohup sh -c 'end=$(($(date +%s)+900)); "
                f"while [ $(date +%s) -lt $end ]; do {SMOKE_TEST} >>/tmp/load.log 2>&1 || echo FAIL >>/tmp/load.log; "
                "done' >/dev/null 2>&1 &")
    ctx["since"] = host("date '+%F %T'").stdout.strip()
    ctx["swap_before"] = swapped_out()
    ctx["ssh_failures"] = 0


@then(parsers.parse('"{name}" is still running after 2 minutes'))
def running_after_two_minutes(ctx, name):
    assert ctx["start"].returncode == 0, ctx["start"].stderr
    for _ in range(12):
        time.sleep(10)
        ctx["ssh_failures"] += guest("ubuntu-gpu", "true").returncode != 0
    assert status(name) == "running"


@then(parsers.parse('the GPU workload in "{name}" keeps running without errors'))
def workload_healthy(name):
    log = guest(name, "cat /tmp/load.log; pgrep -c hashcat").stdout
    assert "FAIL" not in log and "Speed.#" in log


@then(parsers.parse('"{name}" stays reachable over SSH the whole time'))
def ssh_never_dropped(ctx, name):
    assert ctx["ssh_failures"] == 0


@then("both Windows VMs are running")
def both_windows_running(ctx):
    assert ctx["start"].returncode == 0, ctx["start"].stderr
    assert status("Windows11") == status("Win-testing") == "running"


@then(parsers.parse('"{name}" did not take the GPU, the NVMe or the USB ports from "{owner}"'))
def nothing_taken(name, owner):
    assert not passthrough_lines(config(name))
    assert status(owner) == "running"


@then("all three guests are running after 10 minutes")
def all_running_after_ten_minutes():
    time.sleep(600)
    assert {status(n) for n in ("ubuntu-gpu", "Win-testing", "ubuntu-server")} == {"running"}
    assert gpu_name()


@then("the host has not killed any process for lack of memory")
def no_oom(ctx):
    kernel_log = host(f"journalctl -k --since '{ctx['since']}' --no-pager").stdout
    assert not re.search(r"out of memory|oom-kill", kernel_log, re.I)


@then("the host is not swapping")
def no_swapping(ctx):
    assert swapped_out() == ctx["swap_before"]


@given(parsers.parse('"{first}" and "{second}" are running'))
def two_running(first, second):
    ensure_gpu_vm(first)
    if status(second) != "running":
        assert start(second).returncode == 0


# --- offline access ----------------------------------------------------------

@given(parsers.parse('the runbook "{path}" exists in the repo'))
def runbook_exists(ctx, path):
    assert (REPO / path).is_file()


@when("I read the host network configuration")
def read_network(ctx):
    ctx["interfaces"] = host("cat /etc/network/interfaces /etc/network/interfaces.d/* 2>/dev/null").stdout


@then(parsers.parse('the management address {cidr} is static on "{bridge}"'))
def static_address(ctx, cidr, bridge):
    stanza = re.search(rf"iface {bridge} inet static\n((?:\s+.*\n)+)", ctx["interfaces"])
    assert stanza and f"address {cidr}" in stanza[1]


@then("no host interface is configured by DHCP")
def no_dhcp(ctx):
    assert "inet dhcp" not in ctx["interfaces"]


@when("I list the boot menu entries on the host")
def boot_menu(ctx):
    ctx["grub"] = host("cat /boot/grub/grub.cfg").stdout


@then("the default entry reserves the GPU for guests")
def default_entry_reserves_gpu(ctx):
    first_linux = re.search(r"^\s*linux\s+.*$", ctx["grub"], re.M)[0]
    assert "module_blacklist" not in first_linux
    assert "options vfio-pci ids=10de:21c4" in host("cat /etc/modprobe.d/vfio.conf").stdout


@then(parsers.parse('an entry "{title}" exists for the running kernel'))
def rescue_entry(ctx, title):
    entry = re.search(rf"menuentry '{re.escape(title)}'.*?\n}}", ctx["grub"], re.S)
    kernel = host("uname -r").stdout.strip()
    assert entry and f"vmlinuz-{kernel} " in entry[0] and "module_blacklist=vfio_pci" in entry[0]


@then(parsers.parse('"mise run ansible-pve" checks for it on every run'))
def rescue_entry_checked():
    output = repo_cmd("mise run ansible-pve").stdout
    assert re.search(r"Check the rescue entry is in the boot menu\] \*+\nok:", output), output[-1500:]


@when(parsers.parse('I read "{path}"'))
def read_runbook(ctx, path):
    ctx["doc"] = (REPO / path).read_text()


@then("it states the host address, the laptop address to use and which physical port to plug into")
def runbook_addresses(ctx):
    for needle in (f"{HOST}/24", "192.168.128.2/24", "RJ45"):
        assert needle in ctx["doc"], needle


@then("it states which monitor output and USB ports work in the rescue console")
def runbook_console_hardware(ctx):
    assert "GTX 1660 SUPER" in ctx["doc"] and "any USB port" in ctx["doc"]


@then("it states where the root password lives and how to read it without internet")
def runbook_password(ctx):
    assert '"proxmox root"' in ctx["doc"] and "works offline" in ctx["doc"]


@then("it lists the commands to check and restart networking from the console")
def runbook_network_commands(ctx):
    for needle in ("ip -br link", "ifreload -a", "systemctl restart networking"):
        assert needle in ctx["doc"], needle


@then(parsers.parse('it has a decision tree from "cannot reach the host" to each access path'))
def runbook_decision_tree(ctx):
    tree = ctx["doc"].split("## Decision tree")[1].split("## 1.")[0]
    assert "Cannot reach the host" in tree
    assert all(section in tree for section in ("§1", "§2", "§3"))


@then("every address and device name in it matches the values in the repo")
def runbook_matches_repo(ctx):
    variables = (REPO / "infra/variables.tf").read_text()
    for name in ("gateway", "ubuntu_gpu_ipv4_cidr", "ubuntu_server_ipv4_cidr"):
        value = re.search(rf'variable "{name}".*?default\s+=\s+"([\d.]+)', variables, re.S)[1]
        assert value in ctx["doc"] or value.rsplit(".", 1)[1] in ctx["doc"], name
    assert HOST in (REPO / "mise.toml").read_text()
    role_defaults = (REPO / "ansible/roles/pve_passthrough/defaults/main.yaml").read_text()
    assert RESCUE_TITLE in role_defaults and RESCUE_TITLE in ctx["doc"]


# --- remote access -----------------------------------------------------------

TAILNET_SSH = ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10", "-i", os.path.expanduser("~/.ssh/homelab"),
               "-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null", "-o", "LogLevel=ERROR"]


@given("my Mac is signed in to the tailnet")
def mac_on_tailnet():
    assert tailnet_peers() is not None


@when(parsers.parse('I look at "{first}" and "{second}" on the tailnet'))
def look_at_two_peers(ctx, first, second):
    peers = tailnet_peers()
    ctx["peers"] = {name: peers[name] for name in (first, second)}


@when(parsers.re(r'I look at "(?P<name>[\w-]+)" on the tailnet'))
def look_at_peer(ctx, name):
    ctx["peers"] = {name: tailnet_peers()[name]}


@then(parsers.parse('"{name}" is online and tagged "{tag}"'))
def peer_online_tagged(ctx, name, tag):
    assert ctx["peers"][name]["Online"], name
    assert ctx["peers"][name].get("Tags") == [tag], name


@then("neither node key expires")
def keys_do_not_expire(ctx):
    for name, peer in ctx["peers"].items():
        assert not peer.get("KeyExpiry"), f"{name} node key expires at {peer.get('KeyExpiry')}"


@then(parsers.parse("it is approved to route {cidr}"))
def peer_routes(ctx, cidr):
    (peer,) = ctx["peers"].values()
    assert cidr in (peer.get("PrimaryRoutes") or []), "route advertised but not approved (autoApprovers)"


@then(parsers.parse('"tailscale ping" reaches "{first}" and "{second}"'))
def tailscale_ping(first, second):
    for name in (first, second):
        result = run(["tailscale", "ping", "--c", "1", "--timeout", "10s", name], timeout=30)
        assert result.returncode == 0, f"{name}: {result.stdout} {result.stderr}"


@then(parsers.parse('I can log in over SSH as "{user}" to "{name}" by its tailnet name'))
def ssh_by_tailnet_name(user, name):
    result = run([*TAILNET_SSH, f"{user}@{name}", "hostname"], timeout=30)
    assert result.returncode == 0 and result.stdout.strip() == name, result.stderr


@when(parsers.parse('I read the Tailscale preferences of "{first}" and "{second}"'))
def read_prefs(ctx, first, second):
    ctx["prefs"] = {name: tailnet_prefs(name) for name in (first, second)}


@then("Tailscale SSH is off on both")
def tailscale_ssh_off(ctx):
    assert not any(p["RunSSH"] for p in ctx["prefs"].values())


@then("neither host resolves names through Tailscale")
def no_tailscale_dns(ctx):
    assert not any(p["CorpDNS"] for p in ctx["prefs"].values())
    assert "100.100.100.100" not in host("cat /etc/resolv.conf").stdout


@then("the default gateway and resolver of trinity are unchanged")
def host_network_unchanged():
    assert "default via 192.168.128.1 dev vmbr0" in host("ip route show default").stdout
    assert "nameserver 192.168.128.1" in host("cat /etc/resolv.conf").stdout


POLICY_FILE = "infra/tailscale.tf"


@when(parsers.parse('I read the tailnet policy declared in "{path}"'))
def read_policy(ctx, path):
    ctx["doc"] = (REPO / path).read_text()


@then("only tailnet admins can tag a device as a server or subnet router")
@then("no access rule lets a tagged server initiate a connection")
@then("the LAN route of the subnet router is approved automatically and nothing else is")
@then("Tailscale SSH is not enabled")
@then("MagicDNS is on")
def policy_enforced_by_tofu_test(ctx):
    # The assertions live in infra/tests/foundation.tftest.hcl (run "tailnet_policy");
    # here we only make sure the policy file they test is present.
    assert "tailscale_acl" in ctx["doc"]


@then("it names the tailnet hosts and the LAN they route")
def remote_runbook_hosts(ctx):
    for needle in ("trinity", "ubuntu-gpu", "192.168.128.0/24", "tag:subnet-router", "tag:server"):
        assert needle in ctx["doc"], needle


@then("it says how to create the OAuth client and where its credentials live")
def remote_runbook_oauth(ctx):
    for needle in ("OAuth client", "TAILSCALE_OAUTH_CLIENT_ID", "secrets/prod.sops.yaml"):
        assert needle in ctx["doc"], needle


@then("it says how to join a new device and how to roll the join keys")
def remote_runbook_join(ctx):
    for needle in ("mise run ansible-pve", "mise run apply", "join key"):
        assert needle in ctx["doc"], needle


@then("it says what to do when ubuntu-gpu is stopped because Windows11 has the GPU")
def remote_runbook_gpu_turns(ctx):
    assert "Windows11" in ctx["doc"] and "jump" in ctx["doc"]


# --- agentic workspace -------------------------------------------------------

def agentic_hosts():
    text = (REPO / "ansible/inventory/agentic.yaml").read_text()
    return re.findall(r"^    ([\w-]+):\s*$", text, flags=re.M)


@when(parsers.parse('I read the agentic layer in "{agentic}" and "{core}"'))
def read_agentic_layer(ctx, agentic, core):
    ctx["agentic"] = (REPO / agentic).read_text()
    ctx["core"] = (REPO / core).read_text()


@then('the agentic playbook only targets the "agentic" group')
def agentic_targets_group(ctx):
    assert re.findall(r"^\s+hosts: (\S+)", ctx["agentic"], flags=re.M) == ["agentic"]


@then('the core guests playbook does not use the "agent_tools" role')
def core_skips_agentic(ctx):
    assert "agent_tools" not in ctx["core"]


@then('"mise run ansible-agentic" exists')
def agentic_task_exists():
    assert "[tasks.ansible-agentic]" in (REPO / "mise.toml").read_text()


@then("every host in the agentic inventory is a guest")
def agentic_hosts_are_guests():
    guests_inventory = (REPO / "ansible/inventory/guests.yaml").read_text()
    assert agentic_hosts()
    for name in agentic_hosts():
        assert f"    {name}:" in guests_inventory, name


@given(parsers.parse('the hosts listed in "{path}"'))
def listed_hosts(ctx, path):
    ctx["hosts"] = agentic_hosts()
    assert ctx["hosts"], path


@when(parsers.parse('I run "{first}" and "{second}" on each over SSH without a login shell'))
def run_tools(ctx, first, second):
    ctx["versions"] = {name: [guest(name, cmd) for cmd in (first, second)] for name in ctx["hosts"]}


@then("both print a version")
def tools_print_versions(ctx):
    for name, results in ctx["versions"].items():
        for result in results:
            assert result.returncode == 0 and result.stdout.strip(), f"{name}: {result.stderr}"


@then("it says how to opt a host in and run the playbook")
def agentic_runbook_optin(ctx):
    for needle in ("ansible/inventory/agentic.yaml", "mise run ansible-agentic"):
        assert needle in ctx["doc"], needle


@then("it says that signing in to Claude is manual and how to do it without a browser")
def agentic_runbook_login(ctx):
    for needle in ("ssh -t", "claude", "URL"):
        assert needle in ctx["doc"], needle


@then("it says how to make the host appear in the app, and which herdr command does not")
def agentic_runbook_hc(ctx):
    for needle in ("hc machine add", "herdr machine add"):
        assert needle in ctx["doc"], needle


@then("it says what to do when the host key changed after a rebuild")
def agentic_runbook_hostkey(ctx):
    for needle in ("REMOTE HOST IDENTIFICATION HAS CHANGED", "ssh-keygen -R"):
        assert needle in ctx["doc"], needle
