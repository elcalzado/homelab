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
      ];
    };
  };

  systemd.services.radarr = {
    serviceConfig.UMask = lib.mkForce "0002";
    unitConfig.RequiresMountsFor = [ "/mnt/entertainment" ];
  };
}
