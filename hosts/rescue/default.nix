# Self-contained RAM-only NixOS Rescue / kexec / PXE installer image.
# Built once and reused in three places:
#   1. Permanent `/NixOS Rescue (RAM)` entry in Limine (`/boot/rescue/{bzImage,initrd}`)
#   2. Custom `kexec` RAM installer (`nix build .#nixosConfigurations.rescue.config.system.build.kexecTree`)
#   3. MacBook PXE / netboot fallback (`system.build.netbootIpxeScript`)
#
# Supports both wired Ethernet and Wi-Fi (Qualcomm WCN785x Wi-Fi 7 `ath12k` via NetworkManager).
# Wi-Fi credentials are NEVER stored in git, /nix/store, or /boot — for Wi-Fi kexec,
# append an ephemeral cpio archive containing `nm-connections/*.nmconnection` to a temp copy
# of initrd.gz in /tmp before invoking `kexec --load`.
#
# Security: root TTY login is LOCKED (no autologin, no password) so a physical attacker
# cannot use the rescue entry to unseal a TPM2 PCR 7 LUKS volume. Access is SSH-key-only.
{
  config,
  inputs,
  lib,
  modulesPath,
  pkgs,
  ...
}: let
  # Existing desktop + MacBook SSH public keys for Day-1 kexec & emergency recovery.
  # Add your new P-521 MacBook key here once generated in Phase 4, then remove the ed25519 keys.
  authorizedKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMDhDrgJ6HjeS67Il4c2R2PrRu0sYXb2RhsVSp8fL2Xq gxdelerue@proton.me"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPl8kQY7ycthqmktO6rkl2WDjELUOC1Pdl8K/geoGZsr Gustavo Delerue <gxdelerue@proton.me"
  ];
in {
  imports = [
    "${modulesPath}/installer/netboot/netboot-minimal.nix"
  ];

  # Fast zstd-6 squashfs compression while staying compact on the ESP
  netboot.squashfsCompression = "zstd -Xcompression-level 6";

  # Include only the compact network + AMD display firmware needed for ASUS X870E Hero
  # (Qualcomm WCN785x Wi-Fi 7 `ath12k`, Realtek 5GbE `rtl_nic`, and `amdgpu` for RX 7900 XTX / iGPU).
  hardware = {
    enableRedistributableFirmware = lib.mkForce false;
    amdgpu.initrd.enable = true;
    firmware = [
      (pkgs.runCommand "rescue-hw-firmware" {} ''
        mkdir -p $out/lib/firmware/ath12k
        cp -rL ${pkgs.linux-firmware}/lib/firmware/ath12k/WCN7850 $out/lib/firmware/ath12k/
        cp -rL ${pkgs.linux-firmware}/lib/firmware/rtl_nic $out/lib/firmware/
        cp -rL ${pkgs.linux-firmware}/lib/firmware/amdgpu $out/lib/firmware/
      '')
    ];
  };

  # Zen kernel matches the proven 7.x ath12k_wifi7 + RX 7900 XTX stack and is already cached from desktop's zen specialisation
  boot = {
    kernelPackages = lib.mkDefault pkgs.linuxPackages_zen;
    supportedFilesystems = lib.mkForce ["btrfs" "vfat" "ext4"];
    # Put console=tty0 LAST so systemd boot logs & getty always appear on the main monitor
    kernelParams = [
      "console=ttyS0,115200n8"
      "console=tty0"
    ];
    initrd = {
      availableKernelModules = [
        "nvme"
        "xhci_pci"
        "ahci"
        "usbhid"
        "usb_storage"
        "sd_mod"
        "virtio_pci"
        "virtio_blk"
        "virtio_scsi"
        "virtio_net"
        "e1000"
        "igc" # Intel I226-V (eno1 on ASUS ROG Crosshair X870E Hero)
        "r8169" # Realtek 5GbE (enp13s0)
        "dm_crypt"
        "btrfs"
        "vfat"
        "nls_cp437"
        "nls_iso8859-1"
      ];

      # If an ephemeral cpio archive with `nm-connections/*.nmconnection` was concatenated onto
      # initrd.gz for Wi-Fi kexec, stage those profiles into /sysroot before switch-root.
      systemd.services.copy-nm-connections = {
        description = "Copy ephemeral kexec NetworkManager profiles into sysroot";
        wantedBy = ["initrd.target"];
        after = ["sysroot.mount"];
        before = ["initrd-switch-root.target"];
        unitConfig.DefaultDependencies = "no";
        serviceConfig.Type = "oneshot";
        script = ''
          if [ -d /nm-connections ]; then
            mkdir -p /sysroot/etc/NetworkManager/system-connections
            cp -f /nm-connections/*.nmconnection /sysroot/etc/NetworkManager/system-connections/ 2>/dev/null || true
            chmod 700 /sysroot/etc/NetworkManager/system-connections
            chmod 600 /sysroot/etc/NetworkManager/system-connections/*.nmconnection 2>/dev/null || true
          fi
        '';
      };
    };
  };

  networking = {
    hostName = "nixos-rescue";
    useDHCP = false;
    firewall.enable = false; # Rescue/installer RAM environment
    networkmanager = {
      enable = lib.mkForce true;
      dns = "systemd-resolved";
      connectionConfig."connection.mdns" = 2; # Advertise nixos-rescue.local on Ethernet & Wi-Fi
    };
  };

  services = {
    resolved = {
      enable = true;
      settings.Resolve.MulticastDNS = "yes";
    };

    # SSH-key-only root access (no password auth, no TTY autologin)
    openssh = {
      enable = true;
      settings = {
        PermitRootLogin = "prohibit-password";
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };

    # Show IP addresses directly on local monitor (tty1) for easy SSH from MacBook
    getty = {
      autologinUser = lib.mkOverride 90 null;
      helpLine = ''
        NixOS Rescue / Installer (RAM-only, SSH-key-only)
        IPv4: \4   IPv6: \6   Host: nixos-rescue.local
        Connect from MacBook: ssh root@<ip>
      '';
    };
  };

  users = {
    mutableUsers = false;
    users.root = {
      hashedPassword = "!"; # Locked on local TTY to protect TPM2 PCR 7
      openssh.authorizedKeys.keys = authorizedKeys;
    };
  };

  # Essential partitioning, encryption, backup, and NixOS install tools
  nix.settings.experimental-features = ["nix-command" "flakes"];
  environment.systemPackages = with pkgs; [
    inputs.disko.packages.${pkgs.stdenv.hostPlatform.system}.default
    btrfs-progs
    cryptsetup
    curl
    efibootmgr
    git
    gptfdisk
    jq
    parted
    pciutils
    restic
    rsync
    sbctl
    tailscale
    tmux
    usbutils
    vim
  ];

  # Trim docs/extras to keep the RAM rescue initrd sleek
  documentation = {
    enable = false;
    man.enable = false;
    nixos.enable = false;
  };
  programs.command-not-found.enable = false;

  # Work around nixpkgs callPackage auto-injecting pkgs.symlinks into makeInitrdNG
  system.build.netbootRamdisk = lib.mkForce (pkgs.makeInitrdNG {
    inherit (config.boot.initrd) compressor compressorArgs;
    prepend = ["${config.system.build.initialRamdisk}/initrd"];
    symlinks = {};
    contents = [
      {
        source = config.system.build.squashfsStore;
        target = "/nix-store.squashfs";
      }
    ];
  });

  system.stateVersion = "26.05";
}
