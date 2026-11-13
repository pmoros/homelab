#!/usr/bin/env bash
# Issue (or re-issue) the PVE server certificate from the repo CA and upload it
# to the node via the API. Idempotent in effect: re-running replaces the server
# cert with a fresh one from the same CA — clients trusting pki/ca.crt are
# unaffected. Run when the cert nears expiry (validity: 820 days, macOS caps
# private-cert trust at 825).
#
# CA: public cert in pki/ca.crt, private key in secrets/pki.sops.yaml (ca_key).
# Root credentials come from 1Password ("proxmox root") — never written to disk.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

OP_ITEM="${HOMELAB_OP_ITEM:-kh4dms7qqz7ydgjzcap37vjssa}"
ENDPOINT="${PROXMOX_VE_ENDPOINT:-https://192.168.128.16:8006/}"
API="${ENDPOINT%/}/api2/json"
NODE="${PVE_NODE:-trinity}"
HOST_IP="$(echo "$ENDPOINT" | sed -E 's|https?://([^:/]+).*|\1|')"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "==> Extracting CA key from secrets/pki.sops.yaml"
sops --decrypt --extract '["ca_key"]' secrets/pki.sops.yaml > "$WORK/ca.key"

echo "==> Issuing server certificate for $NODE ($HOST_IP)"
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$WORK/server.key" 2>/dev/null
openssl req -new -key "$WORK/server.key" -subj "/CN=$NODE" -out "$WORK/server.csr"
openssl x509 -req -in "$WORK/server.csr" -CA pki/ca.crt -CAkey "$WORK/ca.key" \
  -CAcreateserial -CAserial "$WORK/ca.srl" -days 820 -sha256 \
  -extfile <(printf "subjectAltName=DNS:%s,DNS:%s.home,IP:%s\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n" "$NODE" "$NODE" "$HOST_IP") \
  -out "$WORK/server.crt" 2>/dev/null
cat "$WORK/server.crt" pki/ca.crt > "$WORK/chain.crt"

echo "==> Authenticating to PVE as root (via 1Password)"
ROOT_USER="$(op item get "$OP_ITEM" --fields username --reveal)"
ROOT_PASS="$(op item get "$OP_ITEM" --fields password --reveal)"
[[ "$ROOT_USER" == *@* ]] || ROOT_USER="${ROOT_USER}@pam"
AUTH="$(curl -skf --data-urlencode "username=$ROOT_USER" --data-urlencode "password=$ROOT_PASS" "$API/access/ticket")"
TICKET="$(echo "$AUTH" | python3 -c "import json,sys; print(json.load(sys.stdin)['data']['ticket'])")"
CSRF="$(echo "$AUTH" | python3 -c "import json,sys; print(json.load(sys.stdin)['data']['CSRFPreventionToken'])")"

echo "==> Uploading custom certificate (pveproxy restarts itself)"
curl -skf -X POST -b "PVEAuthCookie=$TICKET" -H "CSRFPreventionToken: $CSRF" \
  --data-urlencode "certificates=$(cat "$WORK/chain.crt")" \
  --data-urlencode "key=$(cat "$WORK/server.key")" \
  --data-urlencode "restart=1" --data-urlencode "force=1" \
  "$API/nodes/$NODE/certificates/custom" >/dev/null

echo "==> Waiting for pveproxy and verifying against pki/ca.crt"
for _ in $(seq 1 12); do
  sleep 5
  if curl -sf --cacert pki/ca.crt "${ENDPOINT%/}/api2/json/version" >/dev/null 2>&1; then
    echo "certificate live and verifies against the homelab CA."
    exit 0
  fi
done
echo "verification failed — pveproxy may still be restarting; check manually:" >&2
echo "  curl --cacert pki/ca.crt ${ENDPOINT%/}/api2/json/version" >&2
exit 1
