#!/usr/bin/env bash
# Commit what the phone added to work-sessions, rebase on origin, secret-scan,
# push. Run by the workhub-sync user timer; safe to run by hand.
#
# Only the paths the phone is meant to touch are staged, so half-finished
# changes an agent session has in flight elsewhere in the repo are left alone.
# Any failure (rebase conflict, a secret found) stops before the push and is
# left for a human: `journalctl --user -u workhub-sync`.
set -euo pipefail

REPO="${WORK_SESSIONS_DIR:-$HOME/repos/work-sessions}"
cd "$REPO"

# An agent (or you) is mid-git-operation: try again next tick.
[[ -e .git/index.lock || -d .git/rebase-merge || -d .git/rebase-apply ]] && exit 0

paths=(
  work/INBOX.md
  'sessions/*/files'
  'sessions/*/docs'
  'sessions/*/journal'
  'sessions/*/SPEC.md'
  'sessions/*/CONTEXT.md'
  'sessions/*/PLAN.md'
  'sessions/*/TASKS.md'
)
git add -A -- "${paths[@]}" 2>/dev/null || true

if ! git diff --cached --quiet; then
  git commit -q -m "chore(sync): capture from workhub ($(git diff --cached --name-only | wc -l) files)" \
    -m "Committed by stacks/workhub/bin/sync-work-sessions.sh on $(hostname)."
fi

git fetch -q origin
branch="$(git symbolic-ref --short HEAD)"
if ! git rebase -q --autostash "origin/$branch"; then
  git rebase --abort
  echo "sync: rebase on origin/$branch conflicts; resolve by hand in $REPO" >&2
  exit 1
fi

[[ "$(git rev-list --count "origin/$branch..HEAD")" -eq 0 ]] && exit 0

if ! mise exec -- scripts/security-check.sh secrets; then
  echo "sync: secret scan failed; NOT pushing. Fix and re-run." >&2
  exit 1
fi
git push -q origin "$branch"
