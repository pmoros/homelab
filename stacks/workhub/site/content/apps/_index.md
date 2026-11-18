---
title: "Apps"
description: "Self-hosted apps beside workhub: Nextcloud, Stirling-PDF, Gotenberg, changedetection, Ghostfolio, Langfuse, Langflow, Portainer."
weight: 4
---

A second compose project, `stacks/apps/` in the homelab repo, separate from
workhub, so either can be restarted without touching the other. Same network
rules: `127.0.0.1` and the LAN address only, `tailscale serve` for HTTPS on the
tailnet, nothing on `0.0.0.0` or the internet.

| App | Tailnet (HTTPS) | LAN (HTTP) | Runs | What it's for |
|---|---|---|---|---|
| [Nextcloud](nextcloud/) + Collabora | {{< url nextcloud >}} | {{< url nextcloud lan >}} | always | iPhone photo backup, office documents in the browser |
| [Stirling-PDF](stirling-pdf/) | {{< url stirling >}} | {{< url stirling lan >}} | always | PDF toolbox for people: merge, split, OCR, sign, convert |
| [Gotenberg](gotenberg/) | — | — | always | PDF API for scripts and agents, `http://127.0.0.1:8454` only |
| [changedetection.io](changedetection/) | {{< url changedetection >}} | {{< url changedetection lan >}} | always | Watch web pages for changes, JS pages included |
| [Ghostfolio](ghostfolio/) | {{< url ghostfolio >}} | {{< url ghostfolio lan >}} | always | Portfolio and net-worth tracking |
| [Langfuse](langfuse/) | {{< url langfuse >}} | {{< url langfuse lan >}} | on demand (`ai`) | LLM traces, evals, prompt management |
| [Langflow](langflow/) | {{< url langflow >}} | {{< url langflow lan >}} | on demand (`ai`) | Visual builder for LLM flows |
| [Portainer](portainer/) | {{< url portainer >}} | — | on demand (`admin`) | Docker UI for this host |

Collabora (the office editor) has its own port, {{< url collabora >}}, which
Nextcloud opens for you; you never visit it directly.

## Starting and stopping

```sh
cd ~/repos/homelab
mise run apps-up                 # always-on set
mise run apps-up -- ai           # + Langfuse, Langflow (checks free memory first)
mise run apps-up -- admin        # + Portainer
mise run apps-down -- ai         # stop just the AI apps
mise run apps-down               # stop everything (data is kept)
```

`apps-up` runs in order: memory check (for `ai`) → Langfuse's S3 key →
`docker compose up` → first-run setup → `tailscale serve` for whatever is
running. Stopped apps lose their tailnet URL until they start again.

## Memory

ubuntu-gpu has no swap and about 9 GiB free with workhub, jarvis and VS Code
running, so every service has a memory limit and the heavy apps are opt-in.

| Set | Limits | Measured at idle (Nov 2026) |
|---|---|---|
| Always on | 7.25 GiB | 2–3 GiB (Stirling-PDF and Collabora are most of it) |
| `ai` (Langfuse incl. ClickHouse, Langflow) | 6.6 GiB | ~2.8 GiB (Langfuse web alone ~1.1 GiB) |
| `admin` (Portainer) | 0.25 GiB | ~70 MiB |

With everything running, about 4.5 GiB stays available on the host.

`apps-up -- ai` refuses to start when available memory is below the `ai`
limits plus 1 GiB, and says how much is missing. `--force` overrides it.
Stop `ai` when you're done with it.

## Security model, in short

- **Every UI needs a login** from the moment `apps-up` returns (Stirling-PDF
  and Langfuse load their page shell for anyone, but nothing works or shows
  data without signing in). Passwords
  are generated into `stacks/apps/.env` (mode 600) by `mise run apps-env`; keep
  them in 1Password ("homelab apps").
- **No self-signup** anywhere: Nextcloud has no registration app, Ghostfolio's
  signup is turned off by setup, Langfuse has `AUTH_DISABLE_SIGNUP`, Langflow
  creates new users inactive.
- **Each app has its own database and network.** No shared Postgres; no app can
  reach another app's database, and none joins workhub's network. Langfuse
  reaches Garage through its published LAN port with a key that can only use
  bucket `langfuse`.
- **Root-equivalent or unauthenticated things are not on the LAN:** Portainer
  (Docker socket) is loopback + tailnet and off by default; Gotenberg (no auth)
  and every database, Redis and ClickHouse are not reachable from outside.
