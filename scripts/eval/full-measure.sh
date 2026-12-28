#!/usr/bin/env bash
# The full measurement of every AI function on Claude (mezo-r36n9.534). `run` makes real, paid model calls.
#
#   scripts/eval/full-measure.sh run --phase MEASURE --area day --round m1 --half tuning \
#       [--feature <key>] [--limit 3] [--overrides <file>] [--day 2026-12-02] [--dry-run] \
#       [--via subscription]   (plain calls through the local claude CLI: free, for comparing versions while tuning)
#   scripts/eval/full-measure.sh judge  --rounds m1 --half tuning --feature <key> [judge flags]
#   scripts/eval/full-measure.sh report --rounds m1,m2 [report flags]
#   scripts/eval/full-measure.sh ledger [--json]
#
# Results live in docs/superpowers/research/claude-compare/full-measure/, outside target/. The spend ledger every run
# writes is ONE file for every checkout and worktree of this machine (~/.local/state/mezo-eval/, or
# FULL_MEASURE_LEDGER): a branch cut before the last run must not start from a smaller total. ledger.jsonl in the repo
# is its copy for the record, refreshed after every command that can spend.
# FULL_MEASURE_ROOT and FULL_MEASURE_MVNW exist for the script's own test (the ledger is then the root's own file).
set -euo pipefail

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
ROOT="${FULL_MEASURE_ROOT:-$REPO/docs/superpowers/research/claude-compare/full-measure}"
MVNW="${FULL_MEASURE_MVNW:-./mvnw}"
RECORD="$ROOT/ledger.jsonl"
if [[ -n "${FULL_MEASURE_LEDGER:-}" ]]; then
  LEDGER="$FULL_MEASURE_LEDGER"
elif [[ -n "${FULL_MEASURE_ROOT:-}" || -z "${HOME:-}" ]]; then
  LEDGER="$RECORD"
else
  LEDGER="$HOME/.local/state/mezo-eval/full-measure-ledger.jsonl"
fi

die() {
  echo "$*" >&2
  exit 2
}

lines_of() {
  [[ -f "$1" ]] && wc -l <"$1" | tr -d ' ' || echo 0
}

# Before reading the ledger: a machine that has none yet starts from the repo's record; a record longer than the
# working ledger means spend this file does not know about, and nothing may run on top of that.
ledger_ready() {
  [[ "$LEDGER" != "$RECORD" ]] || return 0
  local have rec
  have="$(lines_of "$LEDGER")"
  rec="$(lines_of "$RECORD")"
  if [[ ! -f "$LEDGER" && "$rec" -gt 0 ]]; then
    mkdir -p "$(dirname "$LEDGER")"
    cp "$RECORD" "$LEDGER"
  elif [[ "$rec" -gt "$have" ]]; then
    die "the ledger record in the repo has $rec lines, the working ledger $LEDGER only $have: reconcile them by hand"
  fi
}

ledger_record() {
  [[ "$LEDGER" == "$RECORD" || ! -f "$LEDGER" ]] || cp "$LEDGER" "$RECORD"
}

run() {
  local phase="" area="" round="" half="" feature="" limit="" overrides="" via="" day=2026-12-02 dry=false
  while [[ $# -gt 0 ]]; do
    if [[ "$1" == --dry-run ]]; then dry=true; shift; continue; fi
    [[ $# -ge 2 && -n "$2" ]] || die "$1 needs a value"
    case "$1" in
      --phase) phase="$2" ;;
      --area) area="$2" ;;
      --round) round="$2" ;;
      --half) half="$2" ;;
      --feature) feature="$2" ;;
      --limit) limit="$2" ;;
      --overrides) overrides="$2" ;;
      --via) via="$2" ;;
      --day) day="$2" ;;
      *) die "unknown argument $1" ;;
    esac
    shift 2
  done
  [[ -n "$phase" && -n "$area" && -n "$round" && -n "$half" ]] || die "run needs --phase, --area, --round and --half"
  [[ "$half" == tuning || "$half" == held ]] || die "--half is tuning or held"
  [[ "$round" =~ ^[A-Za-z0-9._-]+$ && "$round" != .* ]] || die "--round may hold letters, digits, dot, dash, underscore"

  local cmd=("$MVNW" test -Dtest=FullMeasureEvalIT -Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true
    -Dmezo.eval.arm=PC -Dsurefire.failIfNoSpecifiedTests=false -Dmezo.eval.phase="$phase" -Dmezo.eval.area="$area"
    -Dmezo.eval.round="$round" -Dmezo.eval.half="$half" -Dmezo.eval.day="$day" -Dmezo.eval.ledger="$LEDGER"
    -Dmezo.eval.resume-dir="$ROOT/raw/$round/PC")
  [[ -z "$feature" ]] || cmd+=(-Dmezo.eval.feature="$feature")
  [[ -z "$limit" ]] || cmd+=(-Dmezo.eval.limit="$limit")
  [[ -z "$via" || "$via" == subscription ]] || die "--via takes only subscription"
  [[ -z "$via" ]] || cmd+=(-Dmezo.eval.via="$via")
  if [[ -n "$overrides" ]]; then
    [[ -f "$overrides" ]] || die "no overrides file at $overrides"
    # Maven runs from backend/, so the path must not be relative
    cmd+=(-Dmezo.eval.overrides-file="$(cd "$(dirname "$overrides")" && pwd)/$(basename "$overrides")")
  fi

  if [[ "$dry" == true ]]; then
    printf 'cd backend &&'
    printf ' %q' "${cmd[@]}"
    printf '\n'
    return 0
  fi

  # names only: a key's value must never reach the output
  local key
  for key in ANTHROPIC_API_KEY OPENAI_API_KEY; do
    [[ -n "${!key:-}" ]] || die "$key is not set: refusing to start"
  done
  ledger_ready
  if ! node "$REPO/scripts/eval/eval-ledger.mjs" --file "$LEDGER" >/dev/null; then
    echo "the ledger is over a limit or unreadable (full-measure.sh ledger): refusing to start" >&2
    exit 1
  fi

  local status=0
  (cd "$REPO/backend" && "${cmd[@]}" 2>&1 | tail -25) || status=$?
  # also after a failure: the finished cases are already paid for
  node "$REPO/scripts/eval/full-measure-report.mjs" --collect "$REPO/backend/target/eval/full-measure/$round" \
    --into "$ROOT/raw/$round/PC"
  ledger_record
  [[ "$status" -eq 0 ]] || echo "!! FullMeasureEvalIT failed (exit $status)" >&2
  return "$status"
}

[[ $# -gt 0 ]] || die "usage: full-measure.sh run|judge|report|ledger ..."
command="$1"
shift
case "$command" in
  run) run "$@" ;;
  judge)
    ledger_ready
    status=0
    node "$REPO/scripts/eval/model-compare-judge.mjs" --root "$ROOT" --ledger "$LEDGER" "$@" || status=$?
    ledger_record
    exit "$status"
    ;;
  report) node "$REPO/scripts/eval/full-measure-report.mjs" --root "$ROOT" "$@" ;;
  ledger)
    ledger_ready
    ledger_record
    node "$REPO/scripts/eval/eval-ledger.mjs" --file "$LEDGER" "$@"
    ;;
  *) die "unknown command $command (run, judge, report or ledger)" ;;
esac
