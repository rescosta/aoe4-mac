#!/bin/bash
# Build dist/AoE4-Mac.dmg. The app holds only this project's files: setup.sh downloads MetalSharp and Valve's DLLs.
# Signed ad hoc, not notarized: macOS asks for confirmation the first time.
set -euo pipefail
K="$(cd "$(dirname "$0")/.." && pwd)"; cd "$K"
VERSION="${1:-0.2.0}"; D="$K/dist"; S="$D/stage"; A="$S/AoE4 Mac.app"
rm -rf "$S"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources/aoe4-mac"
shasum -a 256 -c SHA256SUMS
swiftc -O -swift-version 5 -target arm64-apple-macos26.0 -o "$A/Contents/MacOS/AoE4Mac" installer/main.swift
cp -R setup.sh SHA256SUMS LICENSE LICENSES README.md README.pt-BR.md display fex steam-bridge steam-tool scripts tests "$A/Contents/Resources/aoe4-mac/"
cat > "$A/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>AoE4Mac</string>
<key>CFBundleIdentifier</key><string>io.github.rescosta.aoe4-mac</string>
<key>CFBundleName</key><string>AoE4 Mac</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force --sign - "$A"; codesign --verify --strict "$A"
ln -s /Applications "$S/Applications"
rm -f "$D/AoE4-Mac.dmg"
hdiutil create -quiet -volname "AoE4 Mac" -srcfolder "$S" -format UDZO "$D/AoE4-Mac.dmg"
rm -rf "$S"; ls -la "$D/AoE4-Mac.dmg"; shasum -a 256 "$D/AoE4-Mac.dmg"
