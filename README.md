# homelab

Infrastructure-as-code for my Proxmox VE homelab (`192.168.128.16`). Private
repo, held to open-source hygiene: no plaintext secrets anywhere in git
history, enforced by tooling.

## Architecture

| Layer | Tool | What it owns |
|---|---|---|
| Provisioning | OpenTofu + [bpg/proxmox](https://registry.terraform.io/providers/bpg/proxmox), [tailscale](https://registry.terraform.io/providers/tailscale/tailscale) | VMs, hardware mappings, images, the tailnet policy (drift-detected, plan/apply) |
| Configuration | Ansible | PVE host hygiene + GPU passthrough boot config, in-guest baseline and NVIDIA driver, Tailscale membership |
| Toolchain | [mise](https://mise.jdx.dev) | Pinned tools, env, tasks — the only thing you install by hand |
| Optional: agentic | Ansible role `agent_tools` | Claude Code + herdr on opted-in guests ([runbook](docs/runbooks/agentic-workspace.md)); not part of the core flows |
| Secrets | SOPS + age | Encrypted in-repo; one age key carried via 1Password |
| State | OpenTofu native encryption | `terraform.tfstate` committed **encrypted** (AES-GCM) |

Design rationale lives in [docs/adr/](docs/adr/).

## Fleet

One GTX 1660 SUPER, no integrated graphics: the two GPU VMs take turns, and
the host itself is headless (see the [offline-access runbook](docs/runbooks/offline-access.md)).

| VM | ID | Size | GPU | Notes |
|---|---|---|---|---|
| `Windows11` | 100 | 12 vCPU / 20 GiB | yes | boots the passed-through Samsung NVMe; started by hand |
| `ubuntu-gpu` | 103 | 12 vCPU / 20 GiB / 600 GiB | yes | `192.168.128.70`, autostarts with the host |
| `Win-testing` | 101 | 4 vCPU / 6 GiB / 100 GiB | no | runs beside either GPU VM |
| `ubuntu-server` | 102 | 2 vCPU / 2 GiB / 30 GiB | no | `192.168.128.71`, disposable |

Remote access is Tailscale: trinity is a subnet router for the LAN and
`ubuntu-gpu` joins directly ([runbook](docs/runbooks/remote-access.md)).

How the fleet is meant to behave is written down as Gherkin scenarios in
[tests/acceptance/](tests/acceptance/README.md).

## Quick start (new machine)

```sh
git clone git@github.com:pmoros/homelab.git && cd homelab
mise trust && mise install
mise run setup          # ansible collections + git hooks
# place the age key from 1Password ("homelab age key"):
mkdir -p ~/.config/sops/age && $EDITOR ~/.config/sops/age/keys.txt
mise run doctor         # verifies everything above
```

Full onboarding (and one-time PVE bootstrap): [docs/bootstrap.md](docs/bootstrap.md).

## Daily driving

```sh
mise run plan           # preview infra changes
mise run apply          # apply + auto-commit encrypted state (pull-first)
mise run inventory      # regenerate ansible inventory from tofu outputs
mise run ansible-guests # converge guests (baseline role)
mise run ansible-pve    # converge the PVE host
mise run ansible-agentic # optional: Claude Code + herdr on the guests in ansible/inventory/agentic.yaml
mise run lint           # all pre-commit hooks
mise run test           # tofu validate + unit tests (mocked provider) + ansible-lint + static scenarios
mise run acceptance     # read-only acceptance scenarios against the live host
mise run ansible-windows # converge the Windows 11 VM as a Sunshine stream host
mise run windows-desktop # stream the Windows 11 desktop with Moonlight
```

## Workflow: trunk-based + release-please

- Everything lands on `main`, either directly or via short-lived branches —
  no develop/release branches. Keep changes small and always-releasable.
- Commits follow [Conventional Commits](https://www.conventionalcommits.org)
  (enforced by a `commit-msg` hook): `feat:` bumps minor, `fix:` bumps patch,
  `feat!:`/`BREAKING CHANGE:` bumps major (minor while pre-1.0). State
  auto-commits from `mise run apply` are `chore(state):` — never release-worthy.
- [release-please](https://github.com/googleapis/release-please) watches `main`
  and maintains a rolling release PR with the next version and CHANGELOG;
  **merging that PR is the release** (tag + GitHub Release). Versions live in
  `.release-please-manifest.json` / `version.txt`, never hand-edited.

## Repo invariants (enforced by pre-commit + CI)

- Files under `secrets/` are always sops-encrypted (`check-sops-encrypted.sh`).
- A committed `*.tfstate` is always an encrypted envelope (`check-state-encrypted.sh`).
- `gitleaks` scans everything for accidental credentials.
- CI runs the exact same mise-pinned toolchain as dev machines; applies only
  ever happen locally (CI can't reach the homelab).

## Layout

```
infra/     OpenTofu root module, modules/{vm,windows_vm}, tests/ (mocked provider)
ansible/   inventory, playbooks, roles (host passthrough, guest baseline, nvidia)
secrets/   sops-encrypted env files (safe in git)
scripts/   apply guard, inventory gen, bootstrap, encryption checks
docs/      bootstrap, offline-access and windows-streaming runbooks, ADRs
tests/     acceptance scenarios (Gherkin)
```
