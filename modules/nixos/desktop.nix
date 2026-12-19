# Minimal Wayland Desktop: Hyprland + Niri (selectable in greetd/tuigreet),
# Waybar, Fuzzel, SwayNC, screenshots, and AMD VA-API screen/region recording.
{pkgs, ...}: let
  # Clean AMD VA-API region/screen recording toggle script (works on both Hyprland & Niri)
  screenRecord = pkgs.writeShellApplication {
    name = "screen-record";
    runtimeInputs = with pkgs; [wf-recorder slurp libnotify coreutils procps];
    text = ''
      MODE="''${1:-region}"
      OUT_DIR="$HOME/personal/media/recordings"
      PIDFILE="/tmp/screen-record.pid"
      mkdir -p "$OUT_DIR"

      if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
        kill -INT "$(cat "$PIDFILE")"
        rm -f "$PIDFILE"
        notify-send "Recording stopped" "Saved to $OUT_DIR"
        exit 0
      fi

      FILE="$OUT_DIR/$(date +%Y-%m-%d_%H-%M-%S).mp4"
      DEV="/dev/dri/renderD128"
      AUDIO_ARGS=(-a)

      if [ "$MODE" = "region" ]; then
        GEOM=$(slurp) || exit 1
        wf-recorder -g "$GEOM" -d "$DEV" -c h264_vaapi "''${AUDIO_ARGS[@]}" -f "$FILE" &
      else
        wf-recorder -d "$DEV" -c h264_vaapi "''${AUDIO_ARGS[@]}" -f "$FILE" &
      fi
      echo $! > "$PIDFILE"
      notify-send "Recording started ($MODE)" "$FILE"
    '';
  };
in {
  # Both compositors available cleanly from the tuigreet session picker
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  programs.niri.enable = true;

  services = {
    greetd = {
      enable = true;
      settings.default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --remember-session --sessions ${pkgs.hyprland}/share/wayland-sessions:${pkgs.niri}/share/wayland-sessions";
        user = "greeter";
      };
    };
    gnome.gnome-keyring.enable = true;
    gvfs.enable = true;
    power-profiles-daemon.enable = true;
    printing.enable = true;
  };

  xdg.portal = {
    enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-hyprland
      xdg-desktop-portal-gnome
      xdg-desktop-portal-gtk
    ];
  };

  security = {
    polkit.enable = true;
    pam.services.hyprlock = {};
  };

  environment.variables.NIXOS_OZONE_WL = "1";

  # Curated minimal font set (no 25-font bloat)
  fonts = {
    enableDefaultPackages = true;
    packages = with pkgs; [
      nerd-fonts.jetbrains-mono
      maple-mono.NF
      noto-fonts
      noto-fonts-color-emoji
      symbola
    ];
    fontconfig.defaultFonts = {
      monospace = ["Maple Mono NF" "JetBrainsMono Nerd Font"];
      sansSerif = ["Noto Sans"];
      serif = ["Noto Serif"];
      emoji = ["Noto Color Emoji"];
    };
  };

  environment.systemPackages = with pkgs; [
    screenRecord
    waybar
    fuzzel
    swaynotificationcenter
    hyprlock
    hypridle
    hyprpolkitagent
    awww
    grim
    slurp
    swappy
    wl-clipboard
    cliphist
    libnotify
    playerctl
    brightnessctl
    pavucontrol
    networkmanagerapplet
    xwayland-satellite # XWayland support for Niri
  ];
}
