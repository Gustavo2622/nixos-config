# Minimal, encrypted, immutable NixOS flake (desktop-first; macbook & minipc plug in cleanly later)
{
  description = "Minimal immutable NixOS workstation flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence.url = "github:nix-community/impermanence";

    sops-nix = {
      url = "github:mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Do NOT set nixpkgs.follows here — keeps binary cache hits on cache.lantian.pub
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
  };

  outputs = {
    nixpkgs,
    nixos-hardware,
    home-manager,
    disko,
    impermanence,
    sops-nix,
    ...
  } @ inputs: let
    system = "x86_64-linux";
    pkgs = import nixpkgs {
      inherit system;
      config.allowUnfree = true;
    };
  in {
    formatter.${system} = pkgs.alejandra;

    devShells.${system} = {
      # Flake maintenance shell
      default = pkgs.mkShell {
        packages = with pkgs; [
          alejandra
          nil
          statix
          deadnix
          nix-diff
          sops
          age
          ssh-to-age
        ];
      };

      # Shared zero-pollution LaTeX shell: use `use flake ~/personal/coding/nix-config#latex` in any project .envrc
      latex = pkgs.mkShell {
        packages = [
          (pkgs.texliveMedium.withPackages (ps:
            with ps; [
              latexmk
              biber
              biblatex
              mathtools
              cleveref
              tikz-cd
              listings
              minted
              algorithm2e
              cryptocode
              standalone
              wrapfig
            ]))
          pkgs.inkscape
          pkgs.zathura
        ];
      };
    };

    nixosConfigurations = {
      # Permanent on-disk RAM-only NixOS Rescue image (locked TTY to protect TPM2 PCR 7; SSH-key-only)
      rescue = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit inputs;
        };
        modules = [
          ./hosts/rescue
        ];
      };

      # Ephemeral interactive kexec installer (NEVER written to /boot):
      # Auto-logs in as root on the main desktop monitor so you can see boot logs,
      # debug Wi-Fi (`nmtui`/`nmcli`/`ip a`), or run the entire install right from the desktop.
      kexec-installer = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit inputs;
        };
        modules = [
          ./hosts/rescue
          ({lib, ...}: {
            services.getty.autologinUser = lib.mkForce "root";
            users.users.root.hashedPassword = lib.mkForce "";
          })
        ];
      };

      desktop = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit inputs;
        };
        modules = [
          disko.nixosModules.disko
          impermanence.nixosModules.impermanence
          sops-nix.nixosModules.sops
          home-manager.nixosModules.home-manager
          nixos-hardware.nixosModules.common-cpu-amd
          nixos-hardware.nixosModules.common-gpu-amd
          nixos-hardware.nixosModules.common-pc
          nixos-hardware.nixosModules.common-pc-ssd
          ./modules/crypto.nix
          ./hosts/desktop
        ];
      };
    };
  };
}
