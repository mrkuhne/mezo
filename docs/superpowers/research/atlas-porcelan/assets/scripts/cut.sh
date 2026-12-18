#!/bin/bash
# [CIRCLE=cx,cy,r] cut.sh <raw.png> <scene>-<m|f> — raw picture -> trimmed transparent PNG (cut/r8) -> the app's catalog.
# CIRCLE adds a ball the lift left out (it keeps one subject only), in the raw picture's pixels.
# A picture that already has a transparent background only goes through clean.py; the others are lifted first.
set -e
cd "$(dirname "$0")/.."; CAT=../../../../../ios/Boop/Assets.xcassets/Porcelan; N=pc-fig-$2; mkdir -p cut/r8; T=$(mktemp -d)
if python3 -c "import sys;from PIL import Image;i=Image.open(sys.argv[1]);sys.exit(0 if i.mode=='RGBA' and i.getchannel('A').getextrema()[0]==0 else 1)" "$1"; then cp "$1" "$T/l.png"
elif [ -n "$CIRCLE" ]; then swift scripts/lift.swift "$1" "$T/b.png" 4000 full; python3 scripts/add-circle.py "$1" "$T/b.png" "$T/l.png" "$CIRCLE"
else swift scripts/lift.swift "$1" "$T/l.png" 1200; fi
python3 scripts/clean.py "$T/l.png" "cut/r8/$N.png" 840
mkdir -p "$CAT/$N.imageset"; cp "cut/r8/$N.png" "$CAT/$N.imageset/$N.png"
[ -f "$CAT/$N.imageset/Contents.json" ] || sed "s/pc-fig-suly-m/$N/g" "$CAT/pc-fig-suly-m.imageset/Contents.json" > "$CAT/$N.imageset/Contents.json"
