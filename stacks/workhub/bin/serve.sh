#!/usr/bin/env bash
# Put tailnet-only HTTPS in front of the workhub ports on this host's existing
# Tailscale node: https://<host>.<tailnet>.ts.net:<port> → http://127.0.0.1:<port>.
# Needs `sudo tailscale set --operator=$USER` once (already true on ubuntu-gpu).
#   serve.sh up | down | status
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
set -a
# shellcheck disable=SC1091
source .env
set +a
ports=("${NOTES_PORT:-8445}" "${FILES_PORT:-8446}" "${S3_PORT:-8447}" "${DOCS_PORT:-8448}")

case "${1:-status}" in
  up)
    for p in "${ports[@]}"; do tailscale serve --bg --https="$p" "http://127.0.0.1:$p" >/dev/null; done
    tailscale serve status ;;
  down)
    for p in "${ports[@]}"; do tailscale serve --https="$p" off 2>/dev/null || true; done ;;
  status)
    tailscale serve status ;;
  *) echo "usage: serve.sh up|down|status" >&2; exit 2 ;;
esac
