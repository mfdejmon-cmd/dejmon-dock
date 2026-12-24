#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$(realpath "$0")")"

VERSION="1.0.0"
ARCH="amd64"
PREFIX="/opt/dejmon-dock"
OUT="${1:-$PWD/dist}"

mkdir -p "$OUT"
OUT="$(realpath "$OUT")"

PKG="$(mktemp -d)"
trap 'rm -rf "$PKG"' EXIT

if [[ -f build-deb/build.ninja ]]; then
    meson setup --reconfigure build-deb \
        --prefix="$PREFIX" --libdir=lib \
        -Dc_link_args=-Wl,-rpath,/opt/dejmon-dock/lib
else
    meson setup build-deb \
        --prefix="$PREFIX" --libdir=lib \
        -Dc_link_args=-Wl,-rpath,/opt/dejmon-dock/lib
fi

meson compile -C build-deb
DESTDIR="$PKG" meson install -C build-deb --no-rebuild

glib-compile-schemas --strict \
    "$PKG$PREFIX/share/glib-2.0/schemas"

mkdir -p "$PKG/DEBIAN" \
    "$PKG/usr/bin" \
    "$PKG/usr/share/applications" \
    "$PKG/usr/share/doc/dejmon-dock"

cat > "$PKG/DEBIAN/control" <<CONTROL
Package: dejmon-dock
Version: $VERSION
Architecture: $ARCH
Maintainer: Miroslav Fotyi - Dejmon
Section: utils
Priority: optional
Depends: python3, dconf-cli, zenity, libgtk-3-0t64, libglib2.0-0t64, libbamf3-2, libwnck-3-0, libgee-0.8-2, libdbusmenu-gtk3-4, libdbusmenu-glib4, libgnome-menu-3-0, libx11-6, libxi6, libxfixes3
Description: Dejmon Dock
 Native Linux application dock by Dejmon Software Development.
 Based on Plank Reloaded.
CONTROL

cat > "$PKG/usr/bin/dejmon-dock" <<'LAUNCHER'
#!/bin/sh
export GSETTINGS_SCHEMA_DIR=/opt/dejmon-dock/share/glib-2.0/schemas
export DEJMON_LOCALEDIR=/opt/dejmon-dock/share/locale
export PLANK_DOCKLET_DIRS=/opt/dejmon-dock/lib/plank/docklets
exec /opt/dejmon-dock/bin/plank "$@"
LAUNCHER

chmod 755 "$PKG/usr/bin/dejmon-dock"

cat > "$PKG/usr/share/applications/dejmon-dock.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Dejmon Dock
Comment=Dejmon Software Development
Exec=dejmon-dock
Icon=dejmon-dock
Terminal=false
Categories=Utility;
StartupWMClass=plank
DESKTOP

for SIZE in 16 22 24 32 48 64 128 256 512; do
    DIR="$PKG/usr/share/icons/hicolor/${SIZE}x${SIZE}/apps"
    mkdir -p "$DIR"
    convert data/icons/dejmon/dejmon-dock-8.png \
        -resize "${SIZE}x${SIZE}" "$DIR/dejmon-dock.png"
done

DOC="$PKG/usr/share/doc/dejmon-dock"

cp COPYING COPYING.LGPL2.1 \
    README.md README.cs.md README.upstream.md \
    INSTALACE.md PRIRUCKA.md USER-GUIDE.md \
    CHANGELOG.md AUTHORS.md BUILD.md "$DOC/"

cat > "$DOC/copyright" <<'COPYRIGHT'
Dejmon Dock
Copyright 2026 Miroslav Fotyi - Dejmon
Dejmon Software Development

Based on Plank Reloaded and the original Plank project.
Original copyright notices are retained.

Upstream:
https://github.com/zquestz/plank-reloaded

Applicable licenses: GPL-3.0 and LGPL-2.1.
See COPYING, COPYING.LGPL2.1 and original source headers.
COPYRIGHT

desktop-file-validate \
    "$PKG/usr/share/applications/dejmon-dock.desktop"

dpkg-deb --root-owner-group --build "$PKG" \
    "$OUT/dejmon-dock_${VERSION}_${ARCH}.deb"

echo
echo "Sestavení dokončeno:"
ls -lh "$OUT/dejmon-dock_${VERSION}_${ARCH}.deb"
