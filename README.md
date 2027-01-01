# CSI Remote ID Reset Toolkit

Clean IT-admin scripts by **Cyber Space Infocom** to resolve **duplicate remote support IDs** after cloning Windows or Linux disk images — without formatting the PC.

All scripts use **official vendor configuration & service resets**, automatically back up replaced config files before clearing them, and **never** spoof MAC addresses or hardware IDs.

## Supported Platforms & Clients

| Platform | Files | Supported Clients |
| :--- | :--- | :--- |
| **Windows** | `Reset-Remote-IDs-Windows.bat` + `reset-remote-ids-windows.ps1` | AnyDesk, RustDesk, UltraViewer, TeamViewer |
| **Linux** | `reset-remote-ids-linux.sh` | AnyDesk, RustDesk, TeamViewer + `/etc/machine-id` |

---

## Usage

### Windows (Interactive Menu)
1. Download `Reset-Remote-IDs-Windows.bat` and `reset-remote-ids-windows.ps1` into the same folder on the cloned Windows PC.
2. Double-click **`Reset-Remote-IDs-Windows.bat`** (automatically requests Administrator privileges).
3. Choose an individual client (`1`–`4`) or **`5` (ALL Installed)**.

### Windows (Unattended / CLI Flags)
```powershell
# Reset all installed remote clients without prompts
.\Reset-Remote-IDs-Windows.bat -All

# Reset specific clients only
.\Reset-Remote-IDs-Windows.bat -AnyDesk -RustDesk

# Reset all and assign a unique Computer Name
.\Reset-Remote-IDs-Windows.bat -All -NewComputerName "OFFICE-PC-02"
```
Backups are stored in `C:\ProgramData\RemoteIDReset-Backups\<timestamp>\`.

---

### Linux (Interactive Menu)
```bash
chmod +x reset-remote-ids-linux.sh
sudo ./reset-remote-ids-linux.sh
```

### Linux (Unattended / CLI Flags)
```bash
# Reset all installed clients + /etc/machine-id
sudo ./reset-remote-ids-linux.sh --all

# Reset specific clients only
sudo ./reset-remote-ids-linux.sh --anydesk --rustdesk

# Quick download & run directly from GitHub
curl -fsSL https://raw.githubusercontent.com/cyberspaceinfocom/csi-remote-id-reset/main/reset-remote-ids-linux.sh -o /tmp/reset-remote-ids.sh && sudo bash /tmp/reset-remote-ids.sh --all
```
Backups are stored in `/var/backups/remote-id-reset/<timestamp>/`.

---

## What Gets Preserved vs Reset
- **AnyDesk:** Resets `service.conf` only — preserves `user.conf` (favorites & UI settings).
- **RustDesk:** Resets `RustDesk.toml` only — preserves `RustDesk2.toml` (custom relay/ID server settings) and `peers.toml`.
- **UltraViewer (Windows):** Clears cached ID/config data and optionally helps assign a unique PC hostname.
- **TeamViewer:** Clears cached `ClientID` / `global.conf` config data cleanly.

## Golden Image Best Practices (Prevent Duplicate IDs on Future Clones)
- **Windows:** Install remote support clients *after* deployment, or run `C:\Windows\System32\Sysprep\sysprep.exe /generalize /oobe /shutdown` before capturing the master image.
- **Linux:** Clear `/etc/machine-id` (`sudo truncate -s 0 /etc/machine-id`) and remove `/etc/anydesk/service.conf`, `RustDesk.toml`, and `/etc/teamviewer/global.conf` right before capturing the image.
