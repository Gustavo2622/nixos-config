# Gaming stack: Steam + Gamescope + Gamemode + MangoHud + Heroic + DualShock 4 + mkGameSandbox
# Provides `game-sandbox` (network allowed) and `game-sandbox-offline` (--unshare-net)
# isolating games to ~/games/home and ~/games (hiding work/business/personal/data/.ssh/browsers).
{pkgs, ...}: let
  bwrap = "${pkgs.bubblewrap}/bin/bwrap";

  mkGameSandbox = {
    name,
    offline ? false,
  }:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [pkgs.coreutils];
      text = ''
        if [ "$#" -lt 1 ]; then
          echo "Usage: ${name} <command> [args...]" >&2
          exit 1
        fi

        FAKE_HOME="$HOME/games/home"
        mkdir -p "$FAKE_HOME/.config" "$FAKE_HOME/.local/share" "$FAKE_HOME/.cache" "$HOME/games/library" "$HOME/games/saves"

        ARGS=(
          --unshare-pid
          --unshare-ipc
          --unshare-uts
          ${
          if offline
          then "--unshare-net"
          else ""
        }
          --cap-drop ALL
          --new-session
          --die-with-parent
          --proc /proc
          --dev /dev
          --tmpfs /tmp
          --tmpfs /run
          --ro-bind /nix/store /nix/store
          --ro-bind /run/current-system /run/current-system
          --ro-bind /etc /etc
          --ro-bind-try /run/opengl-driver /run/opengl-driver
          --ro-bind-try /run/opengl-driver-32 /run/opengl-driver-32
          --dev-bind-try /dev/dri /dev/dri
          --dev-bind-try /dev/input /dev/input
          --dev-bind-try /dev/uinput /dev/uinput
          --dev-bind-try /dev/shm /dev/shm
          --bind "$FAKE_HOME" "$HOME"
          --bind "$HOME/games" "$HOME/games"
          --setenv HOME "$HOME"
          --setenv XDG_CONFIG_HOME "$HOME/.config"
          --setenv XDG_DATA_HOME "$HOME/.local/share"
          --setenv XDG_CACHE_HOME "$HOME/.cache"
        )

        # Expose DualShock 4 / gamepad hidraw devices
        for h in /dev/hidraw*; do
          [ -e "$h" ] && ARGS+=(--dev-bind "$h" "$h")
        done

        # Expose Wayland + PipeWire + DBus user sockets (no X11 keylogging surface)
        XDG_RT="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
        ARGS+=(--dir "$XDG_RT" --setenv XDG_RUNTIME_DIR "$XDG_RT")
        for sock in "''${WAYLAND_DISPLAY:-wayland-1}" "pipewire-0" "pulse"; do
          [ -e "$XDG_RT/$sock" ] && ARGS+=(--bind "$XDG_RT/$sock" "$XDG_RT/$sock")
        done

        exec ${bwrap} "''${ARGS[@]}" -- "$@"
      '';
    };

  gameSandbox = mkGameSandbox {
    name = "game-sandbox";
    offline = false;
  };
  gameSandboxOffline = mkGameSandbox {
    name = "game-sandbox-offline";
    offline = true;
  };

  heroicSandboxed = pkgs.makeDesktopItem {
    name = "heroic-sandboxed";
    desktopName = "Heroic Games Launcher (Sandboxed)";
    exec = "${gameSandbox}/bin/game-sandbox ${pkgs.heroic}/bin/heroic %U";
    icon = "com.heroicgameslauncher.hgl";
    categories = ["Game"];
  };
in {
  programs = {
    steam = {
      enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = false;
      gamescopeSession.enable = true;
      extraCompatPackages = [pkgs.proton-ge-bin];
    };

    gamescope = {
      enable = true;
      capSysNice = true;
      args = ["--rt" "--expose-wayland"];
    };

    gamemode.enable = true;
  };

  environment.systemPackages = with pkgs; [
    mangohud
    heroic
    heroicSandboxed
    gameSandbox
    gameSandboxOffline
    umu-launcher
  ];
}
