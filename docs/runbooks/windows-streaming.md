# Runbook: streaming the Windows 11 VM (Sunshine + Moonlight)

`Windows11` (VM 100, `192.168.128.72`) is a Sunshine host: its desktop is
captured from a virtual display rendered by the passed-through GTX 1660 SUPER,
encoded with NVENC, and played by Moonlight on a client, with audio. No
monitor needs to be plugged into the server.

## Daily use

```sh
# Windows11 and ubuntu-gpu share the GPU: stop one before starting the other.
ssh root@192.168.128.16 'qm shutdown 103 && qm start 100'
mise run windows-desktop          # opens the stream; quit with Ctrl+Option+Shift+Q
ssh root@192.168.128.16 'qm shutdown 100 && qm start 103'
```

While a client is connected the virtual display is the only active one and
takes the client's resolution; the Proxmox web console for VM 100 shows
nothing until the stream ends.

## What is managed, and by what

| Piece | Where |
|---|---|
| NVIDIA driver (floor 465.89; older ones fail with code 43 in a VM) | role `windows_streaming` |
| Virtual display (VirtualDrivers/Virtual-Display-Driver) and its modes | role, `vdd_settings.xml.j2` |
| Virtual speaker for stream audio (VB-CABLE) | role |
| Sunshine install, `sunshine.conf`, web UI credentials, service | role |
| Static address `192.168.128.72`, network profile Private | role |
| Web UI password | `SUNSHINE_PASSWORD` in `secrets/prod.sops.yaml` (user `pmoros`) |
| Moonlight pairing on a client | `scripts/moonlight-pair.sh` |

Converge with `mise run ansible-windows` (the VM must be running).
Web UI: `https://192.168.128.72:47990` (self-signed certificate).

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
   `scripts/with-secrets.sh ansible-playbook ansible/playbooks/windows.yaml -e ansible_host=<dhcp address>`.
   It reboots Windows for the driver and ends by moving it to the static address.
3. `mise run ansible-windows` again, now against the static address.
4. Read the virtual display's `device_id` ("VDD by MTT") from the top of
   `C:\Program Files\Sunshine\config\sunshine.log`; if it differs from
   `windows_streaming_display_id` in the role defaults, update it and re-run.
5. On each client machine: `mise run moonlight-pair`, then `mise run windows-desktop`.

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
