# Linkding bookmark manager
{
  config,
  hostConfig,
  ...
}: let
  host = "links.${hostConfig.deSecDomain}";
  port = 9090;
in {
  services.linkding = {
    enable = true;
    address = "127.0.0.1";
    inherit port;
    environmentFile = config.sops.secrets.linkding_env.path;
    settings = {
      LD_REQUEST_TIMEOUT = "120";
      LD_CSRF_TRUSTED_ORIGINS = "https://${host}";
    };
  };

  # DynamicUser: root:root 0400 read by systemd before privilege drop
  sops.secrets.linkding_env = {
    mode = "0400";
    restartUnits = ["linkding.service"];
  };

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:${toString port}
  '';
}
