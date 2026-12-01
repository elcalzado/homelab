{ lib, ... }:

let
  httpCheck = lib.types.submodule {
    options = {
      path = lib.mkOption {
        type = lib.types.str;
        description = "Request path; any status below 400 counts as healthy.";
      };
      tls = lib.mkOption {
        type = lib.types.enum [
          "none"
          "verified"
          "unverified"
        ];
        description = "Plain HTTP, HTTPS with a trusted certificate, or HTTPS accepting any certificate.";
      };
    };
  };

  check = lib.types.submodule {
    options = {
      group = lib.mkOption {
        type = lib.types.str;
        description = "Function the service serves, shared by every check of that kind.";
      };
      host = lib.mkOption {
        type = lib.types.str;
        description = "DNS name the monitor connects to.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        description = "TCP port the monitor connects to.";
      };
      http = lib.mkOption {
        type = lib.types.nullOr httpCheck;
        description = "Probe over HTTP; null only checks that the port accepts connections.";
      };
    };
  };
in
{
  options.homelab.monitoring.checks = lib.mkOption {
    type = lib.types.attrsOf check;
    default = { };
    description = "Health checks the fleet's monitor runs against this host's services.";
  };
}
