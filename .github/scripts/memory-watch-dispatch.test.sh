#!/usr/bin/env bash
# Tests for scripts/memory-watch-dispatch.sh (mezo-r36n9.485.45). No network: `gh` is a stub on PATH that only records.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$DIR/../../scripts/memory-watch-dispatch.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$GH_LOG"
if [ "$1 $2" = "run list" ]; then
  [ -n "${GH_LIST_FAILS:-}" ] && exit 1
  printf '%s\n' "${GH_LAST_RUN:-}"   # what the script's -q would print: epoch seconds of createdAt
fi
if [ "$1 $2" = "workflow run" ]; then
  [ -n "${GH_DISPATCH_FAILS:-}" ] && exit 1
fi
exit 0
STUB
chmod +x "$TMP/bin/gh"
export PATH="$TMP/bin:$PATH" GH_LOG="$TMP/gh.log"

fail=0
assert_eq() { if [ "$1" = "$2" ]; then echo "ok   - $3"; else echo "FAIL - $3: got '$1' want '$2'"; fail=1; fi; }
dispatches() { grep -c '^workflow run' "$GH_LOG" 2>/dev/null || true; }
run() { : > "$GH_LOG"; OUT=$(env "$@" bash "$SCRIPT" o/r 2>&1); RC=$?; }
now=$(date +%s)

# ── No run yet, or an old one: dispatch, as a real run on main. ──
run GH_LAST_RUN=
assert_eq "$(dispatches)" "1" "no run yet dispatches"
assert_eq "$RC" "0" "no run yet exits 0"
run GH_LAST_RUN=$((now - 3 * 3600))
assert_eq "$(dispatches)" "1" "a run three hours ago dispatches"
assert_eq "$(grep -c -- '^workflow run memory-watch.yml --repo o/r --ref main -f dry_run=false$' "$GH_LOG")" "1" \
  "the dispatch is a real run on main (dry_run=false), in the named repository"

# ── A recent run, whoever started it, is not doubled. ──
run GH_LAST_RUN=$((now - 600))
assert_eq "$(dispatches)" "0" "a run ten minutes ago is not doubled"
assert_eq "$RC" "0" "a skipped slot exits 0"
assert_eq "$OUT" "" "a skipped slot is silent"
run GH_LAST_RUN=$((now - 600)) MIN_GAP_SECONDS=300
assert_eq "$(dispatches)" "1" "the gap is configurable"

# ── Without the list nothing is dispatched: unknown is not 'no run'. ──
run GH_LIST_FAILS=1
assert_eq "$(dispatches)" "0" "a failed list dispatches nothing"
assert_eq "$RC" "1" "a failed list exits 1"

# ── A failed dispatch is reported. ──
run GH_LAST_RUN= GH_DISPATCH_FAILS=1
assert_eq "$RC" "1" "a failed dispatch exits 1"

# ── DRY_RUN is understood the way people type it. ──
for v in 1 true yes; do
  run GH_LAST_RUN= DRY_RUN=$v
  assert_eq "$(dispatches)" "0" "DRY_RUN=$v dispatches nothing"
done

# ── The repository is required. ──
: > "$GH_LOG"; bash "$SCRIPT" >/dev/null 2>&1; assert_eq "$?" "1" "no repository argument fails"
assert_eq "$(dispatches)" "0" "no repository argument dispatches nothing"

[ "$fail" = "0" ] && echo "memory-watch-dispatch: all passed" || { echo "memory-watch-dispatch: FAILED"; exit 1; }
