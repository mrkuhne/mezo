---
title: AI model quality vs price per feature (eval)
type: research
updated: 2026-12-14
issue: mezo-r36n9.466
---

# AI model quality vs price per feature — 2026-12-14

Owner page (Hungarian): https://claude.ai/artifact/LpLmvVuytARC9LVhdjHZis (built by `build_page.mjs` from
`summary.json` + `blind-pairs.json`). Spec `docs/superpowers/specs/2026-12-14-ai-modell-osszevetes-design.md`, plan
`docs/superpowers/plans/2026-12-14-ai-modell-osszevetes.md`. No production model was changed by this work.

## Reproduce

```bash
scripts/eval/model-compare.sh --dry          # one arm, 2 items per feature, judge 1 item: ~0.25 USD
scripts/eval/model-compare.sh --cap 15       # all arms + judge + report (~7.5 USD, ~4 h wall time)
scripts/eval/model-compare.sh --only-report  # re-aggregate backend/target/eval/model-compare
node docs/superpowers/research/ai-modell-osszevetes/build_page.mjs   # owner page from summary.json
```

Needs `OPENAI_API_KEY`, Docker (Testcontainers). Per arm: `./mvnw test -Dtest=ModelCompareEvalIT
-Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true -Dmezo.eval.arm=<L56|L6|T56|T61|L6-low|S62>` and the
same for `ChatActionEvalIT`. Afterwards unset the API keys before a normal suite run.

## What ran

- 4 invented personas (`backend/src/test/resources/eval/model-compare/personas.json`), 28 days of data each.
- Arms: `L56` gpt-5.6-luna, `L6` gpt-6-luna, `T56` gpt-5.6-terra, `T61` gpt-6.1-terra (production efforts),
  `L6-low` gpt-6-luna at effort low (background features), `S62` gpt-6.2-sol (weekly review, hypothesis; it cannot
  carry tools on Chat Completions).
- Deterministic: chat action cards (79 `ChatActionEvalIT` cases), fact merge (20 labelled pairs, accuracy), meal
  text (20 meals, 100 − median abs % kcal error).
- Judged: chat deep (20), feed (12), weekly review (4), memoir (4), character (4), profile (4), hypothesis (4) by
  blinded `gpt-6.3-astra`, effort low, 4 criteria 1–5, grounded on the first call's captured system + user input
  (persona data for chat). 20 % re-judged with another order: top-arm consistency 4/6.
- Spend: generation 3.91 USD + judge 3.60 USD = 7.51 USD; trial runs 0.72 USD; **total 8.23 USD** (cap 15).

## Results (quality 0–100 · mean cost per item · p50 latency)

| Feature | Now | Recommended | Confidence |
|---|---|---|---|
| chat_deep | T56 55 · 4.05 c · 12.8 s | **T61** 69 · 1.58 c · 14.3 s (L6 64 · 0.28 c) | likely |
| chat_actions | L56 92 · 0.028 c | **L6** 95 · 0.013 c | sure (machine) |
| proactive_feed | L56 55 · 0.25 c | **T61** 90 · 1.20 c (1 error / 12) | sure (both judges) |
| proactive_weekly_review | L56 34 · 0.60 c | **T61** 84 · 1.37 c | likely (n=4) |
| proactive_memoir | L56 41 · 0.17 c | **T61** 70 · 0.73 c | uncertain (n=4, judges differ) |
| character | L56 59 · 0.033 c | **L6** 89 · 0.012 c | likely (n=4) |
| companion_fact_merge | L56 95 · 0.013 c | **L6-low** 95 · 0.006 c | sure (machine) |
| companion_profile | L56 30 · 0.086 c | **T61** 88 · 0.36 c | uncertain (judges disagree) |
| companion_hypothesis | T56 69 · 12.7 c | **S62** 100 · 10.4 c | likely (both judges, n=4) |
| meal_draft | L56 86 (13.6 % kcal err) · 0.051 c | **L6** 89 (10.9 %) · 0.022 c | sure (machine) |

Monthly for the cost audit's average user (`volumes.json`, synthetic-data scale, so absolute numbers are low; the
ratios matter): 13.62 USD now → 8.02 USD with the recommendations (chat deep on L6 instead of T61: 5.01 USD).
Full numbers: `summary.json`.

## Judge bias (important)

The judge is from the 6.x family. A blinded independent check by Claude (sonnet, same rubric and inputs, 22 items
incl. every re-judged item) gave the 6.x arms a **+5.9** point lead over 5.6, the astra judge **+15.7**; top-arm
agreement 11/22, Pearson r 0.38 over 108 answers. Both see 6.x ≥ 5.6, but astra inflates the gap. Therefore a
recommendation is "sure" only where a machine check decides or both judges agree, and the owner's 10 blind pairs
(`blind-pairs.json`, key in `blind-key.json`) calibrate the rest. Agreement per feature: feed 5/6 and hypothesis 3/3
agree with astra; chat deep and profile mostly not.

## Caveats

- 4-item features are small samples. Meal photos were not measured (no invented photos).
- Embedding calls are excluded from cost (same embedder in every arm). Late async calls after a test's DB reset are
  lost (FK error once in the full run).
- The 6.x models need the same wiring as today (tools only with reasoning effort none on Chat Completions); 6.2 Sol
  and 6.3 Astra cannot carry tools there (Responses API needed).
