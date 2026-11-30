_: {
  imports = [
    ../../modules/default.nix
    ../../modules/services/jellyfin.nix
    ../../modules/services/xmltv.nix
  ];

  networking = {
    hostName = "jellyfin";
    usePredictableInterfaceNames = false;
    interfaces.eth0.ipv4.addresses = [
      {
        address = "10.0.30.7";
        prefixLength = 26;
      }
    ];
    defaultGateway = {
      address = "10.0.30.1";
      interface = "eth0";
    };
    nameservers = [ "10.0.30.1" ];
  };

  users.groups.entertainment.gid = 3000;

  fileSystems."/mnt/entertainment" = {
    device = "truenas.home.arpa:/mnt/blueberry/entertainment";
    fsType = "nfs";
    options = [
      "nfsvers=4"
      "_netdev"
      "nofail"
    ];
  };

  homelab.firewall.mode = "enforce";

  sops.defaultSopsFile = ../../secrets/jellyfin.yaml;

  system.stateVersion = "26.05";
}
