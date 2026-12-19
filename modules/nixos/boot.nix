# Bootloader (Limine + Secure Boot + enrollConfig) & Kernels (CachyOS default + Zen & VFIO fallbacks)
{
  lib,
  pkgs,
  inputs,
  hostConfig,
  ...
}: let
  cachyosKernel = inputs.nix-cachyos-kernel.legacyPackages.${pkgs.stdenv.hostPlatform.system}.linuxPackages-cachyos-latest;
in {
  boot = {
    kernelPackages = lib.mkDefault cachyosKernel;

    plymouth.enable = true;

    loader = {
      timeout = 10;
      efi.canTouchEfiVariables = true;
      systemd-boot.enable = lib.mkForce false;

      limine = {
        enable = true;
        efiSupport = true;
        maxGenerations = 5;
        enrollConfig = true;
        secureBoot = {
          enable = hostConfig.enableSecureBoot;
        };
      };
    };
  };

  system.nixos.tags = lib.mkDefault ["cachyos"];

  environment.systemPackages = [pkgs.sbctl];

  # Always-built fallbacks cleanly grouped under Limine Specialisations submenu
  specialisation = {
    zen.configuration = {
      system.nixos.tags = lib.mkForce ["zen"];
      boot.kernelPackages = lib.mkForce pkgs.linuxPackages_zen;
    };

    # Early VFIO fallback: binds RX 7900 XTX (1002:744c + HDMI audio 1002:ab30) to vfio-pci at boot,
    # keeping the host Wayland desktop running on the Ryzen 9 9950X3D Granite Ridge iGPU.
    vfio.configuration = {
      system.nixos.tags = lib.mkForce ["vfio"];
      boot.initrd.kernelModules = lib.mkBefore ["vfio_pci" "vfio" "vfio_iommu_type1"];
      boot.kernelParams = ["vfio-pci.ids=1002:744c,1002:ab30"];
    };
  };
}
