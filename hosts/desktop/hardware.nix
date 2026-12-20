# Desktop hardware: ASUS ROG Crosshair X870E Hero, Ryzen 9 9950X3D (with active Granite Ridge iGPU),
# RX 7900 XTX 24 GB, Dual Wired Ethernet (Intel I226-V + Realtek 5GbE), Bluetooth / PS4 DualShock 4.
{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}: {
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "thunderbolt"
    "usbhid"
    "sd_mod"
  ];
  boot.kernelModules = ["kvm-amd"];

  hardware = {
    cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    enableRedistributableFirmware = true;

    # AMD GPUs (RX 7900 XTX + Granite Ridge iGPU)
    graphics = {
      enable = true;
      enable32Bit = true;
    };

    amdgpu = {
      overdrive.enable = true;
      opencl.enable = true;
      initrd.enable = true;
    };

    # Bluetooth + DualShock 4 (PS4 controller USB & Bluetooth)
    bluetooth = {
      enable = true;
      powerOnBoot = true;
      settings.General.Experimental = true; # battery level reporting
    };
    steam-hardware.enable = true; # udev rules for DualShock 4 / hidraw
  };

  # Wake-on-LAN on both motherboard wired NICs (Intel I226-V eno1 + Realtek 5GbE enp13s0)
  networking.interfaces = {
    eno1.wakeOnLan.enable = true;
    enp13s0.wakeOnLan.enable = true;
  };

  services = {
    lact.enable = true;
    blueman.enable = true;
    fstrim.enable = true;
    smartd.enable = true;
    fwupd.enable = true;
    # Native Linux kernel `wacom` + libwacom database for Wacom Cintiq 16 (Wayland tablet-v2)
    udev.packages = [pkgs.libwacom];
  };

  environment.systemPackages = [pkgs.libwacom];
}
