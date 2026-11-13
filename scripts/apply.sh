#!/usr/bin/env bash
# Guarded apply: the no-remote-locking mitigation for git-committed state.
# 1. Refuse to run on a dirty/diverged tree (pull --ff-only).
# 2. Apply with secrets injected.
# 3. Immediately commit and push the (encrypted) state so other machines see it.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

if [[ -n "$(git status --porcelain infra/terraform.tfstate 2>/dev/null)" ]]; then
  echo "apply: infra/terraform.tfstate has uncommitted changes — commit or restore it first." >&2
  exit 1
fi

if git remote get-url origin >/dev/null 2>&1; then
  git pull --ff-only
fi

scripts/with-secrets.sh tofu -chdir=infra apply "$@"

git add infra/terraform.tfstate infra/.terraform.lock.hcl
if ! git diff --cached --quiet; then
  git commit -m "chore(state): update encrypted state after apply"
  if git remote get-url origin >/dev/null 2>&1; then
    git push
  fi
  echo "apply: encrypted state committed and pushed."
else
  echo "apply: no state changes."
fi
