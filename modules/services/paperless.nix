# Paperless-ngx OCR document management
{
  config,
  hostConfig,
  ...
}: let
  host = "papers.${hostConfig.deSecDomain}";
in {
  services.paperless = {
    enable = true;
    address = "127.0.0.1";
    port = 28981;
    domain = host;
    passwordFile = config.sops.secrets.paperless_admin_password.path;
    environmentFile = config.sops.secrets.paperless_env.path;
    settings = {
      PAPERLESS_URL = "https://${host}";
      PAPERLESS_OCR_LANGUAGE = "eng+por";
      PAPERLESS_TIME_ZONE = "Europe/Lisbon";
      PAPERLESS_ADMIN_USER = hostConfig.username;
    };
  };

  sops.secrets = {
    paperless_admin_password = {
      owner = "paperless";
      group = "paperless";
      mode = "0400";
      restartUnits = ["paperless-web.service"];
    };
    paperless_env = {
      owner = "paperless";
      group = "paperless";
      mode = "0400";
      restartUnits = ["paperless-web.service" "paperless-task-queue.service"];
    };
  };

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:28981
  '';
}
