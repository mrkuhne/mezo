#!/bin/bash
# Builds the five-design Ma spike without an Xcode project and installs it on the given simulator.
# Usage: build.sh <simulator-udid>     (simulator only; the bundle id is never installed on a phone)
set -euo pipefail
UDID="${1:?usage: build.sh <simulator-udid>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
RES="$HERE/../boop-ios-spike/BoopSpike/Res"   # the repo's free-licence photo library (see its CREDITS.md)
APP="$HERE/build/MaOtTerv.app"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"

rm -rf "$APP" && mkdir -p "$APP"
xcrun --sdk iphonesimulator swiftc -target arm64-apple-ios26.0-simulator -sdk "$SDK" \
  -swift-version 5 -parse-as-library -Onone "$HERE"/MaOtTerv/*.swift -o "$APP/MaOtTerv"
cp "$HERE/Info.plist" "$APP/Info.plist"

# name in the spike : file in the photo library
for par in reggel:reggelfeny kaja:zab kaja2:csirke-sq sport:edz-sulyzo egeszseg:aura-erdo \
           alvas:nap-ebredes-sq alkony:aura-alkony naplo:nap-lista ut:aura-futas taj:taj; do
  cp "$RES/${par#*:}.jpg" "$APP/${par%%:*}.jpg"
done

codesign --force --sign - "$APP" >/dev/null 2>&1
xcrun simctl install "$UDID" "$APP"
echo "installed io.mrkuhne.boop.spike.maotterv on $UDID"
