{
  config,
  lib,
  pkgs,
  ...
}:

let
  httpsPort = 8043;
  discoveryPorts = [
    19810
    29810
  ];
  controllerPorts = lib.range 29811 29817;
  firmwareDownloadPorts = [
    httpsPort
    8044
  ];

  autoBackupStaleAfterHours = 48;

  autoBackupDir = "${config.services.omada.dataDir}/data/autobackup";
  keystoreDir = "${config.services.omada.dataDir}/data/keystore";
in
{
  nixpkgs.config.allowUnfreePredicate =
    pkg:
    builtins.elem (lib.getName pkg) [
      "omada-software-controller"
      "mongodb-ce"
    ];

  services.omada = {
    enable = true;
    package = pkgs.omada-software-controller.overrideAttrs (old: {
      meta = old.meta // {
        platforms = old.meta.platforms ++ [ "aarch64-linux" ];
      };
    });
  };

  homelab = {
    backup.jobs.omada = {
      at = "01:20";
      trees = [
        autoBackupDir
        keystoreDir
      ];
      maxAge = autoBackupStaleAfterHours;
      maxAgePaths = [ autoBackupDir ];
    };

    monitoring.checks.omada = {
      group = "management";
      host = "${config.networking.hostName}.home.arpa";
      port = httpsPort;
      http = {
        path = "/";
        tls = "unverified";
      };
    };

    firewall.services = {
      omada-controller = {
        tcp = controllerPorts ++ firmwareDownloadPorts;
        udp = discoveryPorts;
        from = [ "omada-devices" ];
      };

      omada-ui = {
        tcp = [ httpsPort ];
        udp = [ ];
        from = [
          "proxy-mgmt"
          "blackstar"
          "gatus"
        ];
      };
    };
  };
}
