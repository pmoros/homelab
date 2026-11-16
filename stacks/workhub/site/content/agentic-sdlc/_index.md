---
title: "Agentic SDLC"
description: "Your framework for running real work with AI coding agents, and where workhub fits in it."
weight: 4
---

[agentic-sdlc](https://github.com/pmoros/agentic-sdlc) is a portable toolbox
for AI coding agents (Claude Code, Copilot, …): commands, rules, skills and
guardrails for running **work sessions**. It holds tools only. Your actual
backlog and session history live in the private
[work-sessions](https://github.com/pmoros/work-sessions) repo, created from
`work-sessions-template`.

## Two planes

| | Control plane: the **Work Item** | Execution plane: the **Session** |
|---|---|---|
| What | The lasting record of one piece of work | One bounded stretch of work on an item |
| Where | `work/items/<id>.json` | `sessions/<id>/` (episodes: `<id>--e2`, …) |
| Written by | `scripts/define-work-item.sh`, the only writer, with a lock | `init-session.sh`, the agent, you (from the phone, too) |
| Views | `backlog.json`, `wip.json`, `archive.json` are **generated** | `SESSIONS_STATE.md`, one row per episode |

State flows one way. Nothing downstream of `work/items/<id>.json` is edited by
hand. If you're about to edit `backlog.json` or `SESSIONS_STATE.md`, go through
the scripts instead.

## The pipeline

```text
INBOX ─#triage-inbox─▶ Work Item ─start-work-session─▶ Session
                                                         │
  discovery → SPEC.md (BDD: Given/When/Then)             │
      → Gate A: fresh-context reviewer, then your approval
      → TDD implementation in the session's worktrees
      → fresh-context QA
      → Gate B: you approve the push / PR
      → #end_work_session (item → done, worktrees removed)
```

Conventional commits throughout. Pushes and PRs always need your explicit
approval.

## Anatomy of a session

```text
~/repos/
  agentic-sdlc/     tools, read-only reference checkout (default branch)
  homelab/ …        target repos, read-only reference checkouts
  work-sessions/
    work/INBOX.md            raw capture (the phone can write here)
    work/items/<id>.json     control plane (scripts only)
    sessions/<id>/
      CONTEXT.md PLAN.md SPEC.md TASKS.md WORKLOG.md
      files/      inputs/outputs worth keeping   ← phone uploads land here
      docs/       write-ups, runbooks
      journal/    YYYY-MM-DD.md day logs         ← phone text lands here
      adrs/ deployments/ scripts/
      tmp/        throwaway (gitignored)
      workspaces/ machine-local (gitignored)
      worktrees/  git worktrees: agentic-sdlc/ + one per target repo (gitignored)
      .env        session env, loaded into tmux cw-<id> (gitignored)
```

Every session runs in its own tmux session, `cw-<id>`, whose environment comes
from `sessions/<id>/.env`. All code changes happen in that session's
worktrees, never in `~/repos/<repo>` directly.

## Where workhub plugs in

- **notes** edits the session's markdown and the inbox.
- **files** uploads into `sessions/<id>/files/` and serves agent output back.
- **s3** gives each session its own bucket for anything too big for git.
- The **sync timer** commits phone captures, one commit per session, and
  pushes them so the Mac sees them.

Next: [launch a session](launching-sessions/) → [feed it from the
phone](phone-capture/) → [how sessions are kept apart](isolation/).
