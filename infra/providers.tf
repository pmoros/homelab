terraform {
  required_version = ">= 1.13.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = ">= 0.122.0, < 1.0.0"
    }
  }
}

# Endpoint and credentials come from the environment (12-factor):
#   PROXMOX_VE_ENDPOINT / PROXMOX_VE_INSECURE  — mise.toml [env]
#   PROXMOX_VE_API_TOKEN                       — secrets/prod.sops.yaml via scripts/with-secrets.sh
provider "proxmox" {}
