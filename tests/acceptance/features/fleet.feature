Feature: The VM fleet on trinity is exactly what the repo declares
  As the single operator of this homelab
  I want every guest on the host to be declared in this repo
  So that nothing hand-made in the Proxmox UI can drift or surprise me

  Background:
    Given the Proxmox node "trinity" at 192.168.128.16

  @live
  Scenario: The fleet is two GPU VMs and two light test VMs
    When I list the guests on the node
    Then exactly these guests exist:
      | name          | os                  | vcpu | memory_gib | gpu | disk                              | autostart |
      | Windows11     | Windows 11          | 12   | 20         | yes | passed-through Samsung 990 NVMe   | no        |
      | ubuntu-gpu    | Ubuntu Server 26.04 | 12   | 20         | yes | 600 GiB virtual                   | yes       |
      | Win-testing   | Windows 11          | 4    | 6          | no  | 100 GiB virtual                   | no        |
      | ubuntu-server | Ubuntu Server 26.04 | 2    | 2          | no  | 30 GiB virtual                    | no        |

  @live
  Scenario: Guests that are no longer wanted are gone
    When I list the guests on the node
    Then none of these guests exist:
      | name        | vmid | why                                         |
      | pop-os      | 103  | host is a server now; frees its 350 GiB disk |
      | example-vm  | 1000 | only proved the IaC pipeline                |
      | docker-vm   | 1001 | deployed for testing only                   |
      | example-lxc | 1100 | only proved the IaC pipeline                |
    And no orphaned disks of those guests remain on "local-lvm"

  @live
  Scenario: The repo and the host agree
    When I run "mise run plan"
    Then the plan reports no changes
    And every guest on the node is tracked in the OpenTofu state

  @live
  Scenario: Host passthrough configuration is owned by Ansible
    When I run "mise run ansible-pve" twice
    Then the second run reports no changed tasks

  @live
  Scenario: Passed-through hardware is referenced by name, not by raw PCI address
    When I list the PCI resource mappings of the cluster
    Then a mapping "gpu" covers every function of the GTX 1660 SUPER at 0000:08:00
    And a mapping "win-nvme" covers the Samsung 990 EVO Plus at 0000:05:00
    And a mapping "onboard-audio" covers the motherboard audio at 0000:0a:00.4
    And USB mappings "desk-usb-1" and "desk-usb-2" cover the wireless receiver and the Rapoo device by device ID
    And every passthrough device in every VM config uses one of those mappings

  @live
  Scenario: The existing Windows 11 install is adopted, not rebuilt
    Given "Windows11" was created by hand before this repo existed
    When it is brought under OpenTofu management
    Then its VM UUID, TPM state and EFI variables are preserved
    And it still boots from the passed-through Samsung NVMe

  @live
  Scenario: Win-testing no longer claims hardware that belongs to Windows11
    When I read the config of "Win-testing"
    Then it has no passthrough devices
    And it boots from its own virtual disk

  @live @disruptive
  Scenario: The small Ubuntu server is disposable
    Given "ubuntu-server" is built from a cloud image by OpenTofu
    When I destroy it and apply again
    Then a fresh "ubuntu-server" is reachable over SSH as "pmoros" at 192.168.128.71
    And no manual installer steps were needed

  @static
  Scenario: Virtual disks fit on the Proxmox disk with room to spare
    Given the "local-lvm" pool on the Crucial NVMe holds 793 GiB
    And "Windows11" uses the whole 931 GiB Samsung NVMe instead of the pool
    When I add up the virtual disks declared in the repo
    Then "ubuntu-gpu" has 600 GiB, "Win-testing" 100 GiB and "ubuntu-server" 30 GiB
    And at least 50 GiB of the pool is left unallocated

  @static
  Scenario: The fleet shape is enforced without touching the host
    When I run "mise run test"
    Then the mocked-provider tests assert the fleet table above
    And they assert that only "Windows11" and "ubuntu-gpu" reference the "gpu" mapping
