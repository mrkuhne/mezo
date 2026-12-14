# AI model quality vs price per feature — design (mezo-r36n9.466)

Date: 2026-12-14 · Status: approach approved by the owner 2026-12-14 („Igen, így”) · Epic `mezo-r36n9`

## Intent

The owner wants to decide, feature by feature, which OpenAI model Boop should use, seeing quality, cost per call and
latency side by side. Trigger: on 2026-12-14 (mezo-r36n9.453, v3.107.0) six background features moved to
`gpt-5.6-luna` without a quality check, and the target is ~20 USD per user per month (measured ~42 before).
The survey on 2026-12-14 found that the newer generation (`gpt-6-luna`, `gpt-6.1-terra`) costs less than half of
what Boop runs today and works with the current wiring, so the eval also answers "can we just upgrade?".

## Goals · non-goals · anti-goals

- **Goals:** per feature, a table model → quality score → cost per call → latency, plus a recommendation; reproducible
  from one committed command; a 10-pair blind sample the owner grades himself.
- **Non-goals:** changing any production model (each approved change gets its own plan); Gemini or other vendors
  (owner, 2026-12-14: „csak openai van”); the Responses API migration; meal *photos* (no invented photos; can be added
  later if the owner supplies ~8 weighed-plate photos that stay off git).
- **Anti-goals:** the owner's real data in fixtures, reports or the page; a judge verdict presented as certain where
  the sample is too small to show a difference ("no visible difference" is a valid, useful result).

## Constraints

- OpenAI only. Spring AI 2.0.1 speaks Chat Completions only: a request carrying tools must use
  `reasoning_effort: none`. Live probe 2026-12-14: `gpt-6-luna` and `gpt-6.1-terra` accept tools + `none` and strict
  JSON schema (drop-in); `gpt-6.2-sol` and `gpt-6.3-astra` reject `none`, so they cannot run tool-carrying chat turns
  — they are only candidates for tool-free features and the judge.
- Budget: ~12 USD expected, **hard cap 15 USD** for generation + judging, enforced by the runner; a ≤0.5 USD dry run
  first. Spending above 2 USD only after the plan OK.
- `@Tag("eval")` harness, excluded from CI, run with `-Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true`.

## Prices (official, developers.openai.com/api/docs/pricing, read 2026-12-14; USD per 1M tokens in / cached / out)

| Model | Price | Note |
|---|---|---|
| gpt-5.6-luna (today: cheap tier) | 0.20 / 0.02 / 1.20 | |
| gpt-6-luna | 0.10 / 0.01 / 0.50 | drop-in |
| gpt-5.6-terra (today: smart tier) | 2.00 / 0.20 / 12.00 | |
| gpt-6.1-terra | 1.00 / 0.05 / 5.00 | drop-in |
| gpt-6.2-sol | 2.00 / 0.10 / 10.00 | no tools on Chat Completions |
| gpt-6.3-astra | 8.00 / 0.40 / 40.00 | judge only |

Flex/Batch halve the price (not on sol/astra); the 6.x background mode gives 30–40 % off. Neither changes quality, so
the eval measures them only as a cost note, not as arms.

## Approaches considered

1. **Per-feature eval ITs + OpenAI judge (chosen).** One opt-in IT runs every feature on invented personas for one
   model config per JVM (the router resolves models at call time; feature-models must be overridden too); a Node
   script judges blinded outputs with `gpt-6.3-astra`; a report script aggregates. Reproducible, reuses the harness.
2. Two judges from two vendors — rejected: owner has OpenAI only.
3. Claude as judge inside the session — rejected as the primary judge (not re-runnable by command); kept as a spot
   check of disagreements and low-confidence verdicts.

## Design

**Configs (arms).** `L56` gpt-5.6-luna, `L6` gpt-6-luna, `T56` gpt-5.6-terra, `T61` gpt-6.1-terra — each with the
production reasoning efforts. `L6-low` gpt-6-luna at `low` effort on the background features (today they run at
`high`). `S62` gpt-6.2-sol on weekly review and hypotheses only.

**Features and items** (4 invented personas, seeded with the test populators; dates anchored to the run day):

| # | Feature (llm feature key) | Items | Scoring |
|---|---|---|---|
| 1 | Chat deep question (`companion_chat`, plan + answer) | 20 (4 × 5) | judge rubric |
| 2 | Chat simple request + action cards (`chat_fast_path`, FAST) | the ~40 `ChatActionEvalIT` cases | deterministic card match |
| 3 | Daily feed (`proactive_feed`) | 12 (existing `contextual-feed/cases.json`) | judge rubric |
| 4 | Weekly review (`proactive_weekly_review`) | 4 | judge rubric |
| 5 | Memoir (`proactive_memoir`) | 4 | judge rubric |
| 6 | Character observation (`character`) | 4 | judge rubric |
| 7 | Fact merge (`companion_fact_merge`) | 20 labelled pairs | deterministic precision/recall |
| 8 | Profile (`companion_profile`) | 4 | judge rubric |
| 9 | Hypothesis + skeptic (`companion_hypothesis`, preview only) | 4 | judge rubric |
| 10 | Meal from text (`meal_draft`) | 20 meals with reference kcal/macros | deterministic median abs % error |

**Rubric (judge, 1–5 each, criterion order shuffled per call):** facts correct against the supplied data (any
invented number or claim = 1), follows Boop's rules for that feature (the feature's own system prompt is shown to the
judge), usefulness for the user, Hungarian quality (grammar, suffixes, consistent „te” register, no calques or stray
English). Quality score = mean, scaled to 0–100. All arms of one item are judged in one call under random labels;
20 % of items are re-judged with a different order to report position consistency.

**Cost and latency.** From `llm_log_history` rows of the run (cost_usd includes cached tokens; reasoning is inside
OpenAI output tokens), summed per item; latency = wall time per item. Monthly impact = cost per call × production call
volume per feature (last 30 days, read-only query, counts only).

**Outputs.** `target/eval/model-compare/<arm>/<feature>.jsonl` → judge → `summary.json`; committed copy and README
with the command under `docs/superpowers/research/ai-modell-osszevetes/`; a Hungarian Artifact page with the
per-feature tables, recommendations and the 10 blind pairs (current model vs. the cheapest arm that ties or wins).

## Left to the builder

Persona content (invented, realistic), the exact chat questions, meal reference values (standard nutrition tables,
marked as approximate), and the judge prompt wording.

## Prior art

Researcher report (sources): blind labels and order swaps against position bias
(https://arxiv.org/html/2406.07791v9, https://arxiv.org/html/2602.02219); judges favour their own family
(https://aclanthology.org/2026.emnlp-main.629.pdf) — adopted partly: same-vendor judge is unavoidable, so blind labels,
a re-judge sample, Claude spot checks and the owner's 10 pairs calibrate it; multilingual judges are less consistent
(https://arxiv.org/pdf/2505.12201) — adopted: Hungarian-specific fault list in the rubric; paired analysis at small N
(https://arxiv.org/pdf/2411.00640) — adopted: per-item differences, "no visible difference → cheaper model" as the
default reading; deterministic checks for structured outputs — adopted for cards, fact merge, meals.

## Codebase terrain

- Harness: `EvalTarget` (one model per JVM, `mezo.eval.model`), `EvalApiKeyCondition`, `pom.xml` property
  `mezo.excludedTestGroups`; templates `ContextualFeedProviderEvalIT` (feed, llm_log cost readback) and
  `ChatActionEvalIT` (persona via populators + `SeasonFixture`, ~40 card cases).
- Routing: `LlmModelRouter.modelFor` — call-kind → degrade → FAST → `feature-models` → tier. **Trap:** production
  `feature-models` pin ten features to `gpt-5.6-luna`; an eval that only sets `chat-model`/`smart-model` measures luna
  regardless. Override every `feature-models` key per arm.
- Entry points: `FeedGenerationService.generate`, `WeeklyReviewGenerator.generate`, `MemoirGenerator.generate`,
  `CharacterObservationService.generateForDay`, `FactMergeJudge`, `ProfileAssembler`,
  `HypothesisPipelineService.preview`, `MealAiDraftService.preview`, `ChatService` (wrap in
  `LlmActorContext.runAsCaptured`).
- Pricing is keyed by the exact served model id (`mezo.llm-log.pricing.models`); the 6.x models are missing and must be
  added, or their calls log as unpriced.
- Traps: async llm_log write (await), dummy keys in test properties (`registerRealApiKeys`), unset the API keys before a
  normal suite run afterwards, midnight-fragile relative fixtures.
