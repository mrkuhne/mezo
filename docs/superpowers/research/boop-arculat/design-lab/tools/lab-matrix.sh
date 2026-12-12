#!/bin/bash
# Captures the comparison matrix: every concept × every tab, light at three scroll positions and dark at the top,
# plus the states, the shared sheets and the workout flow. Output: build/shots/*.jpg
#   tools/lab-matrix.sh <udid> <app> [concepts, default "A B C D E"]
set -euo pipefail
UDID="$1"; APP="$2"; CONCEPTS="${3:-A B C D E}"
HERE="$(cd "$(dirname "$0")" && pwd)"; OUT="$HERE/../build/shots"; mkdir -p "$OUT"
shot() { local name="$1"; shift; INSTALLED_APP="$APP" "$HERE/lab-shot.sh" "$UDID" "$APP" "$OUT/$name.jpg" -chrome NO "$@" > /dev/null; }
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun simctl install "$UDID" "$APP"
for C in $CONCEPTS; do
  for T in ma naplo edzes test; do
    for Y in 0 800 1600; do shot "$C-$T-light-$Y" -concept "$C" -tab "$T" -appearance light -scrollY "$Y"; done
    shot "$C-$T-dark-0" -concept "$C" -tab "$T" -appearance dark
  done
  shot "$C-ma-light-2400" -concept "$C" -tab ma -appearance light -scrollY 2400
  shot "$C-state-empty" -concept "$C" -tab ma -state empty
  shot "$C-state-offline" -concept "$C" -tab test -state offline
  shot "$C-state-loading" -concept "$C" -tab edzes -state loading
  shot "$C-naplo-day3" -concept "$C" -tab naplo -day 3
  shot "$C-sheet-capture" -concept "$C" -tab ma -sheet capture
  WAIT=3 shot "$C-sheet-boop" -concept "$C" -tab ma -sheet boop -boop gondolkodik
  shot "$C-sheet-checkin" -concept "$C" -tab naplo -sheet checkin
  shot "$C-workout-briefing" -concept "$C" -tab edzes -workout briefing
  WAIT=6.5 shot "$C-workout-completion" -concept "$C" -tab edzes -workout completion
  echo "$C done"
done
