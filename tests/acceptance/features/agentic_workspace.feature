Feature: Coding agents run on a lab VM as an optional layer
  As the single operator of this homelab
  I want Claude Code and herdr installed on the guests I choose
  So that I can run agents that outlive my SSH session, without the core lab depending on them

  @static
  Scenario: The layer is opt-in and separate from the core converge
    When I read the agentic layer in "ansible/playbooks/agentic.yaml" and "ansible/playbooks/guests.yaml"
    Then the agentic playbook only targets the "agentic" group
    And the core guests playbook does not use the "agent_tools" role
    And "mise run ansible-agentic" exists
    And every host in the agentic inventory is a guest

  @live
  Scenario: Claude Code and herdr work in a plain SSH command on every agentic host
    Given the hosts listed in "ansible/inventory/agentic.yaml"
    When I run "claude --version" and "herdr --version" on each over SSH without a login shell
    Then both print a version

  @static
  Scenario: The runbook is usable with nothing but itself
    When I read "docs/runbooks/agentic-workspace.md"
    Then it says how to opt a host in and run the playbook
    And it says that signing in to Claude is manual and how to do it without a browser
    And it says how to make the host appear in the app, and which herdr command does not
    And it says what to do when the host key changed after a rebuild
