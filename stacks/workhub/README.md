# workhub

Notes, files, S3 and ops docs for the homelab. You use them from the phone,
and they're laid out around the agentic-sdlc work-sessions repo. Reachable
only from the home LAN and over this host's existing Tailscale connection.

| Port | Service | Tailnet (HTTPS) |
|---|---|---|
| 8445 | notes: SilverBullet over `~/repos/work-sessions` | `https://<host>.<tailnet>.ts.net:8445` |
| 8446 | files: FileBrowser Quantum (`work-sessions`, `~/drive`) | `:8446` |
| 8447 | s3: Garage, one bucket + key per session | `:8447` |
| 8448 | docs: Hugo site (`site/`), the full guide | `:8448` |

**The full documentation is the docs service**, with its source in
`site/content/`: phone quickstart, services, the agentic-sdlc guide
(launching sessions, feeding them from the phone, isolation) and operations.

```sh
mise run workhub-env      # once: .env with paths, LAN IP, tailnet name, secrets
mise run workhub-up       # build + start + tailscale serve
mise run workhub-s3-init  # once: Garage layout, shared buckets, operator key
mise run workhub-session -- attach <session-id>   # per session: bucket, key, phone links
```

Layout: `compose.yaml` · `bin/` (env, serve, garage, session, sync, `ws-s3`) ·
`filebrowser/config.yaml` · `garage.toml` · `systemd/` (sync timer) · `site/`.
