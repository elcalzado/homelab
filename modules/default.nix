{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  gusterUid = 1000;
in
{
  imports = [
    inputs.sops-nix.nixosModules.sops
    ./backup.nix
    ./firewall.nix
    ./monitoring.nix
    ./proxy.nix
  ];

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [ "root" ];
    extra-trusted-public-keys = [ "builder.home.arpa-1:dubjrvGKdDH8qCEMRSs9WMNjYK+6E+UiKjwZavs8C+o=" ];
  };

  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      UseDns = true;
    };
  };

  homelab.firewall.services.ssh = {
    tcp = config.services.openssh.ports;
    udp = [ ];
    from = [
      "blackstar"
      "runner"
    ];
  };

  security.sudo = {
    wheelNeedsPassword = true;

    extraRules = [
      {
        users = [ "deploy" ];
        commands = [
          {
            command = "ALL";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ];
  };

  users = {
    mutableUsers = false;

    groups = {
      guster.gid = gusterUid;
      deploy = { };
    };

    users = {
      guster = {
        isNormalUser = true;
        uid = gusterUid;
        group = "guster";
        extraGroups = [ "wheel" ];
        hashedPasswordFile = config.sops.secrets."guster/passwordHash".path;
        openssh.authorizedKeys.keys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICrOEgaElLZiqDSSQy/NkyhIqfSnMGlRz/iHR6SXvL5Y" # tap-man
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGypMPZRySmPafnRuN1v48iNwXag/vMJdgkRQnKL5+5K" # magichead
        ];
      };

      root.hashedPassword = "!";

      deploy = {
        isNormalUser = true;
        group = "deploy";
        openssh.authorizedKeys.keys = [
          ''from="${lib.concatStringsSep "," config.homelab.firewall.addresses.runner}",restrict ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBqCbLUC2OL40NzX9gHg6J7vSC6B+6GFLUXYJcElfcpo deploy@runner''
        ];
      };
    };
  };

  image.modules =
    lib.genAttrs
      [
        "iso"
        "sd-card"
      ]
      (_: {
        system.nixos.variant_id = "installer";
        security.sudo.wheelNeedsPassword = lib.mkImageMediaOverride false;
        services.openssh.settings = {
          PermitRootLogin = lib.mkImageMediaOverride "yes";
          PasswordAuthentication = lib.mkImageMediaOverride true;
        };
      });

  networking = {
    # No DHCP by default.
    useDHCP = lib.mkDefault false;
    nftables.enable = true;
  };

  time.timeZone = "America/New_York";

  environment.systemPackages = with pkgs; [
    git
    vim
    rsync
  ];

  sops = {
    age.keyFile = "/var/lib/sops-nix/key.txt";
    secrets."guster/passwordHash".neededForUsers = true;
  };
}
