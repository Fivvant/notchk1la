#!/bin/bash
set -eu
cd "$(dirname "$0")"
./build.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/image" dist
ditto notchk1la.app "$work/image/notchk1la.app"
ln -s /Applications "$work/image/Applications"
version=$(plutil -extract CFBundleShortVersionString raw notchk1la.app/Contents/Info.plist)
name="notchk1la-$version-$(uname -m).dmg"
hdiutil create -quiet -ov -volname notchk1la -srcfolder "$work/image" -format UDZO -fs HFS+ "dist/$name"
hdiutil verify -quiet "dist/$name"
cd dist
shasum -a 256 "$name" > "$name.sha256"
