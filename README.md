# Post-Clone Remote Desktop ID Reset Toolkit

Clean IT-admin scripts to resolve **duplicate remote support IDs** after cloning Windows or Linux disk images — without formatting the PC.

All scripts use **official vendor configuration & service resets** (backing up old configs first) and never spoof MAC addresses or hardware IDs.

## Files Included

| Platform | File | Supported Clients |
| :--- | :--- | :--- |
| **Windows** | `Reset-Remote-IDs-Windows.bat` (launcher) + `reset-remote-ids-windows.ps1` | AnyDesk, RustDesk, UltraViewer, TeamViewer |
| **Linux** | `reset-remote-ids-linux.sh` | AnyDesk, RustDesk, TeamViewer + `/etc/machine-id` |

## Usage

### Windows (Run on the cloned PC)
1. Copy `Reset-Remote-IDs-Windows.bat` and `reset-remote-ids-windows.ps1` into the same folder on the cloned Windows PC.
2. Double-click **`Reset-Remote-IDs-Windows.bat`** (automatically prompts for Administrator UAC).
3. Choose an individual client (`1`–`4`) or **`5` (ALL Installed)**.
4. Backups of removed config files are saved under `C:\ProgramData\RemoteIDReset-Backups\<timestamp>\`.

### Linux (Run on the cloned PC)
```bash
chmod +x reset-remote-ids-linux.sh
sudo ./reset-remote-ids-linux.sh
```
Backups of removed config files are saved under `/var/backups/remote-id-reset/<timestamp>/`.

## Golden Image Best Practices (Prevent Duplicate IDs on Future Clones)
- **Windows:** Install remote support clients *after* deployment, or run `C:\Windows\System32\Sysprep\sysprep.exe /generalize /oobe /shutdown` before capturing the master image.
- **Linux:** Clear `/etc/machine-id` (`sudo truncate -s 0 /etc/machine-id`) and remove `/etc/anydesk/service.conf`, `RustDesk.toml`, and `/etc/teamviewer/global.conf` right before capturing the clone image.
