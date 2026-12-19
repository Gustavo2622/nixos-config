# Headless HDR Game Streaming (Apollo-equivalent on Linux) via Sunshine + DRM/KMS
# Pairs cleanly with Hyprland headless virtual output (`hyprctl output create headless`)
# or an HDMI/DP dummy plug on unused RX 7900 XTX port DP-2.
_: {
  services.sunshine = {
    enable = true;
    autoStart = false; # Start on-demand or enable autoStart once paired with Moonlight
    capSysAdmin = true; # Required for DRM/KMS capture
    openFirewall = true;
  };
}
