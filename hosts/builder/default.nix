_: {
  imports = [
    ../../modules/default.nix
    ../../modules/services/builder.nix
  ];

  networking = {
    hostName = "builder";
    usePredictableInterfaceNames = false;
    interfaces.eth0.ipv4.addresses = [
      {
        address = "10.0.30.13";
        prefixLength = 26;
      }
    ];
    defaultGateway = {
      address = "10.0.30.1";
      interface = "eth0";
    };
    nameservers = [ "10.0.30.1" ];
  };

  homelab.firewall.mode = "enforce";

  sops.defaultSopsFile = ../../secrets/builder.yaml;

  system.stateVersion = "26.05";
}
