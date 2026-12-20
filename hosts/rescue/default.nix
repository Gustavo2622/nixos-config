# Self-contained RAM-only NixOS Rescue / kexec / PXE installer image.
# Built once and reused in three places:
#   1. Permanent `/NixOS Rescue (RAM)` entry in Limine (`/boot/rescue/{bzImage,initrd}`)
#   2. Custom `kexec` RAM installer (`nix build .#nixosConfigurations.rescue.config.system.build.kexecTree`)
#   3. MacBook PXE / netboot fallback (`system.build.netbootIpxeScript`)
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
  # Add your new P-521 MacBook key here once generated in Phase 3/4, then remove the ed25519 keys.
  authorizedKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMDhDrgJ6HjeS67Il4c2R2PrRu0sYXb2RhsVSp8fL2Xq gxdelerue@proton.me"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPl8kQY7ycthqmktO6rkl2WDjELUOC1Pdl8K/geoGZsr Gustavo Delerue <gxdelerue@proton.me"
  ];
in {
  imports = [
    "${modulesPath}/installer/netboot/netboot-minimal.nix"
  ];

  # Fast zstd-6 squashfs compression (~2-3s on 9950X3D) while staying compact on the 2 GB ESP
  netboot.squashfsCompression = "zstd -Xcompression-level 6";

  # Standard cached nixpkgs kernel + drivers for ASUS X870E Hero & QEMU/OVMF test VMs
  boot = {
    kernelPackages = pkgs.linuxPackages;
    supportedFilesystems = lib.mkForce ["btrfs" "vfat" "ext4"];
    kernelParams = [
      "console=tty0"
      "console=ttyS0,115200n8"
    ];
    initrd.availableKernelModules = [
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
  };

  networking = {
    hostName = "nixos-rescue";
    useNetworkd = true;
    useDHCP = false;
    firewall.enable = false; # Rescue/installer RAM environment
  };

  # Auto-configure any wired Ethernet interface via DHCP + IPv4/IPv6 link-local + mDNS
  systemd.network = {
    enable = true;
    wait-online.enable = false;
    networks."10-lan" = {
      matchConfig.Name = "en* eth*";
      networkConfig = {
        DHCP = "yes";
        LinkLocalAddressing = "yes";
        MulticastDNS = "yes";
        IPv6AcceptRA = "yes";
      };
      dhcpV4Config.RouteMetric = 100;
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
      autologinUser = lib.mkForce null;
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
