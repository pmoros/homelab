# ADR-005: Tailscale for remote access

Date: 2026-11-13 · Status: accepted

## Context

The lab is only reachable from its LAN (`192.168.128.0/24`). I want my Mac and
phone to reach trinity, `ubuntu-gpu` and the Windows streaming hosts from
outside, without opening a router port. The host is headless (ADR-004) and the
two GPU VMs take turns, so access cannot depend on a particular guest being up.

## Decisions

1. **Hosted Tailscale**, not self-hosted Headscale. A free personal tailnet
   covers this; running the coordination server myself would add a thing that
   must itself be reachable when I am away.
2. **trinity runs Tailscale on the host, as a subnet router** for `lan_cidr`.
   It is the one machine that is always up, it reaches every guest on the LAN
   (PVE UI, Windows11 and Win-testing for Moonlight, ubuntu-server) without an
   agent in each, and it is the way in when no guest is running.
3. **ubuntu-gpu also joins directly.** Its name and address then work even if
   the subnet route is down. Guests that are rebuilt at will or only reached
   occasionally stay behind the route; adding one is a group entry in the
   `guests` output (`tailnet`).
4. **Tailscale SSH stays off.** Hosts keep the `~/.ssh/homelab` key flow
   (baseline role); Tailscale only provides the network path.
5. **Everything is code.** The ACL, MagicDNS and the join keys live in
   OpenTofu (`infra/tailscale.tf`, provider `tailscale/tailscale`); membership
   of the hosts is the ansible role `tailscale`. The policy in git is the only
   one: console edits are drift and are reverted on apply.
6. **Tags, not users, own servers.** trinity is `tag:subnet-router` and
   `ubuntu-gpu` is `tag:server`. Tagged nodes never expire their key, and the
   policy gives tagged nodes no outbound access, so a compromised server cannot
   reach the Mac or phone. `autoApprovers` approves trinity's LAN route, so
   there is no console step. The OpenTofu OAuth client carries its own tag
   (`tag:homelab-tofu`), which owns the two role tags: a client can only mint
   join keys for tags it owns.
7. **Hosts keep their own resolver and routes.** The role joins with
   `--accept-dns=false` and `--accept-routes=false`: the PVE playbook pins
   `/etc/resolv.conf`, and accepting routes on a node inside the advertised LAN
   could loop traffic.

## Consequences

- One manual bootstrap step remains: creating the Tailscale OAuth client (Trust credentials) and
  putting its credentials into `secrets/prod.sops.yaml`
  ([bootstrap](../bootstrap.md#tailscale-oauth-client)). `mise run plan` and
  `mise run apply` need them from then on.
- The join keys are stored in the encrypted state (ADR-002). They are only read
  when a host first joins, expire after 90 days and are recreated by the
  provider when they lapse.
- If a Windows VM holds the GPU, `ubuntu-gpu` is off and its tailnet name does
  not answer; reach the Windows VMs and the PVE UI through trinity.
- Tailscale on the host is a new way in: it must be covered in the
  [offline-access runbook](../runbooks/offline-access.md) as an alternative to
  the cable when the internet works, and it is not one when it does not.
