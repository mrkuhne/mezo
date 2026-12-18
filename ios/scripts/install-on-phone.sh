#!/usr/bin/env bash
# Builds Boop and installs it on the cabled iPhone with the owner's free Personal Team.
# The free signing profile lasts 7 days from the day it was MADE, and Xcode keeps re-using it until it has run out, so
# installing every day used to leave the same expiry (mezo-r36n9.502). This script therefore sets its own cached
# profiles aside when they are older than BOOP_RENEW_AFTER_HOURS (default 20), which makes Xcode ask for new ones with
# a fresh 7 days (measured 2026-12-18). BOOP_RENEW=1 forces it, BOOP_RENEW=0 switches it off.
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

# Paid Apple team (mezo-r36n9.19): touch ~/.config/boop/paid to sign with push notifications.
# The free Personal Team refuses the Push Notifications capability, so it signs without it.
extra=()
if [[ -f "$HOME/.config/boop/paid" ]]; then
  extra+=(BOOP_APP_ENTITLEMENTS=Boop-Paid.entitlements)   # the app target only, never the widget extension
fi

mkdir -p "$root/ios/build"

# The cached profiles of this app and its widget (never another app's), with their age in hours.
profiles="${BOOP_PROFILE_DIR:-$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles}"
own_profiles() {
  python3 - "$profiles" <<'PY'
import datetime, glob, os, plistlib, subprocess, sys
for path in sorted(glob.glob(os.path.join(sys.argv[1], "*.mobileprovision"))):
    try:
        raw = subprocess.run(["security", "cms", "-D", "-i", path], capture_output=True, check=True).stdout
        info = plistlib.loads(raw)
    except Exception:
        continue
    if info.get("Name", "").split(": ")[-1] not in ("io.mrkuhne.boop", "io.mrkuhne.boop.widgets"):
        continue
    made = info["CreationDate"].replace(tzinfo=datetime.timezone.utc)
    age = (datetime.datetime.now(datetime.timezone.utc) - made).total_seconds() / 3600
    print(f"{int(age)}\t{path}")
PY
}

aside=""
if [[ "${BOOP_RENEW:-auto}" != "0" && -d "$profiles" ]]; then
  limit="${BOOP_RENEW_AFTER_HOURS:-20}"
  while IFS=$'\t' read -r age path; do
    [[ -z "$path" ]] && continue
    if [[ "${BOOP_RENEW:-auto}" == "1" || "$age" -ge "$limit" ]]; then
      [[ -z "$aside" ]] && aside="$(mktemp -d)"
      mv "$path" "$aside/"
    fi
  done < <(own_profiles)
fi

build() {
  xcodebuild -project "$root/ios/Boop.xcodeproj" -scheme Boop -configuration Release \
     -destination "id=$udid" -allowProvisioningUpdates -skipPackagePluginValidation \
     -derivedDataPath "$root/ios/build/device" DEVELOPMENT_TEAM="$team" ${extra[@]+"${extra[@]}"} build > "$root/ios/build/install.log" 2>&1
}

echo "Építem a Boopot a telefonodra…"
if ! build; then
  # No new profile to be had (no net, Apple's service down): put the old ones back and build with them.
  if [[ -n "$aside" ]] && mv "$aside"/*.mobileprovision "$profiles/" 2>/dev/null && build; then
    echo "Nem kaptam új engedélyt az Apple-től, a régivel építettem." >&2
  else
    echo "Az építés nem sikerült. A részletek: ios/build/install.log" >&2
    exit 4
  fi
fi
[[ -n "$aside" ]] && rm -rf "$aside"

app="$root/ios/build/device/Build/Products/Release-iphoneos/Boop.app"
echo "Telepítem…"
if ! xcrun devicectl device install app --device "$udid" "$app" >> "$root/ios/build/install.log" 2>&1; then
  echo "A telepítés nem sikerült. Ha az első alkalom: Beállítások › Általános › VPN és eszközkezelés › Megbízom. Részletek: ios/build/install.log" >&2
  exit 5
fi
xcrun devicectl device process launch --device "$udid" io.mrkuhne.boop >> "$root/ios/build/install.log" 2>&1 || true

# The day the installed profile really runs out (the app's or the widget's, whichever is sooner), in local time.
until="$(python3 - "$app" <<'PY'
import glob, os, plistlib, subprocess, sys
ends = []
for path in [os.path.join(sys.argv[1], "embedded.mobileprovision")] + glob.glob(os.path.join(sys.argv[1], "PlugIns", "*.appex", "embedded.mobileprovision")):
    try:
        raw = subprocess.run(["security", "cms", "-D", "-i", path], capture_output=True, check=True).stdout
        ends.append(plistlib.loads(raw)["ExpirationDate"])
    except Exception:
        pass
if ends:
    import datetime
    end = min(ends).replace(tzinfo=datetime.timezone.utc).astimezone()
    days = round((end - datetime.datetime.now(datetime.timezone.utc)).total_seconds() / 86400)
    print(f"{end:%Y. %m. %d. %H:%M} — még {days} nap")
PY
)"
if [[ -n "$until" ]]; then
  echo "Kész: a Boop a telefonodon van. Az engedélye eddig él: $until."
else
  echo "Kész: a Boop a telefonodon van. A lejárat napját nem tudtam kiolvasni."
fi
