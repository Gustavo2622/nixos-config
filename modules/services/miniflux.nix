# Miniflux RSS reader (Go + Postgres)
{
  config,
  hostConfig,
  ...
}: let
  host = "rss.${hostConfig.deSecDomain}";
  port = 8086;
in {
  services.miniflux = {
    enable = true;
    adminCredentialsFile = config.sops.secrets.miniflux_admin.path;
    config = {
      LISTEN_ADDR = "127.0.0.1:${toString port}";
      BASE_URL = "https://${host}/";
      FORCE_REFRESH_INTERVAL = "30";
    };
  };

  # DynamicUser: root:root 0400 read by systemd before privilege drop
  sops.secrets.miniflux_admin = {
    mode = "0400";
    restartUnits = ["miniflux.service"];
  };

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:${toString port}
  '';
}
