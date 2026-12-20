# Two-tier Btrfs impermanence:
# - @root resets to @root-blank in initrd on every boot (retaining last 5 old_roots/ for diffing)
# - @persist-critical: small, precious state (snapshotted + Restic backed up)
# - @persist-bulk: large, re-downloadable state (excluded from snapshots & cloud backups)
# - Enforces the 6 top-level $HOME directories + 7-day auto-purge of ~/tmp.
{hostConfig, ...}: let
  user = hostConfig.username;
in {
  # Required for Home Manager / user bind-mounts with allow_other
  programs.fuse.userAllowOther = true;

  # Roll back @root to @root-blank on every boot before mounting /sysroot.
  # Keeps the last 5 boots under /old_roots/ so you can inspect any untracked writes.
  boot.initrd.systemd.services.rollback-root = {
    description = "Rollback Btrfs @root subvolume to @root-blank";
    wantedBy = ["initrd.target"];
    after = ["systemd-cryptsetup@cryptroot.service"];
    before = ["sysroot.mount"];
    unitConfig.DefaultDependencies = "no";
    serviceConfig.Type = "oneshot";
    script = ''
      mkdir -p /btrfs_tmp
      mount -t btrfs -o subvol=/ /dev/mapper/cryptroot /btrfs_tmp

      if [[ -e /btrfs_tmp/@root ]]; then
        mkdir -p /btrfs_tmp/old_roots
        timestamp=$(date --date="@$(stat -c %Y /btrfs_tmp/@root)" "+%Y-%m-%d_%H-%M-%S")
        mv /btrfs_tmp/@root "/btrfs_tmp/old_roots/$timestamp"
      fi

      delete_subvolume_recursively() {
        IFS=$'\n'
        for i in $(btrfs subvolume list -o "$1" | cut -f 9- -d ' '); do
          delete_subvolume_recursively "/btrfs_tmp/$i"
        done
        btrfs subvolume delete "$1"
      }

      # Keep only the 5 most recent old_roots for debugging forgotten persist paths
      if [[ -d /btrfs_tmp/old_roots ]]; then
        ls -1dt /btrfs_tmp/old_roots/* 2>/dev/null | tail -n +6 | while read -r old; do
          delete_subvolume_recursively "$old"
        done
      fi

      btrfs subvolume snapshot /btrfs_tmp/@root-blank /btrfs_tmp/@root
      umount /btrfs_tmp
    '';
  };

  # ── Tier 1: Critical persistent state (backed up off-site via Restic + local Btrfs snapshots) ──
  environment.persistence."/persist-critical" = {
    hideMounts = true;

    directories = [
      "/etc/NetworkManager/system-connections"
      "/var/lib/nixos"
      "/var/lib/systemd/coredump"
      "/var/lib/bluetooth"
      "/var/lib/sbctl"
      "/var/lib/sops-nix"
      "/var/lib/tailscale"
      "/var/lib/libvirt"
      "/var/lib/caddy"
      # Self-hosted service state (small & precious; ready to migrate to miniPC later)
      "/var/lib/vaultwarden"
      "/var/lib/forgejo"
      "/var/lib/postgresql"
      "/var/lib/paperless"
      "/var/lib/paperless-gpt"
      "/var/lib/linkding"
      "/var/lib/wallabag"
      "/var/lib/cleene"
      "/var/lib/private/uptime-kuma"
      "/var/lib/private/ntfy-sh"
    ];

    files = [
      "/etc/machine-id"
      "/etc/ssh/ssh_host_ecdsa_key"
      "/etc/ssh/ssh_host_ecdsa_key.pub"
      "/etc/ssh/ssh_host_rsa_key"
      "/etc/ssh/ssh_host_rsa_key.pub"
    ];

    users.${user} = {
      directories = [
        # Top-level life-context folders
        "work"
        "business"
        "personal"
        "data"
        "games/saves"
        "games/manifests"

        # Minimal essential XDG / auth / app state
        {
          directory = ".ssh";
          mode = "0700";
        }
        ".local/share/direnv"
        ".local/share/atuin"
        ".local/share/zoxide"
        ".local/share/keyrings"
        ".local/state/wireplumber"
        ".mozilla"
        ".thunderbird"
        ".config/protonmail"
        ".config/BraveSoftware"
        ".config/obsidian"
        ".config/syncthing"
        ".config/heroic"
        ".config/Zulip"
        ".config/Antigravity"
        ".antigravity"
        ".gemini"
        ".zotero"
      ];
    };
  };

  # ── Tier 2: Bulk persistent state (local-only, excluded from snapshots & cloud backups) ──
  environment.persistence."/persist-bulk" = {
    hideMounts = true;

    directories = [
      "/var/lib/containers"
      "/var/lib/private/ollama"
      "/var/lib/private/forgejo-runner"
      "/var/log"
    ];

    users.${user} = {
      directories = [
        "games/library"
        "games/home"
        ".local/share/Steam"
        ".local/share/containers"
        ".cache/nix"
      ];
    };
  };

  # Enforce the exact 6 top-level $HOME directories + 7-day auto-purge of ~/tmp
  systemd.tmpfiles.rules = [
    "d /home/${user}/work      0750 ${user} users -"
    "d /home/${user}/business  0700 ${user} users -"
    "d /home/${user}/personal  0750 ${user} users -"
    "d /home/${user}/games     0750 ${user} users -"
    "d /home/${user}/data      0750 ${user} users -"
    "d /home/${user}/tmp       0750 ${user} users 7d"
    "d /var/lib/cleene         0755 root root -"
  ];
}
