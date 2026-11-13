#!/usr/bin/env bash
# Pair Moonlight on this machine with Sunshine on the Windows11 VM without
# clicking through either UI: Moonlight asks to pair with a PIN we choose, and
# the pending request is answered with that PIN through Sunshine's web API.
# Run via `mise run moonlight-pair` (injects SUNSHINE_PASSWORD).
set -euo pipefail

HOST="${WINDOWS_STREAM_HOST:-192.168.128.72}"
SUNSHINE_USERNAME="${SUNSHINE_USERNAME:-pmoros}"
MOONLIGHT="${MOONLIGHT_BIN:-/Applications/Moonlight.app/Contents/MacOS/Moonlight}"
: "${SUNSHINE_PASSWORD:?SUNSHINE_PASSWORD is not set — run through mise run moonlight-pair}"
[[ -x "$MOONLIGHT" ]] || { echo "Moonlight not found at $MOONLIGHT (set MOONLIGHT_BIN)" >&2; exit 1; }

PIN="$(printf '%04d' $((RANDOM % 10000)))"

"$MOONLIGHT" pair "$HOST" --pin "$PIN" >/dev/null 2>&1 &
moonlight_pid=$!

# --insecure: Sunshine's web UI serves a self-signed certificate.
# The PIN call only returns once the pairing handshake is done, hence the
# generous timeout.
api() { # api <curl args...>
  curl --silent --insecure --max-time 30 --user "$SUNSHINE_USERNAME:$SUNSHINE_PASSWORD" "$@"
}

# Sunshine lists Moonlight's request as pending; answer it with the same PIN.
accepted=0
for _ in $(seq 1 20); do
  sleep 2
  pairing_id="$(api "https://$HOST:47990/api/pin" |
    python3 -c 'import json,sys; p=json.load(sys.stdin).get("pairings", []); print(p[0]["id"] if p else "")' 2>/dev/null || true)"
  [[ -n "$pairing_id" ]] || continue
  if api --header 'Content-Type: application/json' \
    --data "{\"pairing_id\":\"$pairing_id\",\"pin\":\"$PIN\",\"name\":\"$(hostname -s)\"}" \
    "https://$HOST:47990/api/pin" | grep -q '"status":true'; then
    accepted=1
    break
  fi
done

if [[ "$accepted" -ne 1 ]]; then
  kill "$moonlight_pid" 2>/dev/null || true
  echo "moonlight-pair: Sunshine at $HOST did not accept the PIN (is Windows11 running?)" >&2
  exit 1
fi

wait "$moonlight_pid"
echo "moonlight-pair: paired with $HOST. Start a session with: mise run windows-desktop"
