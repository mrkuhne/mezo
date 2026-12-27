#!/usr/bin/env bash
# One whole round of the full measurement (mezo-r36n9.534): every area is run in turn, and a judge worker scores each
# function as soon as its area's results are collected. `run` makes real, paid model calls; the judge runs on the
# owner's subscription (cost 0).
#
#   scripts/eval/full-measure-round.sh --phase MEASURE --round m1 --half tuning [--judge-rounds m1] \
#       [--areas chat,day,memory,decision,long,pattern,character,other] [--limit N] [--no-judge]
#
# --judge-rounds m1,m2 scores two rounds side by side under blind labels (only cases present in both).
# Functions that are switched off in production (rules/switched-off-features.properties) are run in their own pass
# with their switch on, so every other function is measured with production's switches.
# Logs: <root>/raw/<round>/logs/ (not committed). Safe to start again: finished cases and verdicts are skipped.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
ROOT="${FULL_MEASURE_ROOT:-$REPO/docs/superpowers/research/claude-compare/full-measure}"
FM="$REPO/scripts/eval/full-measure.sh"
OFF_FILE="$ROOT/rules/switched-off-features.properties"
OFF_FEATURES="team_chat/open,team_chat/resolve,character_edition/voice"
CASES="$REPO/backend/src/test/resources/eval/full-measure/cases"

phase="" round="" half="" judge_rounds="" areas="chat,day,memory,decision,long,pattern,character,other" limit="" judge=true
while [[ $# -gt 0 ]]; do
  case "$1" in
    --phase) phase="$2"; shift 2 ;;
    --round) round="$2"; shift 2 ;;
    --half) half="$2"; shift 2 ;;
    --judge-rounds) judge_rounds="$2"; shift 2 ;;
    --areas) areas="$2"; shift 2 ;;
    --limit) limit="$2"; shift 2 ;;
    --no-judge) judge=false; shift ;;
    *) echo "unknown argument $1" >&2; exit 2 ;;
  esac
done
[[ -n "$phase" && -n "$round" && -n "$half" ]] || { echo "needs --phase, --round and --half" >&2; exit 2; }
judge_rounds="${judge_rounds:-$round}"
LOGS="$ROOT/raw/$round/logs"
mkdir -p "$LOGS"
DONE="$LOGS/runs-finished"
rm -f "$DONE"
stamp() { date '+%H:%M:%S'; }

# Scores every function file of the round, again and again until the runs are over and a whole pass found nothing new.
judge_worker() {
  local quiet_passes=0 pauses=0
  while true; do
    local finished=false new=0 f feature before after
    [[ -f "$DONE" ]] && finished=true
    for f in "$ROOT/raw/$round/PC"/*.jsonl; do
      [[ -f "$f" ]] || continue
      feature="$(basename "$f" .jsonl)"
      feature="${feature//__//}"
      before="$(wc -l <"$ROOT/judge-${judge_rounds//,/+}.jsonl" 2>/dev/null || echo 0)"
      if ! "$FM" judge --rounds "$judge_rounds" --half "$half" --feature "$feature" >>"$LOGS/judge.log" 2>&1; then
        echo "$(stamp) judge failed for $feature (see judge.log)" >>"$LOGS/judge-problems.log"
        # a usage limit of the subscription: wait, then go on; a missing rubric fails every time and is only listed
        if tail -5 "$LOGS/judge.log" | grep -qiE "usage limit|rate limit|overloaded|429|hit your limit"; then
          pauses=$((pauses + 1))
          [[ "$pauses" -le 36 ]] || { echo "$(stamp) giving up after 36 pauses" >>"$LOGS/judge-problems.log"; return 1; }
          sleep 600
        fi
      fi
      after="$(wc -l <"$ROOT/judge-${judge_rounds//,/+}.jsonl" 2>/dev/null || echo 0)"
      [[ "$after" -gt "$before" ]] && new=$((new + after - before))
    done
    if [[ "$finished" == true && "$new" -eq 0 ]]; then
      quiet_passes=$((quiet_passes + 1))
      [[ "$quiet_passes" -ge 2 ]] && return 0
    else
      quiet_passes=0
    fi
    [[ "$finished" == true ]] || sleep 60
  done
}

run_pass() {  # area, label, extra args...
  local area="$1" label="$2"
  shift 2
  local args=(run --phase "$phase" --area "$area" --round "$round" --half "$half" "$@")
  [[ -z "$limit" ]] || args+=(--limit "$limit")
  echo "$(stamp) run $label"
  if "$FM" "${args[@]}" >"$LOGS/run-$label.log" 2>&1; then
    echo "$(stamp) run $label ok: $(grep -o 'collected [0-9]* new result lines' "$LOGS/run-$label.log" | tail -1)"
  else
    echo "$(stamp) run $label FAILED: $(grep -E 'ERROR|FAILED|refusing|over' "$LOGS/run-$label.log" | tail -3 | cut -c1-300)"
    return 1
  fi
}

if [[ "$judge" == true ]]; then
  judge_worker &
  judge_pid=$!
fi

failed=0
IFS=',' read -r -a area_list <<<"$areas"
for area in "${area_list[@]}"; do
  if [[ "$area" == other ]]; then
    # production's switches for everything they allow, then the switched-off functions in their own pass
    on="$(node -e '
      const off = new Set(process.argv[2].split(","));
      const cases = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
      console.log([...new Set(cases.map((c) => c.feature))].filter((f) => !off.has(f)).join(","));' "$CASES/other.json" "$OFF_FEATURES")"
    run_pass other other --feature "$on" || failed=$((failed + 1))
    run_pass other other-switched-off --feature "$OFF_FEATURES" --overrides "$OFF_FILE" || failed=$((failed + 1))
  else
    run_pass "$area" "$area" || failed=$((failed + 1))
  fi
  # the provider's own limit is reached (production shares the account): nothing else may start
  if grep -qs "the provider refuses every call" "$LOGS"/run-"$area"*.log; then
    echo "$(stamp) the provider refuses every call: stopping the runs"
    break
  fi
  # the ledger says no: nothing else may start
  if ! "$FM" ledger >/dev/null 2>&1; then
    echo "$(stamp) the ledger is over a limit: stopping the runs"
    failed=$((failed + 1))
    break
  fi
done
touch "$DONE"
echo "$(stamp) runs over, $failed failed pass(es)"

if [[ "$judge" == true ]]; then
  wait "$judge_pid"
  echo "$(stamp) judge over (exit $?)"
  [[ ! -s "$LOGS/judge-problems.log" ]] || { echo "judge problems:"; sort "$LOGS/judge-problems.log" | cut -c10- | sort | uniq -c | head -40; }
fi
"$FM" ledger | grep -E "^[A-Z]+ |^claude|^openai"
exit "$failed"
