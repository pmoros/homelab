#!/usr/bin/env bash
# Commit what the phone added to work-sessions, one commit per session, then
# rebase on origin, secret-scan the outgoing commits and push. Run by the workhub-sync user timer.
#
# - Only the paths the phone writes are staged (inbox, and per session files/,
#   docs/, journal/ and the session markdown), so whatever an agent has in
#   flight elsewhere is left alone.
# - Each session's changes go in their own commit, so history never mixes two
#   sessions and a capture can be reverted on its own.
# - Files over WORKHUB_MAX_FILE_MB (default 10) are never committed: they
#   belong in the session's S3 bucket. They're reported, not deleted.
# - Only runs while the checkout is on WORKHUB_SYNC_BRANCH (default main). A
#   session that switched the shared checkout to its own branch is left alone;
#   captures stay on disk (agents still see them) and sync once it's back.
# - Any failure (rebase conflict, a secret found) stops before the push:
#   `journalctl --user -u workhub-sync`.
set -euo pipefail

REPO="${WORK_SESSIONS_DIR:-$HOME/repos/work-sessions}"
MAX_MB="${WORKHUB_MAX_FILE_MB:-10}"
cd "$REPO"

# An agent (or you) is mid-git-operation: try again next tick.
[[ -e .git/index.lock || -d .git/rebase-merge || -d .git/rebase-apply ]] && exit 0
# Someone switched the shared checkout to another branch: don't commit onto it or push it.
want="${WORKHUB_SYNC_BRANCH:-main}"
branch="$(git symbolic-ref --quiet --short HEAD || echo '(detached)')"
if [[ "$branch" != "$want" ]]; then
  echo "sync: $REPO is on $branch, not $want; skipping this run" >&2
  exit 0
fi
# Never mix our commits into something already staged by someone else.
git diff --cached --quiet || { echo "sync: index already has staged changes; skipping this run" >&2; exit 0; }

# Glob pathspecs must match the whole path (`*` also crosses `/`), hence `/*`.
phone_paths=(work/INBOX.md 'sessions/*/files/*' 'sessions/*/docs/*' 'sessions/*/journal/*'
             'sessions/*/SPEC.md' 'sessions/*/CONTEXT.md' 'sessions/*/PLAN.md' 'sessions/*/TASKS.md')

# Changed or new files under the phone paths, NUL-separated.
mapfile -d '' changed < <(git ls-files -z --modified --others --deleted --exclude-standard -- "${phone_paths[@]}" | sort -zu)

declare -A groups=()
for f in "${changed[@]}"; do
  if [[ -f "$f" ]] && (( $(stat -c %s "$f") > MAX_MB * 1024 * 1024 )); then
    echo "sync: not committing $f (> ${MAX_MB} MB) — move it to the session bucket (ws-s3)" >&2
    continue
  fi
  case "$f" in
    sessions/*/*) g="${f#sessions/}"; g="${g%%/*}" ;;
    *) g="inbox" ;;
  esac
  groups["$g"]+="$f"$'\n'  # bash strings can't hold NUL; newline-in-filename isn't supported
done

for g in "${!groups[@]}"; do
  mapfile -t files < <(printf '%s' "${groups[$g]}")
  git add -A -- "${files[@]}"
  if [[ "$g" == inbox ]]; then subject="chore(inbox): capture from workhub"
  else subject="chore(sessions): $g — capture from workhub"; fi
  git commit -q -m "$subject (${#files[@]} files)" -m "Committed by stacks/workhub/bin/sync-work-sessions.sh on $(hostname)."
done

git fetch -q origin
if ! git rebase -q --autostash "origin/$branch"; then
  git rebase --abort
  echo "sync: rebase on origin/$branch conflicts; resolve by hand in $REPO" >&2
  exit 1
fi

[[ "$(git rev-list --count "origin/$branch..HEAD")" -eq 0 ]] && exit 0

# Scan exactly what is about to be pushed (the repo's pinned gitleaks). A
# full-history scan would block every push on findings that are already on
# origin and that this script can't fix.
if ! mise exec -- gitleaks git --no-banner --redact --log-opts="origin/$branch..HEAD" .; then
  echo "sync: secret scan failed; NOT pushing. Fix and re-run." >&2
  exit 1
fi
git push -q origin "$branch"
