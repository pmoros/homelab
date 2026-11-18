---
title: "Services"
description: "What each app is, where its data lives, and the settings that matter."
weight: 3
---

All four run from `stacks/workhub/compose.yaml` in the homelab repo. Each one
publishes its port on `127.0.0.1` and the LAN address only, and `tailscale
serve` adds HTTPS on the same port number for the tailnet.

| Service | Image | Port | Data |
|---|---|---|---|
| notes | `zefhemel/silverbullet:2.12.1` | 8445 | `~/repos/work-sessions` (the files themselves) |
| files | `gtstef/filebrowser:2.0.2-stable` | 8446 | `~/repos/work-sessions`, `~/drive`; users/shares in `~/.local/share/workhub/filebrowser` |
| s3 | `dxflrs/garage:v2.5.0` | 8447 | `~/.local/share/workhub/garage/{meta,data}` |
| docs | built from `site/` (Hugo 0.165 → nginx 1.30) | 8448 | none, built into the image |

Not sure which one to use? Start with [Which tool when](choosing/).
jarvis (8443) and VS Code in the browser (8444) also run on this host:
[Other phone services](companions/).
