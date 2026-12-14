#!/bin/bash
# Installs ClipStack for GNOME (Ubuntu) from the latest GitHub release, or from a local zip.
#   curl -fsSL https://raw.githubusercontent.com/alirjbzdeh/ClipStack/main/linux/install.sh | bash
#   ./install.sh path/to/ClipStack-gnome.zip
set -euo pipefail

UUID=clipstack@alirjbzdeh.github.io
URL=https://github.com/alirjbzdeh/ClipStack/releases/latest/download/ClipStack-gnome.zip

if ! command -v gnome-extensions >/dev/null; then
    echo "gnome-extensions not found. ClipStack needs the GNOME desktop (Ubuntu's default)." >&2
    exit 1
fi

ZIP=${1:-}
if [ -z "$ZIP" ]; then
    ZIP=$(mktemp --suffix=.zip)
    trap 'rm -f "$ZIP"' EXIT
    echo "Downloading ClipStack..."
    curl -fsSL "$URL" -o "$ZIP"
fi

gnome-extensions install --force "$ZIP"

# Turn it on. If GNOME hasn't noticed the new extension yet, add it to the list directly;
# it starts after you log out and back in.
if ! gnome-extensions enable "$UUID" 2>/dev/null; then
    current=$(gsettings get org.gnome.shell enabled-extensions)
    if [[ "$current" != *"$UUID"* ]]; then
        if [[ "$current" == "@as []" || "$current" == "[]" ]]; then
            gsettings set org.gnome.shell enabled-extensions "['$UUID']"
        else
            gsettings set org.gnome.shell enabled-extensions "${current%]}, '$UUID']"
        fi
    fi
    echo
    echo "ClipStack is installed. Log out and back in to start it,"
    echo "then press Super+Shift+V or click the clipboard icon in the top bar."
    exit 0
fi

echo
echo "ClipStack is on. Press Super+Shift+V or click the clipboard icon in the top bar."
