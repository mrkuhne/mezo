# AI model quality vs price per feature — Implementation Plan (mezo-r36n9.466)

> **For agentic workers:** executed inline with superpowers:executing-plans inside the `munkamenet` frame (repo rule).
> Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a reproducible eval that runs Boop's ten most important AI features on invented personas against several
OpenAI model configs, scores them (deterministic checks + a blinded `gpt-6.3-astra` judge), and produces a Hungarian
owner page with model → quality → cost per call → latency and a recommendation per feature.

**Architecture:** one opt-in JUnit IT (`ModelCompareEvalIT`) runs every feature for ONE arm per JVM (model + effort
set through `@DynamicPropertySource`, every production `feature-models` key overridden) and writes JSONL items with
cost read back from `llm_log_history`. A Node judge script blinds and scores the text features; a Node report script
aggregates into `summary.json`, a README and the Artifact page. A shell runner chains the arms under a hard budget.

**Tech Stack:** Java 25 / Spring Boot / Spring AI 2.0.1 (test scope), JUnit 5 + Testcontainers, Node 22 (`fetch`,
`node --test`), OpenAI Chat Completions.

**Spec:** `docs/superpowers/specs/2026-12-14-ai-modell-osszevetes-design.md`

## Global Constraints

- OpenAI only. Arms: `L56`=gpt-5.6-luna, `L6`=gpt-6-luna, `T56`=gpt-5.6-terra, `T61`=gpt-6.1-terra (production
  efforts), `L6-low`=gpt-6-luna effort `low` (background features only), `S62`=gpt-6.2-sol (weekly review +
  hypothesis only). Judge: `gpt-6.3-astra`.
- Budget: dry run ≤ 0.50 USD; full run expected ~12 USD, **hard cap 15.00 USD** generation + judge combined; the
  runner and the judge stop before exceeding it.
- Invented personas only; no production text, ids or values in fixtures, reports or the page. The production read is
  counts per feature only.
- `@Tag("eval")`, never in CI; run with `-Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true`.
- No production model change in this work.

## Review Focus

1. A production `feature-models` key left un-overridden → that feature silently runs gpt-5.6-luna in every arm.
   Pinned by `EvalArmTest.overridesEveryProductionFeatureModel` (reads the keys from `application.yml`).
2. A served model id without a pricing row (e.g. a dated snapshot id) → null cost, and the table shows 0 c.
   Pinned by the IT: an item with a successful call and `costUsd == null` fails the run with the served id named.
3. A failed call or unusable output counted as "cheap" → errors score 0 quality and are listed per arm, never dropped.
   Pinned by `report.test.mjs › errorItemsScoreZeroAndAreCounted`.
4. Judge position bias / label leak → labels are random per item, model names never appear in the judge prompt.
   Pinned by `judge.test.mjs › blindPromptContainsNoModelIds`.
5. Budget overrun after a slow or verbose arm → the runner checks the spent total before every arm and the judge before
   every call. Pinned by `judge.test.mjs › stopsBeforeCap` and the runner's `--cap` check.

---

### Task 1: Arms and pricing

**Files:**
- Modify: `backend/src/main/resources/application.yml` (pricing block, ~line 837): add
  `gpt-6-luna` {0.10 / cached 0.01 / 0.50}, `gpt-6.1-terra` {1.00 / 0.05 / 5.00}, `gpt-6.2-sol` {2.00 / 0.10 / 10.00},
  `gpt-6.3-astra` {8.00 / 0.40 / 40.00}, all `reasoning-billing: INCLUDED_IN_OUTPUT`, with a dated source comment.
- Create: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval/EvalArm.java`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval/EvalArmTest.java`

**Interfaces:**
- Produces: `record EvalArm(String id, String model, String effort, Set<String> features)`;
  `static EvalArm fromSystemProperties()` reading `mezo.eval.arm` (one of the six ids above);
  `void register(DynamicPropertyRegistry r)` — real keys, provider `openai`, chat-model + smart-model = model, every
  key in `PRODUCTION_FEATURE_MODEL_KEYS` → model, effort (when non-null) → `reasoning-effort.chat`, `.smart`;
  `boolean covers(String feature)`.

- [ ] Step 1: `EvalArmTest`: `overridesEveryProductionFeatureModel` (parse the `openai.feature-models` keys from
  `application.yml`, assert ⊆ `PRODUCTION_FEATURE_MODEL_KEYS`), `l6LowCoversOnlyBackgroundFeatures`,
  `s62CoversOnlyWeeklyReviewAndHypothesis`, `unknownArmThrows`. Run → FAIL (class missing).
- [ ] Step 2: implement `EvalArm` + pricing rows. Run `./mvnw test -Dtest=EvalArmTest` → PASS.
- [ ] Step 3: commit `test(eval): model-compare arms + 6.x pricing rows (mezo-r36n9.466)`.

### Task 2: Personas and datasets

**Files:**
- Create: `backend/src/test/resources/eval/model-compare/personas.json` — 4 invented personas (e.g. a 34-year-old
  office worker cutting weight, a 52-year-old runner with poor sleep, a 27-year-old lifter bulking, a 41-year-old
  parent restarting after illness): 28 days of sleep, weight, check-ins (energy/stress + note), 3–4 workouts/week,
  meals, water, 6–10 knowledge facts, one active goal.
- Create: `.../model-compare/chat-deep.json` — 5 data questions per persona (trend, cause-and-effect, plan advice,
  comparison of two weeks, "what should I change"), each with `mustMention` facts derivable from the persona.
- Create: `.../model-compare/meals.json` — 20 Hungarian meal descriptions with reference kcal / protein / carbs / fat
  from standard nutrition tables (approximate, marked so).
- Create: `.../model-compare/fact-pairs.json` — 20 fact pairs, 10 same-meaning (`merge: true`), 10 different.
- Create: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval/ModelComparePersonas.java`

**Interfaces:**
- Produces: `UUID seed(String personaId, LocalDate today)` (populators; every date relative to `today`);
  `List<Persona> all()`; records `Persona(String id, String summary, ...)`, `DeepQuestion(String personaId, String id,
  String text, List<String> mustMention)`, `Meal(String id, String text, double kcal, double protein, double carbs,
  double fat)`, `FactPair(String id, String a, String b, boolean merge)`.

- [ ] Step 1: a seeding smoke test inside Task 3's IT (persona seeded → sleep, weight, workout counts > 0); the
  datasets are data, checked by a JSON-shape test `ModelCompareDatasetsTest` (counts 4 / 20 / 20 / 20, unique ids).
- [ ] Step 2: write the files; run `./mvnw test -Dtest=ModelCompareDatasetsTest` → PASS. Commit.

### Task 3: `ModelCompareEvalIT` — features 1, 3–10

**Files:**
- Create: `backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval/ModelCompareEvalIT.java`
- Create: `.../eval/ModelCompareItem.java` — `record ModelCompareItem(String arm, String model, String feature,
  String itemId, String personaId, String input, String output, String error, long latencyMs, BigDecimal costUsd,
  int calls, Integer cachedTokens, Map<String,Object> check)`; one JSON line each.

**Behaviour:** `@Tag("eval")`, `@EnabledIfSystemProperty(named="mezo.eval.arm", matches=".+")`,
`EvalArm.register` in `@DynamicPropertySource`, `-Dmezo.eval.features=` filter, `-Dmezo.eval.limit=N` items per
feature (dry run), `-Dmezo.eval.budget-usd=` remaining budget (stop the run when the summed `costUsd` reaches it).
Per item: run under `LlmActorContext.runAsCaptured`, await the llm_log rows (Awaitility, 10 s), sum `cost_usd` and
`cached_tokens` of every row created by that user since the item start. Writes
`target/eval/model-compare/<arm>/<feature>.jsonl`.

| Feature key | Call | `check` |
|---|---|---|
| `chat_deep` | `ChatService.sendMessage` in the production default mode (the classifier decides; the chosen mode is recorded) | `mustMention` hits |
| `proactive_feed` | `FeedGenerationService.generate` per `contextual-feed/cases.json` case | — |
| `proactive_weekly_review` | `WeeklyReviewGenerator.generate(user, weekStart)` (last full week) | — |
| `proactive_memoir` | `MemoirGenerator.generate(user, weekStart)` | — |
| `character` | `CharacterObservationService.generateForDay(user, yesterday)` → read the observation text | — |
| `companion_fact_merge` | `FactMergeJudge.judge(user, [a, b])` per pair | `merged` vs `merge` |
| `companion_profile` | `ProfileAssembler.rebuild(user, quarter)` → read the profile text | — |
| `companion_hypothesis` | `HypothesisPipelineService.preview(user, "", 3)` | candidates + skeptic verdicts |
| `meal_draft` | `MealAiDraftService.preview(user, text)` | abs % error kcal/protein/carbs/fat |

- [ ] Step 1: write the IT with the persona smoke assertion; run with `-Dmezo.eval.arm=L6 -Dmezo.eval.limit=1` →
  every feature writes one non-error line with `costUsd != null` (Review Focus 2). Cost of this step < 0.05 USD.
- [ ] Step 2: commit `test(eval): ModelCompareEvalIT over ten features (mezo-r36n9.466)`.

### Task 4: Feature 2 — chat simple request + cards

**Files:** Modify `ChatActionEvalIT.java` (~line 232–273): when `mezo.eval.arm` is set, use `EvalArm.register`
instead of the `EvalTarget` properties and also write `target/eval/model-compare/<arm>/chat_actions.jsonl`
(`check`: `{expected, got, match}`), cost and latency per case as in Task 3. The existing `.md` report stays.

- [ ] Step 1: run `-Dtest=ChatActionEvalIT -Dmezo.eval.arm=L6 -Dmezo.eval.limit=2` → 2 lines, match field present.
- [ ] Step 2: commit.

### Task 5: Judge

**Files:**
- Create: `scripts/eval/model-compare-judge.mjs`, `scripts/eval/model-compare-rubrics.json`,
  `scripts/eval/model-compare-judge.test.mjs`

**Interfaces:**
- Consumes: the Task 3/4 JSONL tree.
- Produces: `target/eval/model-compare/judge.jsonl` — `{feature, itemId, pass: 1|2, order: [labels], scores: {label:
  {facts, rules, useful, hungarian, note}}, labelToArm, judgeCostUsd}`.
- Exports for tests: `blindItem(itemsByArm, rng) -> {prompt, labelToArm}`, `parseVerdict(json, labels)`,
  `costOf(usage, price)`, `shouldStop(spent, nextEstimate, cap)`.

Rules: judged features = chat_deep, proactive_feed, proactive_weekly_review, proactive_memoir, character,
companion_profile, companion_hypothesis. One call per item with every arm's output under random labels `A…F`; the
feature's own system prompt and the persona data summary are given as context; criterion order shuffled; strict JSON
schema; `reasoning_effort: medium`. A seeded 20 % of items get a second pass with another order. `--cap` and
`--spent` (sum from Task 3/4 lines) stop it before the cap.

- [ ] Step 1: tests `blindPromptContainsNoModelIds`, `labelsAreShuffledPerItem`, `parseVerdictRejectsMissingLabel`,
  `stopsBeforeCap` → `node --test scripts/eval/model-compare-judge.test.mjs` FAIL, implement, PASS. Commit.

### Task 6: Report

**Files:** Create `scripts/eval/model-compare-report.mjs` + `.test.mjs`;
output `target/eval/model-compare/summary.json` and `docs/superpowers/research/ai-modell-osszevetes/`
(`summary.json`, `README.md` with the exact commands, run date, prices used, spend).

Per feature × arm: quality 0–100 (judge mean scaled; or deterministic: card match %, fact-merge F1, meal
100 − median abs % error kcal, floored at 0), error count, mean cost per item, p50 latency, monthly cost =
cost per item × production calls/30 days per feature (`--volumes volumes.json`, from a read-only count query),
position consistency of the re-judged sample. Recommendation rule (stated on the page): the cheapest arm whose quality
is within 5 points of the best arm and has no more errors; otherwise the best arm.

- [ ] Step 1: tests `errorItemsScoreZeroAndAreCounted`, `recommendsCheapestWithinFivePoints`,
  `deterministicScoresMapTo0to100` → FAIL, implement, PASS. Commit.

### Task 7: Runner, dry run, full run

**Files:** Create `scripts/eval/model-compare.sh` — `--dry` (arm L6 only, `limit=2`, no judge re-pass) or full
(all arms in order L6, L56, L6-low, T61, T56, S62); before each arm it sums spent USD from the JSONL tree and passes
`-Dmezo.eval.budget-usd=$((cap - spent))`; then judge, then report. Unsets nothing globally; prints the spend.

- [ ] Step 1: `scripts/eval/model-compare.sh --dry` → every feature has lines, judge ran, report built, spend
  ≤ 0.50 USD. Fix what breaks (small deviations noted in the issue).
- [ ] Step 2: full run in the background → spend ≤ 15.00 USD, error lines listed. Save ÁLLAPOT.
- [ ] Step 3: commit the runner and `docs/superpowers/research/ai-modell-osszevetes/`.

### Task 8: Check the judge, owner page

- [ ] Step 1: Claude spot check (in-session, sonnet subagent): every item where the two judge passes disagree plus
  10 random items; note agreement % in the README.
- [ ] Step 2: pick the 10 blind pairs (current production model vs the recommended arm, mixed features).
- [ ] Step 3: build the Hungarian Artifact page (guide topics pages + design first): per feature table
  modell → minőség → ár/hívás → válaszidő → havi hatás, recommendation in one sentence, "nincs látható különbség"
  where applicable, the 10 blind pairs (A/B, answers given back in chat), method in three lines. Publish.
- [ ] Step 4: `bd update mezo-r36n9.466 --notes` with the per-feature recommendations + artifact link.

### Task 9: Gates, docs, finish

- [ ] `./mvnw test -Dtest='EvalArmTest,ModelCompareDatasetsTest,ArchitectureTest' -Dmezo.test.use-testcontainers=true`
  with OPENAI_API_KEY / GEMINI_API_KEY unset → green; `node --test scripts/eval/*.test.mjs` → green.
- [ ] `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs` → 0 errors / 0 stale; one line in
  `docs/features/` companion LLM doc pointing to the eval command.
- [ ] Merge per AGENTS.md (detached `origin/main`, `--no-ff`, push), delete the branch; `_jegyek.json` state;
  Notion sync once (`boop-notion` §2); `check-beads-backup --fix`; `bd dolt push`; `git push`.
- [ ] Hungarian report to the owner with the page link and the záró blokk; `bd close` only after the owner has seen the
  page (any model change he picks → a new issue with its own plan).

## Kész, ha…

- [ ] Hungarian Artifact: every feature 1–10 has a table (model → quality → cost per call → latency → monthly impact)
      and a one-sentence recommendation; 10 blind pairs included.
- [ ] Reproducible: `scripts/eval/model-compare.sh` + README in `docs/superpowers/research/ai-modell-osszevetes/`
      committed on main; summary.json committed.
- [ ] Spend ≤ 15.00 USD (README states the measured total, generation + judge).
- [ ] No owner data in fixtures, reports or the page (grep the outputs for production user id / email: none).
- [ ] Gates green (unit tests, ArchitectureTest, node tests, codemap, lint-docs); merged and pushed; Notion synced.
- [ ] bd issue holds the results + link; no production model changed.

## Amire most adsz engedélyt

- **Költés:** OpenAI-hívások a mérésre, legfeljebb **15 USD** összesen (próbafutás ≤ 0,5 USD, várható ~12 USD).
- **Beolvasztás a fő ágba:** a mérőkód, a 6.x modellek árai az árlistában (Boopnál semmi nem változik, a modellek
  maradnak), a kutatási összefoglaló.
- **Éles adatbázis:** csak olvasás — funkciónkénti hívásszám az elmúlt 30 napból (számok, szöveg nélkül).
- **Notion:** a jegy állapotának frissítése a táblán.
- **Tőled:** a 10 vak párra adott válaszod (A vagy B) a végén; ezen kívül semmi.
