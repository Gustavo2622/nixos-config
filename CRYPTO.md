# Cryptographic Inventory & Agility Manifest (`nix-config`)

**Policy:**
1. **PQ / Hybrid everywhere** with the largest practical parameters supported by audited upstream tooling.
2. **Classical signing floor (no 256-bit curves):** Minimum **RSA-4096** or **≥384-bit curves** (`P-384`, `P-521`) wherever configurable.
3. **Target Milestone:** Full PQ signing migration (**ML-DSA / SLH-DSA**) by **March 2027**.
4. **Agility:** Shared algorithm parameters are centralized in `modules/crypto.nix`.

---

## System Cryptographic Inventory

| Layer | Component | Active Primitive / Parameters | Key Location | PQ Status | Configured In | March 2027 Upgrade Trigger |
|---|---|---|---|---|---|---|
| **Disk Encryption** | LUKS2 (`nvme0n1p2`) | `aes-xts-plain64` (512-bit key = 256-bit AES), `Argon2id`, `sha512` + AMD fTPM PCR 7 auto-unlock + offline recovery passphrase | TPM2 NV + offline MacBook/paper | **PQ-Safe** (symmetric ~128-bit Grover) | `hosts/desktop/disko.nix` | Keep; optionally add TPM2 PIN if threat model changes |
| **Memory Encryption** | AMD Ryzen 9950X3D / X870E BIOS | Hardware `TSME` (DDR5 RAM encryption) + `amd_iommu=on` | CPU hardware | **Hardware mitigation** | BIOS + `modules/nixos/vfio.nix` | Keep enabled |
| **Boot Integrity** | Limine + `sbctl` | **RSA-4096** UEFI Secure Boot keys (`PK`/`KEK`/`db`) + `enrollConfig = true` (**BLAKE2b-512** hashes of `limine.conf`, kernels, initrds) + `enableEditor = false` | `/var/lib/sbctl` (`@persist-critical`) | **Hashes PQ-Safe**; UEFI signatures RSA-4096 (UEFI spec limit) | `modules/nixos/boot.nix` | Watch UEFI Forum PQ signing specs |
| **On-Disk Rescue** | `NixOS Rescue (RAM)` | RAM-only squashfs in `/boot/rescue/`; root TTY locked (`hashedPassword = "!"`, no autologin) to protect TPM2 PCR 7; SSH-key-only | `hosts/rescue/default.nix` (public keys only) | Day-1 `ed25519` for MacBook kexec; rotate to P-521 in Phase 3 Step 5 | `hosts/rescue/default.nix`, `modules/nixos/boot.nix` | Rotate authorized keys to P-521 right after reboot, then ML-DSA by March 2027 |
| **SSH Transport (KEX)** | OpenSSH `10.3p1` | `mlkem768x25519-sha256`, `sntrup761x25519-sha512`; ciphers `aes256-gcm`, `chacha20-poly1305` | Ephemeral per session | **PQ-Hybrid** (NIST Level 3) | `modules/crypto.nix`, `modules/nixos/networking.nix` | Upgrade to ML-KEM-1024 if upstream OpenSSH adds it |
| **SSH Auth & Host Keys** | OpenSSH `10.3p1` | `ecdsa-sha2-nistp521` / `rsa-sha2-512` (4096-bit); `ed25519`/`nistp256` disabled on own hosts *(YubiKey PIV P-384/RSA-4096 optional)* | `/etc/ssh/ssh_host_*` (`@persist-critical`), `~/.ssh/` | **Classical ≥384-bit / RSA-4096** | `modules/crypto.nix`, `modules/nixos/networking.nix` | Flip to `ml-dsa` host & user keys once `draft-ietf-sshm-ml-dsa` lands in OpenSSH |
| **HTTPS / Reverse Proxy** | Caddy (`Go 1.26` + `caddy-dns/desec`) | TLS 1.3 only; `X25519MLKEM768` (upgrade to `SecP384r1MLKEM1024` as Caddy exposes Go 1.26 curve name); ACME cert `key_type p384` | `/var/lib/caddy` (`@persist-critical`) | **PQ-Hybrid KEX**, P-384 signing | `modules/crypto.nix`, `modules/services/caddy.nix` | Enable `SecP384r1MLKEM1024` + Let's Encrypt ML-DSA certs |
| **Secrets at Rest** | `sops-nix` + `age v1.3.1` | Currently X25519 (`secrets/*.yaml`); Phase 4 rotation → **`age-keygen -pq` (`mlkem768x25519`)** | `/var/lib/sops-nix/key.txt` (`@persist-critical`) | **PQ-Hybrid** (after Phase 4 rotation) | `.sops.yaml`, `modules/nixos/sops.nix` | Verify `sops` + `age` 1.3 PQ recipient support; rotate keys in Phase 4 |
| **Off-Site Backups** | Restic (BSD-2) | **AES-256-CTR** + **Poly1305-AES** + **scrypt** (client-side zero-knowledge) | Repo password on MacBook / offline | **PQ-Safe** (256-bit symmetric) | `run-phase1-backup.sh` | Keep |
| **Mesh VPN** | Tailscale (`1.98.5` in current nixpkgs; track `≥1.106`) | WireGuard (`ChaCha20-Poly1305` + `BLAKE2s`); Noise IKhfs `X25519 + ML-KEM-768` once all peers reach `v1.106+`; all services inside wrapped in PQ TLS/SSH | `/var/lib/tailscale` (`@persist-critical`) | **Mitigated via inner PQ TLS/SSH**; native ML-KEM-768 on v1.106+ | `modules/nixos/networking.nix` | Evaluate **NetBird (`ML-KEM-1024` Strict)** during miniPC phase (no Classic McEliece) |
| **DNS** | `systemd-resolved` + Browsers | DNS-over-TLS (`DNSOverTLS=opportunistic` / strict) & browser DoH over TLS 1.3 | N/A | **TLS 1.3 PQ-Hybrid** | `modules/nixos/networking.nix`, `modules/nixos/browsers.nix` | Move local recursive DoT/DoH resolver to miniPC |
| **Git Commit Signing** | Git + OpenSSH | `ecdsa-sha2-nistp521` / `rsa-4096` SSH signing | `~/.ssh/` (`@persist-critical`) | **Classical ≥384-bit / RSA-4096** | `dotfiles/git/config` | Migrate to ML-DSA SSH signing alongside OpenSSH |
