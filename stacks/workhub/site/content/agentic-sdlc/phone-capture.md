---
title: "Feeding a session from the phone"
description: "Moving text and files between the phone, the Mac and a running session."
weight: 2
---

Everything here assumes the session is [attached](../launching-sessions/#3-connect-the-session-to-workhub)
and you have its links. If you don't, ask the agent: *"give me the workhub
links for this session"*.

## Text

| What | Where | How |
|---|---|---|
| A thought that isn't tied to a session yet | `work/INBOX.md` | notes → INBOX, one line at the top: `- 2026-11-16 18:05 — …`. Later, `#triage-inbox` turns it into a Work Item |
| Context, requirements or feedback for a session | `sessions/<id>/journal/<today>.md` | open the session's **journal** link and type or paste |
| Acceptance criteria | `sessions/<id>/SPEC.md` | open the **spec** link. Keep Given/When/Then. Gate A reviews it |
| A one-off instruction to the agent right now | the agent itself | herdr mobile / [jarvis](../../services/companions/) |

Then tell the agent: *"read today's journal"* or *"SPEC.md changed, re-check
it"*. It reads the same file you just saved. Nothing has to sync first.

## Files

| Size / kind | Phone → session | Session → phone |
|---|---|---|
| Photos, screenshots, PDFs, small data (≤ 10 MB) | files → **upload** link (`sessions/<id>/files/`) | agent writes to `sessions/<id>/files/`; you download in files, or **Share** |
| Big (video, datasets, archives) | S3 app → bucket `ws-<id>`, or files → `drive/` | agent: `ws-s3 cp out.mp4 ws:` → you download in the S3 app |
| Not tied to a session | files → `drive/` | — |

Small files under `sessions/<id>/files/` go into git with the next sync, so
they reach the Mac and survive the session. Big files never go into git: the
sync skips anything over 10 MB and reports it.

## Mac ↔ phone ↔ server

All the same URLs work on the Mac. On top of that:

```sh
# drop a file into a session from the Mac (operator key)
aws --endpoint-url {{< url s3 raw >}} s3 cp ./trace.har s3://ws-adh-019-my-thing/
# or just use the files web UI, or scp:
scp ./trace.har ubuntu-gpu:repos/work-sessions/sessions/ADH-019-my-thing/files/
```

Captures from the phone reach the Mac through git: wait for the sync (10 min,
or `mise run workhub-sync`), then `git pull` in work-sessions.

## Agents using the session bucket

Inside the session's tmux (`cw-<id>`), the agent has `WORKHUB_S3_*` in its
environment and uses the wrapper:

```sh
W=~/repos/homelab/stacks/workhub/bin
$W/ws-s3 ls                         # what's in this session's bucket
$W/ws-s3 cp ./report.pdf ws:out/    # → s3://ws-<id>/out/report.pdf
$W/ws-s3 cp ws:inputs/video.mov .   # ← from the bucket
```

`ws:<path>` means a path inside the session bucket; everything else passes
through to `aws s3` unchanged. `ws-s3` ignores `AWS_PROFILE` and `~/.aws`, so the session's real AWS
credentials and its workhub key never mix.

## A full example

1. On the bus: notes → INBOX → *"homelab: back up Garage to the NAS"*.
2. At home: `#triage-inbox` makes it `ADH-020`. *"Start a work session for
   ADH-020 targeting homelab, attach it to workhub."*
3. The agent writes `SPEC.md`. On the phone you open the **spec** link,
   tweak a scenario, then tell the agent via jarvis *"SPEC updated, go ahead
   with Gate A"*.
4. You photograph the NAS's admin page → files → **upload** link → the agent
   reads `files/IMG_0412.jpg`.
5. The agent puts its runbook in `docs/` and a test archive in its bucket (`ws-s3 cp … ws:`). You
   check both from the phone.
6. `#end_work_session`, then `workhub-session detach ADH-020`.
