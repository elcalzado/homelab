_: {
  imports = [
    ../../configs/mainsail/klipper.nix
    ../../configs/mainsail/moonraker.nix
  ];

  services = {
    mainsail = {
      enable = true;
      hostName = "0.0.0.0";
    };

    moonraker = {
      enable = true;
      group = "klipper";
    };

    klipper = {
      enable = true;
      user = "klipper";
      group = "klipper";
    };
  };

  users = {
    groups.klipper = { };
    users.klipper = {
      isSystemUser = true;
      group = "klipper";
    };
  };

  homelab = {
    proxy.sites."mainsail.guster.xyz" = {
      port = 80;
      tls = "none";
    };

    firewall.services.mainsail = {
      tcp = [ 80 ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
      ];
    };
  };
}
