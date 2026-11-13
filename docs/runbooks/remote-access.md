# Remote access over Tailscale

How to reach the lab from the Mac or phone when not on the LAN. Design and
reasons: [ADR-005](../adr/005-tailscale-remote-access.md). It needs the
internet at both ends; with no internet use the
[offline-access runbook](offline-access.md).

## What is on the tailnet

| Name | Kind | Tag | Why |
|---|---|---|---|
| `trinity` | PVE host, subnet router for `192.168.128.0/24` | `tag:subnet-router` | always up; reaches every LAN guest |
| `ubuntu-gpu` | VM | `tag:server` | direct access to the GPU VM |
| Mac, phone | my devices | none (my user) | clients |

Windows11, Win-testing, ubuntu-server and Portainer have no agent: they are
reached through trinity's route at their LAN addresses.

## Connecting

| Goal | Command or address |
|---|---|
| Proxmox UI | `https://trinity:8006` (or `https://192.168.128.16:8006`) |
| Shell on the host | `ssh root@trinity` |
| Shell on the GPU VM | `ssh pmoros@ubuntu-gpu` |
| Portainer | `https://192.168.128.62:9443` (when docker-vm exists) |
| Stream Windows11 | Moonlight to `192.168.128.72` |
| Stream Win-testing | Moonlight to `192.168.128.73` |

SSH uses the usual `~/.ssh/homelab` key. Names are MagicDNS names; from a
client that does not use Tailscale DNS, use the `100.x` address from
`tailscale status`.

On the phone, switch the Tailscale app on and use the same names. Subnet routes
are accepted by default on iOS and macOS.

### When ubuntu-gpu is stopped

The two GPU VMs take turns (ADR-004). While Windows11 has the GPU, `ubuntu-gpu`
is off and its name does not answer. Use trinity as the jump host, and start or
stop guests from there:

```sh
ssh root@trinity qm list
ssh -J root@trinity pmoros@192.168.128.71     # any LAN guest through the host
```

## One-time setup

1. Install the Tailscale app on each device and sign in with the same account.
2. Create the OAuth client and store it (below).
3. `mise run apply`: creates the policy, MagicDNS and the join keys.
4. `mise run ansible-pve` then `mise run inventory && mise run ansible-guests`:
   installs Tailscale and joins trinity and `ubuntu-gpu` (the join key is read
   from state; the route needs no approval in the admin console).
5. `mise run acceptance` checks the result; do the phone drill below.

### Tailscale OAuth client

OpenTofu manages the tailnet through an OAuth client (the admin console calls
the page **Trust credentials**; OAuth is one credential type there).

1. A credential can only be limited to tags the policy already declares, and
   it can only mint join keys for tags it owns, so it carries one owner tag.
   On a fresh tailnet, add this to Access controls once by hand and save:

   ```json
   "tagOwners": {
     "tag:homelab-tofu": ["autogroup:admin"]
   }
   ```

   `mise run apply` replaces the policy with the one in the repo, which keeps
   that tag and lets it own `tag:server` and `tag:subnet-router`.
2. Settings → Trust credentials → Credential → OAuth. Give **Write** access
   to Policy File, DNS and Auth Keys, and select the single tag
   `tag:homelab-tofu` (not the role tags). Generate it and copy the ID and
   secret: the secret is shown once.
3. Add them to `secrets/prod.sops.yaml` (`sops secrets/prod.sops.yaml`) as
   `TAILSCALE_OAUTH_CLIENT_ID` and `TAILSCALE_OAUTH_CLIENT_SECRET`, and keep a
   copy in 1Password (vault Personal, tag `homelab`, item "homelab tailscale oauth").

## LAN hosts reached through the route

Hosts reached by LAN address need that address to stay put. Where the router
cannot reserve it (no admin access), the host pins its own address instead.

| Host | Address | How it is pinned | Used for |
|---|---|---|---|
| Caseware laptop (`CO-C4WYJJNX6K`) | `192.168.128.5` | on the laptop: Wi-Fi → Details → TCP/IP → "Using DHCP with manual address" (2026-11-13) | SSH from the phone (herdr). The laptop's `.local` name does not resolve over Tailscale: use the address. |

The router does not know about a self-pinned address, so it could lease it to
another device after the host has been off for a long time. If the phone
connection stops working, check who answers at the address
(`arp -a | grep 192.168.128.5`) before suspecting Tailscale. If the laptop's
Private Wi-Fi address is rotating, set it to Fixed.

## Operating it

- **Add a device (phone, laptop):** install the app and sign in. The policy lets
  every device of my user reach everything; nothing in the repo changes.
- **Add a guest to the tailnet:** add `"tailnet"` to its `groups` in
  `infra/outputs.tf`, then `mise run apply`, `mise run inventory`,
  `mise run ansible-guests`.
- **Roll the join keys:** `tofu -chdir=infra apply -replace=tailscale_tailnet_key.router
  -replace=tailscale_tailnet_key.server` via `mise run apply`. Joined hosts are
  unaffected: a key is only used at first join, and tagged nodes never expire.
  Keys lapse after 90 days and are recreated on the next apply.
- **Change the policy:** edit `infra/tailscale.tf` and apply. Console edits are
  reverted. The policy's own `tests` block rejects a change that would let a
  server reach my devices.
- **A host fell off the tailnet:** `ssh` in over the LAN (or the offline-access
  runbook) and run `mise run ansible-pve` / `ansible-guests` again; it rejoins
  with the join key from state. If the key lapsed, `mise run apply` first.

## Drill log

Record each rehearsal of "the phone reaches the lab from outside the house"
(mobile data, Wi-Fi off: Proxmox UI at `https://trinity:8006`, SSH to
`ubuntu-gpu`).

| Date | Result |
|---|---|
| 2026-11-13 | Pass: phone on mobile data, Tailscale on, SSH to the Caseware laptop at `192.168.128.5` through trinity's subnet route |
