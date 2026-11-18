#!/usr/bin/env bash
# Start the apps: always-on set, plus optional profiles.
#   up.sh [ai] [admin] [--force]
# Order: memory check (ai) → Langfuse S3 key (ai) → compose up → first-run setup → tailscale serve.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
profiles=() force=""
for a in "$@"; do
  case "$a" in
    ai|admin) profiles+=(--profile "$a") ;;
    --force)  force=--force ;;
    *) echo "usage: up.sh [ai] [admin] [--force]" >&2; exit 2 ;;
  esac
done
want_ai=0; [[ " $* " == *" ai "* ]] && want_ai=1

if (( want_ai )); then
  bin/mem-check.sh ai $force
  bin/setup.sh langfuse-s3
fi
docker compose "${profiles[@]}" up -d
if ! bin/setup.sh all; then
  # Ghostfolio's signup is only turned off by setup.sh: don't leave it reachable half-configured.
  docker compose stop ghostfolio >/dev/null 2>&1 || true
  echo "up: SETUP FAILED. Ghostfolio was stopped so it isn't reachable with signup open." >&2
  echo "up: fix the error above, then run: mise run apps-up" >&2
  exit 1
fi
bin/serve.sh up >/dev/null
docker compose --profile ai --profile admin ps --format 'table {{.Service}}\t{{.Status}}\t{{.Ports}}'
