#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Packages Inklus's Linux Building as AppImage (a single executable file that works at nearly any
# distribution) x86_64).
#
#   flutter build linux --release
#   APPIMAGETOOL=/ruta/appimagetool-x86_64.AppImage tool/packaging/build_appimage.sh
#
# Result: disc / Inklus- < version > -x86_64.AppImage appimagetool:
# https://github.com/AppImage/appimagetool/releases (continuous).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
VERSION="$(grep '^version:' "$ROOT/pubspec.yaml" | sed 's/version: *//; s/+.*//')"
BUNDLE="$ROOT/build/linux/x64/release/bundle"
APPDIR="$ROOT/build/Inklus.AppDir"
OUT="$ROOT/dist/Inklus-$VERSION-x86_64.AppImage"
TOOL="${APPIMAGETOOL:-appimagetool}"

[ -x "$BUNDLE/inklus" ] || { echo "Falta $BUNDLE: ejecuta 'flutter build linux --release'"; exit 1; }

rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin" "$ROOT/dist"
cp -r "$BUNDLE/." "$APPDIR/usr/bin/"

# The entrance point: Flutter's Bundle looks for lib / and datus / next to the binary.
cat > "$APPDIR/AppRun" <<'RUN'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/bin/inklus" "$@"
RUN
chmod +x "$APPDIR/AppRun"

cat > "$APPDIR/inklus.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Inklus
Comment=Cuadernos de escritura a mano
Exec=inklus
Icon=inklus
Categories=Office;Education;Graphics;
Terminal=false
X-AppImage-Version=$VERSION
DESK

cp "$ROOT/assets/icon/app_icon.png" "$APPDIR/inklus.png"
ln -sf inklus.png "$APPDIR/.DirIcon"

# APPIMAGE_EXTRACT_AND_RUN: works even if the system does not have FUSE.
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$TOOL" --no-appstream "$APPDIR" "$OUT"
echo "AppImage: $OUT"
