#!/bin/bash
# Build dist/Bring-to-Mac.dmg. The app holds only this project's files: setup.sh downloads MetalSharp and Valve's DLLs.
# Signed ad hoc, not notarized: macOS asks for confirmation the first time.
set -euo pipefail
K="$(cd "$(dirname "$0")/.." && pwd)"; cd "$K"
VERSION="${1:-0.4.0}"; D="$K/dist"; S="$D/stage"; A="$S/Bring to Mac.app"
rm -rf "$S"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources/aoe4-mac"
shasum -a 256 -c SHA256SUMS
swiftc -O -swift-version 5 -target arm64-apple-macos26.0 -o "$A/Contents/MacOS/AoE4Mac" installer/main.swift
cp -R setup.sh SHA256SUMS LICENSE LICENSES games README.md README.pt-BR.md audio display fex mullion steam-bridge steam-tool scripts tests wine "$A/Contents/Resources/aoe4-mac/"
cp installer/AppIcon.icns "$A/Contents/Resources/"   # drawn by installer/make-icon.swift
cat > "$A/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>AoE4Mac</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIdentifier</key><string>io.github.rescosta.aoe4-mac</string>
<key>CFBundleName</key><string>Bring to Mac</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "$A"; codesign --verify --strict "$A"
ln -s /Applications "$S/Applications"
cp installer/AppIcon.icns "$S/.VolumeIcon.icns"
# The disk's "custom icon" flag can only be set on a mounted, writable image; compress it afterwards.
rm -f "$D/Bring-to-Mac.dmg" "$D/rw.dmg"; mkdir -p "$D/mnt"
hdiutil create -quiet -volname "Bring to Mac" -srcfolder "$S" -fs HFS+ -format UDRW "$D/rw.dmg"
hdiutil attach -quiet -nobrowse -mountpoint "$D/mnt" "$D/rw.dmg"
xattr -wx com.apple.FinderInfo 0000000000000000040000000000000000000000000000000000000000000000 "$D/mnt"
hdiutil detach -quiet "$D/mnt"; rmdir "$D/mnt"
hdiutil convert -quiet "$D/rw.dmg" -format UDZO -o "$D/Bring-to-Mac.dmg"; rm -f "$D/rw.dmg"
rm -rf "$S"; ls -la "$D/Bring-to-Mac.dmg"; shasum -a 256 "$D/Bring-to-Mac.dmg"
