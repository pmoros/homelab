#!/usr/bin/env bash
# Run a command with the tailnet join keys from tofu state in its environment.
# Needs the state passphrase, so run it under scripts/with-secrets.sh.
#
# The keys are only used the first time a host joins. If tofu can't produce
# them (not applied yet, no passphrase) the command still runs; the ansible
# role then fails only for hosts that actually need to join.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# <tofu output suffix>:<env var the ansible role reads> (bash 3.2 on macOS: no ${var^^})
for pair in router:TAILSCALE_AUTH_KEY_ROUTER server:TAILSCALE_AUTH_KEY_SERVER; do
  role="${pair%%:*}"
  if key="$(tofu -chdir="$REPO_ROOT/infra" output -raw "tailscale_auth_key_$role" 2>/dev/null)"; then
    export "${pair##*:}=$key"
  else
    echo "with-tailscale-keys: no $role join key in state; hosts not on the tailnet yet will fail to join" >&2
  fi
done

exec "$@"
