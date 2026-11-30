_: {
  imports = [
    ../../modules/default.nix
    ../../modules/services/qbittorrent.nix
  ];

  networking = {
    hostName = "qbittorrent";
    usePredictableInterfaceNames = false;
    interfaces.eth0.ipv4.addresses = [
      {
        address = "10.0.30.5";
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
      "noauto"
      "x-systemd.automount"
    ];
  };

  homelab.firewall.mode = "enforce";

  sops.defaultSopsFile = ../../secrets/qbittorrent.yaml;

  system.stateVersion = "26.05";
}
