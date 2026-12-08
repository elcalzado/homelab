_: {
  services.caddy = {
    enable = true;
    openFirewall = false;
    email = "060f4ce11d3b1417b63b052e2237079adfb6f50b39e0d22e0d18e5337e7f3821@guster.xyz";
    virtualHosts."localhost".extraConfig = ''
      respond "OK"
      tls internal
    '';
  };
}
