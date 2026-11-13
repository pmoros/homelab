# Remote access (ADR-005): the tailnet policy, DNS and the keys the ansible
# `tailscale` role joins hosts with. Devices themselves (this Mac, the phone)
# are enrolled by hand in their apps; trinity and ubuntu-gpu join via ansible.

locals {
  tailscale_tag_server = "tag:server"
  tailscale_tag_router = "tag:subnet-router"
  # The tag the OAuth client itself carries. A client may only mint join keys
  # for tags it owns, so this tag owns the two role tags and nothing else.
  tailscale_tag_tofu = "tag:homelab-tofu"
}

resource "tailscale_acl" "this" {
  # The policy in git is the only one: edits made in the admin console are
  # reported as drift and reverted on apply.
  overwrite_existing_content = true

  acl = jsonencode({
    # Only tailnet admins, and the OpenTofu OAuth client, may put these tags
    # on a device.
    tagOwners = {
      (local.tailscale_tag_tofu)   = ["autogroup:admin"]
      (local.tailscale_tag_server) = ["autogroup:admin", local.tailscale_tag_tofu]
      (local.tailscale_tag_router) = ["autogroup:admin", local.tailscale_tag_tofu]
    }

    # My own devices reach everything, including the advertised LAN. Nothing
    # grants the tagged servers a way to initiate a connection to anyone.
    acls = [
      {
        action = "accept"
        src    = ["autogroup:member"]
        dst    = ["*:*", "${var.lan_cidr}:*"]
      },
    ]

    # trinity's LAN route needs no click in the admin console.
    autoApprovers = {
      routes = {
        (var.lan_cidr) = [local.tailscale_tag_router]
      }
    }

    tests = [
      {
        src  = local.tailscale_tag_server
        deny = ["${local.tailscale_tag_router}:22", "${local.tailscale_tag_router}:8006"]
      },
      {
        src  = local.tailscale_tag_router
        deny = ["${local.tailscale_tag_server}:22"]
      },
    ]
  })
}

resource "tailscale_dns_preferences" "this" {
  magic_dns = true
}

# Key descriptions only accept letters, digits, spaces and hyphens.
# Tagged devices never expire their node key, so trinity stays reachable
# without anyone re-authenticating it. The join keys only matter at first join
# (90 days is the maximum lifetime); they are recreated when they lapse.
resource "tailscale_tailnet_key" "router" {
  description         = "homelab trinity subnet router"
  reusable            = true
  preauthorized       = true
  ephemeral           = false
  expiry              = 7776000
  recreate_if_invalid = "always"
  tags                = [local.tailscale_tag_router]

  depends_on = [tailscale_acl.this]
}

resource "tailscale_tailnet_key" "server" {
  description         = "homelab tailnet guests"
  reusable            = true
  preauthorized       = true
  ephemeral           = false
  expiry              = 7776000
  recreate_if_invalid = "always"
  tags                = [local.tailscale_tag_server]

  depends_on = [tailscale_acl.this]
}
