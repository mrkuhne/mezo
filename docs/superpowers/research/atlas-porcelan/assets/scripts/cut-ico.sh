#!/bin/bash
# [FILL=1] cut-ico.sh <raw.png> <key> — raw icon picture -> trimmed transparent PNG (cut/ico, 300 px) -> the app's catalog
# (pc-ico-<key>). The lift alone drops pale or separate parts; key-union.py adds them back (FILL=1: closed-in pale areas too).
set -e
cd "$(dirname "$0")/.."; CAT=../../../../../ios/Boop/Assets.xcassets/Porcelan; N=pc-ico-$2; mkdir -p cut/ico; T=$(mktemp -d)
swift scripts/lift.swift "$1" "$T/b.png" 4000 full
python3 scripts/key-union.py "$1" "$T/b.png" "$T/l.png" ${FILL:+fill}
python3 scripts/clean.py "$T/l.png" "cut/ico/$N.png" 300
mkdir -p "$CAT/$N.imageset"; cp "cut/ico/$N.png" "$CAT/$N.imageset/$N.png"
[ -f "$CAT/$N.imageset/Contents.json" ] || sed "s/pc-fig-suly-m/$N/g" "$CAT/pc-fig-suly-m.imageset/Contents.json" > "$CAT/$N.imageset/Contents.json"
