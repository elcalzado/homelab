{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.homelab.runner;
in
{
  options.homelab.runner = {
    url = lib.mkOption {
      type = lib.types.str;
      description = "Repository the runner registers against.";
    };

    builder = {
      host = lib.mkOption {
        type = lib.types.str;
        description = "Address of the machine that realises every derivation.";
      };

      hostKey = lib.mkOption {
        type = lib.types.str;
        description = "The builder's SSH host public key, pinned so the first connection is verified.";
      };

      maxJobs = lib.mkOption {
        type = lib.types.ints.positive;
        default = 4;
        description = "Derivations the builder runs concurrently.";
      };
    };
  };

  config = {
    homelab = {
      monitoring.checks.runner = {
        group = "infrastructure";
        host = "${config.networking.hostName}.home.arpa";
        port = lib.head config.services.openssh.ports;
        http = null;
      };

      firewall.services = {
        runner = {
          tcp = [ ];
          udp = [ ];
          from = [ ];
        };

        ssh.from = [ "gatus" ];
      };
    };

    services.github-runners.homelab = {
      enable = true;
      inherit (cfg) url;
      tokenFile = config.sops.secrets."github/runnerToken".path;
      ephemeral = true;
      replace = true;
      user = "github-runner";
      group = "github-runner";
      extraLabels = [ "homelab" ];
      extraPackages = with pkgs; [
        git
        openssh
        nix
        inputs.deploy-rs.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];

      serviceOverrides = {
        Restart = lib.mkForce "always";
        RestartSec = 30;
      };
    };

    users = {
      users.github-runner = {
        isSystemUser = true;
        group = "github-runner";
        home = "/var/lib/github-runner";
      };

      groups.github-runner = { };
    };

    programs.ssh.knownHosts.${cfg.builder.host}.publicKey = cfg.builder.hostKey;

    nix = {
      distributedBuilds = true;

      gc = {
        automatic = true;
        dates = "03:45";
        options = "--delete-older-than 14d";
      };

      settings = {
        max-jobs = 0;
        builders-use-substitutes = true;
        extra-substituters = [ "https://nixos-raspberrypi.cachix.org" ];
        extra-trusted-public-keys = [
          "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
        ];
      };

      buildMachines = [
        {
          hostName = cfg.builder.host;
          protocol = "ssh-ng";
          sshUser = "nixbuilder";
          sshKey = config.sops.secrets."builder/sshKey".path;
          systems = [
            "x86_64-linux"
            "aarch64-linux"
          ];
          inherit (cfg.builder) maxJobs;
          speedFactor = 1;
          supportedFeatures = [
            "big-parallel"
            "kvm"
            "nixos-test"
          ];
        }
      ];
    };

    sops.secrets = {
      "github/runnerToken" = { };
      "builder/sshKey" = { };
      "deploy/sshKey" = {
        owner = "github-runner";
        mode = "0400";
      };
    };
  };
}
