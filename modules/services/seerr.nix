{ config, ... }:

let
  dynamicUserStateDir = "/var/lib/private/seerr";
in
{
  # Web UI on :5055
  services.seerr = {
    enable = true;
    openFirewall = false;
  };

  homelab = {
    backup.jobs.seerr = {
      at = "02:40";
      databases = [
        {
          engine = "sqlite";
          path = "${dynamicUserStateDir}/db/db.sqlite3";
        }
      ];
      files = [ "${dynamicUserStateDir}/settings.json" ];
    };

    monitoring.checks.seerr = {
      group = "media";
      host = "${config.networking.hostName}.home.arpa";
      port = config.services.seerr.port;
      http = {
        path = "/";
        tls = "none";
      };
    };

    proxy.sites."seerr.guster.xyz" = {
      port = config.services.seerr.port;
      tls = "none";
    };

    firewall.services.seerr = {
      tcp = [ config.services.seerr.port ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
        "jellyfin"
      ];
    };
  };
}
