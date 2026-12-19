# ntfy self-hosted push notifications
{hostConfig, ...}: let
  host = "ntfy.${hostConfig.deSecDomain}";
  backend = "127.0.0.1:2586";
in {
  services.ntfy-sh = {
    enable = true;
    settings = {
      base-url = "https://${host}";
      listen-http = backend;
      behind-proxy = true;
    };
  };

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy ${backend}
  '';
}
