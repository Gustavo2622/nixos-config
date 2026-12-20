# Self-hosted services aggregator (currently on desktop; move always-on web services
# to hosts/minipc later by swapping imports — ollama stays on desktop for RX 7900 XTX).
_: {
  imports = [
    ./caddy.nix
    ./vaultwarden.nix
    ./forgejo.nix
    ./paperless.nix
    ./paperless-gpt.nix
    ./linkding.nix
    ./miniflux.nix
    ./wallabag.nix
    ./cleene.nix
    ./atuin.nix
    ./syncthing.nix
    ./ollama.nix
    ./ntfy.nix
    ./uptime-kuma.nix
    ./searxng.nix
    ./postgresql.nix
  ];
}
