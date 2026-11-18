---
title: "Nextcloud + Collabora"
description: "iPhone camera-roll backup and office documents edited in the browser."
weight: 1
---

URL: {{< url nextcloud >}} · LAN {{< url nextcloud lan >}} · user `pmoros`,
password `NEXTCLOUD_ADMIN_PASSWORD` in `stacks/apps/.env`

## What it's for

Two things workhub can't do, and nothing else:

1. **Back up the iPhone camera roll** automatically (Nextcloud iOS app).
2. **Edit Word/Excel/PowerPoint files in the browser** (Collabora Online).

Notes, session files and S3 stay in [workhub](../../services/): Nextcloud is
not a third place for those.

## First login

1. Open {{< url nextcloud >}} and sign in as `pmoros`.
2. **iPhone:** install the Nextcloud app → server
   `https://{{< host >}}:{{< param nextcloudport >}}` → sign in (it opens the
   browser login and creates an app password).
3. In the app: **More → Settings → Auto upload** → turn on Photos (and Videos),
   folder `/Photos/iPhone`, "Upload in background".
4. **Tailscale on the iPhone:** Settings → On Demand → on for cellular and
   other Wi-Fi, so uploads work away from home. The upload only runs while
   Tailscale is connected.

## Examples

| You want to… | Do this |
|---|---|
| Free up space on the phone | Check the photos are in Nextcloud `/Photos/iPhone`, then delete them on the phone |
| Edit a `.docx` someone sent you | Upload it to Nextcloud (or save it there from the iOS share sheet), tap it → Collabora opens |
| Make a quick spreadsheet | **+ New → Spreadsheet** in Nextcloud |
| Give an agent a photo | Download it from Nextcloud, then upload to the session's `files/` in [files](../../services/files/), or put it in the session bucket |

## How the editor is wired (and its limits)

- Nextcloud and Collabora talk **directly over their private network**
  (`http://collabora:9980` and back to `http://nextcloud`). Your browser loads
  the editor from {{< url collabora >}}.
- **Office editing works on the tailnet URL only.** The editor needs HTTPS,
  and the LAN URL is plain HTTP. Everything else in Nextcloud works on both.
- Collabora's admin console is off, and it only accepts conversion and
  document requests from the Nextcloud container's address.
- Collabora runs without extra Linux capabilities, so it uses a slightly
  slower sandbox. Fine for one person.

## Settings that matter

- `bin/setup.sh nextcloud` (run by `apps-up`, idempotent): trusted domains
  (tailnet name, LAN IP, `nextcloud` for Collabora's callbacks), cron
  background jobs, Collabora URLs, preview generation for HEIC/JPEG/PNG/video.
- Nextcloud follows the scheme each request arrives with: https links on the
  tailnet (Tailscale sends `X-Forwarded-Proto`), http on the LAN. Login
  throttling sees each client's real address: LAN clients directly, tailnet
  clients through `X-Forwarded-For` from the trusted gateway.
- Data: user files in `NEXTCLOUD_DATA_DIR` (default
  `~/.local/share/homelab-apps/nextcloud/data`, owned by www-data, uid 33).
  Point it at a bigger disk before the photo library grows.
- Server-side encryption is off: one user, own hardware, and it makes
  recovery much harder.
