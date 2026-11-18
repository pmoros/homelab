---
title: "Which tool when"
description: "What each service is good at, when to prefer it, and worked examples."
weight: 0
---

All three tools can hold "a file for a session", so the choice comes down to
**what kind of thing it is** and **who needs to use it next**.

## One-line rule

- **Words you or the agent will read and edit:** use **notes**.
- **A file you want to look at, keep in git, or share as a link:** use **files**.
- **Something big, binary or machine-made, or anything a script moves:** use **s3**.
- **How the stack works:** see **docs** (this site).
- **Photos off the iPhone, or editing a Word/Excel file:** [Nextcloud](../../apps/nextcloud/).
- **Doing something to a PDF yourself:** [Stirling-PDF](../../apps/stirling-pdf/). **Making PDFs from code:** [Gotenberg](../../apps/gotenberg/).
- **Being told when a web page changes:** [changedetection](../../apps/changedetection/), rather than asking an agent to check it.
- **Money:** [Ghostfolio](../../apps/ghostfolio/). **LLM traces and flows:** [Langfuse](../../apps/langfuse/), [Langflow](../../apps/langflow/). **Containers:** [Portainer](../../apps/portainer/).
- **Telling an agent what to do, or approving it:** not workhub. Use **jarvis** or herdr mobile
  ([Other phone services](../companions/)).

## Side by side

| | notes (SilverBullet) | files (FileBrowser) | s3 (Garage) |
|---|---|---|---|
| Best at | Writing and editing markdown | Uploading, previewing and sharing any file | Bulk and big objects, scripted transfers |
| Data lives in | `~/repos/work-sessions` (the `.md` files) | `~/repos/work-sessions` and `~/drive` | `~/.local/share/workhub/garage` (only reachable through S3) |
| In git? | Yes, through the sync timer | Under `work-sessions/` only, and only up to 10 MB | Never |
| Agents use it via | Reading and writing the same files directly | Reading and writing the same files directly | `ws-s3` with the session's own key |
| Per-session isolation | By folder only (one login sees everything) | By folder only (one login sees everything) | **Enforced**: a session's key reaches its own bucket only |
| Phone experience | Fast editor, works offline over HTTPS | Upload from Photos/Files, previews, share links | Needs an S3 client app; nothing to install for the others |
| Size sweet spot | Text | Up to ~10 MB in sessions, any size in `drive/` | Any size, especially more than 10 MB |
| Not for | Binaries, large pastes of logs | Huge datasets you'll script over | Notes you want to read and edit |

## Prefer notes when…

- You're **writing**: requirements, feedback, a decision, a bug repro in words.
- The agent should **act on it**: it reads the same file the moment you save.
- You want **history**: every edit ends up in a git commit.
- You're **offline**: on the Tailscale URL the phone keeps an offline copy.

**Examples**

1. *Kick off a session idea on the bus.* notes → `work/INBOX` → add
   `- 2026-11-16 08:10 — homelab: alert when the Garage disk is 80% full`.
   It gets triaged into a Work Item later.
2. *Tighten acceptance criteria before Gate A.* Open the session's **spec**
   link and edit a `Given/When/Then`, then tell the agent "SPEC changed".
3. *Dictate feedback after a demo.* Open `sessions/<id>/journal/<today>`
   (the page is created when you open it) and use iOS dictation.
4. *Paste an error message from your phone.* Paste it into today's journal,
   in a fenced code block, rather than uploading a screenshot. The agent can
   grep text but can only look at a screenshot.
5. *Read the plan while away from the desk.* `sessions/<id>/PLAN` and
   `TASKS` show progress without SSH.

## Prefer files when…

- The thing is a **file already**: a photo, screenshot, PDF, CSV or zip.
- You want to **preview** it (images, PDFs, video) or **browse** a session's
  folders, including the read-only worktrees.
- You want a **share link** for another of your own devices.
- It's personal and has nothing to do with a session: use `drive/`.

**Examples**

1. *Hand the agent a screenshot of a bug.* files → the session's **upload**
   link (`sessions/<id>/files/`) → Upload → pick from Photos. Tell the
   agent "see files/IMG_2231.png".
2. *Pick up what the agent produced.* The agent writes
   `sessions/<id>/files/report.pdf`. Open it in files and preview or download it.
3. *Check code on the go.* Browse `sessions/<id>/worktrees/<repo>/` to read a
   file the agent changed. It's view-only by convention; edits go through the agent.
4. *Move a document from the phone to the Mac.* Upload it to `drive/inbox/`,
   then open the same URL on the Mac and download it. No git involved.
5. *Send a link to the iPad.* **Share** on a file creates a link. It works on
   any device on your tailnet or home LAN.

## Prefer s3 when…

- It's **big** (more than 10 MB): videos, datasets, model files, archives.
  Git and the sync won't take it.
- It's **machine-made** output the agent produces in bulk: build artifacts,
  test recordings, exports.
- You need **real isolation**: only that session's key, and your operator key,
  can reach `ws-<id>`.
- A **script** moves it: `aws s3 sync`, rclone, backups, or any tool that
  speaks S3.

**Examples**

1. *Give the agent a 400 MB screen recording.* Phone S3 app (signed in with
   the operator key) → bucket `ws-<id>` → upload. Agent: `ws-s3 cp
   ws:recording.mov .`.
2. *Get a dataset the agent generated.* Agent: `ws-s3 cp ./out.parquet
   ws:out/`. You download it in the S3 app or on the Mac with `aws s3 cp`.
3. *Mirror a folder from the Mac.* `aws --endpoint-url {{< url s3 raw >}} s3
   sync ./photos s3://drive/photos/`.
4. *Nightly backups.* restic or rclone to the `backups` bucket with the
   operator key.
5. *Keep agents apart.* Two sessions running at once each get their own bucket.
   A prompt-injected agent in one can't read the other's bucket. Tested:
   AccessDenied.

## workhub or an app?

| Situation | Use | Why not the other |
|---|---|---|
| Screenshot for an agent | **files** (session `files/`) | Nextcloud photos aren't in the session folder or git |
| The whole camera roll | **Nextcloud** auto-upload | files has no background upload from iOS |
| A `.docx` to read or annotate | **Nextcloud** (Collabora) | files only previews it |
| A `.docx` an agent should read | **files** (session `files/`) | the agent reads the session folder, not Nextcloud |
| Merge or OCR a PDF yourself | **Stirling-PDF** | — |
| An agent turns its HTML report into a PDF | **Gotenberg** (`127.0.0.1:8454`) | Stirling-PDF needs a login and a browser |
| Big binary output from an agent | **s3** (session bucket) | Nextcloud isn't per-session and has no per-session keys |
| "Tell me when this page changes" | **changedetection** | an agent would need a schedule and a browser |

## Combining them

The usual pattern is **notes for the words, files or s3 for the payload**:
upload the payload, then write one line in the journal saying where it is and
what to do with it. The agent reads the journal first, so the line is how it
finds the file.

```markdown
## 14:20
Uploaded the NAS export to the bucket: `ws:inputs/nas-2026-11.tar.zst` (1.2 GB).
Restore it into a scratch dir and check that the photo count matches files/count.txt.
```

## Decision flow

1. Is it text you'll edit or the agent should follow? Use **notes**.
2. Is it more than 10 MB, or will a script move it? Use **s3**.
3. Is it tied to a session? Use **files**, in `sessions/<id>/files/`.
4. Otherwise use **files**, in `drive/`.
