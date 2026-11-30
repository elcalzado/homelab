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

    firewall.services.seerr = {
      tcp = [ config.services.seerr.port ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
      ];
    };
  };
}
