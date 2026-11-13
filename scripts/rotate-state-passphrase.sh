#!/usr/bin/env bash
# Rotate the OpenTofu state passphrase without ever printing it.
#
#   1. new random passphrase -> 1Password item "homelab tofu state passphrase"
#      (first, so no step below can leave the only copy in a temp file)
#   2. state re-encrypted in two passes with a temporary encryption config.
#      OpenTofu stores the key provider's *name* in the encrypted state, so the
#      provider keeps the name `state` for the old passphrase, writes under
#      `rotated` (pass 1), then back under `state` with the new one (pass 2).
#   3. new passphrase -> secrets/prod.sops.yaml
#   4. verify the state reads with the new passphrase alone
#
# Refuses to run with uncommitted changes to the secrets or the state, so
# `git checkout secrets/prod.sops.yaml infra/terraform.tfstate` is a full
# rollback (1Password keeps the previous password in the item history).
# The old passphrase still decrypts older states in git history: replace
# anything sensitive those hold (tailnet join keys, see docs/bootstrap.md).
#
# Usage: scripts/rotate-state-passphrase.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

OP_ITEM="homelab tofu state passphrase"
OP_VAULT="Personal"
SECRETS="secrets/prod.sops.yaml"
ENCRYPTION="infra/encryption.tf"
SECRET_KEY='["TF_VAR_state_passphrase"]'

umask 077
WORK="$(mktemp -d)"
cp "$ENCRYPTION" "$WORK/encryption.tf.orig"
restore() {
  cp "$WORK/encryption.tf.orig" "$ENCRYPTION"
  rm -rf "$WORK"
}
trap restore EXIT

# temp_config <state-provider-passphrase-var> <primary-provider> <fallback-provider>
temp_config() {
  python3 - "$WORK/encryption.tf.orig" "$ENCRYPTION" "$@" <<'PY'
import sys
orig, out, state_var, primary, fallback = sys.argv[1:]
head = open(orig).read().split("\nterraform {")[0]
tail = f'''
variable "new_state_passphrase" {{
  type      = string
  sensitive = true
}}

terraform {{
  encryption {{
    key_provider "pbkdf2" "state" {{
      passphrase = var.{state_var}
    }}

    key_provider "pbkdf2" "rotated" {{
      passphrase = var.new_state_passphrase
    }}

    method "aes_gcm" "state" {{
      keys = key_provider.pbkdf2.state
    }}

    method "aes_gcm" "rotated" {{
      keys = key_provider.pbkdf2.rotated
    }}

    state {{
      method   = method.aes_gcm.{primary}
      enforced = true
      fallback {{
        method = method.aes_gcm.{fallback}
      }}
    }}

    plan {{
      method   = method.aes_gcm.{primary}
      enforced = true
      fallback {{
        method = method.aes_gcm.{fallback}
      }}
    }}
  }}
}}
'''
open(out, "w").write(head + "\n" + tail)
PY
}

reencrypt() {
  TF_VAR_new_state_passphrase="$new" scripts/with-secrets.sh \
    tofu -chdir=infra apply -refresh-only -auto-approve >/dev/null
}

echo "==> preflight"
git diff --quiet -- "$SECRETS" infra/terraform.tfstate \
  || { echo "uncommitted changes in $SECRETS or the state; commit or revert them first" >&2; exit 1; }
op item get "$OP_ITEM" --vault "$OP_VAULT" --format json >"$WORK/item.json" \
  || { echo "cannot read 1Password item '$OP_ITEM' (is the desktop-app CLI integration on?)" >&2; exit 1; }
scripts/with-secrets.sh tofu -chdir=infra output -json guests >/dev/null \
  || { echo "state does not read with the current passphrase; fix that first" >&2; exit 1; }

new="$(python3 -c 'import secrets, string; print("".join(secrets.choice(string.ascii_letters + string.digits) for _ in range(40)))')"

echo "==> 1/4 new passphrase into 1Password"
python3 - "$WORK/item.json" "$new" <<'PY'
import json, sys
path, new = sys.argv[1:]
item = json.load(open(path))
for field in item["fields"]:
    if field.get("id") == "password" or field.get("purpose") == "PASSWORD":
        field["value"] = new
        break
else:
    sys.exit("no password field in the 1Password item")
json.dump(item, open(path, "w"))
PY
op item edit "$OP_ITEM" --vault "$OP_VAULT" --template "$WORK/item.json" >/dev/null

echo "==> 2/4 re-encrypt the state (pass 1: old -> rotated, pass 2: rotated -> state)"
temp_config state_passphrase rotated state
reencrypt
temp_config new_state_passphrase state rotated
reencrypt
cp "$WORK/encryption.tf.orig" "$ENCRYPTION"

echo "==> 3/4 new passphrase into $SECRETS"
printf '"%s"' "$new" | sops set --value-stdin "$SECRETS" "$SECRET_KEY"
[[ "$(sops decrypt --extract "$SECRET_KEY" "$SECRETS")" == "$new" ]] \
  || { echo "sops value does not match what was generated" >&2; exit 1; }

echo "==> 4/4 verify the state reads with the new passphrase alone"
scripts/with-secrets.sh tofu -chdir=infra output -json guests >/dev/null \
  || { echo "state does not read with the new passphrase; roll back (see header)" >&2; exit 1; }
git diff --quiet -- infra/terraform.tfstate \
  && echo "warning: state file unchanged on disk; it may not have been re-encrypted" >&2
echo "done: state re-encrypted. Commit $SECRETS and infra/terraform.tfstate together."
