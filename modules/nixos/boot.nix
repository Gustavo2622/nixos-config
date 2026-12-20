# Bootloader (Limine + Secure Boot + enrollConfig + RAM Rescue) & Kernels (CachyOS default + Zen & VFIO fallbacks)
{
  lib,
  pkgs,
  inputs,
  hostConfig,
  ...
}: let
  cachyosKernel = inputs.nix-cachyos-kernel.legacyPackages.${pkgs.stdenv.hostPlatform.system}.linuxPackages-cachyos-latest;
  rescueCfg = inputs.self.nixosConfigurations.rescue.config;
  rescueKernel = "${rescueCfg.boot.kernelPackages.kernel}/${rescueCfg.boot.kernelPackages.kernel.target}";
  rescueInitrd = "${rescueCfg.system.build.netbootRamdisk}/initrd";
  rescueCmdline = lib.concatStringsSep " " ([
      "init=${rescueCfg.system.build.toplevel}/init"
    ]
    ++ rescueCfg.boot.kernelParams);
  enableRescue = hostConfig.enableRescue or true;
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
        enableEditor = false;
        maxGenerations = 5;
        enrollConfig = true;
        secureBoot = {
          enable = hostConfig.enableSecureBoot;
          # Limine boots protocol:linux kernels directly (not via UEFI LoadImage),
          # so sbctl does not need to modify rescue/bzImage in place.
          signAdditionalFiles.skip = lib.optionals enableRescue ["rescue/bzImage"];
        };

        additionalFiles = lib.mkIf enableRescue {
          "rescue/bzImage" = rescueKernel;
          "rescue/initrd" = rescueInitrd;
        };

        extraEntries = lib.mkIf enableRescue ''
          /NixOS Rescue (RAM)
              protocol: linux
              comment: Self-contained RAM-only rescue environment (SSH-key-only)
              kernel_path: boot():/rescue/bzImage
              module_path: boot():/rescue/initrd
              cmdline: ${rescueCmdline}
        '';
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
