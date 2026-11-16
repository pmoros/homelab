#!/usr/bin/env bash
# Connect one agentic-sdlc work session to workhub, isolated from the others.
#
#   workhub-session.sh attach <session-id>   own S3 bucket + a key that can
#                                            only reach it, written to the
#                                            session's .env; prints phone links
#   workhub-session.sh links  <session-id>   print the phone links again
#   workhub-session.sh detach <session-id>   revoke the key (bucket is kept)
#   workhub-session.sh list                  sessions and their buckets
#
# <session-id> is the session folder name, e.g. ADH-018-workhub-stack. The
# session must already exist (start-work-session / init-session.sh create
# it); this never creates session folders.
set -euo pipefail

STACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$STACK_DIR"
set -a
# shellcheck disable=SC1091
source .env
set +a

die() { echo "workhub-session: $*" >&2; exit 1; }
g() { docker compose exec -T -e RUST_LOG=warn s3 /garage "$@"; }

# Valid S3 bucket / Garage key name from a session id: lowercase, [a-z0-9-], ≤ 63.
bucket_for() {
  local b="ws-${1,,}"
  b="${b//[^a-z0-9-]/-}"; b="${b:0:63}"
  while [[ "$b" == *- ]]; do b="${b%-}"; done
  echo "$b"
}

session_dir() {
  local id="$1"
  [[ "$id" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || die "not a session id: '$id'"
  local d="$WORK_SESSIONS_DIR/sessions/$id"
  [[ -f "$d/CONTEXT.md" ]] || die "no session at $d (start it with start-work-session first)"
  echo "$d"
}

MARK_BEGIN="# >>> workhub (managed by stacks/workhub/bin/workhub-session.sh)"
MARK_END="# <<< workhub"

strip_block() { # remove our managed block from a .env, keep everything else
  [[ -f "$1" ]] || return 0
  awk -v b="$MARK_BEGIN" -v e="$MARK_END" '$0==b{skip=1} !skip{print} $0==e{skip=0}' "$1" > "$1.tmp"
  mv "$1.tmp" "$1"
}

links() {
  local id="$1" ts="https://$TS_HOST" lan="http://$LAN_IP"
  cat <<MSG
phone links for $id (tailnet HTTPS · home LAN):
  spec     $ts:$NOTES_PORT/sessions/$id/SPEC
           $lan:$NOTES_PORT/sessions/$id/SPEC
  journal  $ts:$NOTES_PORT/sessions/$id/journal/$(date +%F)
  upload   $ts:$FILES_PORT/files/work-sessions/sessions/$id/files
           $lan:$FILES_PORT/files/work-sessions/sessions/$id/files
  s3       s3://$(bucket_for "$id")  (endpoint $ts:$S3_PORT)
MSG
}

cmd="${1:-}"; id="${2:-}"
case "$cmd" in
  attach)
    [[ -n "$id" ]] || die "usage: attach <session-id>"
    dir="$(session_dir "$id")"
    bucket="$(bucket_for "$id")"
    g bucket info "$bucket" >/dev/null 2>&1 || g bucket create "$bucket" >/dev/null
    g key info "$bucket" >/dev/null 2>&1 || g key create "$bucket" >/dev/null
    # Exactly one bucket for this key, whatever happened before.
    g bucket allow --read --write --owner "$bucket" --key "$bucket" >/dev/null
    info="$(g key info "$bucket" --show-secret)"
    key_id="$(awk -F': *' '/Key ID/{print $2; exit}' <<<"$info")"
    secret="$(awk -F': *' '/Secret key/{print $2; exit}' <<<"$info")"
    [[ -n "$key_id" && -n "$secret" ]] || die "could not read key $bucket from garage"

    env_file="$dir/.env"
    strip_block "$env_file"
    {
      echo "$MARK_BEGIN"
      echo "# This session's own bucket. The key below can reach no other bucket."
      echo "# Use bin/ws-s3, not plain aws: these names leave AWS_PROFILE alone."
      echo "WORKHUB_SESSION=$id"
      echo "WORKHUB_S3_ENDPOINT=http://127.0.0.1:$S3_PORT"
      echo "WORKHUB_S3_BUCKET=$bucket"
      echo "WORKHUB_S3_ACCESS_KEY_ID=$key_id"
      echo "WORKHUB_S3_SECRET_ACCESS_KEY=$secret"
      echo "$MARK_END"
    } >> "$env_file"
    chmod 600 "$env_file"
    # Running tmux session for it? Refresh its environment like session-tmux.sh does.
    if tmux has-session -t "=cw-$id" 2>/dev/null; then
      for v in WORKHUB_SESSION WORKHUB_S3_ENDPOINT WORKHUB_S3_BUCKET WORKHUB_S3_ACCESS_KEY_ID WORKHUB_S3_SECRET_ACCESS_KEY; do
        tmux set-environment -t "=cw-$id" "$v" "$(awk -F= -v k="$v" '$1==k{print substr($0, length(k)+2)}' "$env_file")"
      done
      echo "refreshed tmux env of cw-$id (new panes see it)"
    fi
    echo "attached $id → bucket $bucket (key in $env_file)"
    links "$id" ;;
  links)
    [[ -n "$id" ]] || die "usage: links <session-id>"
    session_dir "$id" >/dev/null; links "$id" ;;
  detach)
    [[ -n "$id" ]] || die "usage: detach <session-id>"
    dir="$(session_dir "$id")"; bucket="$(bucket_for "$id")"
    g bucket deny --read --write --owner "$bucket" --key "$bucket" >/dev/null 2>&1 || true
    g key delete --yes "$bucket" >/dev/null 2>&1 || true
    strip_block "$dir/.env"
    echo "detached $id: key revoked, bucket $bucket kept (operator key still reaches it)" ;;
  list)
    for d in "$WORK_SESSIONS_DIR"/sessions/*/; do
      id="$(basename "$d")"; [[ -f "$d/CONTEXT.md" ]] || continue
      if grep -qF "$MARK_BEGIN" "$d/.env" 2>/dev/null; then echo "attached  $id  s3://$(bucket_for "$id")"; else echo "-         $id"; fi
    done ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
