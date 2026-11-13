"""Shared plumbing for the acceptance scenarios: how to reach the host and
guests, and which scenarios run in which mode (see README.md)."""

import json
import os
import subprocess
import time
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
HOST = "192.168.128.16"
GUEST_IPS = {"ubuntu-gpu": "192.168.128.70", "ubuntu-server": "192.168.128.71"}
# Windows guests are shut down from inside over SSH: an ACPI power-button
# event sent while Windows is still booting is silently lost.
WINDOWS_SSH = {"Windows11": "pmoro@192.168.128.72", "Win-testing": "pmoro@192.168.128.73"}
GPU_VMS = ("Windows11", "ubuntu-gpu")
TEST_VMS = ("Win-testing", "ubuntu-server")

# @static scenarios that are enforced by the mocked-provider tofu tests
# (`mise run test`) rather than by step definitions here.
TOFU_TEST_RUNS = {
    "The tailnet policy is declared in the repo and gives servers no way in": "tailnet_policy",
    "Virtual disks fit on the Proxmox disk with room to spare": "capacity_budgets_hold",
    "The fleet shape is enforced without touching the host": "fleet_shape, only_gpu_vms_get_passthrough",
    "The worst-case set of running guests fits in memory": "capacity_budgets_hold, rejects_oversized_gpu_vms",
}

SSH = ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=8"]


def run(cmd, timeout=900, **kwargs):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, **kwargs)


def host(cmd, timeout=300):
    return run([*SSH, f"root@{HOST}", cmd], timeout=timeout)


def guest(name, cmd, timeout=120):
    # Guests are rebuilt at will, so their host keys are not worth pinning.
    return run(
        [*SSH, "-i", os.path.expanduser("~/.ssh/homelab"), "-o", "StrictHostKeyChecking=no",
         "-o", "UserKnownHostsFile=/dev/null", "-o", "LogLevel=ERROR",
         f"pmoros@{GUEST_IPS[name]}", cmd],
        timeout=timeout,
    )


def tailnet_peers():
    """hostname -> peer entry from this machine's `tailscale status --json`."""
    result = run(["tailscale", "status", "--json"], timeout=30)
    assert result.returncode == 0, f"this machine is not on the tailnet: {result.stderr.strip()}"
    return {p["HostName"]: p for p in (json.loads(result.stdout).get("Peer") or {}).values()}


def tailnet_prefs(name):
    """Tailscale preferences of a host, read over its LAN address."""
    cmd = "tailscale debug prefs"
    result = host(cmd) if name == "trinity" else guest(name, f"sudo {cmd}")
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def repo_cmd(cmd, timeout=1800):
    return run(cmd, timeout=timeout, cwd=REPO, shell=True)


def wait_for(check, timeout, interval=5):
    deadline = time.time() + timeout
    while time.time() < deadline:
        if check():
            return True
        time.sleep(interval)
    return False


def guests():
    """name -> {vmid, status} for every VM and container on the node."""
    found = {}
    for line in host("qm list").stdout.splitlines()[1:]:
        vmid, name, status = line.split()[:3]
        found[name] = {"vmid": int(vmid), "status": status}
    for line in host("pct list").stdout.splitlines()[1:]:
        parts = line.split()
        found[parts[-1]] = {"vmid": int(parts[0]), "status": parts[1]}
    return found


def vmid(name):
    return guests()[name]["vmid"]


def status(name):
    return guests()[name]["status"]


def config(name):
    lines = host(f"qm config {vmid(name)}").stdout.splitlines()
    return dict(line.split(": ", 1) for line in lines if ": " in line)


def gpu_name(name="ubuntu-gpu"):
    result = guest(name, "nvidia-smi --query-gpu=name --format=csv,noheader")
    return result.stdout.strip() if result.returncode == 0 else ""


def start(name):
    return host(f"qm start {vmid(name)}")


def windows(name, cmd, timeout=60):
    return run(
        [*SSH, "-i", os.path.expanduser("~/.ssh/homelab"), "-o", "StrictHostKeyChecking=no",
         "-o", "UserKnownHostsFile=/dev/null", "-o", "LogLevel=ERROR", WINDOWS_SSH[name], cmd],
        timeout=timeout,
    )


def shut_down(name, timeout=300):
    if status(name) == "running":
        if name in WINDOWS_SSH and wait_for(lambda: windows(name, "ver").returncode == 0, 120):
            windows(name, "shutdown /s /f /t 0")
        else:
            host(f"qm shutdown {vmid(name)} --timeout {timeout}", timeout=timeout + 30)
    assert wait_for(lambda: status(name) == "stopped", timeout), f"{name} did not shut down within {timeout}s"


def ensure_gpu_vm(name):
    """Make `name` the GPU VM that is running; the other one has to yield."""
    other = next(vm for vm in GPU_VMS if vm != name)
    shut_down(other)
    if status(name) != "running":
        result = start(name)
        assert result.returncode == 0, result.stderr
    if name == "ubuntu-gpu":
        assert wait_for(lambda: "GTX 1660 SUPER" in gpu_name(), 180), "no working GPU in ubuntu-gpu"


@pytest.fixture
def ctx():
    return {}


@pytest.fixture(autouse=True)
def baseline(request):
    """After a disruptive scenario, put the fleet back to its resting state:
    ubuntu-gpu up with the GPU, everything else stopped."""
    yield
    if request.node.get_closest_marker("disruptive"):
        for name in TEST_VMS:
            if status(name) == "running":
                host(f"qm stop {vmid(name)}")
        ensure_gpu_vm("ubuntu-gpu")


def pytest_collection_modifyitems(items):
    for item in items:
        scenario = getattr(item.function, "__scenario__", None)
        title = scenario.name if scenario else item.name
        if item.get_closest_marker("manual"):
            item.add_marker(pytest.mark.skip(reason="manual: do it at the machine and log it in the runbook"))
        elif title in TOFU_TEST_RUNS:
            item.add_marker(pytest.mark.skip(
                reason=f"enforced by infra/tests/foundation.tftest.hcl ({TOFU_TEST_RUNS[title]})"))
        elif item.get_closest_marker("disruptive") and os.environ.get("HOMELAB_DISRUPTIVE") != "1":
            item.add_marker(pytest.mark.skip(reason="disruptive: run `mise run acceptance-disruptive`"))
