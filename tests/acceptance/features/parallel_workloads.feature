Feature: Test VMs run alongside the active GPU VM without issues
  As the operator
  I want to start the Windows testing VM while my main Ubuntu GPU VM is working
  So that testing never forces me to stop my main workload

  The host has 12 threads and 31 GiB of usable memory. Passthrough VMs pin
  all of their memory, so the budget is fixed rather than overcommitted:
  one GPU VM at 20 GiB, Win-testing at 6 GiB, ubuntu-server at 2 GiB,
  and 3 GiB left for the host.

  @static
  Scenario: The worst-case set of running guests fits in memory
    Given the memory sizes declared in the repo
    When I add up one GPU VM, "Win-testing" and "ubuntu-server"
    Then the total leaves at least 3 GiB for the host
    And no guest relies on ballooning or swap to fit

  @live @disruptive
  Scenario: Win-testing starts while the Ubuntu GPU VM is under load
    Given "ubuntu-gpu" is running a GPU workload
    When I start "Win-testing"
    Then "Win-testing" is still running after 2 minutes
    And the GPU workload in "ubuntu-gpu" keeps running without errors
    And "ubuntu-gpu" stays reachable over SSH the whole time

  @live @disruptive
  Scenario: Win-testing starts while the Windows 11 VM is running
    Given "Windows11" is running with the GPU
    When I start "Win-testing"
    Then both Windows VMs are running
    And "Win-testing" did not take the GPU, the NVMe or the USB ports from "Windows11"

  @live @disruptive
  Scenario: The whole worst-case set runs together
    Given "ubuntu-gpu" is running a GPU workload
    When I start "Win-testing" and "ubuntu-server"
    Then all three guests are running after 10 minutes
    And the host has not killed any process for lack of memory
    And the host is not swapping

  @live @disruptive
  Scenario: Stopping a test VM does not disturb the GPU VM
    Given "ubuntu-gpu" and "Win-testing" are running
    When I stop "Win-testing"
    Then "nvidia-smi" inside "ubuntu-gpu" still succeeds
