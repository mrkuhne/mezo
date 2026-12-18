# Deep chat on Claude: tuning to Terra's level (2026-12-18, `mezo-r36n9.503`)

Owner request: keep OpenAI exactly as measured, give Claude its own settings, and tune Claude on the 20 deep chat
questions until it is close to OpenAI or better. Budget $20; **spent $10.83** (generation $7.76 on Claude and Terra,
judge $3.07). The starting point is [`../chat-deep-remeasure/`](../chat-deep-remeasure/README.md).

## What ships

Under `mezo.companion.llm.claude` only (`application.yml`); the OpenAI and Gemini blocks have no such keys, and
`CompanionPropertiesIT` pins that:

| Setting | Value | Why |
| --- | --- | --- |
| `chat-style` | [`rules/style3.txt`](rules/style3.txt) | Requested number first, no unasked numbers, no cause stated as fact, N closed days, Hungarian wording |
| `planner-style` | [`rules/planner2.txt`](rules/planner2.txt) | `days` counts today, so N days need N+1; advice needs the weight trend |
| `feature-models["companion_chat/conversation_plan"]` | `claude-haiku-5-5` | The planner's 21k-token prompt: $0.002 a question on Haiku, $0.028 to $0.056 on Sonnet |
| `reasoning-effort.smart` | `high` (unchanged) | `medium` and `low` lost facts |

`chat-style` is appended to the chat voice (`ChatService.stableSystemPrompt`), `planner-style` to the planner prompt
(`TurnPlanner.planConversation`); both are `""` for a provider that has none, so its prompt is byte for byte unchanged.

## Result (round 3, one blind judge batch, 20 questions, raw in [`raw/r3/`](raw/r3/))

| | Terra | Sonnet, tuned (run a / run b) | Haiku, tuned | Sonnet before (2026-12-17) |
| --- | ---: | ---: | ---: | ---: |
| Judge: facts | 4.20 | 4.15 / 4.55 | 4.35 | 2.55 |
| Judge: rules | 4.45 | 4.60 / 4.60 | 4.60 | 3.60 |
| Judge: useful | 4.35 | 4.60 / 4.55 | 4.50 | 3.90 |
| Judge: Hungarian | 4.90 | 4.20 / 4.10 | 4.40 | 3.75 |
| Answers with facts = 1 | 4 | 4 / 2 | 3 | 11 |
| Requested number wrong (among the facts = 1 answers, from the judge's notes) | 2 | 0 / 0 | 0 | 0 |
| Median answer length, characters | 413 | 446 / 461 | 324 | 1040 |
| Median / p95 time, s | 20.2 / 50.2 | 12.9 / 33.5 · 12.3 / 36.2 | 13.1 / 40.1 | 15.5 / 28.8 |
| Cost per question | $0.0164 | $0.0183 / $0.0203 | $0.0035 | $0.0531 |
| Per month at 232 questions | $3.80 | $4.48 | $0.81 | $12.31 |

"Sonnet before" was judged in another batch; see the caveat below. Tuned Sonnet costs the same cache-cold and
cache-warm ($0.016 to $0.025 against $0.019), because the expensive cold step (the planner) is on Haiku now; Terra's
cold question was $0.024 in the per-call breakdown, so real, sparse use favours Claude slightly.

What is left on tuned Sonnet's facts = 1 answers: interpretation stated too firmly or a wrong side remark in advice
answers (6 of 40); the requested numbers are right in all 40. Terra's four are look-up windows: "four weeks" asked as
`days=28`, which counts today and drops the first day (two wrong first measurements, two averages over 27 nights).

Not reached: Hungarian wording (4.15 against 4.90; clumsy turns and a few typos, no errors of meaning).

## The rounds

Each row is 20 questions; scores are judge facts / rules / useful / Hungarian, then answers with facts = 1.

| Round | Variant | Scores | f=1 | $ / question |
| --- | --- | --- | ---: | ---: |
| 1 | Terra | 4.95 / 4.85 / 4.95 / 4.90 | 0 | 0.0164 |
| 1 | Sonnet, style 1, effort high | 4.35 / 4.45 / 4.55 / 4.30 | 3 | 0.0451 |
| 1 | Sonnet, style 1, effort low | 2.95 / 3.75 / 3.85 / 3.70 | 10 | 0.0407 |
| 1 | Sonnet, style 1, effort medium, Haiku planner | 3.35 / 4.40 / 4.10 / 4.20 | 7 | 0.0154 |
| 1 | Haiku, style 1 | 4.15 / 4.50 / 4.05 / 4.15 | 4 | 0.0037 |
| 1 | Haiku, style 1, Sonnet planner | 4.40 / 4.65 / 4.25 / 4.20 | 3 | 0.0271 |
| 2 | Terra (same answers as round 1) | 4.20 / 4.50 / 4.30 / 4.85 | 4 | 0.0164 |
| 2 | Sonnet, style 2 + planner 1, Sonnet planner | 4.30 / 4.70 / 4.65 / 4.05 | 3 | 0.0447 |
| 2 | Sonnet, style 2 + planner 1, Haiku planner (a / b) | 4.15, 3.90 / 4.60, 4.40 / 4.65, 4.30 / 4.30, 4.20 | 4, 5 | 0.0195 |
| 2 | Sonnet, the same with effort medium | 3.75 / 4.55 / 4.55 / 4.25 | 6 | 0.0166 |
| 2 | Haiku, style 2 + planner 1 | 4.10 / 4.50 / 4.05 / 4.35 | 4 | 0.0034 |
| 3 | **style 3 + planner 2: the table above** | | | |
| 4 | Terra (15 of 20 judged) | 4.13 / 4.47 / 4.27 / 4.80 | 3 | 0.0164 |
| 4 | Sonnet, style 4 + planner 2, Haiku planner (a / b) | 3.93, 3.80 / 4.73, 4.67 / 4.67, 4.53 / 4.33, 4.20 | 4, 4 | 0.0196 |
| 4 | Haiku, style 4 + planner 2 | 3.93 / 4.47 / 4.33 / 4.27 | 4 | 0.0035 |

Round 4 (stricter wording rules) was not better than round 3 and its judging stopped at 15 questions when the OpenAI
account ran out of credit, so round 3's rules ship. Judge files: [`judge/`](judge/).

What each round taught:

1. The style rule alone took Sonnet from 11 to 3 answers with facts = 1. Lower effort (`low`, `medium`) brought the
   errors back, so the answer stays on `high`. The Haiku planner asked `days=14` where the question needed 15.
2. With the planner rule Claude asks for the right window. That exposed the same window error in Terra's answers, which
   the judge could not see before (caveat below). Sonnet's planner is not measurably better than Haiku's with the rule.
3. Advice answers still invented numbers and stated causes; style 3 limits both.

## Caveats

- **Judge scores compare only within one batch.** The judge is grounded on the union of every arm's look-ups in the
  batch. Terra's identical answers scored facts 4.95 in round 1 and 4.20 in rounds 2 and 3, once a Claude arm had
  fetched the wider window that shows the missing first day.
- One judge model (GPT-6.2 Sol), 20 questions on 4 invented personas, two runs of the shipped setting. In round 3 the
  repeated verdicts agreed poorly (consistency 0 on the 20 % re-pass sample); differences under about 0.3 are noise.
- The automatic "requested facts mentioned" check is a format and window artefact (`mezo-r36n9.498`); its expected
  values assume a narrower window than the correct one, so it under-counts the tuned Claude answers.
- Action cards: the 79-case probe with the style rules scored 76/79 and 78/79 valid (Haiku 70/79 and Sonnet 74/79
  before, [`raw/actions/`](raw/actions/)). The probe's turns ran on Haiku only (cheap tier), so it shows that the style
  rule does no harm there; it says nothing about the planner model.
- Not measured: other chat topics (the style rule is scoped to questions about the user's own data), multi-turn
  conversations, the "thinking" answer mode, real usage.

## How to repeat

`EvalArm` reads `-Dmezo.eval.variant=<name>` (suffix of the arm id and output folder) and
`-Dmezo.eval.overrides-file=<utf-8 .properties>` (settings applied last). Compile once, then run arms in parallel with
`./mvnw -o surefire:test` (parallel `mvn test` runs recompile and delete each other's classes). The judge's `--cap`
counts generation spend too. Persona dates are anchored to the run day: never mix run days in one judge root.
