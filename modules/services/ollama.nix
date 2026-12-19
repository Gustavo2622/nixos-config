# Local LLM backend — ROCm on AMD RX 7900 XTX (stays on desktop permanently)
# Starts clean with zero pre-pulled weights; pull models on demand via `ollama pull`.
{pkgs, ...}: {
  services.ollama = {
    enable = true;
    package = pkgs.ollama-rocm;
    host = "127.0.0.1"; # Accessible locally; expose over Tailscale IP if needed later
    port = 11434;
    loadModels = [];
  };
}
