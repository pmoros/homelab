#!/usr/bin/env bash
# New-machine readiness check. Everything here must pass before plan/apply.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT" || exit 1
FAIL=0

check() { # check <label> <command...>
  local label="$1"; shift
  if "$@" >/dev/null 2>&1; then
    echo "ok    $label"
  else
    echo "FAIL  $label"
    FAIL=1
  fi
}

for tool in tofu sops age tflint gitleaks pre-commit shellcheck ansible-playbook ansible-lint yamllint op; do
  check "tool: $tool" command -v "$tool"
done

AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
check "age key present at $AGE_KEY_FILE" test -s "$AGE_KEY_FILE"
check "secrets decrypt (sops + age key work)" sops --decrypt secrets/prod.sops.yaml
check "proxmox API reachable" curl -skf --connect-timeout 5 "${PROXMOX_VE_ENDPOINT:-https://192.168.128.16:8006/}"
check "ssh-agent has a key (provider disk imports need ~/.ssh/homelab loaded)" sh -c 'ssh-add -l | grep -q .'
check "tailscale OAuth client in secrets (docs/runbooks/remote-access.md)" sh -c 'sops decrypt --extract "[\"TAILSCALE_OAUTH_CLIENT_ID\"]" secrets/prod.sops.yaml'
# .git is a file inside a worktree; ask git where hooks really live
hooks_installed() { test -f "$(git rev-parse --git-path hooks/pre-commit)"; }
check "pre-commit hooks installed" hooks_installed

if [[ "$FAIL" -ne 0 ]]; then
  echo
  echo "doctor: some checks failed — see docs/bootstrap.md for machine onboarding." >&2
  exit 1
fi
echo
echo "doctor: all checks passed."
