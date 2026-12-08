{
  config,
  fleet,
  lib,
  ...
}:

let
  upstreamOf =
    address: site:
    let
      target = "${address}:${toString site.port}";
    in
    {
      none = "reverse_proxy http://${target}";
      unverified = ''
        reverse_proxy https://${target} {
          transport http {
            tls_insecure_skip_verify
          }
        }
      '';
    }
    .${site.tls};

  virtualHostsOf =
    host:
    lib.mapAttrs (_: site: {
      useACMEHost = "guster.xyz";
      extraConfig = upstreamOf host.address site;
    }) host.proxySites;

  domains = lib.concatMap (host: lib.attrNames host.proxySites) fleet;
  duplicateDomains = lib.unique (
    lib.filter (domain: lib.count (other: other == domain) domains > 1) domains
  );
in
{
  assertions = [
    {
      assertion = duplicateDomains == [ ];
      message = "homelab.proxy: domains claimed by more than one host: ${lib.concatStringsSep ", " duplicateDomains}";
    }
  ];

  homelab = {
    monitoring.checks.proxy-lab = {
      group = "infrastructure";
      host = "${config.networking.hostName}.home.arpa";
      port = 443;
      http = null;
    };

    firewall.services.proxy-lab = {
      tcp = [ 443 ];
      udp = [ 443 ];
      from = [
        "main"
        "iot"
        "blackstar"
        "gatus"
      ];
    };
  };

  services.caddy = {
    enable = true;
    openFirewall = false;
    email = "060f4ce11d3b1417b63b052e2237079adfb6f50b39e0d22e0d18e5337e7f3821@guster.xyz";
    virtualHosts = lib.mkMerge (
      [
        {
          "localhost".extraConfig = ''
            respond "OK"
            tls internal
          '';
        }
      ]
      ++ map virtualHostsOf fleet
    );
  };

  security.acme = {
    acceptTerms = true;
    defaults.email = config.services.caddy.email;

    certs."guster.xyz" = {
      domain = "guster.xyz";
      extraDomainNames = [ "*.guster.xyz" ];
      dnsProvider = "cloudflare";
      dnsResolver = "1.1.1.1:53";
      dnsAuthoritativePropagationCheck = true;
      dnsRecursivePropagationCheck = false;
      environmentFile = config.sops.templates."acme.env".path;
    };
  };

  sops = {
    secrets = {
      "acme/cloudflareToken" = { };
    };

    templates."acme.env".content = ''
      CLOUDFLARE_DNS_API_TOKEN=${config.sops.placeholder."acme/cloudflareToken"}
    '';
  };
}
