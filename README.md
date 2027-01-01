# CSI Post-Clone & Master Golden Image Toolkit

All-in-One interactive IT-admin setup package by **Cyber Space Infocom** for **Windows** and **Linux** PCs.

Designed for two real-world cloning workflows:
1. **Post-Clone Fix (Cloned PC):** Fix duplicate remote desktop & OS IDs on already-cloned machines — **without formatting the PC**.
2. **Master Golden Image Prep (Pre-Clone):** Generalize a master Windows or Linux PC right before capturing a disk image (Acronis / Macrium / Clonezilla / dd) so every cloned machine boots with 100% unique IDs automatically.

All resets use **official vendor methods**, create automatic timestamped backups before modifying configs, and **never** spoof MAC addresses or hardware IDs.

---

## Package Structure

```text
csi-remote-id-reset/
├── windows/
│   ├── CSI-PostClone-Setup.bat       # Double-click launcher (auto-UAC -> Native Windows GUI)
│   └── CSI-PostClone-Toolkit.ps1     # Full interactive GUI (Post-Clone, Golden Image Prep & Audit)
├── linux/
│   └── csi-postclone-linux.sh        # Interactive Terminal TUI (whiptail checkboxes + fallback menu)
├── Reset-Remote-IDs-Windows.bat      # Quick CLI / unattended wrapper (Windows)
├── reset-remote-ids-windows.ps1      # CLI / menu script (Windows)
└── reset-remote-ids-linux.sh         # CLI / unattended script (Linux)
```

---

## 1. Windows — Interactive GUI Setup (Zero Command Line Needed)

1. Download the repo (**Code → Download ZIP**) and extract it.
2. Open the **`windows`** folder and double-click **`CSI-PostClone-Setup.bat`**.
3. Click **Yes** on the Administrator prompt — the **CSI Post-Clone & Master Golden Image Toolkit** window opens automatically.

### What You Can Select in the Windows GUI:
- **Tab 1 — Post-Clone Fix (Cloned PC):**
  - **Remote Support IDs:** AnyDesk (`service.conf`, keeps favorites), RustDesk (`RustDesk.toml`, keeps relay config), UltraViewer, TeamViewer
  - **Windows System & Network:** WSUS / Windows Update Client ID (`SusClientId`), Tailscale / ZeroTier VPN identity, DHCP IP & DNS refresh, optional Credential Manager cleanup
  - **Rename Computer:** Type a new unique hostname with optional auto-restart
  - **System Audit Button:** Instantly view current Computer Name, IPv4, MachineGuid, WSUS ID, AnyDesk ID, RustDesk ID, UltraViewer & TeamViewer status
- **Tab 2 — Master Golden Image Prep (Pre-Clone):**
  - Stops & clears all remote support IDs, WSUS ID, VPN identities, saved credentials, and Windows temp/update caches
  - Optional 1-click launch of official **Microsoft Sysprep (`/generalize /oobe /shutdown`)** before capturing the master image

Backups are saved automatically in `C:\ProgramData\CSI-PostClone-Backups\<timestamp>\`.

---

## 2. Linux — Interactive Terminal Setup (Checkbox Menu)

Run in Terminal on any Ubuntu / Linux Mint / Debian / Fedora / Arch machine:
```bash
chmod +x linux/csi-postclone-linux.sh
sudo ./linux/csi-postclone-linux.sh
```

Or run directly from GitHub on any cloned Linux PC:
```bash
curl -fsSL https://raw.githubusercontent.com/cyberspaceinfocom/csi-remote-id-reset/main/linux/csi-postclone-linux.sh -o /tmp/csi-postclone.sh && sudo bash /tmp/csi-postclone.sh
```

### Interactive Modes in Linux Setup:
1. **Post-Clone Fix (Interactive Checklist — toggle with Space, run with Enter):**
   - Reset `/etc/machine-id` & D-Bus ID *(fixes duplicate DHCP IP addresses!)*
   - Change Hostname (`/etc/hostname` & `/etc/hosts`)
   - Reset **AnyDesk** ID *(preserves `user.conf`)*
   - Reset **RustDesk** ID *(preserves `RustDesk2.toml` & `peers.toml`)*
   - Reset **TeamViewer** cloned config
   - Regenerate **SSH Server Host Keys** (`/etc/ssh/ssh_host_*`)
   - Reset **Tailscale / ZeroTier** VPN identities
   - Unlock **MAC-bound NetworkManager profiles**
   - Refresh **DHCP / Network**
2. **Master Golden Image Prep (Pre-Clone):**
   - Cleans all remote IDs, VPN identities, SSH host keys, MAC locks, truncates `/etc/machine-id` (auto-regenerates fresh on next boot), cleans `apt` & `/tmp`, and offers **Power Off** for disk imaging.
3. **System Identity Audit (Read-Only):**
   - Shows Hostname, `machine-id`, IP addresses, AnyDesk ID, RustDesk ID, TeamViewer status, and SSH key count.

Backups are saved automatically in `/var/backups/csi-postclone/<timestamp>/`.

---

## Quick Unattended CLI Mode (Optional for Automation / RMM)
- **Windows:** `.\Reset-Remote-IDs-Windows.bat -All -NewComputerName "OFFICE-PC-02"`
- **Linux:** `sudo ./reset-remote-ids-linux.sh --all`
