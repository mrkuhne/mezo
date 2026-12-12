#!/bin/bash
# Launches the built lab in one simulator with the given launch arguments and saves a screenshot.
#   tools/lab-shot.sh <udid> <app-path> <out.jpg> [launch arguments…]
# e.g. tools/lab-shot.sh $UDID build/main/…/BoopLab.app shots/b-ma.jpg -concept B -tab ma -appearance light -chrome NO
# Arguments: -concept A…E · -tab ma|naplo|edzes|test · -appearance light|dark · -state normal|loading|empty|offline|error
#   -scrollY <points> · -chrome NO (hides the lab handle) · -sheet capture|boop|calendar|account|score|yesterday|experts|checkin
#   -workout briefing|running|completion|done · -day 0…6 · -gallery YES · -compare YES -with <letter> · -boop <state>
# The JPG is 660 px wide (half of the device pixels) to keep it light; set FULL=1 for the full-size PNG next to it.
set -euo pipefail
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
UDID="$1"; APP="$2"; OUT="$3"; shift 3
BUNDLE=io.mrkuhne.boop.arculatlab
xcrun simctl bootstatus "$UDID" -b > /dev/null 2>&1 || true
if [ "${INSTALLED_APP:-}" != "$APP" ]; then xcrun simctl install "$UDID" "$APP"; fi
xcrun simctl terminate "$UDID" "$BUNDLE" > /dev/null 2>&1 || true
xcrun simctl launch "$UDID" "$BUNDLE" "$@" > /dev/null
sleep "${WAIT:-2.2}"
mkdir -p "$(dirname "$OUT")"
PNG="${OUT%.jpg}.png"
xcrun simctl io "$UDID" screenshot "$PNG" > /dev/null 2>&1
sips -s format jpeg -s formatOptions 78 -Z "${EDGE:-1434}" "$PNG" --out "$OUT" > /dev/null
[ "${FULL:-0}" = "1" ] || rm -f "$PNG"
echo "$OUT"
