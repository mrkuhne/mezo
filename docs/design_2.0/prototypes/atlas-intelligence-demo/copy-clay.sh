#!/bin/sh
# Copies the app's clay icons and the figures this showcase uses into AtlasDemo/Clay.xcassets (gitignored).
# actool does not follow symlinked image sets, and the pictures stay out of git: run this once before building.
set -e
cd "$(dirname "$0")"
SRC=../../../../ios/Boop/Assets.xcassets/Porcelan
DST=AtlasDemo/Clay.xcassets
mkdir -p "$DST"
printf '{\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n' > "$DST/Contents.json"
find "$DST" -maxdepth 1 -name '*.imageset' -exec rm -rf {} +
for s in $(ls "$SRC" | grep -E '^pc-(ico|obj|body)-|^pc-fig-(beszelget|kiserlet|tervez|foto|naptar|iras|joslat|tukor|profil|reggel|piheno|regen|terem|meres|szunet|este|eletmod|kesz|siker|nincsnet)-'); do
  cp -R "$SRC/$s" "$DST/$s"
done
echo "copied $(ls "$DST" | grep -c imageset) image sets"
