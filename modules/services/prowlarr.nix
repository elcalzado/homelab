{ config, ... }:

let
  dynamicUserStateDir = "/var/lib/private/prowlarr";
in
{
  # Web UI on :9696
  services.prowlarr = {
    enable = true;
    openFirewall = false;
  };

  homelab = {
    backup.jobs.prowlarr = {
      at = "02:20";
      databases = [
        {
          engine = "sqlite";
          path = "${dynamicUserStateDir}/prowlarr.db";
        }
      ];
      files = [ "${dynamicUserStateDir}/config.xml" ];
    };

    monitoring.checks.prowlarr = {
      group = "media";
      host = "${config.networking.hostName}.home.arpa";
      port = config.services.prowlarr.settings.server.port;
      http = {
        path = "/ping";
        tls = "none";
      };
    };

    proxy.sites."prowlarr.guster.xyz" = {
      port = config.services.prowlarr.settings.server.port;
      tls = "none";
    };

    firewall.services.prowlarr = {
      tcp = [ config.services.prowlarr.settings.server.port ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
        "sonarr"
        "radarr"
      ];
    };
  };
}
