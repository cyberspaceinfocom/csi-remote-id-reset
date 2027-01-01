#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
RPMBUILD_DIR="$ROOT_DIR/build/rpmbuild"
DIST_DIR="$ROOT_DIR/dist"

rm -rf "$RPMBUILD_DIR"
mkdir -p "$RPMBUILD_DIR"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$DIST_DIR"

cp "$ROOT_DIR/linux/csi-postclone-linux.sh" "$RPMBUILD_DIR/SOURCES/"
cp "$ROOT_DIR/packaging/deb/csi-postclone.desktop" "$RPMBUILD_DIR/SOURCES/"
cp "$ROOT_DIR/packaging/assets/csi-postclone.svg" "$RPMBUILD_DIR/SOURCES/"
cp "$ROOT_DIR/packaging/rpm/csi-postclone-toolkit.spec" "$RPMBUILD_DIR/SPECS/"

rpmbuild --define "_topdir $RPMBUILD_DIR" -bb "$RPMBUILD_DIR/SPECS/csi-postclone-toolkit.spec"
cp "$RPMBUILD_DIR/RPMS/noarch/"*.rpm "$DIST_DIR/"
echo "[OK] Built RPM in $DIST_DIR:"
ls -lh "$DIST_DIR/"*.rpm
