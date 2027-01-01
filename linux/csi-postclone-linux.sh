#!/usr/bin/env bash
# ==============================================================================
# Cyber Space Infocom — All-in-One Post-Clone & Master Golden Image Toolkit (Linux)
# Interactive Terminal Setup (whiptail checkbox TUI + clean fallback menu)
#
# Modes:
#   1) Post-Clone Fix (Cloned PC): Select items via interactive checklist
#   2) Master Golden Image Prep (Pre-Clone): Clean & generalize image for cloning
#   3) System Identity Audit: Inspect Hostname, machine-id, IPs, Remote IDs
#
# Uses strictly official vendor reset methods (no MAC or hardware spoofing).
# ==============================================================================

set -u

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "[!] Please run with sudo: sudo $0"
  exit 1
fi

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="/var/backups/csi-postclone/$TIMESTAMP"

# Colors
C_CYAN='\033[1;36m'
C_GREEN='\033[1;32m'
C_YELLOW='\033[1;33m'
C_RED='\033[1;31m'
C_RESET='\033[0m'

log_ok()   { echo -e "${C_GREEN}  [OK]${C_RESET} $*"; }
log_info() { echo -e "${C_CYAN}  [INFO]${C_RESET} $*"; }
log_warn() { echo -e "${C_YELLOW}  [WARN]${C_RESET} $*"; }
log_head() { echo -e "\n${C_CYAN}=== $* ===${C_RESET}"; }

backup_and_remove() {
  local target="$1"
  local tag="$2"
  if [[ -e "$target" ]]; then
    mkdir -p "$BACKUP_ROOT/$tag"
    cp -a "$target" "$BACKUP_ROOT/$tag/" 2>/dev/null || true
    rm -rf "$target"
    log_ok "Backed up & removed: $target"
    return 0
  fi
  return 1
}

# ==============================================================================
# Reset Modules
# ==============================================================================

reset_machine_id() {
  local preclone="${1:-0}"
  log_head "Linux /etc/machine-id & D-Bus ID"
  backup_and_remove "/etc/machine-id" "machine-id" || true
  rm -f /var/lib/dbus/machine-id
  if [[ "$preclone" -eq 1 ]]; then
    # Standard Linux golden image convention: empty /etc/machine-id triggers auto-generation on first boot
    : > /etc/machine-id
    chmod 444 /etc/machine-id
    log_ok "Cleared /etc/machine-id (next boot will auto-generate a unique ID & DHCP client ID)."
  else
    systemd-machine-id-setup
    if [[ -f /etc/machine-id ]]; then
      ln -sf /etc/machine-id /var/lib/dbus/machine-id 2>/dev/null || true
      log_ok "New machine-id: $(cat /etc/machine-id)"
    fi
  fi
}

change_hostname() {
  log_head "Hostname Configuration"
  local current_host
  current_host="$(hostname)"
  local new_host=""
  if command -v whiptail >/dev/null 2>&1; then
    new_host=$(whiptail --title "Change Hostname" --inputbox "Current hostname: $current_host\n\nEnter a new unique hostname (letters, digits, hyphens):" 11 60 "$current_host" 3>&1 1>&2 2>&3) || return
  else
    read -rp "  Current hostname ($current_host). Enter new hostname (blank to skip): " new_host
  fi
  new_host="$(echo "$new_host" | tr -d '[:space:]')"
  if [[ -z "$new_host" || "$new_host" == "$current_host" ]]; then
    log_info "Hostname unchanged ($current_host)."
    return
  fi
  if [[ ! "$new_host" =~ ^[a-zA-Z0-9-]+$ ]]; then
    log_warn "Invalid hostname '$new_host'. Skipped."
    return
  fi
  hostnamectl set-hostname "$new_host" 2>/dev/null || echo "$new_host" > /etc/hostname
  if grep -q "127.0.1.1" /etc/hosts; then
    sed -i "s/^127\.0\.1\.1.*/127.0.1.1\t$new_host/" /etc/hosts
  else
    echo -e "127.0.1.1\t$new_host" >> /etc/hosts
  fi
  log_ok "Hostname updated to: $new_host"
}

reset_ssh_host_keys() {
  local preclone="${1:-0}"
  log_head "SSH Server Host Keys"
  if [[ ! -d /etc/ssh ]]; then
    log_warn "/etc/ssh not found. Skipped."
    return
  fi
  rm -f /etc/ssh/ssh_host_*
  if [[ "$preclone" -eq 1 ]]; then
    log_ok "Removed SSH host keys (will regenerate on clone boot via ssh-keygen -A)."
  else
    if command -v ssh-keygen >/dev/null 2>&1; then
      ssh-keygen -A >/dev/null 2>&1
      systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null || true
      log_ok "Regenerated fresh SSH host keys."
    else
      log_warn "ssh-keygen not installed."
    fi
  fi
}

reset_anydesk() {
  local restart_svc="${1:-1}"
  log_head "AnyDesk ID Reset"
  if ! command -v anydesk >/dev/null 2>&1 && [[ ! -d /etc/anydesk ]]; then
    log_warn "AnyDesk not installed. Skipped."
    return
  fi
  systemctl stop anydesk 2>/dev/null || true
  pkill -x anydesk 2>/dev/null || true
  sleep 1
  local found=0
  backup_and_remove "/etc/anydesk/service.conf" "anydesk-etc" && found=1
  for h in /home/* /root; do
    [[ -d "$h" ]] || continue
    backup_and_remove "$h/.anydesk/service.conf" "anydesk-$(basename "$h")" && found=1
  done
  [[ "$found" -eq 0 ]] && log_info "No existing AnyDesk service.conf found."
  if [[ "$restart_svc" -eq 1 ]]; then
    systemctl start anydesk 2>/dev/null || true
    sleep 3
    local nid
    nid="$(anydesk --get-id 2>/dev/null || true)"
    [[ -n "$nid" ]] && log_ok "New AnyDesk ID: $nid" || log_ok "AnyDesk reset done."
  fi
}

reset_rustdesk() {
  local restart_svc="${1:-1}"
  log_head "RustDesk ID Reset"
  if ! command -v rustdesk >/dev/null 2>&1 && [[ ! -d /root/.config/rustdesk ]]; then
    log_warn "RustDesk not installed. Skipped."
    return
  fi
  systemctl stop rustdesk 2>/dev/null || true
  pkill -x rustdesk 2>/dev/null || true
  sleep 1
  local found=0
  for h in /root /home/*; do
    [[ -d "$h" ]] || continue
    backup_and_remove "$h/.config/rustdesk/RustDesk.toml" "rustdesk-$(basename "$h")" && found=1
  done
  [[ "$found" -eq 0 ]] && log_info "No existing RustDesk.toml found."
  if [[ "$restart_svc" -eq 1 ]]; then
    systemctl start rustdesk 2>/dev/null || true
    sleep 3
    local nid=""
    if [[ -n "${SUDO_USER:-}" ]]; then
      nid="$(su -s /bin/bash "$SUDO_USER" -c 'rustdesk --get-id' 2>/dev/null || true)"
    fi
    [[ -z "$nid" ]] && nid="$(rustdesk --get-id 2>/dev/null || true)"
    [[ -n "$nid" ]] && log_ok "New RustDesk ID: $nid" || log_ok "RustDesk reset done."
  fi
}

reset_teamviewer() {
  local restart_svc="${1:-1}"
  log_head "TeamViewer Cloned Config Reset"
  if ! command -v teamviewer >/dev/null 2>&1 && [[ ! -d /etc/teamviewer ]] && [[ ! -d /opt/teamviewer ]]; then
    log_warn "TeamViewer not installed. Skipped."
    return
  fi
  teamviewer --daemon stop 2>/dev/null || systemctl stop teamviewerd 2>/dev/null || true
  pkill -x teamviewerd 2>/dev/null || true
  pkill -x TeamViewer 2>/dev/null || true
  sleep 1
  local found=0
  backup_and_remove "/etc/teamviewer/global.conf" "teamviewer-etc" && found=1
  backup_and_remove "/opt/teamviewer/config/global.conf" "teamviewer-opt" && found=1
  for h in /root /home/*; do
    [[ -d "$h" ]] || continue
    backup_and_remove "$h/.config/teamviewer" "teamviewer-$(basename "$h")" && found=1
    backup_and_remove "$h/.teamviewer" "teamviewer-legacy-$(basename "$h")" && found=1
  done
  [[ "$found" -eq 0 ]] && log_info "No existing TeamViewer config found."
  if [[ "$restart_svc" -eq 1 ]]; then
    teamviewer --daemon start 2>/dev/null || systemctl start teamviewerd 2>/dev/null || true
    sleep 2
    log_ok "TeamViewer reset & daemon restarted."
  fi
}

reset_vpn_identities() {
  local restart_svc="${1:-1}"
  log_head "VPN / Mesh Identities (Tailscale & ZeroTier)"
  local found=0
  if command -v tailscale >/dev/null 2>&1; then
    found=1
    tailscale logout 2>/dev/null || true
    log_ok "Tailscale logged out cleanly."
  fi
  if [[ -d /var/lib/zerotier-one ]]; then
    found=1
    systemctl stop zerotier-one 2>/dev/null || true
    backup_and_remove "/var/lib/zerotier-one/identity.secret" "zerotier" || true
    backup_and_remove "/var/lib/zerotier-one/identity.public" "zerotier" || true
    if [[ "$restart_svc" -eq 1 ]]; then
      systemctl start zerotier-one 2>/dev/null || true
    fi
    log_ok "ZeroTier identity cleared."
  fi
  [[ "$found" -eq 0 ]] && log_warn "Neither Tailscale nor ZeroTier found. Skipped."
}

reset_nm_mac_locks() {
  log_head "NetworkManager MAC-Locked Profiles"
  local nm_dir="/etc/NetworkManager/system-connections"
  if [[ ! -d "$nm_dir" ]]; then
    log_warn "NetworkManager directory not found. Skipped."
    return
  fi
  local count=0
  for f in "$nm_dir"/*; do
    [[ -f "$f" ]] || continue
    if grep -qE '^mac-address=' "$f"; then
      mkdir -p "$BACKUP_ROOT/nm-profiles"
      cp -a "$f" "$BACKUP_ROOT/nm-profiles/"
      sed -i '/^mac-address=/d' "$f"
      log_ok "Removed MAC lock from $(basename "$f")"
      count=$((count + 1))
    fi
  done
  if [[ "$count" -gt 0 ]]; then
    nmcli connection reload 2>/dev/null || true
  else
    log_info "No MAC-locked NetworkManager profiles found."
  fi
}

refresh_network() {
  log_head "Refreshing Network / DHCP"
  if command -v nmcli >/dev/null 2>&1; then
    nmcli networking off 2>/dev/null && sleep 1 && nmcli networking on 2>/dev/null || true
    log_ok "NetworkManager refreshed."
  elif systemctl is-active --quiet systemd-networkd; then
    systemctl restart systemd-networkd
    log_ok "systemd-networkd restarted."
  else
    log_info "No supported network manager restarted."
  fi
}

system_audit() {
  clear
  log_head "CSI System Identity Audit (Read-Only)"
  echo "  Hostname     : $(hostname)"
  echo "  Machine ID   : $(cat /etc/machine-id 2>/dev/null || echo 'Missing')"
  echo "  IP Addresses : $(hostname -I 2>/dev/null | xargs)"
  if command -v anydesk >/dev/null 2>&1; then
    echo "  AnyDesk ID   : $(anydesk --get-id 2>/dev/null || echo 'Service stopped')"
  else
    echo "  AnyDesk      : Not installed"
  fi
  if command -v rustdesk >/dev/null 2>&1; then
    local rdid=""
    [[ -n "${SUDO_USER:-}" ]] && rdid="$(su -s /bin/bash "$SUDO_USER" -c 'rustdesk --get-id' 2>/dev/null || true)"
    [[ -z "$rdid" ]] && rdid="$(rustdesk --get-id 2>/dev/null || true)"
    echo "  RustDesk ID  : ${rdid:-Service stopped}"
  else
    echo "  RustDesk     : Not installed"
  fi
  if command -v teamviewer >/dev/null 2>&1; then
    local tvid
    tvid="$(teamviewer info 2>/dev/null | grep -i 'TeamViewer ID' | head -n 1 || true)"
    echo "  TeamViewer   : ${tvid:-Installed}"
  else
    echo "  TeamViewer   : Not installed"
  fi
  echo "  SSH Keys     : $(ls /etc/ssh/ssh_host_*_key.pub 2>/dev/null | wc -l) host key(s)"
  echo ""
  read -rp "Press Enter to return to main menu..."
}

# ==============================================================================
# Interactive Flows (whiptail checkbox TUI + clean fallback)
# ==============================================================================

run_postclone_menu() {
  local selected=""
  if command -v whiptail >/dev/null 2>&1; then
    selected=$(whiptail --title "CSI Post-Clone Fix (Linux)" \
      --checklist "Use SPACE to toggle options and ENTER to run:" 20 76 9 \
      "MACHINE_ID" "Reset /etc/machine-id & D-Bus ID (fixes duplicate DHCP IP)" ON \
      "HOSTNAME"   "Change Hostname (/etc/hostname & /etc/hosts)" OFF \
      "ANYDESK"    "Reset AnyDesk ID (preserves favorites)" ON \
      "RUSTDESK"   "Reset RustDesk ID (preserves relay server & peers)" ON \
      "TEAMVIEWER" "Reset TeamViewer Cloned Config" ON \
      "SSH"        "Regenerate SSH Server Host Keys" ON \
      "VPN"        "Reset Tailscale / ZeroTier VPN Identities" ON \
      "NMMAC"      "Unlock MAC-bound NetworkManager Profiles" OFF \
      "NET"        "Refresh DHCP / Network Connection" OFF \
      3>&1 1>&2 2>&3) || return
  else
    echo ""
    echo "Select items to reset (space-separated numbers, e.g.: 1 3 4):"
    echo "  1) Reset /etc/machine-id        5) Reset TeamViewer"
    echo "  2) Change Hostname              6) Regenerate SSH Host Keys"
    echo "  3) Reset AnyDesk ID             7) Reset Tailscale/ZeroTier VPN"
    echo "  4) Reset RustDesk ID            8) Unlock MAC-bound NetworkManager"
    echo "  A) ALL core items (1 3 4 5 6 7)"
    read -rp "Selection: " raw
    case "$raw" in
      A|a) selected="MACHINE_ID ANYDESK RUSTDESK TEAMVIEWER SSH VPN" ;;
      *)
        for n in $raw; do
          case "$n" in
            1) selected+=" MACHINE_ID" ;;
            2) selected+=" HOSTNAME" ;;
            3) selected+=" ANYDESK" ;;
            4) selected+=" RUSTDESK" ;;
            5) selected+=" TEAMVIEWER" ;;
            6) selected+=" SSH" ;;
            7) selected+=" VPN" ;;
            8) selected+=" NMMAC" ;;
          esac
        done
        ;;
    esac
  fi

  clear
  log_head "Running Selected Post-Clone Tasks (Backups: $BACKUP_ROOT)"
  for item in $(echo "$selected" | tr -d '"'); do
    case "$item" in
      MACHINE_ID) reset_machine_id 0 ;;
      HOSTNAME)   change_hostname ;;
      ANYDESK)    reset_anydesk 1 ;;
      RUSTDESK)   reset_rustdesk 1 ;;
      TEAMVIEWER) reset_teamviewer 1 ;;
      SSH)        reset_ssh_host_keys 0 ;;
      VPN)        reset_vpn_identities 1 ;;
      NMMAC)      reset_nm_mac_locks ;;
      NET)        refresh_network ;;
    esac
  done
  echo ""
  log_ok "All selected post-clone resets completed! Backups: $BACKUP_ROOT"
  echo ""
  read -rp "Press Enter to return to main menu..."
}

run_golden_image_prep() {
  local proceed=0
  if command -v whiptail >/dev/null 2>&1; then
    if whiptail --title "Master Golden Image Prep (Pre-Clone)" \
      --yesno "Run this BEFORE capturing your master Linux image (Clonezilla / dd / Acronis).\n\nIt will:\n- Clear AnyDesk, RustDesk & TeamViewer IDs (without restarting them)\n- Clear Tailscale / ZeroTier identities\n- Remove SSH host keys\n- Unlock MAC-bound NetworkManager profiles\n- Truncate /etc/machine-id (regenerates fresh on next boot)\n- Clean apt cache & /tmp\n\nContinue?" 18 76; then
      proceed=1
    fi
  else
    echo ""
    echo "Master Golden Image Prep will wipe remote IDs, VPN IDs, SSH host keys, and /etc/machine-id."
    read -rp "Continue? (y/N): " yn
    [[ "$yn" =~ ^[Yy]$ ]] && proceed=1
  fi

  [[ "$proceed" -eq 0 ]] && return

  clear
  log_head "Master Golden Image Pre-Clone Generalization"
  reset_anydesk 0
  reset_rustdesk 0
  reset_teamviewer 0
  reset_vpn_identities 0
  reset_nm_mac_locks
  reset_ssh_host_keys 1
  reset_machine_id 1

  log_head "Cleaning Package & Temp Caches"
  command -v apt-get >/dev/null 2>&1 && apt-get clean >/dev/null 2>&1 || true
  rm -rf /tmp/* /var/tmp/* 2>/dev/null || true
  log_ok "Cleaned apt and temporary caches."

  echo ""
  log_ok "Master Golden Image is 100% generalized and ready for disk cloning!"
  echo ""
  read -rp "Shut down this PC now so you can capture the disk image? (y/N): " do_off
  if [[ "$do_off" =~ ^[Yy]$ ]]; then
    poweroff
  else
    read -rp "Press Enter to return to main menu..."
  fi
}

# ==============================================================================
# Main Menu Loop
# ==============================================================================

while true; do
  choice=""
  if command -v whiptail >/dev/null 2>&1; then
    choice=$(whiptail --title "Cyber Space Infocom — Linux Post-Clone & Golden Image Toolkit" \
      --menu "Hostname: $(hostname)   |   Select a mode:" 16 74 5 \
      "1" "Post-Clone Fix (Select IDs & settings to reset on cloned PC)" \
      "2" "Master Golden Image Prep (Generalize PC before disk cloning)" \
      "3" "System Identity Audit (View current IDs without changes)" \
      "0" "Exit" \
      3>&1 1>&2 2>&3) || exit 0
  else
    clear
    echo "=============================================================="
    echo "  Cyber Space Infocom — Linux Post-Clone & Golden Image Setup"
    echo "=============================================================="
    echo "  Hostname: $(hostname)"
    echo ""
    echo "  [1] Post-Clone Fix (Interactive Checklist for Cloned PC)"
    echo "  [2] Master Golden Image Prep (Generalize PC before Cloning)"
    echo "  [3] System Identity Audit (Check Current IDs)"
    echo "  [0] Exit"
    echo ""
    read -rp "Select option (0-3): " choice
  fi

  case "$choice" in
    1) run_postclone_menu ;;
    2) run_golden_image_prep ;;
    3) system_audit ;;
    0) clear; exit 0 ;;
  esac
done
