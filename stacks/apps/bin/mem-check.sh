#!/usr/bin/env bash
# Refuse to start a profile when the host doesn't have the memory for it.
# Required = sum of mem_limit of the profile's services that aren't running yet
# + 1 GiB headroom, compared with MemAvailable. There's no swap on ubuntu-gpu,
# so the alternative is the OOM killer picking jarvis or workhub.
#   mem-check.sh <profile> [--force]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
profile="${1:?usage: mem-check.sh <profile> [--force]}"
force="${2:-}"

required="$(
  docker compose --profile "$profile" config --format json |
  python3 -c '
import json, subprocess, sys
cfg = json.load(sys.stdin)
running = set(subprocess.run(["docker","compose","--profile",sys.argv[1],"ps","--services","--status","running"],
                             capture_output=True, text=True).stdout.split())
total = sum(int(s.get("mem_limit", 0)) for n, s in cfg["services"].items()
            if sys.argv[1] in s.get("profiles", []) and n not in running)
print(total + (1 << 30) if total else 0)' "$profile"
)"
# MEMCHECK_AVAILABLE_KB overrides /proc/meminfo (used by the acceptance tests).
available=$(( ${MEMCHECK_AVAILABLE_KB:-$(awk '/MemAvailable/{print $2}' /proc/meminfo)} * 1024 ))
gib() { awk -v b="$1" 'BEGIN{printf "%.1f GiB", b/1073741824}'; }

if (( required == 0 )); then exit 0; fi
if (( available >= required )); then
  echo "mem-check: $profile needs $(gib "$required") (limits + 1 GiB headroom), $(gib "$available") available: ok"
  exit 0
fi
echo "mem-check: $profile needs $(gib "$required") (limits + 1 GiB headroom) but only $(gib "$available") is available." >&2
if [[ "$force" == --force ]]; then echo "mem-check: --force given, starting anyway" >&2; exit 0; fi
echo "mem-check: stop something first (e.g. mise run apps-down -- ai) or pass --force." >&2
exit 1
