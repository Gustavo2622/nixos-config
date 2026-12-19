# Phase 3 Runbook — Clean Encrypted NixOS Install (Desktop NVMe)

> **Before wiping `/dev/nvme0n1`:** Make sure **Phase 1 backup** (`~/migration-staging/run-phase1-backup.sh`) has completed cleanly, **both** Restic repos (local MacBook mirror + Google Drive) passed `restic check`, and your recovery keys (`RESTIC_PASSWORD`, `/var/lib/sops-nix/key.txt`, `~/.ssh`) are safely on your MacBook.

---

## Step 0: Final Pre-Wipe Checklist (On Current NixOS)
1. Run the Phase 1 root backup script in a normal terminal:
   ```bash
   /home/gustavo/migration-staging/run-phase1-backup.sh
   ```
2. Copy the encrypted Restic mirror + `/var/lib/sops-nix/key.txt` + recovery passwords to your MacBook via Taildrop or `rsync` over Tailscale.
3. Push this `nix-config` repo to GitHub (the **only** repo pushed to remote) and clone a copy onto your MacBook:
   ```bash
   cd /home/gustavo/Repos/nix-config
   # Set your GitHub remote, e.g.:
   # git remote add origin git@github.com:Gustavo2622/nix-config.git
   git push -u origin main
   ```
4. Unmount the Windows read-only mount cleanly:
   ```bash
   sudo umount /tmp/win-ro
   ```
5. Flash a current `nixos-unstable` minimal (or graphical) live ISO to a USB drive.

---

## Step 1: BIOS Preparation (ASUS ROG Crosshair X870E Hero)
Reboot into UEFI/BIOS and verify:
- **TSME (Transparent Secure Memory Encryption):** Enabled (hardware DDR5 RAM encryption).
- **AMD fTPM 2.0:** Enabled.
- **AMD IOMMU / SVM:** Enabled (for VFIO + KVM).
- **Wake-on-LAN (Power On By PCI-E):** Enabled.
- **Secure Boot:** Clear keys / reset to **Setup Mode** (leave Secure Boot disabled until Step 5 below).

Boot from the NixOS live USB.

---

## Step 2: Partition, Encrypt & Format via `disko`
From the live USB root shell (`sudo -i`):

1. Connect to the internet (`nmcli` / Ethernet) and clone `nix-config`:
   ```bash
   nix-shell -p git --run "git clone https://github.com/Gustavo2622/nix-config.git /tmp/nix-config"
   ```
2. Write your **strong LUKS2 recovery passphrase** to `/tmp/luks-secret.key` (no trailing newline!) and record it offline on your MacBook:
   ```bash
   printf '%s' 'YOUR-STRONG-RECOVERY-PASSPHRASE' > /tmp/luks-secret.key
   chmod 600 /tmp/luks-secret.key
   ```
3. Run `disko` (formats `/dev/nvme0n1`: 1 GB ESP + LUKS2 AES-256-XTS/Argon2id/SHA-512 + Btrfs `@root`, `@root-blank`, `@nix`, `@persist-critical`, `@persist-bulk`, `@swap`):
   ```bash
   nix --experimental-features "nix-command flakes" run github:nix-community/disko -- \
     --mode destroy,format,mount /tmp/nix-config/hosts/desktop/disko.nix
   ```
4. Immediately shred the temporary passphrase file and verify mounts + `@root-blank`:
   ```bash
   shred -u /tmp/luks-secret.key
   findmnt /mnt /mnt/boot /mnt/nix /mnt/persist-critical /mnt/persist-bulk
   btrfs subvolume list /mnt
   ```

---

## Step 3: Stage Host Keys, Config Repo & Install NixOS
1. Copy your backed-up sops host key into `/mnt/persist-critical/var/lib/sops-nix/key.txt` (from MacBook / backup):
   ```bash
   mkdir -p /mnt/persist-critical/var/lib/sops-nix
   # scp gdel@<macbook>:.../key.txt /mnt/persist-critical/var/lib/sops-nix/key.txt
   chmod 600 /mnt/persist-critical/var/lib/sops-nix/key.txt
   ```
2. Clone `nix-config` into its final persistent location (for hot-editable `dotfiles/` symlinks):
   ```bash
   mkdir -p /mnt/persist-critical/home/gustavo/personal/coding
   cp -a /tmp/nix-config /mnt/persist-critical/home/gustavo/personal/coding/nix-config
   chown -R 1000:100 /mnt/persist-critical/home/gustavo
   ```
3. Run `nixos-install` (with `enableSecureBoot = false` during initial install so activation doesn't wait for `sbctl` keys yet):
   ```bash
   nixos-install --no-root-passwd --flake /tmp/nix-config#desktop
   ```
4. Set your user login password inside the installed system:
   ```bash
   nixos-enter --root /mnt -c 'passwd gustavo'
   ```
5. Reboot into your new system (`reboot`), unlocking LUKS2 once with your recovery passphrase.

---

## Step 4: Verify Limine Boot Menu & First Boot
- Confirm Limine displays:
  - Top-level default **`cachyos`** generation (`timeout = 10`)
  - Collapsible **Specialisations** (`zen`, `vfio`) and **Older Generations** submenus
- Log into Hyprland (or Niri) via `tuigreet` and verify `~/personal/coding/nix-config` and all 6 top-level folders exist (`work`, `business`, `personal`, `games`, `data`, `tmp`).

---

## Step 5: Generate RSA-4096 UEFI Secure Boot Keys & Enable Limine Secure Boot
Instead of `sbctl`'s RSA-2048 default, generate **RSA-4096** Secure Boot keys:

```bash
sudo mkdir -p /var/lib/sbctl/keys/{PK,KEK,db}
sudo chmod 700 /var/lib/sbctl /var/lib/sbctl/keys

for role in PK KEK db; do
  sudo openssl req -newkey rsa:4096 -nodes \
    -keyout "/var/lib/sbctl/keys/$role/$role.key" \
    -new -x509 -sha512 -days 3650 \
    -subj "/CN=Gustavo Desktop Secure Boot $role/" \
    -out "/var/lib/sbctl/keys/$role/$role.pem"
  sudo chmod 600 "/var/lib/sbctl/keys/$role/$role.key"
done

# Verify UEFI is in Setup Mode, then enroll with --microsoft (keeps ASUS X870E + RX 7900 XTX Option ROMs working)
sudo sbctl status
sudo sbctl enroll-keys --microsoft
```
*(If ASUS X870E firmware rejects RSA-4096 on PK/KEK, fall back to `sudo sbctl create-keys` and log the firmware limit in `CRYPTO.md`.)*

Now enable Secure Boot in `~/personal/coding/nix-config/hosts/desktop/default.nix`:
1. Set `enableSecureBoot = true;`
2. Run `nh os switch` (Limine computes BLAKE2b-512 of `limine.conf`, enrolls it via `enrollConfig = true`, and signs Limine EFI with your RSA-4096 `db` key).
3. Verify:
   ```bash
   sudo sbctl verify
   ```
4. Reboot, enable **Secure Boot** in BIOS, and confirm boot succeeds cleanly (`sbctl status` → Secure Boot Enabled).

---

## Step 6: Enroll TPM2 (PCR 7) Auto-Unlock for Seamless Wake-on-LAN
Once Secure Boot is active:
```bash
sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/nvme0n1p2
sudo cryptsetup luksDump /dev/nvme0n1p2 | grep -A5 Tokens
```
Reboot and confirm:
1. Disk unlocks automatically via AMD fTPM PCR 7 straight to `tuigreet` (zero prompt; Wake-on-LAN ready!).
2. Your offline recovery passphrase remains intact in LUKS2 keyslot 0 if a BIOS update ever shifts PCR 7.
