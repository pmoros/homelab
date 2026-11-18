---
title: "Operations"
description: "Running the stack on the server: first deploy, day to day, updates, backups, troubleshooting."
weight: 5
---

Everything is in `stacks/workhub/` of the homelab repo and driven by mise
tasks from the repo root, like the rest of the homelab.

## First deploy

```sh
cd ~/repos/homelab                   # main, read-only reference checkout
mise run workhub-env                 # .env: LAN IP, tailnet name, fresh passwords (mode 600)
mise run workhub-up                  # build docs, start 4 containers, tailscale serve on 8445-8448
mise run workhub-s3-init             # Garage layout, buckets sessions/drive/backups, operator key
# phone captures → git every 10 min
systemctl --user link ~/repos/homelab/stacks/workhub/systemd/workhub-sync.{service,timer}
systemctl --user enable --now workhub-sync.timer
sudo loginctl enable-linger "$USER"
```

Requirements: you're in the `docker` group, Tailscale is up with
`--operator=$USER` (needed for `tailscale serve`), and HTTPS certificates are
enabled for the tailnet.

## Tasks

| Task | Does |
|---|---|
| `mise run workhub-up` | `docker compose up -d --build` + `serve.sh up` |
| `mise run workhub-down` | `serve.sh down` + `docker compose down` (data is kept) |
| `mise run workhub-logs -- <svc>` | follow logs |
| `mise run workhub-session -- attach\|links\|detach\|list <id>` | session buckets and links |
| `mise run workhub-sync` | sync phone captures now |
| `mise run workhub-s3-init` | idempotent Garage bootstrap |

## Network

| Port | Service | Published on | Tailnet |
|---|---|---|---|
| 8445 | notes | `127.0.0.1`, `{{< param lanip >}}` | `https://{{< host >}}:8445` |
| 8446 | files | same | `:8446` |
| 8447 | s3 | same | `:8447` |
| 8448 | docs | same | `:8448` |

The [apps](../apps/) stack (`stacks/apps/`, a separate compose project):

| Port | App | Published on | Tailnet |
|---|---|---|---|
| 8449 | Nextcloud | `127.0.0.1`, `{{< param lanip >}}` | `:8449` |
| 8450 | Collabora (opened by Nextcloud) | `127.0.0.1` only | `:8450` |
| 8451 | Stirling-PDF | `127.0.0.1`, `{{< param lanip >}}` | `:8451` |
| 8452 | changedetection.io | `127.0.0.1`, `{{< param lanip >}}` | `:8452` |
| 8453 | Ghostfolio | `127.0.0.1`, `{{< param lanip >}}` | `:8453` |
| 8454 | Gotenberg (no auth) | `127.0.0.1` only | none |
| 8455 | Portainer (`admin` profile) | `127.0.0.1` only | `:8455` |
| 8456 | Langfuse (`ai` profile) | `127.0.0.1`, `{{< param lanip >}}` | `:8456` |
| 8457 | Langflow (`ai` profile) | `127.0.0.1`, `{{< param lanip >}}` | `:8457` |

Databases, Redis, ClickHouse and the headless browser are never published.

Also on this host, and not part of either stack (see [Other phone services](../services/companions/)):

| Port | Service | Published on | Tailnet |
|---|---|---|---|
| 8443 | jarvis phone page (→ `127.0.0.1:8770`) | `127.0.0.1` only | `:8443` |
| 8444 | VS Code in the browser (→ `127.0.0.1:8000`) | `127.0.0.1` only | `:8444` |

Nothing binds `0.0.0.0`, and nothing is reachable from the internet: no
router ports, no Funnel. `tailscale serve status` lists every tailnet URL.

## Apps stack

```sh
cd ~/repos/homelab
mise run apps-env               # once: stacks/apps/.env + portainer/admin-password (mode 600)
mise run apps-up                # always-on set; `-- ai`, `-- admin` for the optional profiles
mise run apps-down -- ai        # stop a profile; `apps-down` alone stops everything
mise run apps-setup             # re-run first-run setup (idempotent)
mise run apps-logs -- nextcloud
mise run apps-acceptance        # the acceptance scenarios (starts ai/admin, writes and removes test data)
```

Details, memory limits and the security model: [Apps](../apps/).

## Updating

Bump the pinned tag in `compose.yaml` on a branch → PR → merge →
`git pull && mise run workhub-up` on the host.

## Backups

| What | Where | How |
|---|---|---|
| Notes, small session files | `~/repos/work-sessions` | already in git (sync timer) |
| S3 objects and metadata | `~/.local/share/workhub/garage` | copy while stopped, or replicate to a NAS/cloud bucket with rclone |
| FileBrowser users and shares | `~/.local/share/workhub/filebrowser` | copy |
| Drive | `~/drive` | plain files: rsync/restic |
| Secrets | `stacks/workhub/.env` | in 1Password "homelab workhub" |
| Nextcloud files (photos) | `NEXTCLOUD_DATA_DIR` | restic/rsync while Nextcloud is in maintenance mode (`occ maintenance:mode --on`) |
| App databases | Postgres in `nextcloud-db`, `ghostfolio-db`, `langfuse-db` | `docker compose exec <db> pg_dump -U <app> <app> > dump.sql` |
| Langfuse blobs | Garage bucket `langfuse` | with the rest of Garage |
| Apps secrets | `stacks/apps/.env`, `stacks/apps/portainer/admin-password` | in 1Password "homelab apps" |

## Troubleshooting

| Symptom | Check |
|---|---|
| Tailscale URL doesn't load | `tailscale serve status`; `bin/serve.sh up`; is the phone's Tailscale on? |
| LAN URL doesn't load | `docker compose ps`; did the LAN IP change? Update `LAN_IP` in `.env`, then `workhub-up` |
| Phone edits not on the Mac | `journalctl --user -u workhub-sync`: rebase conflict or secret scan failure stop the push |
| Sync log says "is on local/…, not main; skipping" | A session switched the shared `~/repos/work-sessions` checkout to its own branch. Captures are safe on disk and sync once it's back on `main`. Set `WORKHUB_SYNC_BRANCH` only if you really want another branch |
| "file > 10 MB" in sync log | move it to the session bucket (`ws-s3`) or `drive/` |
| S3 `AccessDenied` from an agent | it's using a bucket other than its own, or the session isn't attached |
| `apps-up -- ai` says not enough memory | stop something (`apps-down -- ai` elsewhere, a test VM) or `--force` if you know it's fine |
| An app keeps restarting | `mise run apps-logs -- <svc>`; look for "heap out of memory" (raise its limit) or a failed migration |
| Office documents won't open | use the tailnet URL (the editor needs HTTPS); `mise run apps-setup` re-applies the Collabora settings |
| changedetection: "Fetch blocked … private/reserved IP" | by design; see its page to allow LAN targets |
| notes shows a stale page | pull to refresh. SilverBullet watches the disk and picks up changes within seconds |

## Where it runs

It runs on **ubuntu-gpu** for now. That VM is off while Windows11 has the
GPU, and workhub is down with it. The target is an always-on LXC on trinity,
which first needs data storage (the guest pool has about 13 GB free). To move:
`workhub-down`, copy `~/.local/share/workhub`, `~/drive` and the work-sessions
checkout, run `workhub-env` on the new host, then `workhub-up`. The tailnet
name changes to the new host's, so update the home-screen links.

The spike that evaluates this, with options, pros and cons, characteristics
and capacity numbers, is [pmoros/homelab#18](https://github.com/pmoros/homelab/issues/18).
