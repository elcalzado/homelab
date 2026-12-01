{
  config,
  lib,
  pkgs,
  pkgs-unstable,
  ...
}:
let
  dataDir = "/var/lib/velocity";
  overridesFile = ../../configs/velocity/velocity.toml;

  mergeConfig = pkgs.writeShellApplication {
    name = "velocity-merge-config";
    runtimeInputs = [
      pkgs.yj
      pkgs.jq
    ];
    text = ''
      DATA_DIR=${dataDir}
      OVERRIDES_FILE=${overridesFile}
      ${builtins.readFile ../../scripts/velocity/merge-config.sh}
    '';
  };

  package = pkgs-unstable.velocity;

  server-icon = pkgs.fetchurl {
    url = "https://i.ibb.co/0VG0xybf/server-icon.png";
    hash = "sha256-Xx+bsIyWFz4znW7tv7RwU9eH4/ajnDLcOTPgM9bDGi0=";
  };
in
{
  systemd = {
    services.velocity = {
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        ExecStart = lib.getExe' package "velocity";
        ExecStartPre = lib.getExe mergeConfig;
        User = "velocity";
        Group = "velocity";
        ProtectSystem = "full";
        ProtectHome = true;
        NoNewPrivileges = true;
        ReadWritePaths = "${dataDir}";
        StateDirectory = "velocity";
        LogsDirectory = "velocity";
        WorkingDirectory = "${dataDir}";
        Restart = "on-abnormal";
      };
    };

    tmpfiles.settings.velocity = {
      "${dataDir}/server-icon.png"."L+".argument = "${server-icon}";
    };
  };

  users = {
    groups.velocity = { };
    users.velocity = {
      group = "velocity";
      isSystemUser = true;
      home = "${dataDir}";
    };
  };

  homelab = {
    monitoring.checks.velocity = {
      group = "infrastructure";
      host = "${config.networking.hostName}.home.arpa";
      port = 25565;
      http = null;
    };

    firewall.services.velocity = {
      tcp = [ 25565 ];
      udp = [ ];
      from = [ "internet" ];
    };
  };

  sops = {
    secrets."velocity/forwardingSecret" = { };

    templates."forwarding.secret" = {
      content = "${config.sops.placeholder."velocity/forwardingSecret"}";
      owner = "velocity";
      group = "velocity";
      path = "${dataDir}/forwarding.secret";
    };
  };
}
