#!/bin/bash
# Builds the Design Lab for the iOS Simulator.
#   tools/lab-build.sh            -> the whole lab                      (build/main)
#   tools/lab-build.sh C          -> a sandbox with only concept C real (build/sandbox-C), the other four as stubs,
#                                    so a concept can be built while the others are still being written
# Prints the path of the built app on the last line.
set -euo pipefail
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
LAB="$(cd "$(dirname "$0")/.." && pwd)"
ONE="${1:-}"
if [ -z "$ONE" ]; then
  SRC="$LAB"; OUT="$LAB/build/main"
else
  SRC="$LAB/build/sandbox-$ONE/src"; OUT="$LAB/build/sandbox-$ONE"
  mkdir -p "$SRC"
  rsync -a --delete --exclude 'Concepts/' "$LAB/BoopLab.xcodeproj" "$LAB/BoopLab" "$SRC/"
  mkdir -p "$SRC/BoopLab/Concepts"
  rsync -a --delete "$LAB/BoopLab/Concepts/$ONE" "$SRC/BoopLab/Concepts/"
  for X in A B C D E; do
    [ "$X" = "$ONE" ] && continue
    mkdir -p "$SRC/BoopLab/Concepts/$X"
    printf 'import SwiftUI\n\nstruct Concept%sRoot: View { var body: some View { Text("%s") } }\n' "$X" "$X" > "$SRC/BoopLab/Concepts/$X/Concept${X}Root.swift"
  done
fi
LOG="$OUT/build.log"; mkdir -p "$OUT"
if ! xcodebuild build -project "$SRC/BoopLab.xcodeproj" -scheme BoopLab -configuration Debug \
     -destination 'generic/platform=iOS Simulator' -derivedDataPath "$OUT" ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
     CODE_SIGNING_ALLOWED=NO > "$LOG" 2>&1; then
  grep -E "error:|error " "$LOG" | sed "s|$SRC/||" | sort -u | head -60
  echo "BUILD FAILED (full log: $LOG)"
  exit 1
fi
echo "$OUT/Build/Products/Debug-iphonesimulator/BoopLab.app"
