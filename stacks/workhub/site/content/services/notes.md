---
title: "notes (SilverBullet)"
description: "Plain markdown editing of the work-sessions repo from a browser."
weight: 1
---

URL: {{< url notes >}} · LAN {{< url notes lan >}}

SilverBullet edits the `.md` files in `~/repos/work-sessions` **in place**.
There's no separate database, so whatever you type is immediately the file
agents read and git tracks. Desktop Obsidian can open a work-sessions checkout
as a vault and see the same files.

## What you see, and what's hidden on purpose

Left out of the page list, search and the offline copy through
`SB_SPACE_IGNORE` in `compose.yaml`. You can still open them by exact URL,
so this prevents accidents but doesn't restrict access:

- `sessions/*/worktrees/`: code checkouts. Browse them in **files** instead.
- `sessions/*/tmp/` and `sessions/*/workspaces/`: scratch and machine-local state.
- `work/*.json` and `work/items/`: the control plane. Only
  `define-work-item.sh` writes these. Editing them by hand breaks the framework.

`SESSIONS_STATE.md` is visible but also written by scripts. Read it, don't
edit it.

## Useful pages

- `README`, the home page: the work-sessions overview.
- `work/INBOX`: capture. Add new lines at the top, under the marker.
- `sessions/<id>/SPEC`, `CONTEXT`, `PLAN`, `TASKS`: the session documents.
- `sessions/<id>/journal/YYYY-MM-DD`: a day log. Opening a page that doesn't
  exist yet creates it.

## Settings that matter

- `SB_SHELL_BACKEND=off`: SilverBullet can run shell commands on the server.
  That's turned off.
- Login comes from `SB_USER` in `.env`.
- Offline mode (a service worker) only works over HTTPS, so use the
  Tailscale URL on the phone.
