#!/usr/bin/env bash
# One whole round of the full measurement (mezo-r36n9.534): every area is run in turn, and a judge worker scores each
# function as soon as its area's results are collected. `run` makes real, paid model calls; the judge runs on the
# owner's subscription (cost 0).
#
#   scripts/eval/full-measure-round.sh --phase MEASURE --round m1 --half tuning [--judge-rounds m1] \
#       [--areas chat,day,memory,decision,long,pattern,character,other] [--limit N] [--overrides <file> [--changed-only]] [--no-judge]
#
# --areas a,b/c,d/e runs the groups side by side, each in its own copy of the checkout (two Maven runs must not share
# one target folder). The ledger is locked per write and shared, and no two areas write the same result file.
# --overrides <file> adds a tuning round's settings to every area; --changed-only then runs only the functions whose own
# key is in that file (a stage's block needs its parent function's key there too).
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

phase="" round="" half="" judge_rounds="" areas="chat,day,memory,decision,long,pattern,character,other" limit="" overrides="" changed_only=false judge=true
while [[ $# -gt 0 ]]; do
  case "$1" in
    --phase) phase="$2"; shift 2 ;;
    --round) round="$2"; shift 2 ;;
    --half) half="$2"; shift 2 ;;
    --judge-rounds) judge_rounds="$2"; shift 2 ;;
    --areas) areas="$2"; shift 2 ;;
    --limit) limit="$2"; shift 2 ;;
    --overrides) overrides="$2"; shift 2 ;;
    --changed-only) changed_only=true; shift ;;
    --no-judge) judge=false; shift ;;
    *) echo "unknown argument $1" >&2; exit 2 ;;
  esac
done
[[ "$changed_only" == false || -n "$overrides" ]] || { echo "--changed-only needs --overrides" >&2; exit 2; }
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
  [[ -z "$overrides" || " $* " == *" --overrides "* ]] || args+=(--overrides "$overrides")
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

# The switched-off functions need their switch on, together with the tuning round's settings.
off_overrides="$OFF_FILE"
if [[ -n "$overrides" ]]; then
  [[ -f "$overrides" ]] || { echo "no overrides file at $overrides" >&2; exit 2; }
  overrides="$(cd "$(dirname "$overrides")" && pwd)/$(basename "$overrides")"
  off_overrides="$LOGS/switched-off-with-overrides.properties"
  { cat "$OFF_FILE"; echo; cat "$overrides"; } >"$off_overrides"
fi

# The area's functions that have a setting of their own in the overrides file, comma separated.
changed_in() {
  node -e '
    const fs = require("fs");
    const keys = new Set([...fs.readFileSync(process.argv[2], "utf8").matchAll(/^[^#\n]*?\[([^\]]+)\]=/gm)].map((m) => m[1]));
    const cases = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
    console.log([...new Set(cases.map((c) => c.feature))].filter((f) => keys.has(f)).join(","));' "$CASES/$1.json" "$overrides"
}

run_areas() {  # one group of areas, one after the other; returns the number of failed passes
local failed=0 area area_list on
IFS=',' read -r -a area_list <<<"$1"
for area in "${area_list[@]}"; do
  if [[ "$changed_only" == true ]]; then
    on="$(changed_in "$area")"
    [[ -z "$on" ]] || run_pass "$area" "$area" --feature "$on" || failed=$((failed + 1))
  elif [[ "$area" == other ]]; then
    # production's switches for everything they allow, then the switched-off functions in their own pass
    on="$(node -e '
      const off = new Set(process.argv[2].split(","));
      const cases = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
      console.log([...new Set(cases.map((c) => c.feature))].filter((f) => !off.has(f)).join(","));' "$CASES/other.json" "$OFF_FEATURES")"
    run_pass other other --feature "$on" || failed=$((failed + 1))
    run_pass other other-switched-off --feature "$OFF_FEATURES" --overrides "$off_overrides" || failed=$((failed + 1))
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
return "$failed"
}

# A copy of the tracked files plus the compiled classes; results, ledger and logs stay in this checkout.
lane_copy() {
  mkdir -p "$1"
  (cd "$REPO" && git ls-files -z -co --exclude-standard -- ':!ios' ':!docs' | rsync -a --from0 --files-from=- ./ "$1/")
  [[ ! -d "$REPO/backend/target" ]] || rsync -a --exclude eval --exclude surefire-reports "$REPO/backend/target" "$1/backend/"
}

failed=0
IFS='/' read -r -a lanes <<<"$areas"
lane_pids=()
if [[ "${#lanes[@]}" -gt 1 ]]; then
  export FULL_MEASURE_ROOT="$ROOT"
  export FULL_MEASURE_LEDGER="${FULL_MEASURE_LEDGER:-$HOME/.local/state/mezo-eval/full-measure-ledger.jsonl}"
fi
for ((i = 1; i < ${#lanes[@]}; i++)); do
  dir="${FULL_MEASURE_LANES:-${TMPDIR:-/tmp}}/full-measure-lane$i"
  lane_copy "$dir" || { echo "no copy for lane $i" >&2; exit 2; }
  (FM="$dir/scripts/eval/full-measure.sh"; run_areas "${lanes[$i]}") &
  lane_pids+=("$!")
done
run_areas "${lanes[0]}" || failed=$?
for pid in ${lane_pids[@]+"${lane_pids[@]}"}; do wait "$pid" || failed=$((failed + $?)); done
touch "$DONE"
echo "$(stamp) runs over, $failed failed pass(es)"

if [[ "$judge" == true ]]; then
  wait "$judge_pid"
  echo "$(stamp) judge over (exit $?)"
  [[ ! -s "$LOGS/judge-problems.log" ]] || { echo "judge problems:"; sort "$LOGS/judge-problems.log" | cut -c10- | sort | uniq -c | head -40; }
fi
"$FM" ledger | grep -E "^[A-Z]+ |^claude|^openai"
exit "$failed"
