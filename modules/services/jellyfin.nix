{ config, ... }:

let
  inherit (config.services.jellyfin) configDir dataDir;
in
{
  # Web UI on :8096
  services.jellyfin = {
    enable = true;
    openFirewall = false;
    group = "entertainment";
  };

  homelab = {
    backup.jobs.jellyfin = {
      at = "01:40";
      databases = [
        {
          engine = "sqlite";
          path = "${dataDir}/data/jellyfin.db";
        }
      ];
      trees = [
        configDir
        "${dataDir}/plugins"
      ];
      mayBeEmpty = [ "${dataDir}/plugins" ];
    };

    monitoring.checks.jellyfin = {
      group = "media";
      host = "${config.networking.hostName}.home.arpa";
      port = 8096;
      http = {
        path = "/health";
        tls = "none";
      };
    };

    proxy.sites."jellyfin.guster.xyz" = {
      port = 8096;
      tls = "none";
    };

    firewall.services.jellyfin = {
      tcp = [ 8096 ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
        "seerr"
      ];
    };
  };

  systemd.services.jellyfin.unitConfig.RequiresMountsFor = [ "/mnt/entertainment" ];
}
