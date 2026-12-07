{ config, ... }:

let
  volumeDir = "/var/lib/containers/storage/volumes";
in
{
  virtualisation = {
    podman.enable = true;

    oci-containers.containers.portainer-agent = {
      image = "docker.io/portainer/agent:2.45.4";
      autoStart = true;
      ports = [
        "9001:9001"
      ];
      volumes = [
        "/run/podman/podman.sock:/var/run/docker.sock"
        "${volumeDir}:/var/lib/docker/volumes"
        "/:/host"
      ];
      environmentFiles = [ config.sops.templates."portainer-agent.env".path ];
    };
  };

  homelab = {
    backup.jobs.portainer-agent = {
      at = "01:10";
      trees = [
        volumeDir
      ];
      excludes = [
        "/*_nobackup"
      ];
    };

    firewall.published.portainer-agent = {
      tcp = [ 9001 ];
      udp = [ ];
      from = [ "portainer" ];
    };
  };

  sops = {
    secrets."portainerAgent/secret" = { };

    templates."portainer-agent.env".content = ''
      AGENT_SECRET=${config.sops.placeholder."portainerAgent/secret"}
    '';
  };
}
