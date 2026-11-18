---
title: "Isolation between sessions"
description: "What keeps one session's files, credentials and history away from another's, and where that stops."
weight: 3
---

## What's guaranteed

| Layer | Mechanism | Enforced by |
|---|---|---|
| **Code** | Each session works only in its own worktrees, one branch per repo per session. Reference checkouts in `~/repos` are never edited | agentic-sdlc (`create-worktree.sh`, Reference Repo Policy) |
| **Session folder** | Every phone link points inside `sessions/<id>/`. `workhub-session` validates the id, refuses sessions that don't exist and never creates folders | `bin/workhub-session.sh` |
| **S3** | Bucket `ws-<id>` per session. Key `ws-<id>` is allowed on that bucket and **no other**, and Garage refuses anything else. `attach` re-applies exactly that grant every time | Garage permissions |
| **Credentials** | The session key lives only in `sessions/<id>/.env` (gitignored, mode 600) and in that session's tmux env, `cw-<id>`. Other sessions' tmux environments never get it | `.gitignore`, `session-tmux.sh`, `workhub-session.sh` |
| **AWS vs workhub** | workhub uses `WORKHUB_S3_*` names, never `AWS_*`. `ws-s3` clears `AWS_PROFILE` and ignores `~/.aws`, so the session's AWS profile and its bucket key can't override each other | `bin/ws-s3` |
| **Git history** | The sync commits **one commit per session** (plus one for the inbox). It only stages phone paths, runs only while the shared checkout is on `main` (never commits onto or pushes a session's own branch), skips runs when something else is already staged or a git operation is in progress, never commits files over 10 MB, and gitleaks-scans the commits it is about to push | `bin/sync-work-sessions.sh` |
| **Control plane** | notes leaves `work/*.json`, `work/items/` and every session's worktrees and tmp out of its page list, search and offline copy. Only `define-work-item.sh` (locked) writes items | `SB_SPACE_IGNORE`, the framework |
| **Revocation** | `detach` deletes the session's key. The bucket stays readable to the operator key only | `workhub-session.sh detach` |

Checking it:

```sh
cd ~/repos/homelab/stacks/workhub
docker compose exec s3 /garage key info ws-adh-018-workhub-stack   # lists exactly one bucket
mise run workhub-session -- list
# inside cw-ADH-018…: listing another session's bucket fails with AccessDenied
bin/ws-s3 ls s3://ws-some-other-session/
```

## Where isolation stops

{{< note warn >}}
**Everything runs as the same Unix user (`pmoros`).** The apps and every
agent can read any session's folder on disk. A session is kept apart by
convention (paths, worktrees, the framework's rules) and by **credentials**
(S3). There's no OS sandbox between sessions.
{{< /note >}}

- **Your phone login sees all sessions.** notes and files are your operator
  view of the whole work-sessions repo. That's intended, since you work
  across sessions.
- **An agent could still open another session's folder** if told to. The
  framework's rules tell it not to. For stronger guarantees, run the agent
  under Claude Code's sandbox or permission rules limited to `sessions/<id>/`.
  That would be a per-session `.claude/settings.json`, an agentic-sdlc change
  and not part of this stack.
- **Hidden in notes doesn't mean locked.** `SB_SPACE_IGNORE` keeps paths
  out of the page list, search and the phone's offline copy, but you can still
  open a hidden file by typing its exact URL when signed in. It prevents
  accidents; it's not a permission boundary.
- **jarvis spans all sessions.** The voice assistant on `:8443` can read and
  answer permission prompts for every agent in herdr, whichever session it
  belongs to. It asks for an explicit confirmation and never picks "always
  allow", but it isn't scoped per session. Neither is VS Code in the browser
  (`:8444`), which is a shell as `pmoros`. See
  [Other phone services](../../services/companions/).
- **The LAN URLs are plain HTTP.** Anyone on the home Wi-Fi could read that
  traffic. Use the Tailscale URLs.

## Possible next steps

- Per-session FileBrowser users scoped to `sessions/<id>/`, for handing one
  session's upload page to someone else.
- `attach` called automatically by `init-session.sh`, and `detach` by
  `#end_work_session`.
- Agent sandboxing per session, as described above.
