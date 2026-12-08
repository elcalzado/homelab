{ config, lib, ... }:

let
  inherit (config.services.bazarr) dataDir;
in
{
  # Web UI on :6767
  services.bazarr = {
    enable = true;
    openFirewall = false;
    group = "entertainment";
  };

  homelab = {
    backup.jobs.bazarr = {
      at = "02:30";
      databases = [
        {
          engine = "sqlite";
          path = "${dataDir}/db/bazarr.db";
        }
      ];
      files = [ "${dataDir}/config/config.yaml" ];
    };

    monitoring.checks.bazarr = {
      group = "media";
      host = "${config.networking.hostName}.home.arpa";
      port = config.services.bazarr.listenPort;
      http = {
        path = "/";
        tls = "none";
      };
    };

    proxy.sites."bazarr.guster.xyz" = {
      port = config.services.bazarr.listenPort;
      tls = "none";
    };

    firewall.services.bazarr = {
      tcp = [ config.services.bazarr.listenPort ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
      ];
    };
  };

  systemd.services.bazarr = {
    serviceConfig.UMask = lib.mkForce "0002";
    unitConfig.RequiresMountsFor = [ "/mnt/entertainment" ];
  };
}
