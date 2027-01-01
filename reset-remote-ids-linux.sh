#!/usr/bin/env bash
# ==============================================================================
# Post-Clone Remote Desktop Client ID Reset Utility (Linux)
# Supports: AnyDesk, RustDesk, TeamViewer + standard Linux machine-id reset
# Uses official vendor config/service reset methods (no MAC/hardware spoofing).
#
# Usage:
#   Interactive menu:
#     sudo ./reset-remote-ids-linux.sh
#   Non-interactive CLI flags:
#     sudo ./reset-remote-ids-linux.sh --all
#     sudo ./reset-remote-ids-linux.sh --anydesk --rustdesk
#     sudo ./reset-remote-ids-linux.sh --teamviewer --machine-id
# ==============================================================================

set -u

usage() {
  cat << 'EOF'
Usage: sudo ./reset-remote-ids-linux.sh [OPTIONS]

Run with no options for the interactive menu, or pass one or more flags:
  --anydesk      Reset AnyDesk ID (service.conf; preserves user.conf)
  --rustdesk     Reset RustDesk ID (RustDesk.toml; preserves RustDesk2.toml & peers)
  --teamviewer   Reset TeamViewer cloned config (global.conf & user config)
  --machine-id   Regenerate /etc/machine-id via systemd-machine-id-setup
  --all          Run all of the above for installed clients
  -h, --help     Show this help message
EOF
}

DO_ANYDESK=0
DO_RUSTDESK=0
DO_TEAMVIEWER=0
DO_MACHINE_ID=0
CLI_MODE=0

for arg in "$@"; do
  case "$arg" in
    --anydesk)    DO_ANYDESK=1; CLI_MODE=1 ;;
    --rustdesk)   DO_RUSTDESK=1; CLI_MODE=1 ;;
    --teamviewer) DO_TEAMVIEWER=1; CLI_MODE=1 ;;
    --machine-id) DO_MACHINE_ID=1; CLI_MODE=1 ;;
    --all)
      DO_ANYDESK=1
      DO_RUSTDESK=1
      DO_TEAMVIEWER=1
      DO_MACHINE_ID=1
      CLI_MODE=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "[!] Unknown option: $arg"
      usage
      exit 1
      ;;
  esac
done

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "[!] Please run with sudo: sudo $0 $*"
  exit 1
fi

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="/var/backups/remote-id-reset/$TIMESTAMP"

backup_and_remove() {
  local target="$1"
  local tag="$2"
  if [[ -e "$target" ]]; then
    mkdir -p "$BACKUP_ROOT/$tag"
    cp -a "$target" "$BACKUP_ROOT/$tag/" 2>/dev/null || true
    rm -rf "$target"
    echo "  [OK] Backed up & removed: $target"
    return 0
  fi
  return 1
}

reset_anydesk() {
  echo ""
  echo "--- Resetting AnyDesk ID ---"
  if ! command -v anydesk >/dev/null 2>&1 && [[ ! -d /etc/anydesk ]]; then
    echo "  [SKIP] AnyDesk does not appear to be installed."
    return
  fi

  systemctl stop anydesk 2>/dev/null || true
  pkill -x anydesk 2>/dev/null || true
  sleep 1

  # Official AnyDesk post-clone fix: remove service.conf (keeps user.conf / favorites)
  local found=0
  backup_and_remove "/etc/anydesk/service.conf" "anydesk-etc" && found=1
  for home_dir in /home/* /root; do
    [[ -d "$home_dir" ]] || continue
    backup_and_remove "$home_dir/.anydesk/service.conf" "anydesk-$(basename "$home_dir")" && found=1
  done

  if [[ "$found" -eq 0 ]]; then
    echo "  [INFO] No existing AnyDesk service.conf found."
  fi

  systemctl start anydesk 2>/dev/null || true
  sleep 3

  if command -v anydesk >/dev/null 2>&1; then
    local new_id
    new_id="$(anydesk --get-id 2>/dev/null || true)"
    if [[ -n "$new_id" ]]; then
      echo "  [NEW ID] AnyDesk ID: $new_id"
    else
      echo "  [DONE] AnyDesk reset complete. Open AnyDesk to verify the new ID."
    fi
  fi
}

reset_rustdesk() {
  echo ""
  echo "--- Resetting RustDesk ID ---"
  if ! command -v rustdesk >/dev/null 2>&1 && [[ ! -d /root/.config/rustdesk ]]; then
    echo "  [SKIP] RustDesk does not appear to be installed."
    return
  fi

  systemctl stop rustdesk 2>/dev/null || true
  pkill -x rustdesk 2>/dev/null || true
  sleep 1

  # Official RustDesk post-clone fix: remove/reset RustDesk.toml (keeps RustDesk2.toml & peers.toml)
  local found=0
  for home_dir in /root /home/*; do
    [[ -d "$home_dir" ]] || continue
    local cfg="$home_dir/.config/rustdesk/RustDesk.toml"
    if backup_and_remove "$cfg" "rustdesk-$(basename "$home_dir")"; then
      found=1
    fi
  done

  if [[ "$found" -eq 0 ]]; then
    echo "  [INFO] No existing RustDesk.toml found."
  fi

  systemctl start rustdesk 2>/dev/null || true
  sleep 3

  if command -v rustdesk >/dev/null 2>&1; then
    local new_id=""
    if [[ -n "${SUDO_USER:-}" ]]; then
      new_id="$(su -s /bin/bash "$SUDO_USER" -c 'rustdesk --get-id' 2>/dev/null || true)"
    fi
    if [[ -z "$new_id" ]]; then
      new_id="$(rustdesk --get-id 2>/dev/null || true)"
    fi
    if [[ -n "$new_id" ]]; then
      echo "  [NEW ID] RustDesk ID: $new_id"
    else
      echo "  [DONE] RustDesk reset complete. Open RustDesk to verify the new ID."
    fi
  fi
}

reset_teamviewer() {
  echo ""
  echo "--- Resetting TeamViewer Cloned Config ---"
  if ! command -v teamviewer >/dev/null 2>&1 && [[ ! -d /etc/teamviewer ]] && [[ ! -d /opt/teamviewer ]]; then
    echo "  [SKIP] TeamViewer does not appear to be installed."
    return
  fi

  teamviewer --daemon stop 2>/dev/null || systemctl stop teamviewerd 2>/dev/null || true
  pkill -x teamviewerd 2>/dev/null || true
  pkill -x TeamViewer 2>/dev/null || true
  sleep 1

  # Official Linux post-clone cleanup: clear cached global.conf & user config
  local found=0
  backup_and_remove "/etc/teamviewer/global.conf" "teamviewer-etc" && found=1
  backup_and_remove "/opt/teamviewer/config/global.conf" "teamviewer-opt" && found=1
  for home_dir in /root /home/*; do
    [[ -d "$home_dir" ]] || continue
    backup_and_remove "$home_dir/.config/teamviewer" "teamviewer-$(basename "$home_dir")" && found=1
    backup_and_remove "$home_dir/.teamviewer" "teamviewer-legacy-$(basename "$home_dir")" && found=1
  done

  if [[ "$found" -eq 0 ]]; then
    echo "  [INFO] No existing TeamViewer config files found."
  fi

  teamviewer --daemon start 2>/dev/null || systemctl start teamviewerd 2>/dev/null || true
  sleep 3

  if command -v teamviewer >/dev/null 2>&1; then
    echo "  [INFO] TeamViewer status:"
    teamviewer info 2>/dev/null | grep -iE 'TeamViewer ID|daemon' || true
  fi
  echo "  [NOTE] If this Linux PC was cloned, also use --machine-id (or Option 4) to regenerate /etc/machine-id."
}

reset_machine_id() {
  echo ""
  echo "--- Resetting Linux /etc/machine-id (Standard Post-Clone Step) ---"
  backup_and_remove "/etc/machine-id" "machine-id" || true
  rm -f /var/lib/dbus/machine-id
  systemd-machine-id-setup
  if [[ -f /etc/machine-id ]]; then
    ln -sf /etc/machine-id /var/lib/dbus/machine-id 2>/dev/null || true
    echo "  [OK] New machine-id: $(cat /etc/machine-id)"
  fi
  echo "  [TIP] Reboot after resetting machine-id so all services pick up the new ID."
}

print_banner() {
  echo "=============================================================="
  echo "   Post-Clone Remote Support ID Reset Tool (Linux)"
  echo "   AnyDesk | RustDesk | TeamViewer | Linux machine-id"
  echo "=============================================================="
  echo "Hostname      : $(hostname)"
  echo "Backup Folder : $BACKUP_ROOT"
  echo ""
}

if [[ "$CLI_MODE" -eq 1 ]]; then
  print_banner
  [[ "$DO_MACHINE_ID" -eq 1 ]] && reset_machine_id
  [[ "$DO_ANYDESK" -eq 1 ]]    && reset_anydesk
  [[ "$DO_RUSTDESK" -eq 1 ]]   && reset_rustdesk
  [[ "$DO_TEAMVIEWER" -eq 1 ]] && reset_teamviewer
else
  clear
  print_banner
  echo "Select what to reset:"
  echo "  [1] AnyDesk"
  echo "  [2] RustDesk"
  echo "  [3] TeamViewer"
  echo "  [4] Reset Linux /etc/machine-id (standard post-clone fix)"
  echo "  [5] ALL Installed (AnyDesk + RustDesk + TeamViewer + machine-id)"
  echo "  [0] Exit"
  echo ""
  read -rp "Enter choice (0-5): " choice

  case "$choice" in
    1) reset_anydesk ;;
    2) reset_rustdesk ;;
    3) reset_teamviewer ;;
    4) reset_machine_id ;;
    5)
      reset_machine_id
      reset_anydesk
      reset_rustdesk
      reset_teamviewer
      ;;
    0) exit 0 ;;
    *) echo "Invalid choice." ; exit 1 ;;
  esac
fi

echo ""
echo "Finished! Backups (if any) saved in: $BACKUP_ROOT"
