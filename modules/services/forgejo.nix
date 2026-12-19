# Forgejo personal git forge + Actions runner
{hostConfig, ...}: let
  host = "forgejo.${hostConfig.deSecDomain}";
in {
  services.forgejo = {
    enable = true;
    database.type = "sqlite3";
    settings = {
      DEFAULT.APP_NAME = "forge";
      server = {
        DOMAIN = host;
        HTTP_ADDR = "127.0.0.1";
        HTTP_PORT = 3000;
        START_SSH_SERVER = true;
        SSH_PORT = 3022;
        SSH_LISTEN_PORT = 3022;
        ROOT_URL = "https://${host}/";
      };
      service.DISABLE_REGISTRATION = true;
      session.COOKIE_SECURE = true;
      actions.ENABLED = true;
    };
  };

  # Forgejo Actions runner (new `services.forgejo-runner` module in NixOS 26.11).
  # Re-enable in Phase 4 after restoring Forgejo and registering a runner UUID + token in sops:
  # services.forgejo-runner.instances.default = {
  #   enable = true;
  #   hostPackages = with pkgs; [bash coreutils curl gawk git gnused nix nodejs];
  #   settings = {
  #     runner.labels = ["native:host"];
  #     server.connections.default = {
  #       url = "http://127.0.0.1:3000";
  #       uuid = "<runner-uuid>";
  #     };
  #   };
  #   secrets.server.connections.default.token_url = config.sops.secrets.forgejo_runner_token.path;
  # };

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:3000
  '';

  networking.firewall.allowedTCPPorts = [3022];
}
