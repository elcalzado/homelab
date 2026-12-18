{ config, lib, ... }:

let
  inherit (config.services.radarr) dataDir;
in
{
  # Web UI on :7878
  services.radarr = {
    enable = true;
    openFirewall = false;
    group = "entertainment";
  };

  homelab = {
    backup.jobs.radarr = {
      at = "02:10";
      databases = [
        {
          engine = "sqlite";
          path = "${dataDir}/radarr.db";
        }
      ];
      files = [ "${dataDir}/config.xml" ];
    };

    monitoring.checks.radarr = {
      group = "media";
      host = "${config.networking.hostName}.home.arpa";
      port = config.services.radarr.settings.server.port;
      http = {
        path = "/ping";
        tls = "none";
      };
    };

    proxy.sites."radarr.guster.xyz" = {
      port = config.services.radarr.settings.server.port;
      tls = "none";
    };

    firewall.services.radarr = {
      tcp = [ config.services.radarr.settings.server.port ];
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

  systemd.services.radarr = {
    serviceConfig.UMask = lib.mkForce "0002";
    unitConfig.RequiresMountsFor = [ "/mnt/entertainment" ];
  };
}
