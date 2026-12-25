# Claude on every AI function: measure, re-measure, tune to 4.9 accuracy (design)

Issue `mezo-r36n9.534` · 2026-12-25 · status: approved by the owner 2026-12-25 („Jóváhagyom”)

## Intent and why

The app has run on Claude since 2026-12-16. Only the deep chat was tuned for it (facts 2.55 → 4.3–4.9); the first
whole-app measurement (2026-12-17, nine functions) gave Claude facts 1.5–2.0. The owner wants every AI use in the app
measured on Claude, measured again, then tuned until it is accurate, with the free judge.

Owner, verbatim (2026-12-25): „az ingyenes bíróval kérek egy extensive tesztelést a claude modellekre … nagyon fullos
tesztelési és javító kört kérek szépen hogy kimaxoljuk az összes AI modellt és AI használatot az appban. első körben
extensive tesztelést kérek és visszamérést utána pedig prompt hangolást. ötös skálán 4,9 alatti érték eredményt nem
fogadunk el” · „pontosságra. viszont akkor le kellene mérni kérlek minden AI funkciót. a mintázatosakat is pl, ott
szoktak nagyon hülye fogalmazások lenni. de akkor a 80 féle AI-ból mindegyiket le kéne mérni, pontosság 4,9 legyen
átlagban. API költség limit 70$.”

## Goals

1. **Measure every AI function that runs in the app on Claude**, as production runs it (same model, effort, memory
   switches, same path).
2. **Accuracy (the judge's `facts` score) ≥ 4.9 mean per function** on a held-back case set after tuning. *My reading
   of „átlagban”: the mean over one function's cases, function by function; the all-function mean is reported too.*
   In practice 4.9 means **no answer with a wrong statement** in the held-back set (one such answer in 20 gives 4.80,
   in 30 gives 4.87) and at most two (of 20) or three (of 30) answers with a small deduction.
3. **Wording is measured and improved** (`useful`, `hungarian`), with no hard bar; the pattern findings
   (`companion_hypothesis`) get wording as a named tuning target because the owner called it out.
4. A Hungarian one-page result per phase: per function accuracy, wording, price per call, speed, before and after.

## Non-goals

- Changing the OpenAI branch: it stays byte-identical (owner, 2026-12-18; pinned by `CompanionPropertiesIT`).
- Embeddings (OpenAI) and speech recognition (Gemini): not Claude.
- New features, new screens, changes to what a function is for.

## Anti-goals (a failure even if the numbers pass)

- A function tuned to its test cases: the bar counts only on cases the tuning never saw.
- 4.9 reached by making answers say less (hedged, data-free text). The rubric already denies a 5 to that; `useful` must
  not fall by more than 0.2 while `facts` rises.
- The owner's real data in test files, commits or docs.
- Spending past the cap, or a silent "close enough".

## Constraints

- **API generation spend ≤ 70 USD** in total (hard stop in the harness, counted from returned usage). OpenAI spend
  only for embeddings the harness needs and a small second-judge cross-check, ≤ 3 USD.
- **Judge: Claude Opus 5.5 on the owner's subscription** (`mezo-r36n9.524`), cost 0. It uses the plan's allowance, the
  same one his work sessions use: judging runs at most 2 calls in parallel and resumes after a limit.
- Invented personas only. Production is read for call counts, never for content.
- A model change that raises the monthly bill is proposed, never applied without his OK.

## Approaches

| | What | Trade-off |
| --- | --- | --- |
| **A. Extend the existing harness to every function (picked)** | Each generator runs on invented personas through the real code path; one blind judge call per case | Most building (cases and seeds for ~60 new functions); repeatable, private, measures prompt changes exactly |
| B. Replay production calls from the call log | Re-send stored prompts to Claude, judge the answers | Almost no building and exactly the live prompts, but it is his real health data in test files, 1–40 cases per function, and payloads are scrubbed after a while |
| C. Judge the live answers as they happen | A nightly judge over yesterday's real calls | No test set, so no before/after for a prompt change; real data again |

A is the only one that can prove a tuning step and keeps his data out. B and C are rejected for privacy; the call log
is used only to decide what is live and how often.

## What gets measured

Source of truth: the production call log (which `feature/operation` ran) plus the code inventory in *Codebase terrain*.

- **Group 1, live and shown to the user as text** (about 25): chat answer (the streaming path, which is what the app
  uses and was never measured), follow-up suggestions, day review, day-close lines, meal verdict, the brief's verdicts, weekly review (long and short),
  memoir, profile, pattern findings (propose, critique, revise), character observe / portrait / monthly, Konzilium
  propose / crosstalk / skeptic / integrate / integrate-complex, expert predictions and experiments, daily and
  weekly / monthly summaries, capacity wording, prediction / challenge / weekly suggestion.
- **Group 2, live and internal** (decisions and extraction, about 20): conversation plan, fast-path, answer and council
  attribution, fact extract, person fact extract, people extraction, fact merge, memory label, recall query rewrite,
  life events, graph edges, reflection signals, capacity event score, meal draft from text. These get labelled cases:
  the judge scores the output against the input, and where one right answer exists it is also counted right / wrong.
- **Group 3, ran in the last 60 days but not on Claude yet, or behind a switch that is off** (about 25): the feed cards
  (morning, midday, evening, sleep, weight, hydration, people, advice: 0 calls in the 9 Claude days), recipe, pantry,
  training plan and technique, meso review, quest text, team chat, character edition, money and mail. Measured after
  groups 1–2, in the order of how often they ran. *My call: a function that did not run at all in 60 days is listed in
  the report as not measured.*
- **Photo functions** (meal photo, pantry photo, sleep screenshot): the repo has no test images. The sleep screenshot
  can be rendered; meal and pantry photos are the open item below.

## How a function is measured

- **As production runs it.** A new "production" arm: no model override, the Claude routing and effort from
  `application.yml`, the `MEZO_ATLAS_*` and memory-serving switches as in `k8s/backend/deployment.yaml`. Today's arms
  force one model on everything and run with the memory switches off.
- **Cases.** Two equal halves per function, a tuning set and a held-back set, fixed by seed, spread over at least 6
  invented personas (today 4) so one persona's quirk cannot carry a result. Size by measured price per case: under
  0.02 USD 30 + 30; up to 0.10 USD 20 + 20; above that (pattern findings at about 0.19 USD, the Opus functions)
  20 + 20 with the re-measurement on 10. Each case stores every model call of the function uncut, so the judge grounds
  on exactly what the model was sent.
- **A pinned day.** Personas are dated relative to the run day; the whole programme runs against one fixed date so the
  same case is the same case a week later.
- **Judge.** One function per run, one case per call, blind, the literal facts cap (any wrong statement = 1), the four
  criteria reported separately, never blended. A new "cannot tell" answer excludes a case from the mean and is counted.
- **Trusting the judge.** I read 30 verdicts by hand in each phase and report disagreements; the five functions Opus
  writes itself (weekly review, memoir, profile, integrate, integrate-complex) get a cross-check of 10 cases each with
  the OpenAI judge. *Optional, not blocking:* the owner marks 20 Hungarian answers good / bad for wording.
- **Comparing two versions** (before / after a tuning step) happens inside one judge call, blind, on the same cases:
  scores from different judge runs drift (the same answers scored 4.95 and 4.20 on facts in two batches). The bar itself
  is read from one final run of the held-back set.
- **Judge volume.** Roughly 5,000 judge calls before tuning. Short outputs are judged four cases to a call; runs go at
  night where possible; the smoke run measures what a hundred calls take from the plan's allowance before the rest starts.

## Phases

1. **Harness** (the work the current one lacks): the production arm; the streaming chat path; cases and seeds per
   function with a pinned day; uncut per-call capture and a way to drive one stage of a multi-stage function with a set
   input; a spend ledger on disk that survives re-runs (today a re-run deletes the earlier spend); in the judge: any
   function, one function per run, "cannot tell", parallel calls, grounding from the captured calls; a report with the
   four criteria apart; a call-log key for the knowledge portrait (it logs as `unknown`). Then a 3-case smoke run per
   function fixes the real price per call and the final case counts.
2. **Measurement**: every function's tuning set once. Result page 1.
3. **Re-measurement**: the same cases a second time, for the run-to-run spread (10 cases for the functions above
   0.10 USD a case). Result page 2: the baseline with its noise.
4. **Tuning**, most-used and user-visible first. Per function: read the failures, name the error types, one change,
   re-run the tuning set against the previous version in the same judge call. At most 3 rounds.
5. **Confirmation**: the held-back set once per function, tuned or not. This is where 4.9 is decided.
6. **Ship** each area when its functions pass: merge, deploy, check live.

Budget of the 70 USD: smoke 3 · measurement 18 · re-measurement 9 · tuning 22 · confirmation 14 · reserve 4. The harness
refuses to start a run that would pass its share. The measurement, re-measurement and confirmation of groups 1 and 2
fit; **the 22 USD of tuning will probably not carry every function through three rounds.**

**When money or the plan's allowance runs short, in this order:** group 3 gets half-size case sets; then group 3
functions are measured but not tuned; then tuning stops at the cap and every function not yet at 4.9 is listed with
its measured numbers and what finishing it would cost. Groups 1 and 2 are always measured at full size, and the cap is
never passed.

## What tuning may change

- **Claude-only instruction blocks per function**: a `featureStyles` map on the provider settings (key `feature` or
  `feature/operation`), appended in the shared LLM adapter, empty for OpenAI and Gemini. Same idea as today's
  `chat-style` / `planner-style`.
- **Reasoning effort per function** (the Claude docs suggest `high` on Haiku for strict rule following).
- **Not without the owner:** the model of a function. If three rounds do not reach 4.9, the function goes into the
  final report with the measured options (a stronger model and what it adds to the monthly bill, or a narrower task).

## Prior art

- Anthropic, *Develop tests* and *Demystifying evals for AI agents*: many auto-graded cases over a few hand-graded,
  a judge that is not the generator, several trials, read the transcripts, give the judge an "unknown". Adopted.
  <https://platform.claude.com/docs/en/test-and-evaluate/develop-tests>
  <https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents>
- Anthropic prompting best practices and the per-model pages: be explicit and say why, 3–5 examples, effort is the
  main control on Claude 5, soften MUST / CRITICAL. Adopted as the tuning toolbox.
  <https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/claude-prompting-best-practices>
- *Adding error bars to evals* (arXiv 2411.00640): paired comparisons on the same cases, cluster by persona, size the
  test first. With 20 cases only about 0.44 of a point is detectable. Adopted: 40 cases, paired before / after.
  <https://arxiv.org/abs/2411.00640>
- Hamel Husain's evals FAQ: error analysis before fixes, held-out set, pass / fail over 1–5. Adopted except the scale:
  the owner's bar is on the 1–5 score, so both are reported. <https://hamel.dev/blog/posts/evals-faq/>
- LLM judges on Hungarian (arXiv 2602.02287): validate against human ratings before trusting wording scores. Adopted
  as the optional owner sample; wording carries no hard bar for this reason. <https://arxiv.org/html/2602.02287>

## Codebase terrain

- Routing `backend/src/main/resources/application.yml:1077-1142`, `companion/llm/LlmModelRouter.java`; about 80
  `feature/operation` call types across companion, proactive, character, meal, boop, capacity, recipe, pantry, penz, mail.
- Harness: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval/` (`ModelCompareEvalIT`, `ChatActionEvalIT`,
  `EvalArm`, `ModelComparePersonas`), `scripts/eval/` (judge, rubrics, report). Judge-scored today: 7 functions, 52
  cases. Deterministic only: actions 79, fact merge 20, meal draft 20, fast path 30, tool selection 39.
- Seam for Claude-only prompts: `CompanionProperties.Llm.Tier` (`chatStyle`, `plannerStyle`), shared adapter
  `companion/llm/SpringAiCompanionLlm.java`. Append, never prepend (the fake LLM dispatches on prompt prefixes).
- Traps: every arm needs the OpenAI key for embeddings and Testcontainers; personas are dated relative to the run day;
  character can validly return no observation and hypotheses an empty list; `KnowledgePortraitService` logs as
  `unknown`; `companion_fact_merge` runs on Sonnet with no Claude key of its own.
- Live use, last 9 days on Claude: 314 calls, 4.99 USD; pattern findings are 62 % of it, Konzilium integrate 25 %.

## Left to the builder

Case authoring per function, the seed helpers, judge batching if the allowance needs it, the order inside a group.

## Open items for the owner

1. *My calls, to confirm:* a function that did not run at all in 60 days is listed as not measured; when the budget is
   short the order above decides what is cut.
2. Meal photo recognition (46 runs in 60 days) and the pantry photo have no invented test photos. Either he gives about
   20 food photos that may live in the test set, or they stay unmeasured and are named so in every report.
