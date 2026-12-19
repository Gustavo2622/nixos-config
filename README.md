# `nix-config` — Minimal, Immutable, Encrypted NixOS Workstation Flake

Clean, fully-understood NixOS flake built for the desktop workstation (`hosts/desktop`), structured so `hosts/macbook` (`nix-darwin`) and `hosts/minipc` (self-hosted services + network monitoring) plug in cleanly afterward.

## Highlights
- **Storage & Impermanence (`hosts/desktop/disko.nix`, `impermanence.nix`):** 1 GB ESP + LUKS2 (`AES-256-XTS` / `Argon2id` / `SHA-512`, TPM2 PCR 7 auto-unlock + offline recovery passphrase) + two-tier Btrfs (`@root` blank-snapshot rollback, `@nix`, `@persist-critical`, `@persist-bulk`, `@swap`).
- **Bootloader & Kernels (`modules/nixos/boot.nix`):** `Limine` (`secureBoot` RSA-4096 + `enrollConfig` BLAKE2b-512, `timeout = 10`, collapsible submenus), `nix-cachyos-kernel` default + always-built `zen` & `vfio` specialisations.
- **Cryptography & Agility (`modules/crypto.nix`, `CRYPTO.md`):** PQ/hybrid everywhere, ≥384-bit curve / RSA-4096 signing floor (no 256-bit classical signing curves), March 2027 full-PQ milestone.
- **Hot-Editable Dotfiles (`dotfiles/`):** Linked via Home Manager `mkOutOfStoreSymlink`—edits to Hyprland, Niri, Waybar, Fuzzel, Ghostty, Zellij, Zsh, Yazi, Git, Lazygit, and plain-Lua Neovim apply immediately without `nixos-rebuild`.
- **Zero Global Project Toolchains:** Per-project `flake.nix` + `.envrc` via `direnv` + `nix-direnv`, plus shared `#latex` devShell (`use flake ~/personal/coding/nix-config#latex`).
- **Sandboxing & Virtualization:** `agent-sandbox`, `game-sandbox` / `game-sandbox-offline` (`bubblewrap` + `gamescope`), rootless Podman + Distrobox (no Docker), dynamic RX 7900 XTX VFIO passthrough (`vfio-vm`) while desktop stays on the Granite Ridge iGPU.

## Common Commands
```bash
nix fmt                                                               # Format with alejandra
nix flake check                                                       # Validate flake evaluation
nix build .#nixosConfigurations.desktop.config.system.build.toplevel  # Build system without switching
nix build .#nixosConfigurations.desktop.config.system.build.vm        # Build QEMU test VM
nh os test                                                            # Activate live (0 boot entries)
nh os switch                                                          # Permanent boot generation
```

## Migration Runbooks
- [docs/PHASE3-INSTALL.md](docs/PHASE3-INSTALL.md) — Live USB `disko` + `nixos-install` + RSA-4096 Secure Boot + TPM2 PCR 7 setup.
- [docs/PHASE4-REORG.md](docs/PHASE4-REORG.md) — Restic restore + local/app data reorganization (Anki, Zotero, browsers, services) + PQ key rotation.
