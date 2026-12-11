#!/usr/bin/env bash
# Napi állapot — collect (prod, read-only) → render PDF → keep a local copy.
# Usage: scripts/napi-jelentes/run.sh [YYYY-MM-DD] [summary.md]
#   day defaults to yesterday (Europe/Budapest); with a summary file the PDF gets Claude's summary on top.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DAY="${1:-$(TZ=Europe/Budapest date -v-1d +%F)}"
SUMMARY="${2:-}"
WORK="${NAPI_ALLAPOT_WORK:-$HOME/Documents/Boop napi állapot/.work}"
OUT="$HOME/Documents/Boop napi állapot"
mkdir -p "$WORK" "$OUT"
DATA="$WORK/data-$DAY.json"
[ -s "$DATA" ] && [ -n "$SUMMARY" ] || python3 "$HERE/collect.py" --day "$DAY" --out "$DATA" >/dev/null
python3 "$HERE/render.py" "$DATA" --out-dir "$WORK" ${SUMMARY:+--summary "$SUMMARY"} >/dev/null
python3 "$HERE/check_privacy.py" "$WORK/napi-allapot-$DAY.html"
cp "$WORK/napi-allapot-$DAY.pdf" "$OUT/"
echo "data=$DATA"
echo "signals=$WORK/napi-allapot-$DAY-signals.json"
echo "pdf=$OUT/napi-allapot-$DAY.pdf"
