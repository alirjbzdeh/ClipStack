#!/bin/bash
# Builds ClipStack and wraps it in a .app bundle at ./ClipStack.app
set -euo pipefail
cd "$(dirname "$0")"

# Build for Apple Silicon and Intel, then merge into one universal binary.
swift build -c release --triple arm64-apple-macosx13.0
swift build -c release --triple x86_64-apple-macosx13.0
APP=ClipStack.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
lipo -create \
    .build/arm64-apple-macosx/release/ClipStack \
    .build/x86_64-apple-macosx/release/ClipStack \
    -output "$APP/Contents/MacOS/ClipStack"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>ClipStack</string>
    <key>CFBundleIdentifier</key><string>local.clipstack</string>
    <key>CFBundleExecutable</key><string>ClipStack</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleShortVersionString</key><string>0.1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Built $(pwd)/$APP"

# Shareable disk image: open it, drag ClipStack into Applications.
DMG=ClipStack.dmg
STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname ClipStack -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"
echo "Built $(pwd)/$DMG"
