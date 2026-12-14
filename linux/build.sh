#!/bin/bash
# Packs the GNOME extension into ./ClipStack-gnome.zip (installable with gnome-extensions).
set -euo pipefail
cd "$(dirname "$0")"

UUID=clipstack@alirjbzdeh.github.io
OUT=ClipStack-gnome.zip
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

cp -r "$UUID" "$TMP/"
cp ../LICENSE "$TMP/$UUID/"
glib-compile-schemas "$TMP/$UUID/schemas"

rm -f "$OUT"
(cd "$TMP/$UUID" && zip -qr - .) > "$OUT"
echo "Built $(pwd)/$OUT"
