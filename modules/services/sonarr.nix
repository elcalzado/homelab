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
      ];
    };
  };

  systemd.services.sonarr = {
    serviceConfig.UMask = lib.mkForce "0002";
    unitConfig.RequiresMountsFor = [ "/mnt/entertainment" ];
  };
}
