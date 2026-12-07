{
  config,
  fleet,
  lib,
  ...
}:

let
  cfg = config.homelab.firewall;

  zones = {
    proxy-mgmt = [ "10.0.10.1" ];
    proxy-lab = [ "10.0.30.1" ];
    mgmt = [ "10.0.10.0/27" ];
    omada-devices = [
      "10.0.10.3"
      "10.0.10.4"
      "10.0.10.5"
      "10.0.10.6"
    ];
    proxmox = [
      "10.0.10.24"
      "10.0.10.25"
      "10.0.10.26"
    ];
    blackstar = [ "10.0.100.0/28" ];
    coolify-docker = [ "172.18.0.0/16" ];
    internet = [ "0.0.0.0/0" ];
    fleet = lib.unique (map (host: host.address) fleet);
  };

  fleetServices = lib.unique (lib.concatMap (host: host.services) fleet);

  addressesOfService =
    name: lib.unique (map (host: host.address) (lib.filter (host: lib.elem name host.services) fleet));

  addressesOf = name: zones.${name} or (addressesOfService name);

  nftSet = items: "{ ${lib.concatStringsSep ", " (map toString items)} }";

  rulesFor =
    name: service: protocol: ports:
    let
      sources = lib.unique (lib.concatMap addressesOf service.from);
      accept = lib.optional (
        sources != [ ]
      ) "ip saddr ${nftSet sources} ${protocol} dport ${nftSet ports} accept";
      audit = lib.optional (
        cfg.mode == "audit"
      ) ''${protocol} dport ${nftSet ports} log prefix "fw-audit ${name}: " accept'';
    in
    lib.optionals (ports != [ ]) (accept ++ audit);

  serviceRules =
    name: service: rulesFor name service "tcp" service.tcp ++ rulesFor name service "udp" service.udp;

  publishedRulesFor =
    name: entry: protocol: ports:
    let
      sources = lib.unique (lib.concatMap addressesOf entry.from);
      match = "meta l4proto ${protocol} ct original proto-dst ${nftSet ports}";
      accept = lib.optional (sources != [ ]) "ip saddr ${nftSet sources} ${match} accept";
      audit = lib.optional (
        cfg.mode == "audit"
      ) ''${match} log prefix "fw-audit published ${name}: " accept'';
    in
    lib.optionals (ports != [ ]) (accept ++ audit);

  publishedRules =
    name: entry:
    publishedRulesFor name entry "tcp" entry.tcp ++ publishedRulesFor name entry "udp" entry.udp;

  undeclaredPublished =
    if cfg.mode == "audit" then
      ''log prefix "fw-audit published undeclared: " accept''
    else
      ''log prefix "fw-drop published: " drop'';

  publishedChain = lib.concatStringsSep "\n" (
    [
      "chain forward {"
      "type filter hook forward priority filter; policy accept;"
      "ct state != new accept"
      "ct status & dnat != dnat accept"
    ]
    ++ lib.concatLists (lib.mapAttrsToList publishedRules cfg.published)
    ++ [
      undeclaredPublished
      "}"
    ]
  );

  containerRuntime = config.virtualisation.podman.enable || config.virtualisation.docker.enable;

  unknownSources = lib.concatLists (
    lib.mapAttrsToList (
      name: entry:
      map (source: "${name} <- ${source}") (
        lib.filter (source: !(zones ? ${source}) && !(lib.elem source fleetServices)) entry.from
      )
    ) (cfg.services // cfg.published)
  );

  zoneNamedServices = lib.filter (name: zones ? ${name}) (lib.attrNames cfg.services);

  portRule = lib.types.submodule {
    options = {
      tcp = lib.mkOption {
        type = lib.types.listOf lib.types.port;
        description = "TCP ports.";
      };
      udp = lib.mkOption {
        type = lib.types.listOf lib.types.port;
        description = "UDP ports.";
      };
      from = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        description = "Zones or fleet service names allowed to connect.";
      };
    };
  };
in
{
  options.homelab.firewall = {
    mode = lib.mkOption {
      type = lib.types.enum [
        "audit"
        "enforce"
      ];
      description = ''
        audit accepts every connection to a declared port and logs the ones from undeclared sources.
        enforce accepts only declared sources and requires every open port to be declared here.
      '';
    };

    addresses = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      readOnly = true;
      description = "Addresses of every zone and fleet service, for access rules outside the firewall.";
    };

    services = lib.mkOption {
      default = { };
      description = "Services on this host, the ports they listen on, and the zones or services allowed to reach them.";
      type = lib.types.attrsOf portRule;
    };

    published = lib.mkOption {
      default = { };
      description = "Host ports a container runtime publishes, and the zones or services allowed to reach them.";
      type = lib.types.attrsOf portRule;
    };
  };

  config = {
    homelab.firewall.addresses = lib.genAttrs (lib.attrNames zones ++ fleetServices) addressesOf;

    networking = {
      firewall.extraInputRules = lib.concatStringsSep "\n" (
        lib.optional config.virtualisation.podman.enable ''iifname "podman*" meta l4proto { tcp, udp } th dport 53 accept''
        ++ lib.concatLists (lib.mapAttrsToList serviceRules cfg.services)
      );

      nftables.tables.homelab-published = lib.mkIf containerRuntime {
        family = "inet";
        content = publishedChain;
      };
    };

    assertions = [
      {
        assertion = unknownSources == [ ];
        message = "homelab.firewall: unknown sources: ${lib.concatStringsSep ", " unknownSources}";
      }
      {
        assertion = zoneNamedServices == [ ];
        message = "homelab.firewall: services named like zones: ${lib.concatStringsSep ", " zoneNamedServices}";
      }
      {
        assertion =
          cfg.mode == "audit"
          || (
            config.networking.firewall.allowedTCPPorts == [ ]
            && config.networking.firewall.allowedUDPPorts == [ ]
          );
        message = "homelab.firewall: enforce mode requires every open port to be declared in homelab.firewall.services";
      }
      {
        assertion = cfg.published == { } || containerRuntime;
        message = "homelab.firewall: published ports need podman or docker on this host";
      }
    ];
  };
}
