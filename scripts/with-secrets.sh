#!/usr/bin/env bash
# Run a command with secrets from secrets/prod.sops.yaml injected as env vars.
#
# If the sops file can't be decrypted (no age key — e.g. CI), fall back to a
# dummy state passphrase so offline commands (validate/test/init) still work.
# Commands that actually reach Proxmox or read real state will fail loudly,
# which is the correct behavior on an unprovisioned machine.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SECRETS_FILE="$REPO_ROOT/secrets/prod.sops.yaml"

if sops --decrypt "$SECRETS_FILE" >/dev/null 2>&1; then
  exec sops exec-env "$SECRETS_FILE" "$(printf '%q ' "$@")"
fi

echo "with-secrets: cannot decrypt $SECRETS_FILE — running with dummy state passphrase (offline mode)" >&2
export TF_VAR_state_passphrase="${TF_VAR_state_passphrase:-offline-dummy-passphrase-not-for-state}"
exec "$@"
