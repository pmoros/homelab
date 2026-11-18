---
title: "Other phone services on this host"
description: "jarvis and VS Code in the browser: not part of workhub, but they run beside it and complete the phone workflow."
weight: 5
---

workhub carries **content**: text, files and payloads. Two other services on
ubuntu-gpu cover the rest of working from the phone. They aren't in
`stacks/workhub/` and have their own repos and docs. This page says what they
are, how they fit, and what to keep in mind.

| Port | Service | What for | Source |
|---|---|---|---|
| 8443 | **jarvis**: voice and text control of herdr agents | Talk to agents, hear when one is blocked, approve or reject it | `~/jarvis` (README) |
| 8444 | **VS Code in the browser** (`code serve-web`) | A full editor and terminal on the host when the phone isn't enough (iPad, borrowed laptop) | `~/.config/code-serve-web` |
| 8445–8448 | workhub | Notes, files, S3, these docs | `stacks/workhub` |
| 8449–8457 | [apps](../../apps/) | Nextcloud, Stirling-PDF, changedetection, Ghostfolio, Langfuse, Langflow, Portainer (Gotenberg: host only) | `stacks/apps` |

Both use the same pattern as workhub: they listen on `127.0.0.1`, and
`tailscale serve` adds tailnet-only HTTPS on that port. Neither has a LAN or
internet address.

## jarvis

The phone page ({{< host >}}:8443) is only a mic and a speaker. Speech-to-text,
the model (Claude Haiku), herdr and text-to-speech all run on the PC.

- **Ask** what an agent did, or what it's waiting for.
- **Hear** "<agent> is waiting for your permission". The page also shows a banner and the phone vibrates.
- **Approve or reject** by voice. Jarvis says what the agent wants and which
  option it will pick, then needs an explicit *yes* on a later turn. The
  confirmation expires after 120 s, and it's refused if the dialog changed.
  It never picks "always allow / don't ask again".
- **Send instructions** to an agent.
- Access requires a tailnet login that matches `JARVIS_ALLOWED_USERS`. Tailscale
  Serve adds that identity, and jarvis checks it.

## Which one when

| You want to… | Use |
|---|---|
| Tell an agent to do something, or answer its permission prompt | **jarvis** (hands-free), or herdr mobile (typing in its terminal) |
| Give an agent context it should keep: requirements, feedback | **notes**, the session journal or SPEC. Then say "read today's journal" via jarvis |
| Give an agent a screenshot, PDF or dataset | **files** or **s3**, plus a journal line saying where |
| Edit code yourself, or run a command | **VS Code in the browser** or herdr mobile |
| Find out how any of this works | **docs** (here) |

An instruction you give through jarvis lives only in the agent's conversation.
If it matters later, also write it in the journal so it ends up in git.

## Things to keep in mind

- **jarvis spans all sessions.** It can read and answer the prompts of
  *every* agent in herdr, whichever session it belongs to. That's the point
  of it, but it means jarvis sits outside the per-session isolation workhub
  provides. See [Isolation](../../agentic-sdlc/isolation/).
- **VS Code in the browser is a shell as `pmoros`.** It's the same trust
  level as SSH. Keep its connection token in 1Password.
- **Status (Nov 2026):** jarvis's phone page is still on a feature branch
  (pmoros/jarvis PR #2, with #3 and #4 open) and is started by hand rather than
  as a systemd service, so it doesn't come back after a reboot. Its README
  has the setup. This page will describe how to run it once that's merged.
