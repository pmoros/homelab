---
title: "files (FileBrowser Quantum)"
description: "Upload, download, preview and share files in work-sessions and your drive."
weight: 2
---

URL: {{< url files >}} · LAN {{< url files lan >}}

There are two sources:

| Source | Folder on the host | Use for |
|---|---|---|
| `work-sessions` | `~/repos/work-sessions` | Uploading into a session: `sessions/<id>/files/` |
| `drive` | `~/drive` | Everything that isn't tied to a session |

Uploads from the phone go through **Upload** in the folder you're in.
Thumbnails and previews work for photos, PDFs and video. Session worktrees can
be browsed and viewed, but they aren't indexed for search.

## Examples

| You want to… | Do this |
|---|---|
| Give a session a screenshot | Open the session's upload link (`sessions/<id>/files/`), tap **Upload**, then tell the agent the file name |
| Read what the agent produced | Open `sessions/<id>/files/` or `docs/` and tap the file to preview it |
| Look at code the agent changed | Browse `sessions/<id>/worktrees/<repo>/` (view only) |
| Move a file from the phone to the Mac without git | Upload it to `drive/inbox/`, then download it from the same URL on the Mac |
| Grab a whole folder | Select it, then **Download**, which gives an archive |
| Find a file you uploaded last week | Search (top bar). It covers `drive` and session folders, but not worktrees |

For anything over 10 MB that belongs to a session, use [s3](../s3/) instead.
See also [Which tool when](../choosing/).

## Sharing

**Share** on a file or folder creates a link. The link only works for devices
that can reach the service, meaning your tailnet or the home LAN. That covers
moving things between your own devices. Sending to someone outside isn't
possible by design.

## Size and git

Anything under `work-sessions/` ends up in git through the sync timer, which
**refuses files over 10 MB**. They stay on disk and are reported in the sync
log. Put big files (videos, datasets, archives) in `drive/` or in the
session's S3 bucket, and link to them from the session's `CONTEXT.md`.

## Settings that matter

- Config: `stacks/workhub/filebrowser/config.yaml`. Admin password:
  `FILEBROWSER_ADMIN_PASSWORD` in `.env`. It's reset to that value on every
  start.
- Sign-ins last 30 days (`tokenExpirationHours: 720`).
- `trustProxyHeaders: true`: Tailscale Serve sits in front. Without it,
  every client would look like `127.0.0.1` and one wrong password would lock
  everyone out.
