#!/usr/bin/env bash
# One-time (but idempotent) PVE bootstrap: least-privilege API credentials for
# the bpg provider + SSH key for ansible. Root credentials are read from
# 1Password and never touch disk. Usage: bootstrap-pve.sh [--rotate-token]
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

# 1Password item "proxmox root" (vault Personal, tag homelab)
OP_ITEM="${HOMELAB_OP_ITEM:-kh4dms7qqz7ydgjzcap37vjssa}"
ENDPOINT="${PROXMOX_VE_ENDPOINT:-https://192.168.128.16:8006/}"
API="${ENDPOINT%/}/api2/json"
PVE_HOST="$(echo "$ENDPOINT" | sed -E 's|https?://([^:/]+).*|\1|')"
ROLE_ID="TofuProvisioner"
USER_ID="terraform@pve"
TOKEN_NAME="provider"
SSH_PUBKEY_FILE="$HOME/.ssh/homelab.pub"
ROTATE=0
[[ "${1:-}" == "--rotate-token" ]] && ROTATE=1

# Privileges the bpg provider needs for VM/LXC/image management.
# PVE 9 removed VM.Monitor (replaced by VM.GuestAgent.*).
# Mapping.* covers the PCI/USB resource mappings passthrough VMs refer to
# (an API token may only pass through mapped devices, never raw addresses).
PRIVS="Datastore.Allocate,Datastore.AllocateSpace,Datastore.AllocateTemplate,Datastore.Audit,Mapping.Audit,Mapping.Modify,Mapping.Use,Pool.Allocate,Sys.Audit,Sys.Console,Sys.Modify,SDN.Use,VM.Allocate,VM.Audit,VM.Clone,VM.Config.CDROM,VM.Config.Cloudinit,VM.Config.CPU,VM.Config.Disk,VM.Config.HWType,VM.Config.Memory,VM.Config.Network,VM.Config.Options,VM.Migrate,VM.GuestAgent.Audit,VM.PowerMgmt,User.Modify"

command -v op >/dev/null || { echo "1Password CLI (op) not found — mise install"; exit 1; }
command -v sops >/dev/null || { echo "sops not found — mise install"; exit 1; }

echo "==> Reading root credentials from 1Password item $OP_ITEM"
ROOT_USER="$(op item get "$OP_ITEM" --fields username --reveal)"
ROOT_PASS="$(op item get "$OP_ITEM" --fields password --reveal)"
[[ "$ROOT_USER" == *@* ]] || ROOT_USER="${ROOT_USER}@pam"

json() { python3 -c "import json,sys; d=json.load(sys.stdin); print(d$1)"; }

echo "==> Authenticating against $API"
AUTH="$(curl -skf --data-urlencode "username=$ROOT_USER" --data-urlencode "password=$ROOT_PASS" "$API/access/ticket")"
TICKET="$(echo "$AUTH" | json "['data']['ticket']")"
CSRF="$(echo "$AUTH" | json "['data']['CSRFPreventionToken']")"

pve() { # pve <METHOD> <path> [curl data args...]
  local method="$1" path="$2"; shift 2
  curl -skf -X "$method" -b "PVEAuthCookie=$TICKET" -H "CSRFPreventionToken: $CSRF" "$@" "$API$path"
}

echo "==> Node + network sanity"
NODE="$(pve GET /nodes | json "['data'][0]['node']")"
echo "    node: $NODE (infra/variables.tf default is 'pve' — update if different)"
GATEWAY="$(pve GET "/nodes/$NODE/network" | python3 -c "
import json,sys
for i in json.load(sys.stdin)['data']:
    if i.get('gateway'): print(i['gateway']); break")"
echo "    gateway: ${GATEWAY:-unknown} (infra/variables.tf default is 192.168.128.1)"

echo "==> Role $ROLE_ID"
if pve GET "/access/roles/$ROLE_ID" >/dev/null 2>&1; then
  pve PUT "/access/roles/$ROLE_ID" --data-urlencode "privs=$PRIVS" >/dev/null
  echo "    exists — privileges synced"
else
  pve POST /access/roles --data-urlencode "roleid=$ROLE_ID" --data-urlencode "privs=$PRIVS" >/dev/null
  echo "    created"
fi

echo "==> User $USER_ID"
if pve GET "/access/users/$USER_ID" >/dev/null 2>&1; then
  echo "    exists"
else
  pve POST /access/users --data-urlencode "userid=$USER_ID" --data-urlencode "comment=OpenTofu provisioner (homelab repo)" >/dev/null
  echo "    created"
fi

echo "==> ACL: $ROLE_ID on / for $USER_ID"
pve PUT /access/acl --data-urlencode "path=/" --data-urlencode "users=$USER_ID" --data-urlencode "roles=$ROLE_ID" >/dev/null
echo "    granted"

echo "==> API token $USER_ID!$TOKEN_NAME"
TOKEN_EXISTS=0
pve GET "/access/users/$USER_ID/token/$TOKEN_NAME" >/dev/null 2>&1 && TOKEN_EXISTS=1
if [[ "$TOKEN_EXISTS" -eq 1 && "$ROTATE" -eq 1 ]]; then
  pve DELETE "/access/users/$USER_ID/token/$TOKEN_NAME" >/dev/null
  TOKEN_EXISTS=0
  echo "    old token deleted (--rotate-token)"
fi
if [[ "$TOKEN_EXISTS" -eq 1 ]]; then
  echo "    exists — keeping (use --rotate-token to replace). secrets file left untouched."
else
  SECRET="$(pve POST "/access/users/$USER_ID/token/$TOKEN_NAME" --data-urlencode "privsep=0" | json "['data']['value']")"
  FULL_TOKEN="$USER_ID!$TOKEN_NAME=$SECRET"
  sops set secrets/prod.sops.yaml '["PROXMOX_VE_API_TOKEN"]' "$(python3 -c "import json,sys; print(json.dumps(sys.argv[1]))" "$FULL_TOKEN")"
  echo "    created and stored in secrets/prod.sops.yaml (encrypted)"
fi

echo "==> SSH key for root@$PVE_HOST (ansible pve-host play)"
if [[ ! -f "$SSH_PUBKEY_FILE" ]]; then
  echo "    $SSH_PUBKEY_FILE missing — skipping"
elif ssh -i "${SSH_PUBKEY_FILE%.pub}" -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new "root@$PVE_HOST" true 2>/dev/null; then
  echo "    key auth already works"
else
  expect <<EOF >/dev/null
set timeout 20
spawn ssh-copy-id -i "$SSH_PUBKEY_FILE" -o StrictHostKeyChecking=accept-new "root@$PVE_HOST"
expect {
  "*assword*" { send "$ROOT_PASS\r"; exp_continue }
  eof
}
EOF
  ssh -i "${SSH_PUBKEY_FILE%.pub}" -o BatchMode=yes -o ConnectTimeout=5 "root@$PVE_HOST" true
  echo "    key installed"
fi

echo
echo "bootstrap complete. Next: mise run init && mise run plan"
