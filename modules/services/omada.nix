{
  config,
  lib,
  pkgs,
  ...
}:

let
  version = "6.2.10.17";

  omadaUser = "omada";

  omadaHome = "/opt/tplink/EAPController";
  stateDir = "/var/lib/omada";

  httpsPort = 8043;

  maxHeap = "2048m";

  jre = pkgs.openjdk21_headless;
  jsvc = pkgs.jsvc.override {
    inherit jre;
    jdk = pkgs.openjdk21;
  };
  jsvcBin = lib.getExe' jsvc "jsvc";
  mongodBin = lib.getExe' pkgs.mongodb-ce "mongod";

  classpath = "${pkgs.commons-daemon}/share/java/*:${omadaHome}/lib/*:${omadaHome}/properties";

  javaOpts = [
    "-server"
    "-Xmx${maxHeap}"
    "-XX:MaxHeapFreeRatio=60"
    "-XX:MinHeapFreeRatio=30"
    "-XX:+HeapDumpOnOutOfMemoryError"
    "-XX:HeapDumpPath=${stateDir}/logs/java_heapdump.hprof"
    "-Djava.awt.headless=true"
    "-Djdk.lang.Process.launchMechanism=vfork"
  ];

  mainClass = "com.tplink.smb.omada.starter.OmadaLinuxMain";

  omada-controller = pkgs.stdenv.mkDerivation {
    pname = "omada-controller";
    inherit version;

    # The download URL is not derivable from the version. On a bump, copy the new link from
    # TP-Link's download page and refresh the hash: nix store prefetch-file <url>
    src = pkgs.fetchurl {
      url = "https://static.tp-link.com/upload/software/2026/202604/20260429/Omada_Network_Application_v${version}_linux_x64_20260428102037.tar.gz";
      hash = "sha256-1euU8jW2747kLQUhSY6Eopne1E+OZ65vu3TFK9SCJCU=";
    };

    dontConfigure = true;
    dontBuild = true;
    dontPatchELF = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r lib properties data "$out/"
      runHook postInstall
    '';
  };

  dataDirs = [
    "db"
    "keystore"
    "autobackup"
    "pdf"
    "cluster"
    "device-firmware"
    "chromium"
    "check-mongo"
  ];

  autoBackupStaleAfterHours = 48;

  propertiesFile = "${omadaHome}/properties/omada.properties";
  autoBackupDir = "${stateDir}/data/autobackup";
  keystoreDir = "${stateDir}/data/keystore";

  mongodPort = 27217;
in
{
  nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "mongodb-ce";

  homelab = {
    backup.jobs.omada = {
      at = "01:20";
      databases = [
        {
          engine = "mongodb";
          name = "mongodump";
          port = mongodPort;
        }
      ];
      trees = [
        autoBackupDir
        keystoreDir
      ];
      files = [ propertiesFile ];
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
      omada-devices = {
        tcp = lib.range 29810 29817;
        udp = [
          29810
          19810
        ];
        from = [ "mgmt" ];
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

  users = {
    groups.${omadaUser} = { };
    users.${omadaUser} = {
      isSystemUser = true;
      group = omadaUser;
      home = stateDir;
    };
  };

  systemd = {
    tmpfiles.settings.omada = {
      "/opt/tplink".d = {
        mode = "0755";
        user = "root";
        group = "root";
      };
      "${omadaHome}".d = {
        mode = "0755";
        user = omadaUser;
        group = omadaUser;
      };
      "${omadaHome}/bin".d = {
        mode = "0755";
        user = omadaUser;
        group = omadaUser;
      };
      "${omadaHome}/lib".d = {
        mode = "0755";
        user = omadaUser;
        group = omadaUser;
      };
      "${omadaHome}/properties".d = {
        mode = "0750";
        user = omadaUser;
        group = omadaUser;
      };
      "${omadaHome}/bin/mongod"."L+" = {
        argument = mongodBin;
      };
      "${omadaHome}/data"."L+" = {
        argument = "${stateDir}/data";
      };
      "${omadaHome}/logs"."L+" = {
        argument = "${stateDir}/logs";
      };
      "${omadaHome}/work"."L+" = {
        argument = "${stateDir}/work";
      };
      "${stateDir}".d = {
        mode = "0750";
        user = omadaUser;
        group = omadaUser;
      };
      "${stateDir}/data".d = {
        mode = "0750";
        user = omadaUser;
        group = omadaUser;
      };
      "${stateDir}/logs".d = {
        mode = "0750";
        user = omadaUser;
        group = omadaUser;
      };
      "${stateDir}/work".d = {
        mode = "0750";
        user = omadaUser;
        group = omadaUser;
      };
      "${stateDir}/data/html"."L+" = {
        argument = "${omada-controller}/data/html";
      };
      "${stateDir}/data/static"."L+" = {
        argument = "${omada-controller}/data/static";
      };
      # log4j2 tracks the store read-only; omada.properties is a writable copy the controller rewrites
      "${omadaHome}/properties/omada.properties".C = {
        mode = "0640";
        user = omadaUser;
        group = omadaUser;
        argument = "${omada-controller}/properties/omada.properties";
      };
      "${omadaHome}/properties/log4j2.properties"."L+" = {
        argument = "${omada-controller}/properties/log4j2.properties";
      };
    }
    // lib.genAttrs (map (d: "${stateDir}/data/${d}") dataDirs) (_: {
      d = {
        mode = "0750";
        user = omadaUser;
        group = omadaUser;
      };
    });

    services.omada = {
      description = "TP-Link Omada SDN Controller";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      restartTriggers = [
        omada-controller
        pkgs.commons-daemon
        jsvc
      ];

      path = [ pkgs.bash ]; # Omada execs `sh` to spawn its child mongod

      environment = {
        HOME = stateDir;
        OMADA_HOME = omadaHome;
        XDG_CONFIG_HOME = "${omadaHome}/data/chromium";
      };

      serviceConfig = {
        Type = "simple";
        User = omadaUser;
        Group = omadaUser;

        RuntimeDirectory = "omada";
        WorkingDirectory = "${omadaHome}/lib";
        ExecStart = lib.concatStringsSep " " (
          [
            jsvcBin
            "-nodetach"
            "-home"
            jre.home
            "-cwd"
            "${omadaHome}/lib"
            "-procname"
            "omada"
            "-pidfile"
            "/run/omada/omada.pid"
            "-outfile"
            "&2"
            "-errfile"
            "&2"
            "-cp"
            classpath
          ]
          ++ javaOpts
          ++ [
            mainClass
            "start"
          ]
        );
        ExecStop = lib.concatStringsSep " " [
          jsvcBin
          "-stop"
          "-home"
          jre.home
          "-cwd"
          "${omadaHome}/lib"
          "-pidfile"
          "/run/omada/omada.pid"
          "-cp"
          classpath
          mainClass
          "stop"
        ];

        Restart = "on-failure";
        RestartSec = 10;
        TimeoutStartSec = 300;
        TimeoutStopSec = 120;
        LimitNOFILE = 65536;

        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ReadWritePaths = [
          omadaHome
          stateDir
        ];
        # Bind-mount (not symlink) the store jars at the /opt path, so Omada's realpath() of a
        # loaded jar stays under /opt instead of the read-only Nix store.
        BindReadOnlyPaths = [ "${omada-controller}/lib:${omadaHome}/lib" ];
        ProtectHome = true;
        ProtectControlGroups = true;
        ProtectKernelTunables = true;
        RestrictSUIDSGID = true;
        # Don't add MemoryDenyWriteExecute or SystemCallFilter: they break the JVM JIT and the mongod fork.
      };
    };
  };
}
