{ config, ... }:
{
  services.flaresolverr.enable = true;

  homelab = {
    monitoring.checks.flaresolverr = {
      group = "media";
      host = "${config.networking.hostName}.home.arpa";
      port = config.services.flaresolverr.port;
      http = {
        path = "/";
        tls = "none";
      };
    };

    firewall.services.flaresolverr = {
      tcp = [ config.services.flaresolverr.port ];
      udp = [ ];
      from = [
        "prowlarr"
        "gatus"
      ];
    };
  };
}
