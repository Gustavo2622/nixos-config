# Declarative disk layout for /dev/nvme0n1 (4 TB NVMe) via disko.
# Single-OS encrypted NixOS: 2 GB FAT32 ESP (hosts Limine + built-in RAM rescue image) +
# LUKS2 (AES-256-XTS, Argon2id, SHA-512) hosting two-tier Btrfs impermanence
# (@root, @root-blank, @nix, @persist-critical, @persist-bulk, @swap).
{
  disko.devices = {
    disk.nvme0 = {
      type = "disk";
      device = "/dev/nvme0n1";
      content = {
        type = "gpt";
        partitions = {
          ESP = {
            size = "2G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = ["umask=0077"];
            };
          };

          luks = {
            size = "100%";
            content = {
              type = "luks";
              name = "cryptroot";
              passwordFile = "/tmp/luks-secret.key"; # Used only during live-USB disko format; removed immediately after
              settings = {
                allowDiscards = true;
                bypassWorkqueues = true;
              };
              extraFormatArgs = [
                "--type=luks2"
                "--cipher=aes-xts-plain64"
                "--key-size=512" # 256-bit effective AES-XTS key
                "--hash=sha512"
                "--pbkdf=argon2id"
                "--iter-time=4000"
              ];
              content = {
                type = "btrfs";
                extraArgs = ["-f" "-L" "nixos"];
                postCreateHook = ''
                  MNT=$(mktemp -d)
                  mount -t btrfs /dev/mapper/cryptroot "$MNT"
                  trap 'umount "$MNT" && rmdir "$MNT"' EXIT
                  # Create empty read-only baseline snapshot for initrd @root rollback
                  btrfs subvolume snapshot -r "$MNT/@root" "$MNT/@root-blank"
                '';
                subvolumes = {
                  "@root" = {
                    mountpoint = "/";
                    mountOptions = ["compress=zstd" "noatime"];
                  };
                  "@nix" = {
                    mountpoint = "/nix";
                    mountOptions = ["compress=zstd" "noatime"];
                  };
                  "@persist-critical" = {
                    mountpoint = "/persist-critical";
                    mountOptions = ["compress=zstd" "noatime"];
                  };
                  "@persist-bulk" = {
                    mountpoint = "/persist-bulk";
                    mountOptions = ["compress=zstd" "noatime"];
                  };
                  "@swap" = {
                    mountpoint = "/.swapvol";
                    swap.swapfile.size = "32G";
                  };
                };
              };
            };
          };
        };
      };
    };
  };

  fileSystems."/persist-critical".neededForBoot = true;
  fileSystems."/persist-bulk".neededForBoot = true;

  # Fast compressed RAM swap in addition to encrypted disk swapfile
  zramSwap = {
    enable = true;
    memoryPercent = 25;
  };
}
