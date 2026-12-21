# Phase 3 Runbook — Clean Single-Pass Encrypted NixOS Install via `kexec` (No USB Required)

> **Before wiping `/dev/nvme0n1`:** Make sure **Phase 1 backup** (`~/migration-staging/run-phase1-backup.sh`) has completed cleanly, **both** Restic repos (local MacBook mirror + Google Drive) passed `restic check`, and your recovery keys (`RESTIC_PASSWORD`, `/var/lib/sops-nix/key.txt`, `~/.ssh`) are safely on your MacBook.
>
> **Note:** Leave the **Wacom Cintiq 16** unplugged during install — we calibrate and verify its output mapping in Phase 4 after the first reboot.

---

## Step 0: Final Pre-Wipe Checklist (On Current NixOS)
1. Run the Phase 1 root backup script in a normal terminal:
   ```bash
   /home/gustavo/migration-staging/run-phase1-backup.sh
   ```
2. Copy the encrypted Restic mirror (`/home/gustavo/migration-backup-restic`) + `/var/lib/sops-nix/key.txt` + recovery passphrases to your MacBook via Taildrop or `rsync` over Tailscale.
3. Push this `nix-config` repo to a clean orphan branch (`immutable-v2`) on GitHub (the **only** repo pushed to remote) and clone that branch onto your MacBook:
   ```bash
   cd /home/gustavo/Repos/nix-config
   git branch -m main immutable-v2
   git remote add origin git@github.com:Gustavo2622/nixos-config.git
   git push -u origin immutable-v2
   ```
   On MacBook:
   ```bash
   git clone --single-branch -b immutable-v2 git@github.com:Gustavo2622/nixos-config.git ~/Desktop/nix-config
   ```
4. Unmount the Windows read-only mount cleanly:
   ```bash
   sudo umount /tmp/win-ro
   ```
5. Record your desktop's wired LAN IP (`ip -4 addr show eno1`) and build our self-contained **`kexec` RAM installer** directly from this flake into `/tmp/kexec-installer`:
   ```bash
   cd /home/gustavo/Repos/nix-config
   nix build .#nixosConfigurations.rescue.config.system.build.kexecTree -o /tmp/kexec-installer
   ```
   *(Already includes your SSH public keys, `disko`, `btrfs-progs`, `cryptsetup`, `efibootmgr`, `sbctl`, `git`, `restic`, and wired Ethernet DHCP + mDNS.)*

---

## Step 1: BIOS Preparation (ASUS ROG Crosshair X870E Hero)
Reboot once into UEFI/BIOS (before running `kexec`) and verify:
- **TSME (Transparent Secure Memory Encryption):** Enabled (hardware DDR5 RAM encryption).
- **AMD fTPM 2.0:** Enabled.
- **AMD IOMMU / SVM:** Enabled (for VFIO + KVM).
- **Wake-on-LAN (Power On By PCI-E):** Enabled.
- **Secure Boot:** Clear keys / reset to **Setup Mode** and leave **Disabled** until Step 5 (`kexec` requires Secure Boot off to load the unsigned RAM installer kernel).
- **Network Stack / IPv4 PXE Support:** Enabled (cheap insurance — lets your MacBook PXE-boot the desktop over Ethernet if the ESP ever fails).

Boot back into your current NixOS one final time.

---

## Step 2: `kexec` into RAM Installer (Local Shell on Main Monitor + SSH from MacBook)
1. On the desktop (normal terminal), build our interactive `kexec-installer` (ephemeral RAM-only; auto-logs in as `root` on your main monitor with `amdgpu` + `ath12k_wifi7`, while keeping the permanent on-disk `/boot/rescue/` entry locked):
   ```bash
   cd /home/gustavo/Repos/nix-config
   KEXEC_DIR=$(nix build --no-link --print-out-paths .#nixosConfigurations.kexec-installer.config.system.build.kexecTree)
   echo "KEXEC_DIR=$KEXEC_DIR"
   ```
2. **If using Wi-Fi** (no Ethernet cable plugged in), bundle your existing NetworkManager Wi-Fi profile into an **ephemeral `/tmp` cpio overlay** (never stored in git, `/nix/store`, or `/boot`) and trigger a clean **`systemctl kexec`** (so `amdgpu` resets cleanly and brings up your monitor!):
   ```bash
   mkdir -p /tmp/wifi-overlay/nm-connections
   cp /home/gustavo/migration-staging/nixos-services/nm-connections/Vodafone-5BBF5D.nmconnection /tmp/wifi-overlay/nm-connections/
   chmod 600 /tmp/wifi-overlay/nm-connections/*.nmconnection
   (cd /tmp/wifi-overlay && find nm-connections | nix shell nixpkgs#cpio -c cpio -o -H newc) > /tmp/wifi.cpio
   cat /tmp/wifi.cpio "$KEXEC_DIR/initrd.gz" > /tmp/initrd-wifi.gz
   CMDLINE=$(sed -n 's/.*--command-line "\(.*\)"/\1/p' "$KEXEC_DIR/kexec-boot")
   sudo nix shell nixpkgs#kexec-tools -c kexec --load "$KEXEC_DIR/bzImage" --initrd=/tmp/initrd-wifi.gz --command-line "$CMDLINE"
   sudo systemctl kexec
   ```
   *(If plugged into wired Ethernet instead, load with `kexec --load "$KEXEC_DIR/bzImage" --initrd="$KEXEC_DIR/initrd.gz" --command-line "$CMDLINE"` then `sudo systemctl kexec`.)*
3. On the **main desktop monitor**, you'll see the full boot log and drop straight into a **`root@nixos-rescue`** shell!
   - Check your IP right on screen: `ip -4 addr` (or connect to Wi-Fi interactively via `nmtui` if needed).
   - You can run Steps 3–4 **directly on the desktop**, or SSH in from your **MacBook** using the IP shown on screen:
     ```bash
     ssh root@<desktop-ip>
     # (or ssh root@nixos-rescue.local)
     ```
4. Verify `/dev/nvme0n1` is completely unmounted and we are running 100% from RAM:
   ```bash
   findmnt /
   lsblk /dev/nvme0n1
   ```

---

## Step 3: Partition, Encrypt & Format via `disko` (From `kexec` RAM SSH Session)
1. From a **second terminal on your MacBook**, copy `nix-config` straight into RAM (works even if the GitHub repo is private):
   ```bash
   scp -r ~/Desktop/nix-config root@nixos-rescue.local:/tmp/nix-config
   ```
   *(Or if public: `git clone --single-branch -b immutable-v2 https://github.com/Gustavo2622/nixos-config.git /tmp/nix-config` inside `ssh root@nixos-rescue.local`.)*
2. Write your **strong LUKS2 recovery passphrase** to `/tmp/luks-secret.key` (no trailing newline!) and record it offline on your MacBook:
   ```bash
   printf '%s' 'YOUR-STRONG-RECOVERY-PASSPHRASE' > /tmp/luks-secret.key
   chmod 600 /tmp/luks-secret.key
   ```
3. Run `disko` (formats `/dev/nvme0n1`: **2 GB ESP** + LUKS2 AES-256-XTS/Argon2id/SHA-512 + Btrfs `@root`, `@root-blank`, `@nix`, `@persist-critical`, `@persist-bulk`, `@swap`):
   ```bash
   disko --mode destroy,format,mount /tmp/nix-config/hosts/desktop/disko.nix
   ```
4. Immediately shred the temporary passphrase file and verify mounts + `@root-blank`:
   ```bash
   shred -u /tmp/luks-secret.key
   findmnt -R /mnt
   btrfs subvolume list /mnt
   ```

---

## Step 4: Stage Host Keys, Install NixOS & Run In-RAM Pre-Reboot Gate
1. Copy your backed-up sops host key from your MacBook into `/mnt/persist-critical/var/lib/sops-nix/key.txt`:
   ```bash
   mkdir -p /mnt/persist-critical/var/lib/sops-nix
   # From a second terminal on your MacBook:
   # scp ~/Desktop/sops-host-key.txt root@nixos-rescue.local:/mnt/persist-critical/var/lib/sops-nix/key.txt
   chmod 600 /mnt/persist-critical/var/lib/sops-nix/key.txt
   ```
2. Copy `nix-config` and your Wi-Fi profile into their final persistent locations (so hot-editable `dotfiles/` symlinks AND Wi-Fi both work on first boot!):
   ```bash
   mkdir -p /mnt/persist-critical/home/gustavo/personal/coding /mnt/persist-critical/etc/NetworkManager/system-connections
   cp -a /tmp/nix-config /mnt/persist-critical/home/gustavo/personal/coding/nix-config
   chown -R 1000:100 /mnt/persist-critical/home/gustavo
   cp -f /etc/NetworkManager/system-connections/*.nmconnection /mnt/persist-critical/etc/NetworkManager/system-connections/ 2>/dev/null || true
   chmod 700 /mnt/persist-critical/etc/NetworkManager/system-connections
   chmod 600 /mnt/persist-critical/etc/NetworkManager/system-connections/*.nmconnection 2>/dev/null || true
   ```
3. Run `nixos-install` (with `enableSecureBoot = false` during initial install so activation doesn't wait for `sbctl` keys yet):
   ```bash
   nixos-install --no-root-passwd --flake /tmp/nix-config#desktop
   ```
4. Set your user login password inside the installed system:
   ```bash
   nixos-enter --root /mnt -c 'passwd gustavo'
   ```
5. **CRITICAL — In-RAM Pre-Reboot Verification Gate** (still inside `kexec`; fix anything here before rebooting!):
   ```bash
   # Verify Limine EFI binary, config, and built-in RAM Rescue files exist on the 2 GB ESP
   ls -lh /mnt/boot/efi/limine/BOOTX64.EFI /mnt/boot/limine/limine.conf /mnt/boot/rescue/bzImage /mnt/boot/rescue/initrd
   # Inspect generated limine.conf (confirm NixOS cachyos, zen, vfio, and NixOS Rescue (RAM) entries)
   cat /mnt/boot/limine/limine.conf
   # Verify UEFI NVRAM boot entry points to \efi\limine\BOOTX64.EFI on /dev/nvme0n1p1
   efibootmgr -v
   # Verify LUKS2 header & Btrfs @root-blank snapshot
   cryptsetup luksDump /dev/nvme0n1p2 | head -n 30
   ```
   Only once all four checks look clean:
   ```bash
   reboot
   ```

---

## Step 5: Verify First Boot, Limine Menu & SSH Policy
- At Limine (`timeout = 10`), confirm you see:
  - Top-level default **`cachyos`** generation
  - Collapsible **Specialisations** (`zen`, `vfio`) and **Older Generations**
  - **`NixOS Rescue (RAM)`** permanent zero-USB recovery entry *(SSH-key-only; locked TTY to protect TPM2 PCR 7)*
- Unlock LUKS2 once with your recovery passphrase and log into Hyprland (or Niri) via `tuigreet`.
- Verify `~/personal/coding/nix-config` and all 6 top-level folders exist (`work`, `business`, `personal`, `games`, `data`, `tmp`).
- **MacBook SSH key upgrade:** Because the installed desktop enforces `ecdsa-sha2-nistp521` / `nistp384` / `rsa-sha2-512` (no 256-bit `ed25519`), generate a P-521 key on your MacBook (`ssh-keygen -t ecdsa -b 521`) and add its `.pub` to `~/.ssh/authorized_keys` (and `hosts/rescue/default.nix`) so you can retire the legacy `ed25519` keys.

---

## Step 6: Generate RSA-4096 UEFI Secure Boot Keys & Enable Limine Secure Boot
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

## Step 7: Enroll TPM2 (PCR 7) Auto-Unlock for Seamless Wake-on-LAN
Once Secure Boot is active:
```bash
sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 /dev/nvme0n1p2
sudo cryptsetup luksDump /dev/nvme0n1p2 | grep -A5 Tokens
```
Reboot and confirm:
1. Disk unlocks automatically via AMD fTPM PCR 7 straight to `tuigreet` (zero prompt; Wake-on-LAN ready!).
2. Your offline recovery passphrase remains intact in LUKS2 keyslot 0 if a BIOS update ever shifts PCR 7.

---

## Emergency Recovery Playbook (Zero USB Needed)
1. **Broken NixOS generation / LUKS / impermanence:** Pick **`NixOS Rescue (RAM)`** in Limine → read IP on screen (or `nixos-rescue.local`) → `ssh root@nixos-rescue.local` from your MacBook → `cryptsetup open /dev/nvme0n1p2 cryptroot` → repair or `nixos-enter`.
2. **Broken ESP / Limine won't even load (MacBook PXE fallback):**
   On your MacBook (same Ethernet LAN), serve our `rescue` netboot image via `pixiecore` (or `nix run nixpkgs#pixiecore`):
   ```bash
   # Build on MacBook (or reuse the bzImage/initrd exported from nix-config):
   # sudo pixiecore boot <bzImage> <initrd> --cmdline "init=<rescue-toplevel>/init loglevel=4"
   ```
   Press **F8** on the desktop at POST → select **UEFI: IPv4 Intel I226-V (`eno1`)** → boots the exact same `nixos-rescue` RAM environment over Ethernet.
