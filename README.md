# CSI Post-Clone & Master Golden Image Toolkit

All-in-One installable IT-admin application suite by **Cyber Space Infocom** for **Windows** (`.exe` / `.msi`) and **Linux** (`.deb` / `.rpm`).

Built for two real-world cloning workflows:
1. **Post-Clone Fix (Cloned PC):** Fix duplicate remote desktop & system IDs on cloned PCs — **without formatting**.
2. **Master Golden Image Prep (Pre-Clone):** Generalize a master Windows or Linux PC before capturing a disk image (Acronis / Macrium / Clonezilla / dd) so every cloned PC boots with 100% unique IDs automatically.

All resets use **official vendor methods**, create automatic timestamped backups before modifying configs, and **never** spoof MAC addresses or hardware IDs.

---

## Download Installers (GitHub Releases)

Grab the latest pre-built packages from **[Releases](https://github.com/cyberspaceinfocom/csi-remote-id-reset/releases)**:

| Platform | Package Format | How to Install / Run |
| :--- | :--- | :--- |
| **Debian / Ubuntu / Linux Mint** | `.deb` (`csi-postclone-toolkit_1.0.0_all.deb`) | `sudo apt install ./csi-postclone-toolkit_1.0.0_all.deb` → Launch from **Start Menu → CSI Post-Clone Toolkit** or run `sudo csi-postclone` |
| **Fedora / RHEL / Rocky / CentOS** | `.rpm` (`packaging/rpm/build-rpm.sh`) | `sudo dnf install ./csi-postclone-toolkit-1.0.0-1.noarch.rpm` → Run `sudo csi-postclone` |
| **Windows 10 / 11 (Standalone App)** | `.exe` (`windows/Build-Windows-EXE.bat`) | Double-click `CSI-PostClone-Toolkit-1.0.0.exe` (auto-UAC Admin shield, native GUI — no console window) |
| **Windows 10 / 11 (Enterprise MSI)** | `.msi` (`packaging/msi/CSI-PostClone-Setup.wxs`) | Installs to `Program Files\Cyber Space Infocom\CSI Post-Clone Toolkit` with Start Menu & Desktop shortcuts |

---

## What Each App Includes

### Windows Native GUI App (`CSI-PostClone-Toolkit`)
- **Tab 1 — Post-Clone Fix:** Checkboxes for **AnyDesk**, **RustDesk**, **UltraViewer**, **TeamViewer**, **WSUS Update ID (`SusClientId`)**, **Tailscale / ZeroTier VPN**, **DHCP & DNS Refresh**, optional **Saved Credentials**, **Computer Rename**, and **System Identity Audit** with live console log.
- **Tab 2 — Master Golden Image Prep:** Stops & cleans all remote/system IDs + temp caches and offers 1-click official **Microsoft Sysprep (`/generalize /oobe /shutdown`)**.
- **Build standalone `.exe` locally on any Windows 10/11 PC in 2 seconds** (zero Visual Studio needed — uses built-in `.NET Framework csc.exe`):
  Double-click **`windows\Build-Windows-EXE.bat`** → outputs `dist\CSI-PostClone-Toolkit-1.0.0.exe`.

### Linux App (`.deb` / `.rpm` — Start Menu Icon + Interactive Terminal TUI)
- Installs `/usr/bin/csi-postclone`, a Start Menu launcher (**CSI Post-Clone Toolkit**), and a custom SVG icon.
- **3 Interactive Modes:**
  1. **Post-Clone Fix (Checkbox Checklist):** `/etc/machine-id` (fixes duplicate DHCP IP!), Hostname, **AnyDesk**, **RustDesk**, **TeamViewer**, **SSH Host Keys**, **Tailscale/ZeroTier VPN**, **MAC-locked NetworkManager profiles**, and **DHCP Refresh**.
  2. **Master Golden Image Prep:** Generalizes all IDs, SSH keys, MAC locks, truncates `/etc/machine-id`, cleans `apt` & `/tmp`, and offers **Power Off** for disk cloning.
  3. **System Identity Audit:** Read-only check of Hostname, `machine-id`, IP, AnyDesk ID, RustDesk ID, TeamViewer status, and SSH host keys.

---

## Automated CI/CD Release Builds (EXE + MSI + DEB + RPM)
A complete GitHub Actions workflow is included at [`packaging/github-release-workflow.yml`](packaging/github-release-workflow.yml). Copy it to `.github/workflows/release.yml` via the GitHub web UI to automatically compile & attach **`.exe`**, **`.msi`**, **`.deb`**, and **`.rpm`** installers on every `v*` tag release!
