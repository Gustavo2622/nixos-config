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

  # Toggle Wacom Cintiq 16 display on/off (works on both Hyprland and Niri).
  # Set connector name once plugged in: `echo HDMI-A-1 > ~/.config/wacom-output`
  wacomToggle = pkgs.writeShellApplication {
    name = "wacom-toggle";
    runtimeInputs = with pkgs; [coreutils libnotify jq];
    text = ''
      CFG="$HOME/.config/wacom-output"
      OUT="''${1:-$( [ -f "$CFG" ] && tr -d '[:space:]' < "$CFG" || echo "HDMI-A-1" )}"
      STATE="/tmp/wacom-disabled-$OUT"

      if [ -n "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        if [ -f "$STATE" ]; then
          hyprctl keyword monitor "$OUT,preferred,auto,1" >/dev/null
          rm -f "$STATE"
          notify-send "Wacom Cintiq 16" "Enabled display $OUT"
        else
          hyprctl keyword monitor "$OUT,disable" >/dev/null
          touch "$STATE"
          notify-send "Wacom Cintiq 16" "Disabled display $OUT"
        fi
      elif [ -n "''${NIRI_SOCKET:-}" ]; then
        if [ -f "$STATE" ]; then
          niri msg output "$OUT" on
          rm -f "$STATE"
          notify-send "Wacom Cintiq 16" "Enabled display $OUT"
        else
          niri msg output "$OUT" off
          touch "$STATE"
          notify-send "Wacom Cintiq 16" "Disabled display $OUT"
        fi
      else
        notify-send "Wacom Cintiq 16" "Unsupported compositor (expected Hyprland or Niri)"
        exit 1
      fi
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
    wacomToggle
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
