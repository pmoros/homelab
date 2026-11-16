# workhub — files, S3 and notes from the phone

Three web apps over the tailnet, laid out around the
[agentic-sdlc](https://github.com/pmoros/agentic-sdlc) work-sessions repo so
that whatever you add from the phone lands where sessions and agents already
look for it.

| URL (tailnet only) | App | Serves |
|---|---|---|
| `https://notes.tailc9b6f9.ts.net` | [SilverBullet](https://silverbullet.md) 2.12 | the `work-sessions` checkout as editable markdown |
| `https://files.tailc9b6f9.ts.net` | [FileBrowser Quantum](https://github.com/gtsteffaniak/filebrowser) 2.0 | `work-sessions` (upload into sessions) + `drive` (everything else) |
| `https://s3.tailc9b6f9.ts.net` | [Garage](https://garagehq.deuxfleurs.fr) 2.5 | S3 API, buckets `sessions`, `drive`, `backups` |

Every app sits behind its own Tailscale sidecar, which gives it its own tailnet
name and a real HTTPS certificate. Nothing is published on the LAN, and only
your tailnet devices can reach it (`autogroup:member → *:*` in
`infra/tailscale.tf`). Phone edits reach git through a 10-minute sync timer.

## Where things go

| From the phone I want to… | Open | It lands in | Then |
|---|---|---|---|
| Jot down an idea or a task | **notes** → `work/INBOX.md`, one line under `<!-- newest entries at the top -->` | `work/INBOX.md` | `#triage-inbox` turns it into a Work Item |
| Write or review a spec | **notes** → `sessions/<id>/SPEC.md` | the session | Gate A as usual |
| Keep a day log for a project | **notes** → `sessions/<id>/journal/YYYY-MM-DD.md` | the session | — |
| Attach a photo, PDF or screenshot to a project | **files** → `work-sessions/sessions/<id>/files/` → Upload | the session, in git | the agent sees it next time it reads the session |
| Store something big (video, dataset, > ~10 MB) | **files** → `drive/`, or S3 `sessions/<id>/…` | outside git | link it from the session's `CONTEXT.md` |
| Start a new project | herdr mobile / the jarvis phone page: *"start a work session for …"* | `sessions/<id>/` + `work/items/<id>.json` | runs `start-work-session`, which needs a shell |
| Add a worktree to a session | same: *"`#create_work_tree` homelab"* | `sessions/<id>/worktrees/<repo>` | same |
| Read code in a worktree | **files** → `work-sessions/sessions/<id>/worktrees/…` | — | can be viewed, but isn't indexed for search |
| Send someone a file | **files** → ⋯ → Share | a share link | the link only opens on tailnet devices |

**Never from the phone:** `work/*.json`, `work/items/` and `SESSIONS_STATE.md`.
The scripts own those files (`define-work-item.sh` is the only writer), and
notes hides them on purpose. Sessions and worktrees are created by agents or
the scripts, never by making folders by hand: an empty folder isn't a session.

## First run (on the host)

```sh
# once per host: docker without sudo (log out and back in afterwards)
sudo usermod -aG docker "$USER"

cd ~/repos/homelab                 # main, after this branch is merged
mise run workhub-env               # writes stacks/workhub/.env: fresh passwords + the tag:server join key
mise run workhub-up                # pulls and starts the 6 containers
mise run workhub-s3-init           # Garage layout, buckets, access key (prints it once; save it)

# phone captures → git, every 10 minutes
systemctl --user link ~/repos/homelab/stacks/workhub/systemd/workhub-sync.{service,timer}
systemctl --user enable --now workhub-sync.timer
sudo loginctl enable-linger "$USER" # keep user timers running after you log out
```

`workhub-env` asks for a Tailscale key if it can't read one from tofu state
(that needs the age key on this machine). Create one under Admin console →
Settings → Keys, reusable and pre-approved, with tag `tag:server`. It's only
used for the first join: each sidecar keeps its identity in
`$WORKHUB_DATA/tailscale/<name>`.

HTTPS certificates must be enabled for the tailnet (Admin console → DNS →
HTTPS Certificates). The first request to each name takes a few seconds while
the certificate is issued.

## On the iPhone

1. Tailscale on (it can stay on: it only routes tailnet traffic).
2. Safari → `https://notes.tailc9b6f9.ts.net`, sign in → Share → **Add to Home
   Screen**. Do the same for `files`. Both work like apps afterwards.
   SilverBullet keeps an offline copy and syncs back when the phone is on the
   tailnet again.
3. S3 (optional): any S3 client, e.g. *S3 Files* on iOS or Cyberduck on the
   Mac. Endpoint `https://s3.tailc9b6f9.ts.net`, region `garage`, **path-style**
   addressing, and the key from `workhub-s3-init`.

From the Mac, `rclone` or `aws s3 --endpoint-url https://s3.tailc9b6f9.ts.net`
work the same way. Agents can use the bucket for session artifacts too.

## Day to day

```sh
mise run workhub-logs -- notes     # follow one service
mise run workhub-sync              # push phone captures now instead of waiting
journalctl --user -u workhub-sync  # why a sync stopped (rebase conflict, secret found)
mise run workhub-down              # stop; data stays
```

The sync only stages the paths the phone is meant to write (the inbox,
`files/`, `docs/`, `journal/` and the session's markdown). It rebases on
origin and runs `scripts/security-check.sh secrets` (gitleaks) before every
push. If anything fails it doesn't push and leaves the repo for you to fix.

**Updating:** bump the pinned tag in `compose.yaml`, then `mise run workhub-up`.

**Backups:** `work-sessions` is already in git. Back up
`$WORKHUB_DATA/garage` (objects and metadata) and `$WORKHUB_DATA/filebrowser`
(users, share links); `drive/` is plain files.

## Where it runs

For now it runs on `ubuntu-gpu`: Docker is already there and there's 550 GB
free. **When Windows11 has the GPU, ubuntu-gpu is off and so is workhub.** The
target is an always-on LXC on trinity. That needs data storage first, since the
guest pool only has about 13 GB to spare. To move it, stop the stack, copy
`$WORKHUB_DATA`, `drive/` and a work-sessions checkout across, and run
`workhub-up` there. The sidecars bring their tailnet identities with them, so
the URLs stay the same.

## Why these tools

- **SilverBullet**, not Obsidian LiveSync or Joplin: it edits the plain `.md`
  files of the work-sessions repo in place, from a URL. LiveSync and Joplin
  keep notes in their own databases (CouchDB, Postgres), so agents and git
  would never see them. Desktop Obsidian can still open a work-sessions
  checkout as a vault.
- **FileBrowser Quantum**: one small container, mobile uploads, share links,
  several roots. It's the actively developed fork; upstream filebrowser is in
  maintenance mode.
- **Garage**, not MinIO: MinIO's community edition stopped shipping images and
  dropped its console. Garage is a single static binary, built for small
  self-hosted clusters, and works fine as one node.
- **A Tailscale sidecar per app**, not the repo CA: iOS makes trusting a
  private CA painful, while Tailscale certificates are public and renew
  themselves. Separate names also avoid fighting k3s/Traefik for :443 on the
  host.
