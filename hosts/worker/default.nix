_: {
  imports = [
    ../../modules/default.nix
    ../../modules/services/caddy/proxy-dmz.nix
    ../../modules/services/velocity.nix
  ];

  networking = {
    hostName = "worker";
    usePredictableInterfaceNames = false;
    interfaces.eth0.ipv4.addresses = [
      {
        address = "10.0.50.2";
        prefixLength = 27;
      }
    ];
    defaultGateway = {
      address = "10.0.50.1";
      interface = "eth0";
    };
    nameservers = [ "10.0.50.1" ];
  };

  homelab.firewall.mode = "enforce";

  sops.defaultSopsFile = ../../secrets/worker.yaml;

  system.stateVersion = "26.05";
}
