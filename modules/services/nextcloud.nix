{ config, ... }:

let
  mountDir = "/mnt/documents";
  dataDir = "${mountDir}/nextcloud";
in
{
  services.nextcloud = {
    enable = true;
    config = {
      adminpassFile = config.sops.secrets."webui/adminPass".path;
      adminuser = "guster";
      dbtype = "pgsql";
    };
    database.createLocally = true;
    datadir = dataDir;
    hostName = "nextcloud.guster.xyz";
    settings.trusted_domains = [ "nextcloud.home.arpa" ];
    https = true;
  };

  users.users.nextcloud.extraGroups = [ "documents" ];

  homelab = {
    backup.jobs.nextcloud = {
      at = "00:00";
      databases = [
        {
          engine = "postgres";
          name = "nextcloud";
        }
      ];
    };

    monitoring.checks.nextcloud = {
      group = "documents";
      host = "${config.networking.hostName}.home.arpa";
      port = 443;
      http = {
        path = "/";
        tls = "verified";
      };
    };

    firewall.services.nextcloud = {
      tcp = [
        80
        443
      ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
      ];
    };
  };

  systemd = {
    tmpfiles.settings.nextcloud."${dataDir}".d = {
      mode = "0770";
      user = "nextcloud";
      group = "nextcloud";
    };

    services = {
      phpfpm-nextcloud.unitConfig.RequiresMountsFor = [ mountDir ];
      nextcloud-setup.unitConfig.RequiresMountsFor = [ mountDir ];
      nextcloud-cron.unitConfig.RequiresMountsFor = [ mountDir ];
    };
  };

  sops.secrets."webui/adminPass" = { };
}
