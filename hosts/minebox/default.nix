{ config, lib, ... }:
{
  imports = [
    ../../modules/default.nix
    ../../modules/services/portainer-agent.nix
  ];

  networking = {
    hostName = "minebox";
    usePredictableInterfaceNames = false;
    interfaces.eth0.ipv4.addresses = [
      {
        address = "10.0.50.3";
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
        lib.nameValuePair "minecraft-${toString port}" {
          group = "games";
          host = "${config.networking.hostName}.home.arpa";
          inherit port;
          http = null;
        }
      ) config.homelab.firewall.published.minecraft.tcp
    );

    firewall = {
      mode = "enforce";
      published.minecraft = {
        tcp = [
          25565
          25566
          25567
        ];
        udp = [ ];
        from = [
          "velocity"
          "gatus"
        ];
      };
    };
  };

  sops.defaultSopsFile = ../../secrets/minebox.yaml;

  system.stateVersion = "26.05";
}
