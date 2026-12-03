_: {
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
    firewall = {
      mode = "enforce";
      published.ark = {
        tcp = [ ];
        udp = [
          7777
          7778
          27015
          7787
          7788
          27025
          7797
          7798
          27035
        ];
        from = [
          "internet"
        ];
      };
    };
  };

  sops.defaultSopsFile = ../../secrets/arkbox.yaml;

  system.stateVersion = "26.05";
}
