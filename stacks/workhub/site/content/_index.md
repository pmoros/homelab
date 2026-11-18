---
title: "workhub"
description: "Notes, files and S3 for the homelab. You use them from the phone, and they're laid out around your agentic-sdlc work sessions."
---

workhub is four small web services on **{{< host >}}**. You can only reach
them from the home network or over this host's Tailscale connection. Nothing
is exposed to the internet, and no other tailnet machines were added.

| Service | Over Tailscale (HTTPS) | On the home LAN (HTTP) | What it's for |
|---|---|---|---|
| **notes**: SilverBullet | {{< url notes >}} | {{< url notes lan >}} | Edit the markdown in `work-sessions`: inbox, specs, journals |
| **files**: FileBrowser Quantum | {{< url files >}} | {{< url files lan >}} | Upload and download files: session `files/`, your `drive/` |
| **s3**: Garage | {{< url s3 >}} | {{< url s3 lan >}} | S3 API: one bucket per session, plus `drive` and `backups` |
| **docs**: this site | {{< url docs >}} | {{< url docs lan >}} | How it all works and how to run it |

{{< note >}}
**Use the Tailscale URLs.** They're HTTPS with a real certificate and work
anywhere, home included, as long as Tailscale is on on the phone. The LAN
URLs are a fallback over plain HTTP.
{{< /note >}}

Beside it, a second stack of [self-hosted apps](apps/) on ports 8449–8457:
Nextcloud (photo backup, office documents), Stirling-PDF, Gotenberg,
changedetection.io, Ghostfolio, and on demand Langfuse, Langflow and Portainer.

## How it fits together

```text
 iPhone / Mac ── Tailscale (HTTPS :8445-8448) ─┐
 home Wi-Fi ──── LAN (HTTP, {{< url notes raw >}}…) ─┤
                                               ▼
              ubuntu-gpu  127.0.0.1 / LAN_IP only
   ┌──────────┬──────────┬──────────┬──────────┐
   │  notes   │  files   │    s3    │   docs   │
   └────┬─────┴────┬─────┴────┬─────┴──────────┘
        │          │          │
  ~/repos/work-sessions   ~/drive   ~/.local/share/workhub/garage
        │  (git: sync timer → GitHub every 10 min)
        ▼
  sessions/<id>/ { SPEC.md, files/, journal/, docs/, worktrees/ … }
        ▲
  agents in tmux session cw-<id> work here
```

The point is that **the phone writes straight into the session folder an
agent is working in**. Uploads to `sessions/<id>/files/` are on the agent's
disk the moment they finish. The sync timer exists only to get them into git
and over to the Mac.

## Start here

- [Phone quickstart](quickstart/): set up the iPhone in five minutes.
- [Agentic SDLC](agentic-sdlc/): how sessions work, how to launch them, how
  to feed them from the phone, and how they're kept apart.
- [Services](services/): what each workhub app does and the details that matter.
- [Apps](apps/): Nextcloud, PDF tools, page watching, portfolio, LLM tooling, Portainer.
- [Operations](operations/): starting, stopping, updating, backups, and
  moving the stack.
