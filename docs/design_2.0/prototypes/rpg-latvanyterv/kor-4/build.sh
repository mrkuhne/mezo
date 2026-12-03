#!/bin/bash
# Builds the round 3 prototype and starts it: ./build.sh <simulator udid> [screen 1…19] [-hour 21.5 -weather snow …].
# The app goes to $OUT.
set -euo pipefail
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
here="$(cd "$(dirname "$0")" && pwd)"; udid="$1"; screen="${2:-0}"
out="${OUT:-${TMPDIR:-/tmp}/rpg-kor-4}"; app="$out/RpgWorld.app"; id=hu.boop.rpgworld.kor4
mkdir -p "$app"
xcrun -sdk iphonesimulator swiftc -parse-as-library -O -target arm64-apple-ios26.0-simulator "$here"/App/*.swift -o "$app/RpgWorld"
cp "$here"/art/*.png "$here"/art/living*.json "$app/"
xcrun -sdk iphonesimulator metal -target air64-apple-ios26.0-simulator "$here"/App/Living.metal -o "$app/living.metallib"
cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$id</string><key>CFBundleExecutable</key><string>RpgWorld</string>
<key>CFBundleName</key><string>Völgy</string><key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1</string><key>CFBundleVersion</key><string>1</string>
<key>MinimumOSVersion</key><string>26.0</string><key>UILaunchScreen</key><dict/>
<key>CFBundleDevelopmentRegion</key><string>hu</string>
<key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string></array>
</dict></plist>
PLIST
xcrun simctl install "$udid" "$app"
xcrun simctl launch --terminate-running-process "$udid" "$id" -screen "$screen" "${@:3}"
