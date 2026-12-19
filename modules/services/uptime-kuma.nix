# Uptime Kuma service health dashboard
{hostConfig, ...}: let
  host = "uptime.${hostConfig.deSecDomain}";
in {
  services.uptime-kuma = {
    enable = true;
    settings = {
      UPTIME_KUMA_HOST = "127.0.0.1";
      UPTIME_KUMA_PORT = "3001";
    };
  };

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:3001
  '';
}
