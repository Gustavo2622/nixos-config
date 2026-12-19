# Desktop Host (`desktop`) — ASUS ROG Crosshair X870E Hero + Ryzen 9 9950X3D + RX 7900 XTX
{lib, ...}: {
  imports = [
    ./disko.nix
    ./hardware.nix
    ./impermanence.nix

    ../../modules/nixos/boot.nix
    ../../modules/nixos/nix.nix
    ../../modules/nixos/locale.nix
    ../../modules/nixos/audio.nix
    ../../modules/nixos/networking.nix
    ../../modules/nixos/sops.nix
    ../../modules/nixos/desktop.nix
    ../../modules/nixos/gaming.nix
    ../../modules/nixos/sunshine.nix
    ../../modules/nixos/vfio.nix
    ../../modules/nixos/podman.nix
    ../../modules/nixos/sandboxing.nix
    ../../modules/nixos/browsers.nix
    ../../modules/nixos/user.nix

    # All self-hosted services live on desktop initially; move to hosts/minipc later
    # simply by removing imports here and adding them to hosts/minipc.
    ../../modules/services
  ];

  # Host identity & shared config values (flat, explicit, easy to audit)
  _module.args.hostConfig = {
    username = "gustavo";
    gitName = "Gustavo Delerue";
    gitEmail = "gxdelerue@proton.me";
    hostName = "gustavo-desktop";
    tailnetFqdn = "desktop.taildd2a68.ts.net";
    deSecDomain = "gxdelerue.dedyn.io";
    # Path where this repo lives on the installed system (for hot-editable mkOutOfStoreSymlink dotfiles)
    configDir = "/home/gustavo/personal/coding/nix-config";

    # Flip to true in Phase 3 Step 4 AFTER generating RSA-4096 keys in /var/lib/sbctl
    enableSecureBoot = false;
  };

  # Clean VM override so `nix build .#nixosConfigurations.desktop.config.system.build.vm`
  # works cleanly without needing real LUKS2/NVMe hardware or live sops host keys.
  virtualisation.vmVariant = {
    virtualisation = {
      memorySize = 4096;
      cores = 4;
      graphics = true;
    };
    # Disable hardware-only features inside QEMU test VM
    boot.initrd.systemd.services.rollback-root.enable = lib.mkForce false;
    boot.loader.limine.secureBoot.enable = lib.mkForce false;
    system.activationScripts.setupSecrets = lib.mkForce "";
    services = {
      caddy.enable = lib.mkForce false;
      vaultwarden.enable = lib.mkForce false;
      paperless.enable = lib.mkForce false;
      linkding.enable = lib.mkForce false;
      miniflux.enable = lib.mkForce false;
      searx.enable = lib.mkForce false;
    };
    virtualisation.oci-containers.containers = lib.mkForce {};
  };

  system.stateVersion = "26.05";
}
