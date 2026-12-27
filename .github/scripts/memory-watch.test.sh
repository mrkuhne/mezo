#!/usr/bin/env bash
# Tests for memory-watch.sh (mezo-r36n9.485.16). No network: `gh` and `curl` are stubs on PATH that only record.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$1 $2" >> "$GH_LOG"
if [ "$1 $2" = "issue list" ]; then
  [ -n "${GH_LIST_FAILS:-}" ] && exit 1
  printf '%s\n' ${GH_OPEN_ISSUE:-}
fi
if [ "$1 $2" = "issue view" ]; then
  [ -n "${GH_VIEW_FAILS:-}" ] && exit 1
  printf '%s\n' "${GH_ISSUE_TOUCHED:-0}"   # what the script's -q would print: epoch seconds of updatedAt
fi
exit 0
STUB
cat > "$TMP/bin/curl" <<'STUB'
#!/usr/bin/env bash
out=""; while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done
printf '%s' "$CURL_BODY" > "$out"; printf '%s' "${CURL_CODE:-200}"
STUB
chmod +x "$TMP/bin/gh" "$TMP/bin/curl"
export PATH="$TMP/bin:$PATH" GH_LOG="$TMP/gh.log" REPO=o/r STATUS_URL=http://stub MEMORY_HEALTH_TOKEN=t

fail=0
assert_eq() { if [ "$1" = "$2" ]; then echo "ok   - $3"; else echo "FAIL - $3: got '$1' want '$2'"; fail=1; fi; }
writes() { grep -c -E '^(issue (create|close|comment)|label create)' "$GH_LOG" 2>/dev/null || true; }
now_iso() { date -u +%Y-%m-%dT%H:%M:%SZ; }
run() { : > "$GH_LOG"; OUT=$(env "$@" bash "$DIR/memory-watch.sh" 2>&1); RC=$?; }

# ── An invented verdict never touches a real issue, whatever DRY_RUN says (the 2026-12-26 false alarms). ──
for s in red stale unreachable; do
  run SIMULATE=$s DRY_RUN=0
  assert_eq "$(writes)" "0" "simulate=$s with DRY_RUN=0 writes nothing"
  assert_eq "$RC" "1" "simulate=$s still exits 1"
done
run SIMULATE=green DRY_RUN=0 GH_OPEN_ISSUE=7
assert_eq "$(writes)" "0" "simulate=green does not close an open alert"

# ── DRY_RUN is understood the way people type it. ──
export CURL_BODY='{"status":"red","checkedAt":"'"$(now_iso)"'","red":["embed_canary"],"yellow":[]}'
for v in 1 true yes; do
  run DRY_RUN=$v
  assert_eq "$(writes)" "0" "DRY_RUN=$v writes nothing on a red answer"
done

# ── The real thing: red opens one issue, an open one gets a comment, green closes it, yellow is not an alert. ──
run DRY_RUN=0
assert_eq "$(grep -c '^issue create' "$GH_LOG")" "1" "red answer opens an issue"
assert_eq "$RC" "1" "red answer exits 1"
run DRY_RUN=0 GH_OPEN_ISSUE=7
assert_eq "$(grep -c '^issue comment' "$GH_LOG")/$(grep -c '^issue create' "$GH_LOG")" "1/0" "an open alert gets a comment, not a second issue"
run DRY_RUN=0 GH_OPEN_ISSUE=7 GH_ISSUE_TOUCHED="$(( $(date -u +%s) - 3600 ))"
assert_eq "$(writes)/$RC" "0/1" "an alert updated an hour ago gets no second comment, the run stays red"
run DRY_RUN=0 GH_OPEN_ISSUE=7 GH_ISSUE_TOUCHED="$(( $(date -u +%s) - 7 * 3600 ))"
assert_eq "$(grep -c '^issue comment' "$GH_LOG")" "1" "an alert untouched for seven hours is reminded"
run DRY_RUN=0 GH_OPEN_ISSUE=7 GH_VIEW_FAILS=1
assert_eq "$(grep -c '^issue comment' "$GH_LOG")" "1" "an unreadable alert age reminds rather than stays silent"
export CURL_BODY='{"status":"yellow","checkedAt":"'"$(now_iso)"'","red":[],"yellow":["used_share"]}'
run DRY_RUN=0 GH_OPEN_ISSUE=7
assert_eq "$(grep -c '^issue close' "$GH_LOG")/$RC" "1/0" "yellow counts as recovered and closes the alert"
run DRY_RUN=0
assert_eq "$(writes)/$RC" "0/0" "yellow with no open alert does nothing"

run DRY_RUN=0 GH_OPEN_ISSUE="7 9"
assert_eq "$(grep -c '^issue close' "$GH_LOG")" "2" "recovery closes every open alert"

# ── A failed list call is not "no open alert": nothing is opened or closed, and the run is red. ──
export CURL_BODY='{"status":"red","checkedAt":"'"$(now_iso)"'","red":["embed_canary"],"yellow":[]}'
run DRY_RUN=0 GH_LIST_FAILS=1
assert_eq "$(writes)/$RC" "0/1" "red answer + failed list call opens nothing"
export CURL_BODY='{"status":"green","checkedAt":"'"$(now_iso)"'","red":[],"yellow":[]}'
run DRY_RUN=0 GH_LIST_FAILS=1
assert_eq "$(writes)/$RC" "0/1" "green answer + failed list call closes nothing"

# ── Stale, unreachable, and a hostile body. ──
export CURL_BODY='{"status":"green","checkedAt":"2020-01-01T00:00:00Z","red":[],"yellow":[]}'
run DRY_RUN=1; assert_eq "$(echo "$OUT" | head -1)" "memory health: stale" "an old check is stale"
export CURL_BODY='oops'; run DRY_RUN=1 CURL_CODE=404
assert_eq "$(echo "$OUT" | head -1)" "memory health: unreachable (404)" "a 404 is unreachable"
export CURL_BODY='{"status":"red","checkedAt":"'"$(now_iso)"'","red":["embed_canary","Titkos Szöveg 42","x; rm -rf"]}'
run DRY_RUN=1
assert_eq "$(echo "$OUT" | head -1)" "memory health: red (embed_canary)" "only well-formed keys leave the answer"
assert_eq "$(echo "$OUT" | grep -c 'Titkos\|rm -rf')" "0" "nothing else of the body is echoed"

[ "$fail" = "0" ] && echo "✅ memory-watch tests passed." || { echo "❌ memory-watch tests failed."; exit 1; }
