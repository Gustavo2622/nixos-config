# Phase 4 Runbook — Data Restore, App Data Reorganization & PQ Key Rotation

Run after Phase 3 first boot + Secure Boot + TPM2 PCR 7 are verified.

---

## Step 1: Restore Data from Encrypted Restic Snapshot
Pull your encrypted Restic repo from your MacBook over Tailscale (fastest!) or directly from Google Drive (`rclone:gdrive:nixos-migration-restic`):

```bash
# Example: restore into ~/tmp/restore first (non-destructive staging!)
mkdir -p ~/tmp/restore
nix shell nixpkgs#restic --command restic -r /path/to/migration-backup-restic restore latest --target ~/tmp/restore
```

Map restored files cleanly into your **new 6-folder `$HOME` layout**:

| Source in Restore | New Destination |
|---|---|
| `Repos/{easycrypt,formosa-*,Mayo,secsynthesis,secsynthesis.git,Cleene}` | `~/work/repos/` |
| `Documents/RWC-2026-*.pdf` | `~/work/admin/` |
| `Documents/Comprovativo*Nov2025*` / `*Dez2025*` | `~/business/2025/` (and create `~/business/2026/`) |
| `Repos/AoC` | `~/personal/coding/AoC` |
| `Repos/Notes` | `~/personal/notes/` (Obsidian vault) |
| `Documents/MuseScore4` + `migration-staging/windows-personal/music/*` | `~/personal/music/` |
| `Downloads/*.pdf` (`SetsLogicAndComputation.pdf`, `Sonntag.pdf`, `EssaisI.pdf`, etc.) | `~/personal/reading/` |
| `Documents/FotoAutoRosto.jpg` | `~/personal/admin/` |
| `migration-staging/windows-personal/screenshots/*` | `~/personal/media/screenshots/` |
| `migration-staging/windows-personal/game-art/*` | `~/personal/media/game-art/` |
| `migration-staging/windows-personal/game-osts/*` | `~/personal/media/game-osts/` |
| `migration-staging/windows-saves/*` | `~/games/saves/` |
| `migration-staging/windows-games-list.md` | `~/games/manifests/` |
| `.local/share/Anki2/*` | `~/data/anki/` *(already targeted by `ANKI_BASE=$HOME/data/anki`)* |
| `Zotero/*` | `~/data/zotero/` |
| `.zotero/*` | `~/.zotero/` |
| `.ssh/*` (temporarily until Step 4 key rotation) | `~/.ssh/` (`chmod 700 ~/.ssh && chmod 600 ~/.ssh/id_*`) |
| `.local/share/atuin`, `.config/obsidian`, `.config/syncthing` | Same XDG paths (persisted in `@persist-critical`) |

*(Keep `migration-staging/browsers/bookmarks-brave-cold-archive.html` strictly inside the encrypted Restic archive—do NOT import into Firefox.)*

---

## Step 2: Application Data Reorganization (Anki, Zotero, Obsidian, Browsers, Games)

### A. Anki (`~/data/anki`, currently ~4.7 GB)
1. Launch `anki` (opens `~/data/anki` automatically via `ANKI_BASE`).
2. Run **Tools → Check Database** and **Tools → Check Media** to identify & purge unused media files (often reclaims gigabytes).
3. Review old auto-backups under `~/data/anki/<Profile>/backups/` and tidy deck hierarchy by pursuit (`Work`, `Languages`, `Music`, etc.).

### B. Zotero (`~/data/zotero`, currently ~3.3 GB)
1. Launch `zotero` → **Settings → Advanced → Files and Folders → Data Directory Location → Custom → `/home/gustavo/data/zotero`**.
2. Import **Justin Hsu (2017)** — *Probabilistic Couplings for Probabilistic Reasoning* (`arXiv:1710.09951`) directly from `~/tmp/restore/.../migration-staging/zotero-inbox/Hsu2017_Probabilistic_Couplings.pdf`.
3. Reorganize collections to mirror your `work/` (crypto/PQC/formal verification) vs `personal/` pursuits, merge duplicates via **Duplicate Items**, and clean up orphaned attachments.

### C. Obsidian (`~/personal/notes`)
1. Open Vault → `/home/gustavo/personal/notes`.
2. Review the 12 dirty/deleted note files carried over from `Repos/Notes` and commit cleanly locally.

### D. Firefox & Linkding
1. Open Firefox → **Bookmarks → Manage Bookmarks → Import Bookmarks from HTML** → select `migration-staging/browsers/bookmarks-active.html` (the clean 7-link curated list).
2. Configure **Multi-Account Containers** (`Work`, `Business`, `Personal`).
3. Sign into the Bitwarden extension pointed at `https://vault.gxdelerue.dedyn.io`.

### E. Games & DualShock 4
1. Pair your PS4 DualShock 4 via USB or `blueman-manager` (Bluetooth).
2. Open **Heroic Games Launcher (Sandboxed)** from `fuzzel`; set default install path to `~/games/library`.
3. For offline/untrusted single-player games, set Heroic's **Wrapper Command** to `game-sandbox-offline` (`--unshare-net` zero-network isolation).

### F. Wacom Cintiq 16 (First Plug-In)
1. Plug in the Cintiq 16 (USB + HDMI/DP) and check its exact connector name:
   - Hyprland: `hyprctl monitors` (and verify pen detection via `libwacom-list-local-devices`)
   - Niri: `niri msg outputs`
2. Lock 1:1 pen-to-display mapping (hot-editable, zero rebuild!):
   - Uncomment `output = <OUTPUT>` under `input { tablet { ... } }` in `dotfiles/hypr/hyprland.conf`.
   - Uncomment `map-to-output "<OUTPUT>"` under `input { tablet { ... } }` in `dotfiles/niri/config.kdl`.
   - Set `<OUTPUT>` in `dotfiles/wacom-output` (symlinked to `~/.config/wacom-output`) for the `Super+Shift+T` display toggle.
3. Test-drive `rnote`, `xournalpp`, `krita`, `mypaint`, `inkscape`, `ipe`, `blender` (ROCm/HIP), and `gimp`, then remove whichever ones you don't want from `modules/home/default.nix`.

### G. Multi-Provider Email Aggregator & 100% Local AI PDF Archiving
All email & PDF processing stays strictly on your machine (zero cloud AI):
1. **Proton Mail Bridge:** Run `protonmail-bridge --cli`, sign into `gxdelerue@proton.me`, note the local IMAP/SMTP password (`127.0.0.1:1143` / `1025`), and store it in your keyring (`secret-tool store --label="Proton Bridge" service protonmail-bridge user gxdelerue@proton.me`).
2. **Unified Local Maildir (`mbsync` + `notmuch` + `aerc` + `Thunderbird`):**
   - Store App Passwords / IMAP credentials for Gmail, Work, and Academic in `gnome-keyring` via `secret-tool`.
   - Uncomment the 4 account blocks in `dotfiles/mail/isyncrc`, then run:
     ```bash
     mkdir -p ~/data/mail/{proton,gmail,work,academic}
     mbsync -a && notmuch new
     ```
   - Open `Thunderbird` (GUI unified inbox across all 4 accounts) and/or configure `~/.config/aerc/accounts.conf` (`notmuch://~/data/mail`) for blazing-fast TUI search & reading.
3. **Automatic PDF Attachment Pulling (Paperless-ngx):**
   - In Paperless-ngx (`https://papers.gxdelerue.dedyn.io` → **Settings → Mail**), add Mail Accounts for Proton (`127.0.0.1:1143`), Gmail, Work, and Academic IMAP.
   - Add **Mail Rules** to pull PDF attachments (e.g., matching invoices/receipts/faturas/comprovativos or a dedicated `Archive/Invoices` folder) and automatically assign the tag **`paperless-gpt`**.
4. **100% Local Ollama AI Triage with Manual Review (`paperless-gpt`):**
   - Pull a local model on your RX 7900 XTX: `ollama pull qwen2.5:14b`.
   - Generate a Paperless API token in Paperless-ngx → **My Profile → Auth Token**, and add `paperless_gpt_env` (`PAPERLESS_API_TOKEN=<token>`) to `secrets/server.yaml` via `sops`.
   - In `modules/services/paperless-gpt.nix`, uncomment `environmentFiles` and flip `autoStart = true`, then `nh os switch`.
   - Visit **`https://papers-ai.gxdelerue.dedyn.io`** to **review, edit, and approve** AI-suggested titles, vendors, dates, and tags (`business/2026`, `work`, `personal`) before anything is written to Paperless-ngx.

---

## Step 3: Restore Self-Hosted Service State
Stop the freshly started empty services, copy restored state into `/persist-critical/var/lib/*`, and restore Postgres:

```bash
# 1. Restore SQLite / file-backed services (stop -> rsync -> fix ownership -> start)
for svc in vaultwarden forgejo paperless-web paperless-scheduler paperless-consumer paperless-task-queue linkding uptime-kuma ntfy-sh podman-wallabag; do
  sudo systemctl stop "$svc" || true
done

# Copy restored dirs from ~/tmp/restore/.../migration-staging/nixos-services/ to /var/lib/
# (vaultwarden, forgejo, paperless, linkding, wallabag, cleene, tailscale, private/uptime-kuma, private/ntfy-sh)

# 2. Restore PostgreSQL logical dump
sudo -u postgres psql -f ~/tmp/restore/.../migration-staging/nixos-services/pg_dumpall.sql

# 3. Rebuild Cleene container on Podman (zero Docker!)
sudo podman build -t localhost/cleene ~/work/repos/Cleene
sudo systemctl start podman-cleene

# 4. Restart all services & verify Caddy subdomains
sudo systemctl restart vaultwarden forgejo paperless-web linkding miniflux uptime-kuma ntfy-sh podman-wallabag caddy
```

Verify Tailscale (`tailscale status` & version check) and confirm `https://vault.gxdelerue.dedyn.io`, `forgejo.`, `papers.`, `links.`, `rss.`, `read.`, `search.`, `ntfy.`, `uptime.`, `atuin.` all serve valid P-384 TLS 1.3 certs.

---

## Step 4: PQ Crypto Rotation & `CRYPTO.md` Audit
1. **Rotate classical 256-bit SSH keys on BOTH Desktop and MacBook to P-521 / RSA-4096 (retiring `ed25519`):**
   ```bash
   # On Desktop:
   ssh-keygen -t ecdsa -b 521 -f ~/.ssh/id_ecdsa_p521 -C "gustavo@desktop"
   # On MacBook:
   ssh-keygen -t ecdsa -b 521 -f ~/.ssh/id_ecdsa_p521 -C "gustavo@macbook"
   # (Optionally also generate RSA-4096 or provision YubiKey PIV P-384/RSA-4096)
   ```
   - Add the new public keys to **GitHub**, **Forgejo**, desktop `~/.ssh/authorized_keys`, **`hosts/rescue/default.nix`** (`authorizedKeys`), and any other remote servers you access.
   - Configure Git SSH signing in `dotfiles/git/config` (`user.signingkey = ~/.ssh/id_ecdsa_p521.pub`).
   - Verify logins work everywhere with the new P-521 keys, then **revoke & remove** the old `ed25519` keys from GitHub, Forgejo, `hosts/rescue/default.nix`, `authorized_keys`, and remote servers.
2. **Rotate `sops-nix` keys to PQ-hybrid `age` (`age v1.3.1` `mlkem768x25519`):**
   ```bash
   age-keygen -pq -o /tmp/new-host-age.txt      # -> move to /var/lib/sops-nix/key.txt (chmod 600)
   age-keygen -pq -o /tmp/new-personal-age.txt  # -> store safely on MacBook / offline
   # Update public recipients in .sops.yaml, then re-encrypt:
   sops updatekeys secrets/server.yaml secrets/secrets.yaml
   ```
   *(Verify `sops` version in nixpkgs supports `age1pq1...` recipients before replacing the old X25519 key; keep old key until `nh os switch` decrypts cleanly!)*
3. **Verify cryptographic posture against `CRYPTO.md`:**
   - `ssh -vv localhost` → confirm `mlkem768x25519-sha256` KEX + `ecdsa-sha2-nistp521` host key.
   - `openssl s_client -connect vault.gxdelerue.dedyn.io:443 -tls1_3` → confirm TLS 1.3, P-384 cert, PQ hybrid group.
   - `sudo sbctl status && sudo sbctl verify` → confirm Secure Boot active & Limine signed/enrolled.

---

## Step 5: Final End-to-End Verification
- **Impermanence reboot test:** Create `/tmp-test-file` in `/` (`sudo touch /should-vanish`) and `touch ~/personal/should-survive`, reboot → verify `/should-vanish` is gone (visible only in `old_roots/`), while `~/personal/should-survive` and all services survive.
- **Compositors & capture:** Test both **Hyprland** and **Niri** from `tuigreet`, `Super+D` (`fuzzel`), `Super+R` (`screen-record region`), and `Super+S` screenshot.
- **Sandboxes & VFIO:** Test `agent-sandbox --offline ls ~` (must NOT see `~/work` or `~/.ssh`!), `game-sandbox-offline`, `vfio-vm status`, and `nix develop ~/personal/coding/nix-config#latex`.
- **Clean up:** Delete `~/tmp/restore` once every service and file is verified!
