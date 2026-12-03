#!/usr/bin/env bash
# One-time copy of Boop into the RPG app (mezo-r36n9.247.2, decision #184; plan 2026-12-03-rpg-hat-terulet Task 1).
# Copies the app, the kit, the Lock Screen card and the tests into ios/Rpg*, renames the modules and the identity, and
# leaves every Boop file untouched. After the first run the copy is edited by hand; re-running it refuses to overwrite.
# Usage: ios/tools/rpg-fork.sh   (from anywhere; works on the checkout it lives in)
set -euo pipefail
ios="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ios"
[[ -e Rpg || -e RpgKit ]] && { echo "ios/Rpg already exists: the fork is done, edit the copy by hand" >&2; exit 1; }

copy() { rsync -a --exclude '.build' --exclude 'build' --exclude '.swiftpm' --exclude 'xcuserdata' "$1/" "$2/"; }
copy Boop Rpg
copy BoopKit RpgKit
copy BoopLive RpgLive
copy BoopWidgets RpgWidgets
copy BoopTests RpgTests
mkdir -p Rpg.xcodeproj
cp Boop.xcodeproj/project.pbxproj Rpg.xcodeproj/project.pbxproj
cp Boop-Info.plist Rpg-Info.plist
cp BoopWidgets-Info.plist RpgWidgets-Info.plist
cp Boop.entitlements Rpg.entitlements
cp BoopWidgets.entitlements RpgWidgets.entitlements

# Module folders inside the kit.
for m in API Core Design Shared; do mv "RpgKit/Sources/Boop$m" "RpgKit/Sources/Rpg$m"; done
for t in CoreTests SharedTests; do mv "RpgKit/Tests/Boop$t" "RpgKit/Tests/Rpg$t"; done
rm -rf RpgKit/Tests/BoopDesignTests   # the RPG kit gets its own tests (spec §11)

# Names inside every copied text file: modules, targets, identity. Swift type names (BoopApp, BoopChat…) stay:
# „Boop" is still the character's name. Visible app-name strings are rewritten by hand.
files=$(grep -rlI -e 'Boop' -e 'io\.mrkuhne\.boop' Rpg RpgKit RpgLive RpgWidgets RpgTests Rpg.xcodeproj \
  Rpg-Info.plist RpgWidgets-Info.plist Rpg.entitlements RpgWidgets.entitlements || true)
for f in $files; do
  perl -pi -e '
    s/io\.mrkuhne\.boop/io.mrkuhne.rpg/g;
    s/\bBoop(API|Core|Design|Shared|Kit|Live|Widgets|Tests|CoreTests|SharedTests)\b/Rpg$1/g;
    s/\bimport Boop\b/import Rpg/g;
  ' "$f"
done

# The project file: the app target, its product and its files.
perl -pi -e '
  s/\bBoop\.app\b/Rpg.app/g; s/\/Boop";/\/Rpg";/g;
  s/path = Boop;/path = Rpg;/; s/\/\* Boop \*\//\/* Rpg *\//g;
  s/name = Boop;/name = Rpg;/; s/productName = Boop;/productName = Rpg;/; s/remoteInfo = Boop;/remoteInfo = Rpg;/;
  s/Boop-Info\.plist/Rpg-Info.plist/g; s/default=Boop\.entitlements/default=Rpg.entitlements/g;
  s/INFOPLIST_KEY_CFBundleDisplayName = Boop;/INFOPLIST_KEY_CFBundleDisplayName = "Boop RPG";/g;
  s/"A Boop /"A Boop RPG /g;
' Rpg.xcodeproj/project.pbxproj
mkdir -p Rpg.xcodeproj/xcshareddata/xcschemes Rpg.xcodeproj/project.xcworkspace/xcshareddata/swiftpm
cp Boop.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved Rpg.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/
perl -pe 's/\bBoop\.app\b/Rpg.app/g; s/"Boop"/"Rpg"/g; s/BoopTests/RpgTests/g; s/Boop\.xcodeproj/Rpg.xcodeproj/g' \
  Boop.xcodeproj/xcshareddata/xcschemes/Boop.xcscheme > Rpg.xcodeproj/xcshareddata/xcschemes/Rpg.xcscheme
sed -i '' '/BoopDesignTests/d' RpgKit/Package.swift
echo "forked into ios/Rpg*; next: build RpgKit and the Rpg scheme"
