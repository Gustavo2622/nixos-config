# Caddy unified HTTPS reverse proxy (deSEC DNS-01 wildcard subdomains + Tailscale FQDN)
# Enforces TLS 1.3 + P-384 ACME certs + PQ hybrid KEX from modules/crypto.nix.
{
  config,
  lib,
  pkgs,
  hostConfig,
  ...
}: let
  fqdn = hostConfig.tailnetFqdn;
  domain = hostConfig.deSecDomain;
  tlsCfg = config.myCrypto.tls;
  curvesStr = lib.concatStringsSep " " tlsCfg.curves;
in {
  services.tailscale.permitCertUid = "caddy";

  systemd.services.caddy.serviceConfig.EnvironmentFile =
    config.sops.secrets.caddy_desec_env.path;

  services.caddy = {
    enable = true;
    package = pkgs.caddy.withPlugins {
      plugins = ["github.com/caddy-dns/desec@v1.1.0"];
      hash = "sha256-Ha0Rmc9946Er9rT1qc0FxlglIjjYutDOras0LzKUf2M=";
    };

    # Enforce P-384 (floor >=384-bit, no P-256) ACME cert keys globally
    globalConfig = ''
      key_type ${tlsCfg.acmeKeyType}
    '';

    extraConfig = ''
      (le_desec) {
        tls {
          protocols tls1.3
          curves ${curvesStr}
          dns desec {
            token {env.DESEC_API_TOKEN}
          }
          propagation_delay 120s
          propagation_timeout 10m
        }
      }
    '';

    virtualHosts = {
      "${fqdn}".extraConfig = ''
        tls {
          protocols tls1.3
          curves ${curvesStr}
          get_certificate tailscale
        }
        respond "Caddy up — Tailscale FQDN. Services live at *.${domain}" 200
      '';

      "${domain}".extraConfig = ''
        import le_desec
        respond "Caddy up — services live at subdomains of ${domain}" 200
      '';

      "http://desktop".extraConfig = ''
        redir https://${fqdn}{uri} permanent
      '';
    };
  };
}
