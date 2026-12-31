#!/bin/bash
# Builds Punch Cursor.app next to this script.
set -e
cd "$(dirname "$0")"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple's Command Line Tools are needed. Install them, then run this again:"
  echo "  xcode-select --install"
  exit 1
fi

if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 13 ]; then
  echo "This version needs macOS 13 (Ventura) or newer."
  exit 1
fi

APP="Punch Cursor.app"
VERSION="$(cat VERSION)"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "Compiling..."
compile() {   # $1 = output file, then any extra compiler options
  local out="$1"; shift
  xcrun swiftc -O -swift-version 5 "$@" *.swift -o "$out" \
    -framework Cocoa -framework SwiftUI -framework ServiceManagement
}
BIN="$APP/Contents/MacOS/PunchCursor"
if [ -n "${CI:-}" ]; then
  # Releases run on both Apple Silicon and Intel Macs.
  compile "$BIN-arm64" -target arm64-apple-macos13
  compile "$BIN-x86_64" -target x86_64-apple-macos13
  lipo -create "$BIN-arm64" "$BIN-x86_64" -output "$BIN"
  rm "$BIN-arm64" "$BIN-x86_64"
else
  compile "$BIN"
fi
cp Frames/*.png "$APP/Contents/Resources/"

# App icon (the logo)
ICONS="$(mktemp -d)/Punch.iconset"
mkdir -p "$ICONS"
sips -z 1024 1024 icon.png --out "$ICONS/square.png" >/dev/null
for s in 16 32 128 256 512; do
  sips -z $s $s "$ICONS/square.png" --out "$ICONS/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$ICONS/square.png" --out "$ICONS/icon_${s}x${s}@2x.png" >/dev/null
done
rm "$ICONS/square.png"
iconutil -c icns "$ICONS" -o "$APP/Contents/Resources/Punch.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>PunchCursor</string>
  <key>CFBundleIdentifier</key><string>local.punchcursor</string>
  <key>CFBundleName</key><string>Punch Cursor</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIconFile</key><string>Punch</string>
  <key>CFBundleShortVersionString</key><string>__VERSION__</string>
  <key>CFBundleVersion</key><string>__VERSION__</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

sed -i '' "s/__VERSION__/$VERSION/g" "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"

# On GitHub: zip the app for the release and stop here.
if [ -n "${CI:-}" ]; then
  ditto -c -k --keepParent "$APP" Punch-Cursor.zip
  exit 0
fi

# Disk image with the usual "drag to Applications" window
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "Punch Cursor.dmg"
hdiutil create -volname "Punch Cursor" -srcfolder "$STAGE" -ov -format UDZO "Punch Cursor.dmg" >/dev/null
rm -rf "$STAGE" "$APP"

echo "Done. Drag Punch Cursor onto Applications, then open it from there."
open "Punch Cursor.dmg"
