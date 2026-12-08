{
  config,
  lib,
  pkgs,
  ...
}:

let
  lanInterface = "eth0";
  lanNet = "10.0.30.0/26";
  lanGateway = "10.0.30.1";
  mgmtNet = "10.0.100.0/28";

  wgAddress = "10.2.0.2/32";
  wgDns = "10.2.0.1";

  vpnPublicKey = "D7+AG9clQ1F/6uaY8apeoKDOKAD7p6tf65dFIVLGsHg=";
  vpnEndpointIp = "149.102.224.162";
  vpnEndpointPort = 51820;

  mountDir = "/mnt/entertainment";
  saveDir = "${mountDir}/torrents";
  tempDir = "${saveDir}/temp";
  webuiPort = 8080;

  profileDir = "/var/lib/qbittorrent";
  configDir = "${profileDir}/qBittorrent/config";
  resumeDir = "${profileDir}/qBittorrent/data/BT_backup";
  scanLog = "/var/log/qbittorrent/clamav_scan.log";

  webuiConfFile = "${configDir}/qBittorrent.conf";
  webuiPasswordPlaceholder = "@qbittorrent-webui-passwordHash@";
  webuiApiKeyPlaceholder = "@qbittorrent-webui-apiKey@";

  injectWebuiCredentials = pkgs.writeShellApplication {
    name = "qbittorrent-inject-webui-credentials";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      conf=${lib.escapeShellArg webuiConfFile}
      password_hash=$(cat ${lib.escapeShellArg config.sops.secrets."webui/passwordHash".path})
      api_key=$(cat ${lib.escapeShellArg config.sops.secrets."webui/apiKey".path})

      content=$(cat "$conf")
      content=''${content//${webuiPasswordPlaceholder}/$password_hash}
      content=''${content//${webuiApiKeyPlaceholder}/$api_key}
      printf '%s\n' "$content" > "$conf"
    '';
  };

  clamavScan = pkgs.writeShellApplication {
    name = "clamav_scan";
    runtimeInputs = [
      pkgs.clamav
      pkgs.coreutils
    ];
    text = ''
      SCAN_LOG=${lib.escapeShellArg scanLog}
      ${builtins.readFile ../../scripts/qbittorrent/clamav_scan.sh}
    '';
  };

  forwardedPortSet = "inet qbittorrent-vpn forwarded";

  portForward = pkgs.writeShellApplication {
    name = "vpn-portforward";
    runtimeInputs = [
      pkgs.libnatpmp
      pkgs.curl
      pkgs.gnused
      pkgs.coreutils
      pkgs.nftables
    ];
    text = ''
      GATEWAY=${lib.escapeShellArg wgDns}
      WEBUI_PORT=${toString webuiPort}
      FORWARDED_SET=${lib.escapeShellArg forwardedPortSet}
      ${builtins.readFile ../../scripts/qbittorrent/vpn-portforward.sh}
    '';
  };
in
{
  services = {
    qbittorrent = {
      enable = true;
      group = "entertainment";
      inherit profileDir webuiPort;
      openFirewall = false;
      serverConfig = {
        AutoRun = {
          enabled = true;
          program = "${lib.getExe clamavScan} \"%F\"";
        };
        BitTorrent = {
          Session = {
            DefaultSavePath = "${saveDir}";
            TempPath = "${tempDir}";
            TempPathEnabled = true;
            MaxActiveDownloads = "24";
            MaxActiveTorrents = "40";
            MaxActiveUploads = "24";
          };
        };
        LegalNotice = {
          Accepted = true;
        };
        Network = {
          PortForwardingEnabled = false;
        };
        Preferences = {
          WebUI = {
            Username = "guster";
            Password_PBKDF2 = webuiPasswordPlaceholder;
            APIKey = webuiApiKeyPlaceholder;
            LocalHostAuth = true;
          };
        };
      };
    };

    dnsmasq = {
      enable = true;
      resolveLocalQueries = true; # point the system resolver at 127.0.0.1
      settings = {
        no-resolv = true;
        bind-interfaces = true;
        listen-address = "127.0.0.1";
        server = [
          "/home.arpa/${lanGateway}"
          "/30.0.10.in-addr.arpa/${lanGateway}"
          wgDns
        ];
      };
    };

    clamav = {
      updater.enable = true;
      daemon.enable = true;
    };
  };

  homelab = {
    backup.jobs.qbittorrent = {
      at = "02:50";
      trees = [
        resumeDir
        configDir
      ];
      excludes = [
        "qBittorrent.conf"
        "lockfile"
      ];
    };

    monitoring.checks.qbittorrent = {
      group = "media";
      host = "${config.networking.hostName}.home.arpa";
      port = webuiPort;
      http = {
        path = "/";
        tls = "none";
      };
    };

    proxy.sites."qbittorrent.guster.xyz" = {
      port = webuiPort;
      tls = "none";
    };

    firewall.services.qbittorrent = {
      tcp = [ webuiPort ];
      udp = [ ];
      from = [
        "proxy-lab"
        "blackstar"
        "gatus"
        "sonarr"
        "radarr"
        "prowlarr"
      ];
    };
  };

  systemd = {
    tmpfiles.settings.qbittorrent = {
      "/var/log/qbittorrent".d = {
        mode = "0755";
        inherit (config.services.qbittorrent) user group;
      };
      "${profileDir}/qBittorrent/config".d = {
        mode = "0755";
        inherit (config.services.qbittorrent) user group;
      };
    };

    services = {
      qbittorrent = {
        serviceConfig = {
          Restart = "always";
          RestartSec = 10;
          UMask = "0002";
          ExecStartPre = lib.mkAfter [ (lib.getExe injectWebuiCredentials) ];
        };
        unitConfig.RequiresMountsFor = [ mountDir ];
        after = [
          "wg-quick-wg0.service"
          "clamav-daemon.service"
        ];
        bindsTo = [ "clamav-daemon.service" ];
      };

      vpn-portforward = {
        description = "VPN NAT-PMP port forwarding for qBittorrent";
        after = [
          "wg-quick-wg0.service"
          "qbittorrent.service"
        ];
        partOf = [ "qbittorrent.service" ];
        wants = [ "wg-quick-wg0.service" ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          ExecStart = lib.getExe portForward;
          Restart = "always";
          RestartSec = 10;
          LoadCredential = "apikey:${config.sops.secrets."webui/apiKey".path}";
          AmbientCapabilities = [ "CAP_NET_ADMIN" ];
          CapabilityBoundingSet = [ "CAP_NET_ADMIN" ];
          DynamicUser = true;
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
        };
      };

      clamav-daemon = {
        serviceConfig = {
          Restart = "always";
          RestartSec = 10;
        };
      };
    };
  };

  networking = {
    wg-quick.interfaces.wg0 = {
      address = [ wgAddress ];
      privateKeyFile = config.sops.secrets."wireguard/privateKey".path;
      # DNS deliberately unset here: split-DNS is handled declaratively by dnsmasq
      postUp = [
        "${lib.getExe' pkgs.iproute2 "ip"} route replace ${mgmtNet} via ${lanGateway} dev ${lanInterface}"
      ];
      preDown = [
        "${lib.getExe' pkgs.iproute2 "ip"} route del ${mgmtNet}"
      ];
      peers = [
        {
          publicKey = vpnPublicKey;
          allowedIPs = [ "0.0.0.0/0" ];
          endpoint = "${vpnEndpointIp}:${toString vpnEndpointPort}";
          persistentKeepalive = 25;
        }
      ];
    };

    firewall = {
      trustedInterfaces = [ "wg0" ];
      checkReversePath = "loose";
      extraInputRules = "ip saddr ${vpnEndpointIp} udp sport ${toString vpnEndpointPort} accept";
    };

    nftables.tables = {
      qbittorrent-vpn = {
        family = "inet";
        content = ''
          set forwarded {
            type inet_service
          }

          chain input {
            type filter hook input priority filter; policy accept;
            iifname != "wg0" accept
            ct state established,related accept
            meta l4proto { tcp, udp } th dport @forwarded accept
            drop
          }
        '';
      };

      qbittorrent-killswitch = {
        family = "inet";
        content = ''
          chain output {
            type filter hook output priority filter; policy drop;
            oif "lo" accept
            ct state established,related accept
            ip daddr ${vpnEndpointIp} udp dport ${toString vpnEndpointPort} accept
            oifname "wg0" accept
            ip daddr ${lanNet} accept
            ip daddr ${mgmtNet} accept
          }

          chain forward {
            type filter hook forward priority filter; policy drop;
          }
        '';
      };
    };
  };

  environment.systemPackages = [
    clamavScan
    pkgs.wireguard-tools
    pkgs.libnatpmp
  ];

  sops.secrets = {
    "wireguard/privateKey" = { };
    "webui/passwordHash" = {
      owner = config.services.qbittorrent.user;
      restartUnits = [ "qbittorrent.service" ];
    };
    "webui/apiKey" = {
      owner = config.services.qbittorrent.user;
      restartUnits = [ "qbittorrent.service" ];
    };
  };
}
