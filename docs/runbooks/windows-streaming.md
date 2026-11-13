# Runbook: streaming the Windows VMs (Sunshine + Moonlight)

Both Windows VMs are Sunshine hosts, played by Moonlight on a client, with
audio. No monitor needs to be plugged into the server.

| VM | Address | Picture comes from | Encoder |
|---|---|---|---|
| `Windows11` (100) | `192.168.128.72` | a virtual display rendered by the passed-through GTX 1660 SUPER | NVENC (hardware) |
| `Win-testing` (101) | `192.168.128.73` | the emulated display the Proxmox web console also shows | CPU (software) |

`Win-testing` has no GPU, so expect a usable desktop, not a gaming stream.

## Daily use

```sh
# Windows11 and ubuntu-gpu share the GPU: stop one before starting the other.
ssh root@192.168.128.16 'qm shutdown 103 && qm start 100'
mise run windows-desktop          # opens the stream; quit with Ctrl+Option+Shift+Q
ssh root@192.168.128.16 'qm shutdown 100 && qm start 103'

mise run win-testing-desktop      # Win-testing runs beside either GPU VM
```

Sound plays on the client's current output device. If a stream is silent,
check that first (headphones plugged in but not worn, for one).

## The Windows11 web console is blank on purpose

Windows11 has two display adapters: the emulated one that the Proxmox web
console shows, and the virtual display Sunshine streams. Left alone, Windows
treats them as two screens side by side and draws the login screen on the
emulated one, so a Moonlight client sees an empty desktop. The role therefore
**disables the emulated adapter inside Windows**
(`windows_streaming_hide_emulated_display`, on by default for GPU hosts).

What you see in the web console for VM 100 as a result: firmware and the
Windows boot logo, then nothing once Windows has loaded. That is expected.
Reach Windows through Moonlight or SSH.

**To get the web console back for troubleshooting** (stream not working,
virtual display broken, need to see a boot or login problem):

```sh
ssh pmoro@192.168.128.72 "powershell -Command \"Get-PnpDevice -Class Display | Where-Object FriendlyName -eq 'Microsoft Basic Display Adapter' | Enable-PnpDevice -Confirm:\$false\""
```

The web console shows the desktop again within a few seconds, no reboot
needed. If SSH is not reachable either, plug a monitor into the GTX 1660
SUPER: Windows uses a real display on that card regardless of this setting.

**To hide it again**, run `mise run ansible-windows`: the role re-applies the
disabled state. To keep it enabled permanently, set
`windows_streaming_hide_emulated_display: false` for `Windows11` in
`ansible/inventory/windows.yaml` and re-run; the role then enables it.

## What is managed, and by what

| Piece | Where |
|---|---|
| NVIDIA driver (floor 465.89; older ones fail with code 43 in a VM) | role `windows_streaming`, GPU hosts |
| Virtual display (VirtualDrivers/Virtual-Display-Driver) and its modes | role, `vdd_settings.xml.j2`, GPU hosts |
| Emulated display adapter disabled | role, GPU hosts |
| Virtual speaker for stream audio (VB-CABLE) | role |
| Sunshine install, `sunshine.conf`, web UI credentials, service | role |
| Static address (per host in `ansible/inventory/windows.yaml`), network profile Private | role |
| Web UI password | `SUNSHINE_PASSWORD` in `secrets/prod.sops.yaml` (user `pmoros`) |
| Moonlight pairing on a client | `scripts/moonlight-pair.sh` |

Converge with `mise run ansible-windows` (the VMs must be running; one host
only: `mise run ansible-windows -- --limit Win-testing`).
Web UI: `https://<address>:47990` (self-signed certificate).

## Setting up from scratch

1. **Enable SSH in Windows once, by hand** (administrator PowerShell). This is
   the only step that cannot be automated: it is how Ansible gets in.

   ```powershell
   Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
   Set-Service sshd -StartupType Automatic; Start-Service sshd
   Add-Content C:\ProgramData\ssh\administrators_authorized_keys "<contents of ~/.ssh/homelab.pub>"
   icacls C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r /grant "Administrators:F" /grant "SYSTEM:F"
   New-NetFirewallRule -DisplayName sshd -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow
   ```

   The capability install can sit at one progress value for several minutes.
2. First run, while Windows is still on DHCP:
   `mise run ansible-windows -- --limit <name> -e ansible_host=<dhcp address>`.
   On a GPU host it reboots Windows for the driver. It ends by moving the
   guest to its static address.
3. `mise run ansible-windows -- --limit <name>` again, now against the static address.
4. Read the virtual display's `device_id` ("VDD by MTT") from the top of
   `C:\Program Files\Sunshine\config\sunshine.log`; if it differs from
   `windows_streaming_display_id` in the role defaults, update it and re-run.
5. On each client machine: `mise run moonlight-pair` (Windows11) or
   `mise run moonlight-pair -- 192.168.128.73` (Win-testing), then
   `mise run windows-desktop` / `mise run win-testing-desktop`.

## Troubleshooting

- **Moonlight shows the host offline**: is VM 100 running (`qm list`)? Does
  `nc -z 192.168.128.72 47989` connect? If not, check the network profile is
  Private (`Get-NetConnectionProfile`).
- **Stream is blurry or laggy, Sunshine log says `libx264 [software]`**: it is
  capturing the emulated display. Check `output_name` against the log's
  display list and that the NVIDIA adapter is healthy
  (`Get-CimInstance Win32_VideoController`, error code must be 0).
- **GPU shows code 43**: driver older than 465.89, or the VM was started
  without the `gpu` mapping.
- **No sound**: the Proxmox web console never carries audio; Moonlight does.
