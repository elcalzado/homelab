{ config, lib, ... }:

let
  mediaLocation = "/mnt/photos";
in
{
  # Web UI on :2283
  services.immich = {
    enable = true;
    openFirewall = false;
    host = "0.0.0.0";
    group = "photos";
    inherit mediaLocation;
  };

  homelab = {
    backup.jobs.immich = {
      at = "00:20";
      databases = [
        {
          engine = "postgres";
          name = "immich";
        }
      ];
    };

    monitoring.checks.immich = {
      group = "photos";
      host = "${config.networking.hostName}.home.arpa";
      port = config.services.immich.port;
      http = {
        path = "/api/server/ping";
        tls = "none";
      };
    };

    proxy.sites."immich.guster.xyz" = {
      port = config.services.immich.port;
      tls = "none";
    };

    firewall.services.immich = {
      tcp = [ config.services.immich.port ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
      ];
    };
  };

  systemd = {
    tmpfiles.settings.immich."${mediaLocation}".e.mode = lib.mkForce "0770";

    services = {
      immich-server = {
        unitConfig.RequiresMountsFor = [ mediaLocation ];
        serviceConfig.UMask = lib.mkForce "0007";
      };

      immich-machine-learning.serviceConfig.UMask = lib.mkForce "0007";
    };
  };
}
