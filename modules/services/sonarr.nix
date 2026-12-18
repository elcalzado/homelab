{ config, lib, ... }:

let
  inherit (config.services.sonarr) dataDir;
in
{
  # Web UI on :8989
  services.sonarr = {
    enable = true;
    openFirewall = false;
    group = "entertainment";
  };

  homelab = {
    backup.jobs.sonarr = {
      at = "02:00";
      databases = [
        {
          engine = "sqlite";
          path = "${dataDir}/sonarr.db";
        }
      ];
      files = [ "${dataDir}/config.xml" ];
    };

    monitoring.checks.sonarr = {
      group = "media";
      host = "${config.networking.hostName}.home.arpa";
      port = config.services.sonarr.settings.server.port;
      http = {
        path = "/ping";
        tls = "none";
      };
    };

    proxy.sites."sonarr.guster.xyz" = {
      port = config.services.sonarr.settings.server.port;
      tls = "none";
    };

    firewall.services.sonarr = {
      tcp = [ config.services.sonarr.settings.server.port ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
        "bazarr"
        "seerr"
        "prowlarr"
        "jellyfin"
      ];
    };
  };

  systemd.services.sonarr = {
    serviceConfig.UMask = lib.mkForce "0002";
    unitConfig.RequiresMountsFor = [ "/mnt/entertainment" ];
  };
}
