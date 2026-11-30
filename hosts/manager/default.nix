_: {
  imports = [
    ../../modules/default.nix
    ../../modules/services/omada.nix
  ];

  networking = {
    hostName = "manager";
    usePredictableInterfaceNames = false;
    interfaces.eth0.ipv4.addresses = [
      {
        address = "10.0.10.2";
        prefixLength = 27;
      }
    ];
    defaultGateway = {
      address = "10.0.10.1";
      interface = "eth0";
    };
    nameservers = [ "10.0.10.1" ];
  };

  homelab.firewall.mode = "enforce";

  sops.defaultSopsFile = ../../secrets/manager.yaml;

  system.stateVersion = "26.05";
}
