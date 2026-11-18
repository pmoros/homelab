Feature: Self-hosted apps on ubuntu-gpu, LAN and existing tailnet only
  The `stacks/apps` compose project (ADH-019). Run on ubuntu-gpu with
  `mise run apps-acceptance`. It starts the ai and admin profiles and writes
  test files into Nextcloud and Garage, removing them again afterwards.

  @apps
  Scenario: Always-on set runs without the optional profiles
    Given only the always-on apps are up
    Then these services are running: nextcloud, nextcloud-cron, nextcloud-db, nextcloud-redis, collabora, stirling-pdf, gotenberg, changedetection, sockpuppetbrowser, ghostfolio, ghostfolio-db, ghostfolio-redis
    And no container exists for: langfuse-web, langfuse-worker, langfuse-db, langfuse-clickhouse, langfuse-redis, langflow, portainer

  @apps
  Scenario: AI apps refuse to start into an OOM
    Given the host reports less available memory than the ai profile needs
    When I start the ai profile
    Then it fails, says how much memory is needed and available, and starts nothing

  @apps
  Scenario: AI and admin profiles start on demand and stop again
    When I start the ai and admin profiles
    Then these services are running: langfuse-web, langfuse-worker, langfuse-db, langfuse-clickhouse, langfuse-redis, langflow, portainer
    When I stop the ai profile
    Then no container exists for: langfuse-web, langfuse-worker, langfuse-db, langfuse-clickhouse, langfuse-redis, langflow
    And these services are running: nextcloud, collabora, stirling-pdf, ghostfolio, portainer

  @apps
  Scenario: Exposure follows the port table exactly
    Given all apps are up
    Then ports 8449 to 8457 listen only where the port table allows
    And nothing in the apps project is published on 0.0.0.0
    And only the app front ends publish ports

  @apps
  Scenario: Portainer only over the tailnet
    Given all apps are up
    Then the tailnet URL on port 8455 shows the Portainer login
    And the LAN address refuses port 8455

  @apps
  Scenario: Every UI asks for credentials right after start
    Given all apps are up
    Then every app URL on the LAN and on the tailnet answers with a login page or 401
    And Nextcloud, Ghostfolio and Langfuse do not allow self-signup
    And Langflow does not log in automatically

  @apps
  Scenario: Nextcloud works on both schemes
    Given all apps are up
    Then Nextcloud on the LAN address serves plain http without redirecting to https
    And Nextcloud on the tailnet URL generates https links only

  @apps
  Scenario: iPhone photo backup with previews
    Given all apps are up
    When a HEIC photo is uploaded over WebDAV to Photos/iPhone on the tailnet URL
    Then the photo is stored under the user's Photos/iPhone folder in the Nextcloud data directory
    And after the preview job runs a preview exists for it

  @apps
  Scenario: Office document round trip through Collabora
    Given all apps are up
    When a docx in Nextcloud is opened for editing over the tailnet URL
    Then the editor page points the browser at the Collabora tailnet URL
    And Collabora can read the file from Nextcloud over the internal network
    And a save from Collabora is written back to the file

  @apps
  Scenario: Collabora internals are not exposed
    Given all apps are up
    Then the Collabora admin console is not served on the tailnet URL
    And Collabora refuses document conversion requests that don't come from Nextcloud

  @apps
  Scenario: Gotenberg converts for local callers only
    Given all apps are up
    When a script on the host posts an HTML file to Gotenberg on 127.0.0.1
    Then it receives a PDF
    And the LAN address refuses port 8454

  @apps
  Scenario: changedetection renders JS pages through Playwright
    Given all apps are up
    When a watch using the Playwright fetcher checks a page that renders its text with JavaScript
    Then the snapshot contains the JavaScript-rendered text

  @apps
  Scenario: Langfuse stores blobs in Garage with its own key
    Given all apps are up
    When a trace is ingested through the Langfuse API with the initial project's keys
    Then the trace can be read back through the API
    And event objects appear in Garage bucket langfuse
    And a presigned upload through the tailnet S3 URL succeeds with the langfuse key
    And the langfuse key is denied on every other bucket

  @apps
  Scenario: Apps are isolated from each other
    Given all apps are up
    Then no two apps share a network
    And each database container is reachable only from its own app's network
    And no apps container is attached to a workhub network

  @apps
  Scenario: Every service has a memory limit
    Given all apps are up
    Then every container in the apps project has a memory limit

  @manual
  Scenario: Survives a reboot
    When ubuntu-gpu reboots
    Then the always-on apps are running again and their tailnet URLs answer

  @apps
  Scenario: Re-runs are safe
    Given all apps are up
    When I run apps-env and apps-setup again
    Then apps-env refuses to overwrite .env
    And .env, the Ghostfolio token and the Langfuse key are unchanged
    And there is still one langfuse Garage key, one Ghostfolio user and the same Collabora settings

  @apps
  Scenario: Docs describe every app
    Then the docs site has a page for each app with purpose, URL, first login and examples
    And the port map, Which tool when and Operations pages mention every app
