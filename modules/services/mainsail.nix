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

  networking.firewall.allowedTCPPorts = [ 80 ];
}
