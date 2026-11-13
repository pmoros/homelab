# Runbook: reaching trinity without internet (or without a network)

The host reserves its only GPU for guests and the CPU has no integrated
graphics, so **in normal operation a monitor plugged into the machine shows
nothing after the boot menu**. That is expected. Use the paths below, in order.

If the internet works, [Tailscale](remote-access.md) is a way in from anywhere
and needs no cable; this runbook is for when it does not.

## Facts you need

| What | Value |
|---|---|
| Host management address | `192.168.128.16/24`, static on bridge `vmbr0` (never DHCP) |
| Web UI | `https://192.168.128.16:8006` |
| SSH | `ssh -i ~/.ssh/homelab root@192.168.128.16` |
| Physical network port | the single rear RJ45 (Realtek 2.5GbE, `nic0`) |
| Address to give your laptop | `192.168.128.2/24`, no gateway, no DNS |
| Root password | 1Password, vault Personal, item **"proxmox root"** |
| Monitor output for the rescue console | any port on the GTX 1660 SUPER (the motherboard video ports are dead: no iGPU) |
| Keyboard for the rescue console | any USB port |
| Rescue boot entry | **"Proxmox VE (rescue console, no passthrough)"**, third item of the boot menu, shown for 5 seconds |

1Password works offline: the desktop and phone apps keep an encrypted local
copy of the vault. Open the app and search "proxmox root" — no network needed.
If you have never opened 1Password on the device you are holding, it has no
copy; use one that has.

## Decision tree

```
Cannot reach the host
│
├─ Does https://192.168.128.16:8006 answer from a device on the LAN?
│    yes → only the internet is down. Nothing to fix on the host; see §1.
│    no  ↓
├─ Is the router/switch itself down or suspect?
│    yes → §2 Direct cable.
│    no  → still try §2 first: it takes the LAN out of the picture.
│
└─ §2 does not answer either (no link light, no ping)
     → §3 Rescue console.
```

## 1. Internet down, LAN up

Nothing on the host depends on the internet to boot or to run guests:
`ubuntu-gpu` autostarts, addresses are static, logins use SSH keys.

- Web UI and SSH work as usual from any LAN device.
- From the Mac, `mise run doctor` and `mise run plan` work offline as long as
  `mise install` and `mise run init` were run once while online (tools,
  provider and state are all local). `doctor` reports the `op` and API checks
  truthfully; nothing is downloaded.
- What does **not** work until the internet is back: `apt` on host and guests,
  image downloads during `mise run apply`, `git push` of the state commit
  (`apply` commits locally; push later).

## 2. Direct cable

Takes router, switch, Wi-Fi and DHCP out of the picture.

1. Plug an ethernet cable from your laptop straight into the host's rear RJ45
   port (unplug the host's LAN cable; there is only one port). Any cable
   works, no crossover needed.
2. Give the laptop a static address on that interface:
   - macOS: System Settings → Network → the ethernet/USB-LAN adapter →
     Details → TCP/IP → Configure IPv4: Manually → IP `192.168.128.2`,
     mask `255.255.255.0`, router empty.
     Or: `sudo ifconfig en<N> inet 192.168.128.2 netmask 255.255.255.0`
     (`networksetup -listallhardwareports` shows which `en<N>`).
   - Linux: `sudo ip addr add 192.168.128.2/24 dev <iface> && sudo ip link set <iface> up`
3. If Wi-Fi is on the same `192.168.128.0/24` network, turn Wi-Fi off so
   traffic takes the cable.
4. Check: `ping 192.168.128.16`
5. Log in: `ssh -i ~/.ssh/homelab root@192.168.128.16`, or open
   `https://192.168.128.16:8006` (user `root`, realm *Linux PAM*, password
   from 1Password).
6. Guests: every VM can be started, stopped and reached through its web
   console from the UI (`qm list`, `qm start <id>`, `qm terminal <id>` over
   SSH). Guest addresses `192.168.128.70` (`ubuntu-gpu`) and `.71`
   (`ubuntu-server`) are on the same bridge and answer over the same cable.
7. When done: put the host's LAN cable back and set the laptop interface
   back to DHCP.

## 3. Rescue console

For when the host does not answer on the cable either: bad network config,
dead NIC, or it is not booting.

1. Plug a monitor into the GTX 1660 SUPER and a USB keyboard into the host.
2. Power-cycle the host (hold the power button ~5 s, press again). A running
   GPU VM owns the keyboard ports and the screen, so there is no gentler way
   in from here.
3. The boot menu appears on the monitor for **5 seconds**. Press ↓ twice to stop the
   countdown and select **"Proxmox VE (rescue console, no passthrough)"**,
   then Enter.
4. A text login prompt appears. Log in as `root` with the 1Password password.

In this mode the GPU stays with the host, so **GPU VMs cannot start**
(`ubuntu-gpu`'s autostart fails harmlessly). `Win-testing` and
`ubuntu-server` still can.

### Checking and fixing the network from the console

```sh
ip -br link                      # is nic0 UP? (NO-CARRIER = cable/switch problem)
ip -br addr show vmbr0           # must show 192.168.128.16/24
ip route                         # default via 192.168.128.1 dev vmbr0
cat /etc/network/interfaces      # vmbr0: static, bridge-ports nic0
ifreload -a                      # re-apply /etc/network/interfaces
systemctl restart networking     # heavier hammer
ping -c3 192.168.128.1           # router
systemctl status pveproxy sshd   # web UI and SSH daemons
journalctl -b -p err             # errors since boot
```

Known-good `/etc/network/interfaces` stanza:

```
auto vmbr0
iface vmbr0 inet static
	address 192.168.128.16/24
	gateway 192.168.128.1
	bridge-ports nic0
	bridge-stp off
	bridge-fd 0
```

If the interface was renamed (new kernel, moved card) `nic0` will be missing
from `ip -br link`; put the name that *is* there in `bridge-ports` and
`ifreload -a`.

### If the monitor stays black even at the boot menu

The firmware is sending video elsewhere or not posting. Try the other GPU
outputs, then reseat the card. The boot menu is drawn by the firmware, before
any passthrough config applies, so it does not depend on anything in this repo.

### Leaving

`reboot`, and do not touch the boot menu: after 5 seconds the default entry
boots, the GPU is reserved for guests again, the monitor goes dark after the
boot messages, and `ubuntu-gpu` autostarts.

## Drill log

Rehearse §2 and §3 after any change to host boot or network config.

| Date | Section | Outcome | Notes |
|---|---|---|---|
| | | | |
