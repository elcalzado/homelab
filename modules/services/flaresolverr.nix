{ config, ... }:
{
  services.flaresolverr.enable = true;

  homelab.firewall.services.flaresolverr = {
    tcp = [ config.services.flaresolverr.port ];
    udp = [ ];
    from = [ "prowlarr" ];
  };
}
