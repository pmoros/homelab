#!/usr/bin/env bash
# Stop apps. Data is kept.
#   down.sh            everything (all profiles)
#   down.sh ai|admin   only that profile's services; the rest keeps running
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
if (( $# == 0 )); then
  bin/serve.sh down
  docker compose --profile ai --profile admin down
  exit 0
fi
for p in "$@"; do
  case "$p" in ai|admin) ;; *) echo "usage: down.sh [ai|admin]" >&2; exit 2 ;; esac
  mapfile -t svcs < <(comm -13 <(docker compose config --services | sort) <(docker compose --profile "$p" config --services | sort))
  docker compose --profile "$p" rm -sf "${svcs[@]}"
done
bin/serve.sh up >/dev/null   # drops serve entries for what just stopped
