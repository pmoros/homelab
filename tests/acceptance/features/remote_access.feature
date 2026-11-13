Feature: The homelab is reachable from anywhere over Tailscale
  As the single operator of this homelab
  I want my Mac and phone to reach trinity and ubuntu-gpu from outside the house
  So that I can administer and use the lab without being on its LAN

  @static
  Scenario: The tailnet policy is declared in the repo and gives servers no way in
    When I read the tailnet policy declared in "infra/tailscale.tf"
    Then only tailnet admins can tag a device as a server or subnet router
    And no access rule lets a tagged server initiate a connection
    And the LAN route of the subnet router is approved automatically and nothing else is
    And Tailscale SSH is not enabled
    And MagicDNS is on

  @live
  Scenario: trinity and ubuntu-gpu are tailnet members that never need re-authentication
    Given my Mac is signed in to the tailnet
    When I look at "trinity" and "ubuntu-gpu" on the tailnet
    Then "trinity" is online and tagged "tag:subnet-router"
    And "ubuntu-gpu" is online and tagged "tag:server"
    And neither node key expires

  @live
  Scenario: trinity routes the home LAN for the tailnet
    Given my Mac is signed in to the tailnet
    When I look at "trinity" on the tailnet
    Then it is approved to route 192.168.128.0/24

  @live
  Scenario: My devices reach the hosts by name
    Given my Mac is signed in to the tailnet
    Then "tailscale ping" reaches "trinity" and "ubuntu-gpu"
    And I can log in over SSH as "root" to "trinity" by its tailnet name
    And I can log in over SSH as "pmoros" to "ubuntu-gpu" by its tailnet name

  @live
  Scenario: Tailscale does not take over what the hosts already own
    When I read the Tailscale preferences of "trinity" and "ubuntu-gpu"
    Then Tailscale SSH is off on both
    And neither host resolves names through Tailscale
    And the default gateway and resolver of trinity are unchanged

  @static
  Scenario: The runbook is usable with nothing but itself
    When I read "docs/runbooks/remote-access.md"
    Then it names the tailnet hosts and the LAN they route
    And it says how to create the OAuth client and where its credentials live
    And it says how to join a new device and how to roll the join keys
    And it says what to do when ubuntu-gpu is stopped because Windows11 has the GPU

  @manual
  Scenario: The phone reaches the lab from outside the house
    Given the phone is on mobile data with Wi-Fi off
    When I open the Proxmox web UI at "https://trinity:8006" and SSH to "ubuntu-gpu" from the phone
    Then both work
    And I record the date and outcome in the runbook's drill log
