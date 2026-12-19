# Wallabag read-later service (Podman OCI container — zero Docker daemon!)
{
  config,
  hostConfig,
  ...
}: let
  host = "read.${hostConfig.deSecDomain}";
  port = 8484;
in {
  virtualisation.oci-containers.containers.wallabag = {
    image = "wallabag/wallabag:2.6.13";
    autoStart = true;
    ports = ["127.0.0.1:${toString port}:80"];
    environment = {
      SYMFONY__ENV__DOMAIN_NAME = "https://${host}";
      SYMFONY__ENV__SERVER_NAME = "wallabag";
      SYMFONY__ENV__DATABASE_DRIVER = "pdo_sqlite";
      SYMFONY__ENV__DATABASE_NAME = "wallabag";
      SYMFONY__ENV__FOSUSER_REGISTRATION = "false";
      SYMFONY__ENV__FOSUSER_CONFIRMATION = "false";
      SYMFONY__ENV__TWOFACTOR_AUTH = "false";
    };
    environmentFiles = [config.sops.secrets.wallabag_env.path];
    volumes = [
      "/var/lib/wallabag/data:/var/www/wallabag/data"
      "/var/lib/wallabag/images:/var/www/wallabag/web/assets/images"
    ];
  };

  sops.secrets.wallabag_env = {
    mode = "0400";
    restartUnits = ["podman-wallabag.service"];
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/wallabag        0755 root root - -"
    "d /var/lib/wallabag/data   0755 root root - -"
    "d /var/lib/wallabag/images 0755 root root - -"
  ];

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:${toString port}
  '';
}
