---
title: "Portainer"
description: "Docker UI for ubuntu-gpu. Off by default (admin profile), tailnet only."
weight: 8
---

URL: {{< url portainer >}} (tailnet only) · user `admin`, password in
`stacks/apps/portainer/admin-password` · starts with `mise run apps-up -- admin`

## What it's for

Looking at containers, logs, volumes and resource use from a browser or the
phone, and restarting something without SSH.

## First login

Sign in as `admin`. The password was set at first start from the file above,
so there's no "create the admin" window anyone else could grab.

## Examples

| You want to… | Where |
|---|---|
| See why an app is restarting | **Containers** → the container → **Logs** |
| Check memory per container | **Containers** (stats column) or the container's **Stats** |
| Restart Nextcloud after an upgrade | **Containers** → `apps-nextcloud-1` → **Restart** |
| See every compose stack | **Stacks** (workhub and apps show as "limited": they're managed by mise, not Portainer) |

## Why it's off by default

Portainer mounts the Docker socket, which is **root on the host**: anyone
signed in to Portainer can do anything to ubuntu-gpu. So it is:

- in the `admin` profile, started only when you want it, and stopped after
  (`mise run apps-down -- admin`)
- on `127.0.0.1` and the tailnet only, **never the LAN**
- the one place where a stolen password means a compromised host

Don't change stacks from Portainer. The compose files in the homelab repo are
the source of truth; edits made in Portainer are lost on the next
`apps-up`.
