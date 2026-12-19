# AI Agent & Untrusted Code Sandboxing (`agent-sandbox` via non-setuid bubblewrap + systemd-run cgroups)
# Mounts /nix/store read-only, exposes ONLY $PWD read-write, hides real $HOME (~/.ssh, ~/business, ~/work, ~/data),
# shadows blocked paths with --tmpfs, and applies RAM/CPU cgroup limits.
{pkgs, ...}: let
  # Pin non-setuid bwrap directly (NixOS's /run/wrappers/bin/bwrap setuid wrapper breaks userns nesting)
  bwrap = "${pkgs.bubblewrap}/bin/bwrap";

  agentSandbox = pkgs.writeShellApplication {
    name = "agent-sandbox";
    runtimeInputs = with pkgs; [coreutils systemd];
    text = ''
      if [ "$#" -lt 1 ]; then
        echo "Usage: agent-sandbox [--offline] [--mem 16G] [--cpu 800%] <command> [args...]" >&2
        exit 1
      fi

      OFFLINE=0
      MEM_MAX="16G"
      CPU_QUOTA="800%"

      while [ "$#" -gt 0 ]; do
        case "$1" in
          --offline) OFFLINE=1; shift ;;
          --mem) MEM_MAX="$2"; shift 2 ;;
          --cpu) CPU_QUOTA="$2"; shift 2 ;;
          --) shift; break ;;
          -*) echo "Unknown option: $1" >&2; exit 1 ;;
          *) break ;;
        esac
      done

      WORK_DIR="$PWD"
      SANDBOX_HOME="$(mktemp -d /tmp/agent-sandbox-home.XXXXXX)"
      trap 'rm -rf "$SANDBOX_HOME"' EXIT

      BWRAP_ARGS=(
        --unshare-pid
        --unshare-ipc
        --unshare-uts
        --cap-drop ALL
        --new-session
        --die-with-parent
        --proc /proc
        --dev /dev
        --tmpfs /tmp
        --tmpfs /run
        --ro-bind /nix/store /nix/store
        --ro-bind /run/current-system /run/current-system
        --ro-bind /etc/resolv.conf /etc/resolv.conf
        --ro-bind /etc/ssl /etc/ssl
        --ro-bind /etc/static /etc/static
        --ro-bind /etc/passwd /etc/passwd
        --ro-bind /etc/group /etc/group
        --ro-bind /etc/hosts /etc/hosts
        --ro-bind /etc/nsswitch.conf /etc/nsswitch.conf
        --tmpfs "$HOME"
        --bind "$SANDBOX_HOME" "$HOME"
        --bind "$WORK_DIR" "$WORK_DIR"
        --chdir "$WORK_DIR"
        --setenv HOME "$HOME"
        --setenv XDG_CONFIG_HOME "$HOME/.config"
        --setenv XDG_DATA_HOME "$HOME/.local/share"
        --setenv XDG_STATE_HOME "$HOME/.local/state"
        --setenv XDG_CACHE_HOME "$HOME/.cache"
      )

      if [ "$OFFLINE" -eq 1 ]; then
        BWRAP_ARGS+=(--unshare-net)
      fi

      exec systemd-run --user --scope --quiet \
        -p "MemoryMax=$MEM_MAX" \
        -p "CPUQuota=$CPU_QUOTA" \
        -- ${bwrap} "''${BWRAP_ARGS[@]}" -- "$@"
    '';
  };
in {
  environment.systemPackages = [
    pkgs.bubblewrap
    agentSandbox
  ];
}
