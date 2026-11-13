# State and plan files are encrypted client-side before touching disk, which is
# what makes committing terraform.tfstate to git safe (see ADR-002).
# The passphrase arrives as TF_VAR_state_passphrase from secrets/prod.sops.yaml
# and is also stored in 1Password ("homelab tofu state passphrase").

variable "state_passphrase" {
  description = "Passphrase for state/plan encryption (TF_VAR_state_passphrase)"
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.state_passphrase) >= 16
    error_message = "State passphrase must be at least 16 characters."
  }
}

terraform {
  encryption {
    key_provider "pbkdf2" "state" {
      passphrase = var.state_passphrase
    }

    method "aes_gcm" "state" {
      keys = key_provider.pbkdf2.state
    }

    state {
      method   = method.aes_gcm.state
      enforced = true # never write plaintext state, even on partial failures
    }

    plan {
      method   = method.aes_gcm.state
      enforced = true
    }
  }
}
