# Atuin encrypted shell-history sync server
{hostConfig, ...}: let
  host = "atuin.${hostConfig.deSecDomain}";
in {
  services.atuin = {
    enable = true;
    openRegistration = true; # tailnet-gated; flip false after pairing all hosts
    host = "127.0.0.1";
    port = 8888;
  };

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:8888
  '';
}
