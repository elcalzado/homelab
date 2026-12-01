{ config, lib, ... }:

let
  restrictedTo =
    sources:
    ''restrict,from="${lib.concatStringsSep "," sources}",command="${config.nix.package}/bin/nix-daemon --stdio"'';
  inherit (config.homelab.firewall) addresses;
in
{
  nix = {
    settings = {
      trusted-users = [ "nixbuilder" ];
      max-jobs = "auto";
      cores = 0;
      secret-key-files = [ config.sops.secrets."builder/signingKey".path ];
      extra-substituters = [ "https://nixos-raspberrypi.cachix.org" ];
      extra-trusted-public-keys = [
        "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
      ];
    };

    gc = {
      automatic = true;
      dates = "03:15";
      options = "--delete-older-than 30d";
    };
  };

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  homelab = {
    monitoring.checks.builder = {
      group = "infrastructure";
      host = "${config.networking.hostName}.home.arpa";
      port = lib.head config.services.openssh.ports;
      http = null;
    };

    firewall.services.ssh.from = [ "gatus" ];
  };

  users = {
    users.nixbuilder = {
      isNormalUser = true;
      group = "nixbuilder";
      openssh.authorizedKeys.keys = [
        "${restrictedTo addresses.runner} ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDvtoguMoRLIXpHSi8Nq6b8z32MUiCX/FIjZBf9Z4HcO nixbuilder@runner"
        "${restrictedTo addresses.blackstar} ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAOLM3CeBJuj7a8Rf88k/iIkE5+YJrPSrm1d0fc5EnUD nixbuilder@tap-man"
      ];
    };

    groups.nixbuilder = { };
  };

  sops.secrets."builder/signingKey" = { };
}
