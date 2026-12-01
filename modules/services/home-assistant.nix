{ config, pkgs, ... }:
let
  stateDir = "/var/lib/hass";
  automationsFile = "${stateDir}/automations.yaml";
  autoBackupDir = "${stateDir}/backups";
  autoBackupStaleAfterHours = 48;
in
{
  services = {
    # Web UI on :8123
    home-assistant = {
      enable = true;
      extraComponents = [
        "analytics"
        "google_translate"
        "met"
        "radio_browser"
        "shopping_list"
        "isal"
        "zwave_js"
        "mqtt"
      ];
      customComponents = [ pkgs.home-assistant-custom-components.alarmo ];
      config = {
        default_config = { };
        "automation ui" = "!include automations.yaml";
        homeassistant = {
          latitude = "!secret latitude";
          longitude = "!secret longitude";
          elevation = "!secret elevation";
          unit_system = "metric";
          time_zone = "America/New_York";
        };
        http = {
          use_x_forwarded_for = true;
          trusted_proxies = [ "10.0.30.1" ];
        };
        recorder.db_url = "postgresql://@/hass";
      };
      extraPackages = ps: with ps; [ psycopg2 ];
    };

    postgresql = {
      enable = true;
      ensureDatabases = [ "hass" ];
      ensureUsers = [
        {
          name = "hass";
          ensureDBOwnership = true;
        }
      ];
    };
  };

  systemd.tmpfiles.settings.home-assistant."${automationsFile}".f = {
    mode = "0644";
    user = "hass";
    group = "hass";
  };

  homelab = {
    backup.jobs.home-assistant = {
      at = "00:10";
      databases = [
        {
          engine = "postgres";
          name = "hass";
        }
      ];
      trees = [ autoBackupDir ];
      maxAge = autoBackupStaleAfterHours;
      maxAgePaths = [ autoBackupDir ];
    };

    monitoring.checks.home-assistant = {
      group = "management";
      host = "${config.networking.hostName}.home.arpa";
      port = config.services.home-assistant.config.http.server_port;
      http = {
        path = "/";
        tls = "none";
      };
    };

    firewall.services.home-assistant = {
      tcp = [ config.services.home-assistant.config.http.server_port ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
      ];
    };
  };

  sops = {
    secrets = {
      "config-secrets/latitude" = { };
      "config-secrets/longitude" = { };
      "config-secrets/elevation" = { };
    };

    templates."config-secrets.yaml" = {
      content = ''
        latitude: ${config.sops.placeholder."config-secrets/latitude"}
        longitude: ${config.sops.placeholder."config-secrets/longitude"}
        elevation: ${config.sops.placeholder."config-secrets/elevation"}
      '';
      owner = "hass";
      group = "hass";
      path = "/var/lib/hass/secrets.yaml";
    };
  };
}
