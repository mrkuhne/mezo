#!/usr/bin/env bash
# Builds Boop RPG (Debug, invented data until the account is connected, #172) and installs it next to Boop on the
# cabled iPhone with the owner's free Personal Team (mezo-r36n9.247.2).
# Weekly: the free signing profile lasts 7 days, so run this once a week.
# Exit codes: 0 ok · 2 no team id · 3 no iPhone · 4 build failed · 5 install failed
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="$(cd "$(dirname "$0")/../.." && pwd)"

team="${BOOP_TEAM:-$(cat "$HOME/.config/boop/team" 2>/dev/null || true)}"
team="$(echo "$team" | tr -d '[:space:]')"
if [[ -z "$team" ]]; then
  echo "Hiányzik a fejlesztői csapat azonosítója. Írd be egy sorba ide: ~/.config/boop/team" >&2
  exit 2
fi

devices="$(mktemp)"
xcrun devicectl list devices --json-output "$devices" >/dev/null 2>&1 || true
udid="$(python3 - "$devices" <<'PY'
import json, sys
try:
    devs = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception:
    devs = []
phones = [d for d in devs
          if d.get("hardwareProperties", {}).get("platform") == "iOS"
          and d.get("connectionProperties", {}).get("transportType") not in (None, "sameMachine")
          and d.get("connectionProperties", {}).get("pairingState") == "paired"
          and (d["connectionProperties"].get("transportType") == "wired"
               or d["connectionProperties"].get("tunnelState") == "connected")]
phones.sort(key=lambda d: d["connectionProperties"].get("transportType") != "wired")
print(phones[0]["hardwareProperties"]["udid"] if phones else "")
PY
)"
rm -f "$devices"
if [[ -z "$udid" ]]; then
  echo "Nem látok iPhone-t. Dugd be kábellel, oldd fel a képernyőt, és ha kérdezi, bízz meg a gépben." >&2
  exit 3
fi

extra=()   # the RPG app has no paid-team entitlements yet; the free Personal Team signs it

mkdir -p "$root/ios/build"
echo "Építem a Boop RPG-t a telefonodra…"
if ! xcodebuild -project "$root/ios/Rpg.xcodeproj" -scheme Rpg -configuration Debug \
     -destination "id=$udid" -allowProvisioningUpdates -skipPackagePluginValidation \
     -derivedDataPath "$root/ios/build/rpg-device" DEVELOPMENT_TEAM="$team" ${extra[@]+"${extra[@]}"} build > "$root/ios/build/install-rpg.log" 2>&1; then
  echo "Az építés nem sikerült. A részletek: ios/build/install-rpg.log" >&2
  exit 4
fi

app="$root/ios/build/rpg-device/Build/Products/Debug-iphoneos/Rpg.app"
echo "Telepítem…"
if ! xcrun devicectl device install app --device "$udid" "$app" >> "$root/ios/build/install-rpg.log" 2>&1; then
  echo "A telepítés nem sikerült. Ha az első alkalom: Beállítások › Általános › VPN és eszközkezelés › Megbízom. Részletek: ios/build/install-rpg.log" >&2
  exit 5
fi
xcrun devicectl device process launch --device "$udid" io.mrkuhne.rpg >> "$root/ios/build/install-rpg.log" 2>&1 || true

until="$(date -v+7d '+%Y. %m. %d.')"
echo "Kész: a Boop RPG 7 napig fut a telefonodon (lejár: $until)."
