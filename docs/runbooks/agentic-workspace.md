# Agentic workspace (optional)

Claude Code and herdr on a lab VM, driven from the Mac. Design and reasons:
[ADR-006](../adr/006-agentic-workspace-layer.md). The core lab never depends on
this; skip it on hosts that do not run agents.

## What is installed where

| Where | What | How |
|---|---|---|
| Hosts in `ansible/inventory/agentic.yaml` (now `ubuntu-gpu`) | Claude Code and herdr in `~pmoros/.local/bin`, `PATH` set first in `~/.bashrc` | `mise run ansible-agentic` |
| The Mac | the herdr app, with the host registered | `hc machine add <host> --install` |

Note the two herdr command sets: the app talks to `hc` (herdr core), which has
its own machine list. `herdr machine add` fills a different list and does not
make a host appear in the app.

## Set up a host

1. List the host in `ansible/inventory/agentic.yaml` (name as in
   `guests.yaml`).
2. Install the tools:
   ```sh
   mise run ansible-agentic                  # narrow with: -- --limit ubuntu-gpu
   ```
   Safe to repeat: it installs only what is missing and never upgrades.
3. Reach the host over SSH once to accept its host key. `~/.ssh/config`
   needs an entry using `~/.ssh/homelab` (the guests are key-only, no
   passwords):
   ```
   Host ubuntu-gpu
     HostName ubuntu-gpu
     User pmoros
     IdentityFile ~/.ssh/homelab
     IdentitiesOnly yes
   ```
4. Sign in to Claude on the host. It has no browser, so pick the login option
   that prints a URL, open it on the Mac and paste the code back:
   ```sh
   ssh -t ubuntu-gpu claude
   ```
5. Register the host with the app on the Mac:
   ```sh
   hc machine add ubuntu-gpu --install       # copies hc to the host
   hc machine ls                             # state: connected
   ```

Start an agent there that survives disconnects:
`hc run --on ubuntu-gpu --bg claude`.

## Updating

Both tools update themselves: `claude update` and `herdr update` on the host.
`hc machine update ubuntu-gpu` refreshes `hc` there from the Mac's copy.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `ssh host claude` says `command not found` | `PATH` line is below Ubuntu's non-interactive guard in `~/.bashrc`; `mise run ansible-agentic` puts it first |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` after a rebuild | the VM got new host keys. Compare the fingerprint from `ssh root@trinity ssh-keyscan -t ed25519 <ip>` with the one SSH printed, then `ssh-keygen -R <ip>` |
| Host not in the app after `herdr machine add` | wrong tool: use `hc machine add` |
| `hc machine ls` shows `connecting` for long | VM stopped (Windows11 has the GPU, ADR-004) or `hc` is not running there; `hc machine login` / start the VM |
| `claude` asks to log in again after a rebuild | credentials lived in the old VM's home; repeat step 4 |
