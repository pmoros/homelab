---
title: "Phone quickstart"
description: "Set up the iPhone once, then capture into any session from anywhere."
weight: 2
---

## 1. Tailscale

Install Tailscale on the iPhone and sign in with your account. Leave it
connected: it only routes tailnet traffic, so normal browsing is unaffected.

## 2. Add the apps to the home screen

In Safari, open each URL, sign in, then tap **Share → Add to Home Screen**:

| App | URL | Sign in as |
|---|---|---|
| notes | {{< url notes >}} | `pmoros`, password in 1Password "homelab workhub" |
| files | {{< url files >}} | `pmoros`, password in 1Password "homelab workhub" |
| docs | {{< url docs >}} | no login |

They open full screen like apps. notes keeps an offline copy of your pages
and syncs when you're back on the tailnet.

## 3. (Optional) an S3 app

Any S3 client works, for example *S3 Files* on iOS or Cyberduck on the Mac:

- Endpoint: {{< url s3 >}}
- Region: `garage`
- Addressing: **path-style**
- Keys: the operator key `workhub` (1Password). It sees every bucket.
  [Session keys](agentic-sdlc/isolation/) are for agents.

## 4. Daily use

| You want to… | Do this |
|---|---|
| Capture a thought | notes → `work/INBOX.md` → add a line under `<!-- newest entries at the top -->` |
| Add text to a session | notes → `sessions/<id>/journal/<today>` (just open the link; the page is created) |
| Add a photo or PDF to a session | files → `work-sessions/sessions/<id>/files/` → **Upload** |
| Get something an agent produced | files → `sessions/<id>/files/` → download, or **Share** for a link |

The fastest way in is through the session's own links: ask the agent (or run
`mise run workhub-session -- links <id>`), then save them in Safari. See
[Feeding a session from the phone](agentic-sdlc/phone-capture/).
