Feature: GPU passthrough to either the Windows 11 VM or the Ubuntu GPU VM
  As the operator
  I want the single GTX 1660 SUPER available inside whichever powerful VM I am using
  So that I can run GPU workloads on Ubuntu day to day and still use Windows when I need it

  The host has one GPU and no integrated graphics, so the two GPU VMs take
  turns: only one of them can be running at any moment.

  Background:
    Given the Proxmox node "trinity" has been converged with "mise run ansible-pve"
    And the node has been rebooted since the last passthrough config change

  @live
  Scenario: The host reserves the GPU for guests at boot
    When I inspect the GTX 1660 SUPER on the host
    Then IOMMU is enabled
    And all four functions of 0000:08:00 are bound to "vfio-pci"
    And the "nouveau", "nvidiafb" and "nova_core" drivers are not loaded
    And the GPU shares its IOMMU group with no other device

  @live @disruptive
  Scenario: Ubuntu GPU VM runs GPU workloads
    Given no GPU VM is running
    When I start "ubuntu-gpu"
    Then it is reachable over SSH as "pmoros" at 192.168.128.70 within 2 minutes
    And "nvidia-smi" inside it lists a "GeForce GTX 1660 SUPER"
    And a CUDA smoke test inside it completes on the GPU

  @live @disruptive
  Scenario: Ubuntu GPU VM keeps its GPU across guest reboots
    Given "ubuntu-gpu" is running with a working GPU
    When I reboot it from inside the guest 3 times
    Then "nvidia-smi" succeeds after every reboot

  @live
  Scenario: Ubuntu GPU VM is as powerful as the Windows 11 VM
    When I compare "ubuntu-gpu" with "Windows11"
    Then both have 12 vCPUs of CPU type "host"
    And both have 20 GiB of memory with ballooning disabled
    And both use the "q35" machine type with UEFI firmware

  @live @disruptive
  Scenario: Windows 11 VM starts with the GPU
    Given no GPU VM is running
    When I start "Windows11"
    Then it boots from the passed-through Samsung NVMe
    And the GPU, its HDMI audio, the onboard audio and the two desk USB devices are attached to it

  @manual
  Scenario: Windows 11 drives the monitor through the GPU
    Given "Windows11" is running
    And a monitor is plugged into the GTX 1660 SUPER
    When I look at the monitor
    Then I see the Windows desktop
    And Device Manager shows the GPU working, without error code 43
    And the desk USB devices control Windows
    And my files and applications are as I left them before the VM was adopted

  @live @disruptive
  Scenario Outline: Starting the second GPU VM is refused, the first keeps running
    Given "<running>" is running with the GPU
    When I try to start "<other>"
    Then the start fails with an error naming the GPU as in use by "<running>"
    And "<running>" is still running with a working GPU

    Examples:
      | running    | other      |
      | ubuntu-gpu | Windows11  |
      | Windows11  | ubuntu-gpu |

  @live @disruptive
  Scenario: Switching between the GPU VMs needs no host reboot
    Given "ubuntu-gpu" is running with a working GPU
    When I shut down "ubuntu-gpu"
    And I start "Windows11"
    And I shut down "Windows11"
    And I start "ubuntu-gpu"
    Then "nvidia-smi" inside "ubuntu-gpu" lists a "GeForce GTX 1660 SUPER"
    And the host was not rebooted in between

  @live @disruptive
  Scenario: After a power cycle the server comes back on its own
    When the host is rebooted
    Then "ubuntu-gpu" starts automatically with a working GPU
    And "Windows11" stays stopped until I start it
