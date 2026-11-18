#!/usr/bin/env bash
# Tailnet-only HTTPS for the apps that are running, on this host's existing
# Tailscale node: https://<host>.<tailnet>.ts.net:<port> → http://127.0.0.1:<port>.
# Stopped apps get their serve entry removed. Gotenberg never gets one (no auth).
#   serve.sh up | down | status
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
set -a
# shellcheck disable=SC1091
source .env
set +a

declare -A port_of=(
  [nextcloud]="${NEXTCLOUD_PORT:-8449}"     [collabora]="${COLLABORA_PORT:-8450}"
  [stirling-pdf]="${STIRLING_PORT:-8451}"   [changedetection]="${CHANGEDETECTION_PORT:-8452}"
  [ghostfolio]="${GHOSTFOLIO_PORT:-8453}"   [portainer]="${PORTAINER_PORT:-8455}"
  [langfuse-web]="${LANGFUSE_PORT:-8456}"   [langflow]="${LANGFLOW_PORT:-8457}"
)

case "${1:-status}" in
  up)
    running="$(docker compose --profile ai --profile admin ps --services --status running)"
    for svc in "${!port_of[@]}"; do
      p="${port_of[$svc]}"
      if grep -qx "$svc" <<<"$running"; then
        tailscale serve --bg --https="$p" "http://127.0.0.1:$p" >/dev/null
      else
        tailscale serve --https="$p" off 2>/dev/null || true
      fi
    done
    tailscale serve status ;;
  down)
    for p in "${port_of[@]}"; do tailscale serve --https="$p" off 2>/dev/null || true; done ;;
  status)
    tailscale serve status ;;
  *) echo "usage: serve.sh up|down|status" >&2; exit 2 ;;
esac
