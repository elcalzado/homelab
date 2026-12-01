{ config, ... }:
{
  imports = [
    ./default.nix
  ];

  homelab = {
    monitoring.checks.proxy-dmz = {
      group = "infrastructure";
      host = "${config.networking.hostName}.home.arpa";
      port = 443;
      http = null;
    };

    firewall.services.proxy-dmz = {
      tcp = [
        80
        443
      ];
      udp = [ 443 ];
      from = [ "internet" ];
    };
  };

  services.caddy = {
    virtualHosts = {
      "coolify.guster.xyz" = {
        useACMEHost = "guster.xyz";
        extraConfig = ''
          reverse_proxy http://coolify.home.arpa:8000
        '';
      };
    };
  };
}
