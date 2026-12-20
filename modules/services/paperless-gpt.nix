# Paperless-GPT: 100% local AI metadata/tag triage for Paperless-ngx via local Ollama (RX 7900 XTX).
# Runs strictly in MANUAL-REVIEW mode (no AUTO_TAG): Paperless pulls PDF attachments from IMAP
# and tags them `paperless-gpt`; you review & approve/edit suggestions at https://papers-ai.gxdelerue.dedyn.io.
#
# Enable in Phase 4 after `ollama pull qwen2.5:14b` and adding `paperless_gpt_env`
# (`PAPERLESS_API_TOKEN=...`) to secrets/server.yaml, then flip `autoStart = true`.
{hostConfig, ...}: let
  host = "papers-ai.${hostConfig.deSecDomain}";
  port = 8085;
in {
  virtualisation.oci-containers.containers.paperless-gpt = {
    image = "icereed/paperless-gpt:latest";
    autoStart = false;
    # Host networking lets the container reach local Paperless (127.0.0.1:28981) and
    # local Ollama (127.0.0.1:11434) directly without exposing Ollama externally.
    extraOptions = ["--network=host"];
    environment = {
      LISTEN_INTERFACE = "127.0.0.1:${toString port}";
      PAPERLESS_BASE_URL = "http://127.0.0.1:28981";
      LLM_PROVIDER = "ollama";
      LLM_MODEL = "qwen2.5:14b";
      OLLAMA_HOST = "http://127.0.0.1:11434";
      OLLAMA_CONTEXT_LENGTH = "8192";
      MANUAL_TAG = "paperless-gpt";
      AUTO_TAG = ""; # Disabled: always require manual review before applying changes
      FAIL_TAG = "paperless-gpt-failed";
      LLM_LANGUAGE = "English";
      LOG_LEVEL = "info";
    };
    # Uncomment after adding `paperless_gpt_env` (PAPERLESS_API_TOKEN=...) to secrets/server.yaml:
    # environmentFiles = [config.sops.secrets.paperless_gpt_env.path];
    volumes = [
      "/var/lib/paperless-gpt/prompts:/app/prompts"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/paperless-gpt         0755 root root - -"
    "d /var/lib/paperless-gpt/prompts 0755 root root - -"
  ];

  services.caddy.virtualHosts."${host}".extraConfig = ''
    import le_desec
    reverse_proxy 127.0.0.1:${toString port}
  '';
}
