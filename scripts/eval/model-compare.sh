#!/usr/bin/env bash
# Per-feature model quality vs price comparison (mezo-r36n9.466). Real OpenAI calls: needs OPENAI_API_KEY.
#
#   scripts/eval/model-compare.sh --dry            # one arm (L6), 2 items per feature, judge 2 items: <= ~0.5 USD
#   scripts/eval/model-compare.sh [--cap 15]       # every arm, then judge, then report (hard cap in USD)
#   scripts/eval/model-compare.sh --only-report    # re-aggregate existing results
#
# Results: backend/target/eval/model-compare/<arm>/<feature>.jsonl, judge.jsonl, summary.json;
# the committed copy goes to docs/superpowers/research/ai-modell-osszevetes/.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
ROOT="$REPO/backend/target/eval/model-compare"
PUBLISH="$REPO/docs/superpowers/research/ai-modell-osszevetes"
CAP=15
JUDGE_RESERVE=7.5
MODE=full
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry) MODE=dry ;;
    --only-report) MODE=report ;;
    --cap) CAP="$2"; shift ;;
    *) echo "unknown argument $1" >&2; exit 2 ;;
  esac
  shift
done

model_of() {
  case "$1" in
    L56) echo gpt-5.6-luna ;; L6|L6-low) echo gpt-6-luna ;; T56) echo gpt-5.6-terra ;;
    T61) echo gpt-6.1-terra ;; S62) echo gpt-6.2-sol ;; *) echo "unknown arm $1" >&2; exit 2 ;;
  esac
}

spent() {
  node --input-type=module -e "
    import { readItems, spentUsd } from '$REPO/scripts/eval/model-compare-judge.mjs';
    import fs from 'node:fs';
    const j = fs.existsSync('$ROOT/judge.jsonl') ? fs.readFileSync('$ROOT/judge.jsonl','utf8').split('\n').filter(Boolean)
      .reduce((s,l)=>s+(JSON.parse(l).judgeCostUsd||0),0) : 0;
    console.log((spentUsd(readItems('$ROOT')) + j).toFixed(4));"
}

run_arm() { # arm limit budget
  local arm="$1" limit="$2" budget="$3" model
  model="$(model_of "$arm")"
  local common=(-q -Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true -Dmezo.eval.arm="$arm"
    -Dmezo.eval.model="$model" -Dmezo.eval.budget-usd="$budget" -Dsurefire.failIfNoSpecifiedTests=false)
  [[ -n "$limit" ]] && common+=(-Dmezo.eval.limit="$limit")
  echo "== arm $arm ($model), budget $budget USD"
  (cd "$REPO/backend" && ./mvnw test -Dtest=ModelCompareEvalIT "${common[@]}" 2>&1 | tail -25) || echo "!! ModelCompareEvalIT failed for $arm"
  case "$arm" in
    L56|L6|T56|T61)
      (cd "$REPO/backend" && ./mvnw test -Dtest=ChatActionEvalIT "${common[@]}" 2>&1 | tail -15) || echo "!! ChatActionEvalIT failed for $arm" ;;
  esac
  echo "   spent so far: $(spent) USD"
}

if [[ "$MODE" == dry ]]; then
  rm -rf "$ROOT"
  mkdir -p "$ROOT" && TZ=Europe/Budapest date +%F > "$ROOT/run-date"
  run_arm L6 2 0.5
  node "$REPO/scripts/eval/model-compare-judge.mjs" --root "$ROOT" --cap 0.5 --limit 1 --repass 0 || echo "!! judge stopped"
  node "$REPO/scripts/eval/model-compare-report.mjs" --root "$ROOT" --volumes "$PUBLISH/volumes.json"
  echo "dry run spend: $(spent) USD"
  rm -rf "$ROOT-dry" && mv "$ROOT" "$ROOT-dry"
  exit 0
fi

if [[ "$MODE" == full ]]; then
  mkdir -p "$ROOT" && [[ -f "$ROOT/run-date" ]] || TZ=Europe/Budapest date +%F > "$ROOT/run-date"
  for arm in L6 L56 L6-low T61 T56 S62; do
    left="$(node -e "console.log(Math.max(0, $CAP - $JUDGE_RESERVE - $(spent)).toFixed(4))")"
    if [[ "$(node -e "console.log($left <= 0.05)")" == true ]]; then
      echo "!! budget for generation used up before arm $arm (cap $CAP, judge reserve $JUDGE_RESERVE)"; break
    fi
    run_arm "$arm" "" "$left"
  done
  node "$REPO/scripts/eval/model-compare-judge.mjs" --root "$ROOT" --cap "$CAP" || echo "!! judge stopped (exit $?)"
fi

node "$REPO/scripts/eval/model-compare-report.mjs" --root "$ROOT" --volumes "$PUBLISH/volumes.json" --publish "$PUBLISH"
echo "total spend: $(spent) USD (cap $CAP)"
