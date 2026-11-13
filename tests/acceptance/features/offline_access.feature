Feature: The homelab keeps working, and stays reachable, without internet
  As the operator
  I want a written and rehearsed way into the host when the network is gone
  So that losing internet, the router, or the LAN never locks me out

  The GPU is reserved for guests and the CPU has no integrated graphics, so
  in normal operation the host shows nothing on a monitor. The way in is,
  in order: the LAN, a laptop cabled straight to the host, a rescue boot.

  Background:
    Given the runbook "docs/runbooks/offline-access.md" exists in the repo

  @manual
  Scenario: The host boots and serves guests with the internet uplink down
    Given the router has no internet uplink
    When the host is rebooted
    Then the host finishes booting within 3 minutes
    And "ubuntu-gpu" starts automatically with a working GPU
    And the web UI answers on https://192.168.128.16:8006 from the LAN
    And SSH logins to the host and to "ubuntu-gpu" are not delayed by DNS timeouts

  @manual
  Scenario: Day-to-day operation from my Mac needs no internet
    Given my Mac is on the LAN with no internet
    And I ran "mise install" and "mise run init" while I still had internet
    When I run "mise run doctor" and "mise run plan"
    Then both succeed without downloading anything

  @manual
  Scenario: Reaching the host with a laptop cabled directly to it
    Given the router is unplugged
    And I follow the runbook section "Direct cable"
    When I connect an ethernet cable from my laptop to the host's 2.5GbE port
    And I give my laptop the static address 192.168.128.2/24
    Then "ssh root@192.168.128.16" logs me in with the homelab key
    And the web UI answers on https://192.168.128.16:8006
    And I can start, stop and open the console of every VM from there

  @live
  Scenario: The host never depends on DHCP for its own address
    When I read the host network configuration
    Then the management address 192.168.128.16/24 is static on "vmbr0"
    And no host interface is configured by DHCP

  @manual
  Scenario: Getting a local console when even the network path is broken
    Given the host is unreachable over the network
    And I follow the runbook section "Rescue console"
    When I plug a monitor into the GTX 1660 SUPER and a keyboard into a rear USB port
    And I power-cycle the host and pick "Proxmox VE (rescue console, no passthrough)" in the boot menu
    Then a login prompt appears on the monitor
    And I can log in as root with the password from the 1Password item "proxmox root"
    And no guest that uses the GPU was started

  @manual
  Scenario: Leaving the rescue console restores normal operation
    Given the host was booted into the rescue console
    When I reboot without touching the boot menu
    Then the host boots the default entry after 5 seconds
    And the GPU is reserved for guests again
    And "ubuntu-gpu" starts automatically with a working GPU

  @live
  Scenario: The rescue boot entry is managed and survives kernel upgrades
    When I list the boot menu entries on the host
    Then the default entry reserves the GPU for guests
    And an entry "Proxmox VE (rescue console, no passthrough)" exists for the running kernel
    And "mise run ansible-pve" checks for it on every run

  @static
  Scenario: The runbook is usable with nothing but itself
    When I read "docs/runbooks/offline-access.md"
    Then it states the host address, the laptop address to use and which physical port to plug into
    And it states which monitor output and USB ports work in the rescue console
    And it states where the root password lives and how to read it without internet
    And it lists the commands to check and restart networking from the console
    And it has a decision tree from "cannot reach the host" to each access path
    And every address and device name in it matches the values in the repo

  @manual
  Scenario: The runbook has been rehearsed
    When I perform the "Direct cable" and "Rescue console" sections end to end
    Then I record the date and outcome in the runbook's drill log
