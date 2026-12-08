{ lib, ... }:

let
  site = lib.types.submodule {
    options = {
      port = lib.mkOption {
        type = lib.types.port;
        description = "Port the service listens on.";
      };
      tls = lib.mkOption {
        type = lib.types.enum [
          "none"
          "unverified"
        ];
        description = "Plain HTTP, or HTTPS accepting any certificate.";
      };
    };
  };
in
{
  options.homelab.proxy.sites = lib.mkOption {
    type = lib.types.attrsOf site;
    default = { };
    description = "Domains the LAB reverse proxy serves, keyed by domain, forwarded to this host.";
  };
}
