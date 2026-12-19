# Nix daemon, nh, garbage collection, binary caches, and non-Nix binary compatibility (zero pollution)
{
  lib,
  pkgs,
  hostConfig,
  ...
}: {
  nixpkgs.config = {
    allowUnfree = true;
    # Required by pkgs.zotero until upstream Zotero rebases off Firefox ESR 140
    permittedInsecurePackages = [
      "firefox-esr-140-bin-unwrapped-140.17.0esr"
    ];
  };

  nix = {
    package = pkgs.nixVersions.latest;
    settings = {
      experimental-features = ["nix-command" "flakes"];
      auto-optimise-store = true;
      # Both allowed-users (connection gate) and trusted-users (privilege gate) must include forgejo-runner
      allowed-users = [hostConfig.username "forgejo-runner" "root"];
      trusted-users = ["root" "@wheel" "forgejo-runner"];

      substituters = lib.mkAfter [
        "https://cache.nixos.org"
        "https://cache.lantian.pub/lantian"
        "https://nix-community.cachix.org"
      ];
      trusted-public-keys = lib.mkAfter [
        "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
    };
  };

  programs = {
    nh = {
      enable = true;
      flake = hostConfig.configDir;
      clean = {
        enable = true;
        extraArgs = "--keep 5 --keep-since 7d";
      };
    };

    # Non-Nix binary compatibility without polluting $HOME or /usr
    nix-ld = {
      enable = true;
      libraries = with pkgs; [
        stdenv.cc.cc
        zlib
        openssl
        curl
        libGL
        libx11
        wayland
        libxkbcommon
      ];
    };

    appimage = {
      enable = true;
      binfmt = true;
    };
  };

  services.envfs.enable = true;

  environment.systemPackages = with pkgs; [
    steam-run
    git
    ripgrep
    fd
    jq
    moreutils
    udisks2
    wget
    curl
    ethtool
    pciutils
    usbutils
  ];
}
