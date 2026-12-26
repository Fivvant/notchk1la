#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.cargo/bin:$PATH"
export MACOSX_DEPLOYMENT_TARGET=13.0
cargo build --release
app=notchk1la.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
icons="$tmp/AppIcon.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" assets/icon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
  retina=$((size*2))
  sips -z "$retina" "$retina" assets/icon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$app/Resources/AppIcon.icns"
cp target/release/notchk1la "$app/MacOS/notchk1la"
cat > "$app/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleExecutable</key><string>notchk1la</string>
<key>CFBundleIdentifier</key><string>io.github.k1la0000.notchk1la</string>
<key>CFBundleName</key><string>notchk1la</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon.icns</string>
<key>CFBundleShortVersionString</key><string>0.2.1</string>
<key>CFBundleVersion</key><string>3</string>
<key>LSUIElement</key><true/>
<key>NSPasteboardUsageDescription</key><string>Для локальной истории скопированных файлов и текста.</string>
</dict></plist>
PLIST
mkdir -p "$app/Resources/"{en,ru}.lproj
echo '"NSPasteboardUsageDescription" = "Keep a local history of copied files and text."; ' > "$app/Resources/en.lproj/InfoPlist.strings"
echo '"NSPasteboardUsageDescription" = "Для локальной истории скопированных файлов и текста."; ' > "$app/Resources/ru.lproj/InfoPlist.strings"
codesign --force --sign - notchk1la.app
