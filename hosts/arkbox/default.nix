{ config, lib, ... }:
{
  imports = [
    ../../modules/default.nix
    ../../modules/services/portainer-agent.nix
  ];

  networking = {
    hostName = "arkbox";
    usePredictableInterfaceNames = false;
    interfaces.eth0.ipv4.addresses = [
      {
        address = "10.0.50.5";
        prefixLength = 27;
      }
    ];
    defaultGateway = {
      address = "10.0.50.1";
      interface = "eth0";
    };
    nameservers = [ "10.0.50.1" ];
  };

  homelab = {
    monitoring.checks = lib.listToAttrs (
      map (
        port:
        lib.nameValuePair "ark-${toString port}" {
          group = "games";
          host = "${config.networking.hostName}.home.arpa";
          inherit port;
          http = null;
        }
      ) config.homelab.firewall.published.ark.tcp
    );

    firewall = {
      mode = "enforce";
      published.ark = {
        tcp = [
          27015
        ];
        udp = [ ];
        from = [
          "internet"
        ];
      };
    };
  };

  sops.defaultSopsFile = ../../secrets/arkbox.yaml;

  system.stateVersion = "26.05";
}
