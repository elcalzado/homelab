{ config, ... }:

let
  domain = "portainer.guster.xyz";
  stateDir = "/var/lib/portainer";
  dataDir = "${stateDir}/data";
  adminPasswordFile = "/run/portainer-admin-password";
in
{
  virtualisation = {
    podman.enable = true;

    oci-containers.containers.portainer = {
      image = "docker.io/portainer/portainer-ce:2.45.4";
      autoStart = true;
      ports = [
        "9443:9443"
      ];
      volumes = [
        "${dataDir}:/data"
        "${config.sops.secrets."webui/adminPassword".path}:${adminPasswordFile}:ro"
      ];
      environmentFiles = [ config.sops.templates."portainer.env".path ];
      cmd = [
        "--trusted-origins=https://${domain}"
        "--admin-password-file=${adminPasswordFile}"
      ];
    };
  };

  systemd.tmpfiles.settings.portainer = {
    "${stateDir}".d = {
      mode = "0700";
      user = "root";
      group = "root";
    };
    "${dataDir}".d = {
      mode = "0700";
      user = "root";
      group = "root";
    };
  };

  homelab = {
    backup.jobs.portainer = {
      at = "01:00";
      trees = [ dataDir ];
    };

    monitoring.checks.portainer = {
      group = "management";
      host = "${config.networking.hostName}.home.arpa";
      port = 9443;
      http = {
        path = "/";
        tls = "unverified";
      };
    };

    proxy.sites.${domain} = {
      port = 9443;
      tls = "unverified";
    };

    firewall = {
      services.portainer = {
        tcp = [ ];
        udp = [ ];
        from = [ ];
      };

      published.portainer-ui = {
        tcp = [ 9443 ];
        udp = [ ];
        from = [
          "proxy-lab"
          "blackstar"
          "gatus"
        ];
      };
    };
  };

  sops = {
    secrets = {
      "webui/adminPassword" = { };
      "portainerAgent/secret" = { };
    };

    templates."portainer.env".content = ''
      AGENT_SECRET=${config.sops.placeholder."portainerAgent/secret"}
    '';
  };
}
