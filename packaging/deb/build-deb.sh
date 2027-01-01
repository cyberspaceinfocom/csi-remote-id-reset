#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
VERSION="1.0.0"
PKG_NAME="csi-postclone-toolkit"
BUILD_DIR="$ROOT_DIR/build/deb/${PKG_NAME}_${VERSION}_all"
DIST_DIR="$ROOT_DIR/dist"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR/DEBIAN" \
         "$BUILD_DIR/usr/bin" \
         "$BUILD_DIR/usr/share/applications" \
         "$BUILD_DIR/usr/share/icons/hicolor/scalable/apps" \
         "$DIST_DIR"

cat << EOF > "$BUILD_DIR/DEBIAN/control"
Package: ${PKG_NAME}
Version: ${VERSION}
Section: admin
Priority: optional
Architecture: all
Depends: bash, whiptail, systemd
Maintainer: Cyber Space Infocom <cyberspaceinfocom@users.noreply.github.com>
Homepage: https://github.com/cyberspaceinfocom/csi-remote-id-reset
Description: CSI Post-Clone & Master Golden Image Toolkit for Linux
 Interactive Terminal setup tool to resolve duplicate client IDs on cloned
 Linux PCs (AnyDesk, RustDesk, TeamViewer, SSH host keys, Tailscale/ZeroTier,
 Hostname, and /etc/machine-id) or generalize a Master Golden Image prior to
 disk cloning.
EOF

install -m 0755 "$ROOT_DIR/linux/csi-postclone-linux.sh" "$BUILD_DIR/usr/bin/csi-postclone"
install -m 0644 "$ROOT_DIR/packaging/deb/csi-postclone.desktop" "$BUILD_DIR/usr/share/applications/csi-postclone.desktop"
install -m 0644 "$ROOT_DIR/packaging/assets/csi-postclone.svg" "$BUILD_DIR/usr/share/icons/hicolor/scalable/apps/csi-postclone.svg"

find "$BUILD_DIR" -type d -exec chmod 0755 {} +
chmod 0644 "$BUILD_DIR/DEBIAN/control"

fakeroot dpkg-deb --build "$BUILD_DIR" "$DIST_DIR/${PKG_NAME}_${VERSION}_all.deb"
echo "[OK] Built: $DIST_DIR/${PKG_NAME}_${VERSION}_all.deb"
