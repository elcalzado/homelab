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
    proxmox = [
      "10.0.10.24"
      "10.0.10.25"
      "10.0.10.26"
    ];
    blackstar = [ "10.0.100.0/28" ];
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

  unknownSources = lib.concatLists (
    lib.mapAttrsToList (
      name: service:
      map (source: "${name} <- ${source}") (
        lib.filter (source: !(zones ? ${source}) && !(lib.elem source fleetServices)) service.from
      )
    ) cfg.services
  );

  zoneNamedServices = lib.filter (name: zones ? ${name}) (lib.attrNames cfg.services);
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
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            tcp = lib.mkOption {
              type = lib.types.listOf lib.types.port;
              description = "TCP ports the service listens on.";
            };
            udp = lib.mkOption {
              type = lib.types.listOf lib.types.port;
              description = "UDP ports the service listens on.";
            };
            from = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              description = "Zones or fleet service names allowed to connect.";
            };
          };
        }
      );
    };
  };

  config = {
    homelab.firewall.addresses = lib.genAttrs (lib.attrNames zones ++ fleetServices) addressesOf;

    networking.firewall.extraInputRules = lib.concatStringsSep "\n" (
      lib.concatLists (lib.mapAttrsToList serviceRules cfg.services)
    );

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
    ];
  };
}
