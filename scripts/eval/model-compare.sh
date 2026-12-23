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
CAP_SET=false
OPENAI_CAP=10
OPENAI_BUFFER=0.5
OPENAI_JUDGE_RESERVE=3
# The judge is Claude (owner, 2026-12-18, mezo-r36n9.507), on the owner's subscription through the local claude CLI
# (mezo-r36n9.524); --judge-via api uses API credit instead. Empty = the judge script's default for the model.
JUDGE_MODEL=claude-opus-5-5
JUDGE_VIA=
JUDGE_RESERVE=7.5
MODE=full
ROOT_OVERRIDE=
SKIP_ACTIONS=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry) MODE=dry ;;
    --claude) MODE=claude ;;
    --claude-retest) MODE=claude-retest ;;
    --claude-dry) MODE=claude-dry ;;
    --claude-report) MODE=claude-report ;;
    --only-report) MODE=report ;;
    --cap) CAP="$2"; CAP_SET=true; shift ;;
    --openai-cap) OPENAI_CAP="$2"; shift ;;
    --openai-judge-reserve) OPENAI_JUDGE_RESERVE="$2"; shift ;;
    --judge-model) JUDGE_MODEL="$2"; shift ;;
    --judge-via) JUDGE_VIA="$2"; shift ;;
    --root) ROOT_OVERRIDE="$2"; shift ;;
    --skip-actions) SKIP_ACTIONS=true ;;
    *) echo "unknown argument $1" >&2; exit 2 ;;
  esac
  shift
done
if [[ "$MODE" == claude* ]]; then
  ROOT="$REPO/backend/target/eval/claude-compare"
  PUBLISH="$REPO/docs/superpowers/research/claude-compare"
  if [[ "$CAP_SET" == false ]]; then CAP=50; fi
  JUDGE_RESERVE=8
fi
[[ -z "$ROOT_OVERRIDE" ]] || ROOT="$ROOT_OVERRIDE"

model_of() {
  case "$1" in
    L56) echo gpt-5.6-luna ;; L6|L6-low) echo gpt-6-luna ;; T56) echo gpt-5.6-terra ;;
    T61) echo gpt-6.1-terra ;; S62) echo gpt-6.2-sol ;;
    CH55) echo claude-haiku-5-5 ;; CS55) echo claude-sonnet-5-5 ;;
    CO55) echo claude-opus-5-5 ;; *) echo "unknown arm $1" >&2; exit 2 ;;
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

openai_spent() {
  node --input-type=module -e "
    import { readItems } from '$REPO/scripts/eval/model-compare-judge.mjs';
    import fs from 'node:fs';
    const generation = readItems('$ROOT').filter(x => x.model?.startsWith('gpt-'))
      .reduce((s,x)=>s+(Number(x.costUsd)||0),0);
    const judge = fs.existsSync('$ROOT/judge.jsonl')
      ? fs.readFileSync('$ROOT/judge.jsonl','utf8').split('\\n').filter(Boolean).map(l=>JSON.parse(l))
        .filter(v=>(v.judgeModel??'gpt-').startsWith('gpt-')).reduce((s,v)=>s+(v.judgeCostUsd||0),0) : 0;
    console.log((generation+judge).toFixed(4));"
}

run_arm() { # arm limit budget
  local arm="$1" limit="$2" budget="$3" model starting budget_left
  starting="$(spent)"
  model="$(model_of "$arm")"
  local common=(-q -Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true -Dmezo.eval.arm="$arm"
    -Dmezo.eval.model="$model" -Dmezo.eval.budget-usd="$budget" -Dmezo.eval.output-root="$ROOT"
    -Dsurefire.failIfNoSpecifiedTests=false)
  [[ -n "$limit" ]] && common+=(-Dmezo.eval.limit="$limit")
  echo "== arm $arm ($model), budget $budget USD"
  (cd "$REPO/backend" && ./mvnw test -Dtest=ModelCompareEvalIT "${common[@]}" 2>&1 | tail -25) || echo "!! ModelCompareEvalIT failed for $arm"
  budget_left="$(node -e "console.log(Math.max(0, $budget - ($(spent) - $starting)).toFixed(4))")"
  common=(-q -Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true -Dmezo.eval.arm="$arm"
    -Dmezo.eval.model="$model" -Dmezo.eval.budget-usd="$budget_left" -Dmezo.eval.output-root="$ROOT"
    -Dsurefire.failIfNoSpecifiedTests=false)
  [[ -n "$limit" ]] && common+=(-Dmezo.eval.limit="$limit")
  case "$arm" in
    L56|L6|T56|T61|CH55|CS55|CO55)
      if [[ "$SKIP_ACTIONS" == false && "$(node -e "console.log($budget_left > 0.05)")" == true ]]; then
        (cd "$REPO/backend" && ./mvnw test -Dtest=ChatActionEvalIT "${common[@]}" 2>&1 | tail -15) || echo "!! ChatActionEvalIT failed for $arm"
      fi ;;
  esac
  echo "   spent so far: $(spent) USD"
}

if [[ "$MODE" == dry || "$MODE" == claude-dry ]]; then
  rm -rf "$ROOT"
  mkdir -p "$ROOT" && TZ=Europe/Budapest date +%F > "$ROOT/run-date"
  if [[ "$MODE" == claude-dry ]]; then
    run_arm CH55 1 0.5
  else
    run_arm L6 2 0.5
  fi
  node "$REPO/scripts/eval/model-compare-judge.mjs" --root "$ROOT" --cap 0.5 --limit 1 --repass 0 --model "$JUDGE_MODEL" ${JUDGE_VIA:+--via "$JUDGE_VIA"} || echo "!! judge stopped"
  node "$REPO/scripts/eval/model-compare-report.mjs" --root "$ROOT" --volumes "$PUBLISH/volumes.json"
  echo "dry run spend: $(spent) USD"
  rm -rf "$ROOT-dry" && mv "$ROOT" "$ROOT-dry"
  exit 0
fi

if [[ "$MODE" == full || "$MODE" == claude || "$MODE" == claude-retest ]]; then
  mkdir -p "$ROOT" && [[ -f "$ROOT/run-date" ]] || TZ=Europe/Budapest date +%F > "$ROOT/run-date"
  if [[ "$MODE" == claude-retest ]]; then
    # Keep the first, adapter-broken judging artifact for diagnosis; new answers need fresh blind scores.
    [[ ! -f "$ROOT/judge.jsonl" ]] || mv -f "$ROOT/judge.jsonl" "$ROOT/judge-before-text-fix.jsonl"
    [[ ! -f "$ROOT/summary.json" ]] || cp -f "$ROOT/summary.json" "$ROOT/summary-before-text-fix.json"
    arms=(CH55 CS55 CO55)
  elif [[ "$MODE" == claude ]]; then
    arms=(L6 T61 CH55 CS55 CO55)
  else
    arms=(L6 L56 L6-low T61 T56 S62)
  fi
  for arm in "${arms[@]}"; do
    left="$(node -e "console.log(Math.max(0, $CAP - $JUDGE_RESERVE - $(spent)).toFixed(4))")"
    if [[ "$MODE" == claude && ( "$arm" == L* || "$arm" == T* ) ]]; then
      left="$(node -e "console.log(Math.max(0, Math.min($left, $OPENAI_CAP - $OPENAI_BUFFER - $([[ "$JUDGE_MODEL" == gpt-* ]] && echo "$OPENAI_JUDGE_RESERVE" || echo 0) - $(openai_spent))).toFixed(4))")"
      if [[ "$(node -e "console.log($left <= 0.05)")" == true ]]; then
        echo "!! OpenAI generation budget used up; skipping $arm"
        continue
      fi
    fi
    if [[ "$(node -e "console.log($left <= 0.05)")" == true ]]; then
      echo "!! budget for generation used up before arm $arm (cap $CAP, judge reserve $JUDGE_RESERVE)"; break
    fi
    run_arm "$arm" "" "$left"
  done
  judge_cap="$CAP"
  if [[ "$MODE" == claude* && "$JUDGE_MODEL" == gpt-* ]]; then
    judge_cap="$(node -e "console.log(Math.min($CAP, $(spent) + Math.max(0, $OPENAI_CAP - $OPENAI_BUFFER - $(openai_spent))).toFixed(4))")"
  fi
  node "$REPO/scripts/eval/model-compare-judge.mjs" --root "$ROOT" --cap "$judge_cap" --model "$JUDGE_MODEL" ${JUDGE_VIA:+--via "$JUDGE_VIA"} || echo "!! judge stopped (exit $?)"
fi

node "$REPO/scripts/eval/model-compare-report.mjs" --root "$ROOT" --volumes "$REPO/docs/superpowers/research/ai-modell-osszevetes/volumes.json" --publish "$PUBLISH"
echo "total spend: $(spent) USD (cap $CAP)"
