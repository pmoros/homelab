---
title: "Launching work sessions"
description: "Start a session at the desk or from the phone, add worktrees, and connect it to workhub."
weight: 1
---

## The short version

```sh
# 1. start the session (in Claude Code, from the reference checkout)
cd ~/repos/agentic-sdlc && claude
> start a work session for "<goal>"            # runs the start-work-session skill

# 2. connect it to workhub: own S3 bucket + phone links
cd ~/repos/homelab && mise run workhub-session -- attach ADH-019-my-thing

# 3. work in its tmux session
tmux attach -t cw-ADH-019-my-thing
```

## 1. Start the session

**At the desk.** Run Claude Code from `~/repos/agentic-sdlc`, the reference
checkout, never from inside another session's worktree, and ask it to *start a
work session*. The `start-work-session` skill:

1. shows the repo doctrine reminder,
2. asks which repos under `~/repos/` the work targets,
3. runs `#initialize_work_session_folder`, which creates `sessions/<id>/` from
   the template, registers it in `SESSIONS_STATE.md`, opens the item's episode
   and adds the mandatory `worktrees/agentic-sdlc/`,
4. runs `#create_work_tree` once per target repo, giving each its own branch
   and worktree in `sessions/<id>/worktrees/<repo>/`,
5. creates the tmux session `cw-<id>` and loads the session `.env` into it.

Session ids are the ticket key when there is one (`IO-101`), otherwise the
next `ADH-NNN`. The folder name is `<id>-<slug>`.

The same steps without an agent:

```sh
cd ~/repos/agentic-sdlc
scripts/init-session.sh ADH-019-my-thing --goal "One-line goal" --scope M --task-type feat
scripts/create-worktree.sh ~/repos/homelab \
  --dest ~/repos/work-sessions/sessions/ADH-019-my-thing/worktrees/homelab \
  --branch feat/my-thing
```

Picking up a `done`, `on hold` or `in review` item again opens a new episode
rather than a new session: `scripts/init-session.sh --reopen-item ADH-019 --goal "…"`.

**From the phone.** Sessions need a shell, so ask an agent:

- open **herdr mobile** or the [**jarvis**](../../services/companions/) phone page
  (`https://{{< host >}}:8443`, hold to talk),
- talk to the agent running in `~/repos/agentic-sdlc`: *"start a work
  session for <goal>, targeting homelab, then attach it to workhub and give me
  the phone links"*.

The agent runs the same skill. You approve its prompts from the phone.

## 2. Add more worktrees later

Ask the session's agent for `#create_work_tree <repo>`. Each repo gets one
worktree and one branch per session. Two sessions never share a worktree.

## 3. Connect the session to workhub

```sh
cd ~/repos/homelab
mise run workhub-session -- attach ADH-019-my-thing
```

This:

- creates bucket `ws-adh-019-my-thing` and key `ws-adh-019-my-thing`, which can
  reach **only** that bucket,
- writes the key into `sessions/ADH-019-my-thing/.env` inside a managed
  `# >>> workhub` block (gitignored, mode 600) and refreshes the `cw-<id>`
  tmux environment,
- prints the session's phone links:

```text
phone links for ADH-019-my-thing (tailnet HTTPS · home LAN):
  spec     {{< url notes raw "/sessions/ADH-019-my-thing/SPEC" >}}
  journal  {{< url notes raw "/sessions/ADH-019-my-thing/journal/2026-11-16" >}}
  upload   {{< url files raw "/files/work-sessions/sessions/ADH-019-my-thing/files" >}}
  s3       s3://ws-adh-019-my-thing
```

`attach` refuses ids that have no session folder. It never creates sessions,
so a typo can't produce a stray folder. `links <id>` prints the links again,
and `list` shows which sessions are attached.

## 4. End the session

`#end_work_session` closes the item and removes the worktrees. Then revoke the
session's S3 key:

```sh
mise run workhub-session -- detach ADH-019-my-thing   # key revoked; bucket kept
```
