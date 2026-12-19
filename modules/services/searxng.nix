# SearXNG private meta-search engine
{
  config,
  pkgs,
  hostConfig,
  ...
}: let
  host = "search.${hostConfig.deSecDomain}";
in {
  services.searx = {
    enable = true;
    package = pkgs.searxng;
    configureUwsgi = true;
    environmentFile = config.sops.secrets.searxng_secret_key.path;
    uwsgiConfig.http = "127.0.0.1:8080";
    settings = {
      server = {
        base_url = "https://${host}/";
        secret_key = "$SEARXNG_SECRET_KEY";
      };
      search = {
        safe_search = 0;
        autocomplete = "duckduckgo";
        default_lang = "auto";
        formats = ["html" "json"];
      };
      ui = {
        infinite_scroll = true;
        default_theme = "simple";
        theme_args.simple_style = "auto";
      };
    };
  };

  sops.secrets.searxng_secret_key = {
    owner = "searx";
    group = "searx";
    mode = "0400";
    restartUnits = ["uwsgi.service"];
  };

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:8080
  '';
}
