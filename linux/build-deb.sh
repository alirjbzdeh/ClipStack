#!/bin/bash
# Packs the GNOME extension into ./clipstack_<version>_all.deb (install with: sudo apt install ./clipstack_<version>_all.deb).
# Needs glib-compile-schemas and dpkg-deb (Ubuntu: sudo apt install libglib2.0-bin dpkg-dev).
set -euo pipefail
cd "$(dirname "$0")"

UUID=clipstack@alirjbzdeh.github.io
VERSION=0.1-1
PKG=clipstack
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

DEST="$TMP/usr/share/gnome-shell/extensions/$UUID"
mkdir -p "$DEST" "$TMP/DEBIAN" "$TMP/usr/share/doc/$PKG"

cp -r "$UUID"/. "$DEST/"
cp ../LICENSE "$DEST/"
glib-compile-schemas "$DEST/schemas"
find "$DEST" -type d -exec chmod 755 {} +
find "$DEST" -type f -exec chmod 644 {} +

cp ../LICENSE "$TMP/usr/share/doc/$PKG/copyright"

cat > "$TMP/DEBIAN/control" <<EOF
Package: $PKG
Version: $VERSION
Architecture: all
Maintainer: alirjbzdeh <noreply@github.com>
Depends: gnome-shell (>= 46)
Section: gnome
Priority: optional
Homepage: https://github.com/alirjbzdeh/ClipStack
Description: clipboard history for the GNOME top bar
 ClipStack remembers the last 50 things you copied (text and images) and
 lets you bring any of them back from the top bar or with Super+Shift+V.
 After installing, run "gnome-extensions enable $UUID" (or log out and
 back in, then enable it from the Extensions app) to turn it on.
EOF
chmod 755 "$TMP"

OUT="$PKG"_"$VERSION"_all.deb
rm -f "$OUT"
dpkg-deb --root-owner-group --build "$TMP" "$OUT" >/dev/null
echo "Built $(pwd)/$OUT"
