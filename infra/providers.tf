terraform {
  required_version = ">= 1.13.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.122.0, < 1.0.0"
    }
    tailscale = {
      source  = "tailscale/tailscale"
      version = ">= 0.29.0, < 1.0.0"
    }
  }
}

# Endpoint and credentials come from the environment (12-factor):
#   PROXMOX_VE_ENDPOINT / PROXMOX_VE_INSECURE  — mise.toml [env]
#   PROXMOX_VE_API_TOKEN                       — secrets/prod.sops.yaml via scripts/with-secrets.sh
provider "proxmox" {}

# Credentials come from the environment, like the Proxmox provider:
#   TAILSCALE_OAUTH_CLIENT_ID / TAILSCALE_OAUTH_CLIENT_SECRET — secrets/prod.sops.yaml
#   (OAuth client scopes: policy_file, dns, auth_keys — see docs/bootstrap.md)
# The tailnet is the one the OAuth client belongs to.
provider "tailscale" {}
