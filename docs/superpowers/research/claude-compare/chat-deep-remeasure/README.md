# Deep chat, measured again with the fixed judge — 2026-12-17 (`mezo-r36n9.496`)

Five models, the same 20 questions about four **invented** personas, same blind judge (GPT-6.2 Sol). Code: `main` at
`9adbce7bd` (v3.132.0) with test defaults, so the Atlas memory switches that production has on were off. Unlike the
first run, the judge saw the context snapshot and every tool result. 100 answers, 0 errors. Spend: $3.835 generation +
$0.763 judge + $0.018 trial = **$4.62** (embedding side calls not counted). Owner approval: at most $5.

## Result

| | Luna | Terra | Haiku | Sonnet | Opus |
| --- | ---: | ---: | ---: | ---: | ---: |
| **Asked-for numbers right (checked by hand)** | 19/20 | **20/20** | 17/20 | **20/20** | **20/20** |
| Answers with a wrong side remark (by hand, among facts = 1) | 0 | 0 | 5 | 8 | 5 |
| Judge: facts, 1–5 | 4.75 | 4.75 | 2.65 | 2.55 | 2.45 |
| Judge: instructions | 4.65 | 5.00 | 3.65 | 3.60 | 3.40 |
| Judge: usefulness | 4.55 | 4.85 | 3.40 | 3.90 | 3.70 |
| Judge: Hungarian | 4.65 | 4.85 | 3.50 | 3.75 | 3.90 |
| Judge: facts = 1 | 1/20 | 1/20 | 11/20 | 11/20 | 12/20 |
| Median answer length (characters) | 236 | 328 | 717 | 1,040 | 1,173 |
| Median / p95 time | 19.8 / 55.2 s | 22.9 / 66.9 s | 12.8 / 35.0 s | 15.5 / 28.8 s | 18.5 / 50.0 s |
| Cost per question | $0.0024 | $0.0156 | $0.0037 | $0.0531 | $0.1170 |
| Monthly at 232 deep questions | $0.56 | $3.62 | $0.85 | $12.31 | $27.15 |

**Reading.** Sonnet, Opus and Terra all gave every requested number correctly. The Claude models lose points on what
they add: three to four times longer answers with side remarks, some of them wrong. Terra gives the same correct core,
shorter, with no wrong side remark found, at about 30 % of Sonnet's price, but its median answer took 7 s longer.

## How far to trust the facts score

Every first-pass facts = 1 (36 answers) was checked by hand against the seeded data:

| | Luna | Terra | Haiku | Sonnet | Opus | All |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| The requested number is wrong | 1 | 0 | 3 | 0 | 0 | 4 |
| The requested number is right, a side remark is wrong | 0 | 0 | 5 | 8 | 5 | 18 |
| Harsh: an opinion, an estimate or a trivial wording | 0 | 0 | 2 | 3 | 7 | 12 |
| The judge is wrong | 0 | 1 | 1 | 0 | 0 | 2 |

- **Requested number wrong:** Luna missed one run (`ilona-edzes-het`); Haiku counted 3 workouts instead of 4
  (`mate-edzes-het`), gave 7.7 h instead of 7.9 h (`mate-alvas-energia`) and called an existing night missing
  (`bence-alvas-het`). In both lookup cases Haiku's answer itself says that the day was missing from what it got.
- **Typical wrong side remark:** "all three nights were under 6 hours" when one was 6.1; a Sunday called Saturday; a 7 g
  fat surplus said to explain most of a 156 kcal surplus. The weightiest is Opus on `anna-mit-valtoztassak`: it took the
  goal's start weight for a measurement and concluded that she is not losing weight, while the log shows −1.0 kg.
- **The judge miscounts.** On `ilona-alvas-energia` it rejected the group sizes 11 and 11 in four answers. The data gives
  exactly 11 and 11. For Sonnet and Opus another remark in the same answer was wrong, so they stay in the second row.
- Only facts = 1 verdicts were audited in full. For the other answers the requested numbers were checked, not every
  side remark, so the true number of wrong side remarks can be higher in every column. The classification is one reader's.
- Two of 35 repeated facts verdicts moved between 1 and 4–5. One judge model, from the OpenAI family; no second judge.

## "Requested facts mentioned" is not a quality measure

The automatic count gives Luna 21, Terra 22, Haiku 26, Sonnet 28 and Opus 32 of 38. The gap is almost only **format**: the
check looks for "6,6" and misses "6 óra 36 perc", and looks for "1500" and misses the more exact "1465 kcal". The same
check produced the 18/23/27/27 figures of the first run, so its claim that Claude mentions more of the requested facts
does not hold either. Tracked as a follow-up.

## Compared with the first run

Facts rose for every arm once the judge saw the data (Luna 2.55 → 4.75, Terra 2.80 → 4.75, Haiku 1.35 → 2.65, Sonnet
1.60 → 2.55, Opus 1.55 → 2.45). The order between the families did not change. The answers are new too, and the chat now
finds runs, so the change is not from the judge alone.

Raw answers, lookups and verdicts: `raw/`. Automatic aggregate: `summary.json` (its "recommended" field is the older
heuristic, not a decision).

## Where the money goes — three questions with a per-call breakdown (2026-12-18, `mezo-r36n9.503`)

Three questions again on Sonnet and Terra, with one row per model call (`check.rounds`, raw in `raw-rounds/`). Spend
$0.21; the whole exercise is now at $4.83 of the approved $5. Three questions are a picture, not a statistic.

One deep question makes five calls: the planner twice (decides what to look up), the answer, the source attribution
and the follow-up suggestions. In production under Claude the planner and the answer run on Sonnet (smart tier) and the
last two on Haiku; the measurement ran all five on the arm's model, which overstates Sonnet by about $0.005 a question.

| Per question | Sonnet | Terra |
| --- | ---: | ---: |
| Planner prompt, tokens (same text) | 21,200 | 15,200 |
| Planner, two calls, prompt cached | $0.011–0.014 | $0.003–0.005 |
| Planner, first call after a 5-minute gap | **$0.056** | $0.016 |
| Answer call, output tokens (thinking + text) | 870–2,730 | 295–1,260 |
| Answer call | $0.011–0.033 | $0.002–0.008 |
| Whole question, cache warm | $0.026–0.053 | $0.007–0.015 |
| Whole question, cache cold | **$0.086** | $0.024 |

What makes Sonnet about 3.5 times Terra here:

1. **List price is double** ($2 / $10 against $1 / $5 per million tokens in / out).
2. **The same prompt is about 39 % more tokens** on Claude's tokenizer (21.2k against 15.2k).
3. **The planner's 21k-token prompt dominates.** On Claude a cache miss pays a write surcharge ($2.50 per million):
   $0.052 for the first question after five quiet minutes. A single user asks a few questions a day, so most real
   questions are cache-cold; the 20-question run was mostly warm. **The monthly estimates above ($12.31 Sonnet, $3.62
   Terra) are therefore low for both**: at the cold price 232 questions are about $20 and $5.6.
4. **Effort is `high` on the smart tier.** Sonnet's answer call spends roughly half to two thirds of its output on
   thinking (estimated; Claude's thinking tokens are not logged separately). Anthropic's own guidance for Sonnet 5.5:
   "For chat and other latency-sensitive work, start with `medium` or `low`."
5. **Longer visible answers** (a small part of the cost, the main part of the wrong side remarks).

Why the side remarks: `ChatService.SYSTEM_PROMPT` has no length limit ("Ne told fel, de ne is csonkold le") and asks for
interpretation ("Van véleményed. Ha feltűnik valami az adatban, mondd ki … hogy szerinted mit jelent"; the good example
ends with "Szerintem az alvás a különbség"). The prompt was tuned on OpenAI models, which follow this sparingly; the
Claude models follow it in full.

Levers, none measured yet:

- `reasoning-effort.features["companion_chat/send"]: medium` (or `low`) under Claude: configuration only.
- Planner on Haiku under Claude (`feature-models["companion_chat/conversation_plan"]`): configuration only; cuts the
  planner to about a twentieth. Risk: Haiku's two lookup-window misses in the 20-question run came from this step.
- A Claude-only style rule (requested number first, at most a set number of sentences, interpretation only when asked or
  clearly supported): code, in the prompt.
- A smaller planner prompt helps every provider; not yet investigated.
- Lookup windows: "the last 7 days and the 7 before" asked with a 14-day window that includes the empty today loses a
  day. A tool-side fix would help every model.
