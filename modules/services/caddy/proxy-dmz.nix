{
  imports = [
    ./default.nix
  ];

  services.caddy = {
    virtualHosts = {
      "coolify.guster.xyz" = {
        useACMEHost = "guster.xyz";
        extraConfig = ''
          reverse_proxy http://coolify.home.arpa:8000
        '';
      };
    };
  };
}
