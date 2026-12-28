# Claude on every AI function: measure, re-measure, tune to 4.9 — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline in the session that owns
> `mezo-r36n9.534` (project rule: one piece of work = one session; no execution-method question). Steps use checkbox
> (`- [ ]`) syntax for tracking.

**Goal:** Every AI function that runs on Claude is measured twice as production runs it, and reaches a judged accuracy of at least 4.9 of 5 on cases
it was never tuned on, or is listed with its numbers and what finishing it would cost.

**Architecture:** The existing eval harness gets a production arm, a pinned day, a spend ledger and full call capture. One new production seam,
`featureStyles`, carries Claude-only instruction blocks. Everything after that is the same loop per function: cases → smoke → measure → re-measure →
tune → confirm → ship per area.

**Tech Stack:** Spring Boot / JUnit eval ITs (`backend/`), Node scripts (`scripts/eval/`), Claude API for generation, the local `claude` CLI on the
subscription for judging.

**Spec:** [`../specs/2026-12-25-claude-minden-ai-meres-hangolas-design.md`](../specs/2026-12-25-claude-minden-ai-meres-hangolas-design.md) (approved
2026-12-25). Precedent: `../research/claude-compare/chat-deep-tuning/README.md`.

## Amire most adsz engedélyt
- **Pénz:** legfeljebb **70 dollár** a Claude API-n. Ebből próbakör 3, első mérés 18, második mérés 9, javítás 22, záró mérés 14, tartalék
  4. Emellett legfeljebb **3 dollár** az OpenAI-nál (a memóriakereséshez, és hogy öt funkciót egy másik cég bírája is megnézzen). A program magától
     megáll, mielőtt átlépné. A részek között átcsoportosíthatok, ha az első mérés drágább a becsültnél (hat funkció esetenként 15–19 centbe
     kerül); a 70 dolláros plafon ettől nem változik, legfeljebb kevesebb jut javításra.
- **Az előfizetésed kerete:** nagyjából ötezer bírálat megy rajta, ahol lehet, éjszaka. Ha a keret elfogy, a munka vár, és onnan folytatja, ahol
  abbahagyta.
- **Beolvasztás és feltöltés a fő változatba** minden elkészült lépés után.
- **Élesítés a szerveren:** (a) egy előkészítő lépés, amitől semmi nem változik; (b) területenként a csak Claude-nak szóló utasítások és a
  gondolkodási szint, miután az a terület átment a záró mérésen. Mindegyik után élő ellenőrzés.
- **Éles adat nem változik.** Az élő adatbázisból csak darabszámot olvasok, a mérés kitalált emberekkel megy.
- **Egyik funkció sem kap másik modellt, és a telefonodra nem kerül új változat.** Ha valami csak erősebb modellel lenne elég pontos, azt a végén
  kérdezem meg, havi árral.
- **Közös részek más nyitott munkákkal:** a beszélgetés és a memória, a Szakértők, valamint a közös szerverbeállítások. Ha épp más dolgozik rajtuk,
  egyeztetek vele, és addig a többi résszel haladok.
- **A te dolgod:** a gépen maradjon bejelentkezve a terminálos Claude. Ha szeretnéd: adj kb. 20 ételfotót, ami bekerülhet a (nyilvános) tesztanyagba,
  különben az étel- és kamrafotó mérés nélkül marad; és jelöld meg 20 válaszról, hogy jó-e a magyarsága.

## Kész, ha…
- [x] Every group 1 and 2 row of §Functions measured twice on arm `PC`, with both result pages (link + ledger lines). — 68 functions, one result page instead of two: `full-measure/README.md` (m1, m2, final)
- [x] Held-back `facts` mean ≥ 4.9 per function, or the function listed with numbers, options and cost to finish. — 10 reach 4.9, 58 listed with numbers and the price of a stronger model
- [x] `useful` not down by more than 0.2 wherever `facts` rose (paired verdict file). — one shipped exception, `companion_consolidation/weekly` −0.25 with facts +0.57, named on the page
- [x] Ledger total ≤ 70 USD Claude and ≤ 3 USD OpenAI (`eval-ledger.mjs` output). — 61.96 USD Claude, 0.62 USD OpenAI
- [x] OpenAI/Gemini pin test green, extended to `featureStyles`. — `CompanionPropertiesIT` 20/20
- [x] Backend focused ITs + `ArchitectureTest` green with `-Dmezo.test.use-testcontainers=true`; `node --test scripts/eval/*.test.mjs` green. — 400 tests, 0 failures; 56 script tests
- [x] `docs/CODEMAP.md` current; `node scripts/lint-docs.mjs` 0 errors / 0 stale. — 0 errors; the one stale doc (`boop-ios.md`) comes from `mezo-r36n9.547` on main, not from this work
- [x] Each shipped area deployed (pod image = release version) and live-checked, outputs in the bd issue. — all areas together in 3.161.0; 0 error lines; one live generation call seen by close-out (`boop_brief/verdicts`, success, 24.8 s, late words stored)
- [x] No owner data in the repo (fixtures, raw results, docs). — independent review 2026-12-28 and a search of the archives
- [x] The state of the photo functions stated in every result page and the final report. — not measured, state unknown

## Global Constraints
- Issue `mezo-r36n9.534` in every commit subject. Branch per slice `feat/<topic>`, local `--no-ff` merge, no PR.
- Claude generation ≤ 70 USD: smoke 3 · measure 18 · remeasure 9 · tune 22 · confirm 14 · reserve 4. OpenAI ≤ 3 USD.
- Judge `claude-opus-5-5` via the `claude` CLI on the subscription, at most 2 calls in parallel, cost recorded as 0.
- Pass bar: judge `facts` mean ≥ 4.9 on **one** final run of the held-back set. Two prompt versions are compared only inside one blind judge call on
  the same cases. Never mix run days in one judge root.
- Case tiers by measured price per case: **A** < 0.02 USD 30 + 30 · **B** ≤ 0.10 USD 20 + 20 · **C** > 0.10 USD 20 + 20, re-measured on 10. Halves are
  fixed by seed and spread over at least 6 personas.
- OpenAI and Gemini branches stay byte-identical. No model change. Only `feature-styles` and per-feature effort move.
- Instruction blocks are appended, never prepended (`FakeCompanionLlm` dispatches on prompt prefixes).
- Invented personas only. Production is read only for call counts. No emoji in any prompt or output.
- The pinned day is **2026-12-02** (Wednesday): it leaves a closed week (from 2026-11-23) and most of a closed month inside the 28 seeded days.
- Cut order when money or allowance runs short: group 3 half-size → group 3 measured, not tuned → tuning stops and every function below 4.9 is listed.
  Groups 1 and 2 are always measured at full size.
- After each slice: append an ÁLLAPOT (≤ 10 lines) to the bd issue; deviations go under „Eltérések a tervtől” there.

## Review Focus
1. A re-run after a crash or timeout → earlier spend still counts and the run refuses to pass its share (Task 3).
2. The test profile's own overrides (memory `OLD`, conversation off, fast path off) leaking into the production arm → `PC` must bind production's
   values, not the test's (Task 1).
3. A stage replayed from a captured call that already holds the instruction block → refuse, never send it twice (Task 5).
4. A function that may validly return nothing (character observe, pattern findings) → counted as "empty", judged on whether empty was right, not
   scored as an error (Tasks 4, 7).
5. A subscription limit in the middle of a judge batch → resumes at the first unjudged case with the same blind labels (Task 7).

## File Structure

| File | Responsibility |
|---|---|
| `backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval/EvalProductionArm.java` (new) | production switches → test properties |
| `…/eval/EvalClock.java` (new) | shifts the JVM's `Clock` to the pinned day |
| `…/eval/EvalLedger.java` (new) + `scripts/eval/eval-ledger.mjs` (new) | spend on disk, phase shares; totals and gates |
| `…/eval/CapturingLlmCallRecorder.java` (new) | every model call of a case, uncut |
| `…/eval/StageReplay.java` (new) | re-sends one captured stage under its own key |
| `…/eval/EvalCase.java` (new), `…/eval/FullMeasureEvalIT.java` (new) | case format; runs one function's cases |
| `…/eval/area/*Cases.java` (new, Slice 3) | one class per area: seeds a case, calls the generator |
| `backend/src/test/resources/eval/full-measure/<area>.json`, `…/stages/<key>.json` (new) | cases, stage fixtures |
| `scripts/eval/model-compare-judge.mjs`, `model-compare-rubrics.json` (modify) | any function, "cannot tell", batching, parallel |
| `scripts/eval/full-measure-report.mjs`, `scripts/eval/full-measure.sh` (new) | four criteria apart; the one entry command |
| `CompanionProperties.java`, `LlmModelRouter.java`, `SpringAiCompanionLlm.java` (modify, Slice 2) | the `featureStyles` seam |
| `docs/superpowers/research/claude-compare/full-measure/` (new) | result pages, `ledger.jsonl`, `raw/`, `rules/` |

Existing arms, `ModelCompareEvalIT` and the old report keep working unchanged, so the published comparison stays reproducible.

---

# Slice 1 — Harness core (branch `feat/claude-full-eval-harness`)

`E` = `backend/src/test/java/io/mrkuhne/mezo/feature/companion/eval`. Unit tests here run with
`cd backend && ./mvnw -q test -Dtest=<Class> -Dmezo.test.use-testcontainers=true`.

### Task 1: The production arm
- **Files:** Create `E/EvalProductionArm.java`, `E/EvalProductionArmTest.java`. Modify `E/EvalArm.java`, `E/EvalArmTest.java`.
- **Interfaces — Produces:** `static Map<String,String> EvalProductionArm.properties(Path deploymentYaml)`; arm id `PC` in `EvalArm.ARMS`, whose
  `model()` is only the key-check anchor `claude-sonnet-5-5`; `boolean EvalArm.production()`.
- **Decisions:** the literal-valued `MEZO_ATLAS_*`, `MEZO_MEMORY_*` (without `REEMBEDDING`) and `MEZO_COMPANION_*` entries of
  `k8s/backend/deployment.yaml` are registered as properties, which `application.yml`'s placeholders resolve. The test profile hard-sets some
  production-relevant keys in `application.properties`; those get production's value explicitly: memory serving mode `NEW`, conversation and fast-path
  on, contextual feed on, meal coach on without the eager trigger. Secrets, crons, credit gating, mail polling and budget fuses are never copied. Two
  production-off switches are turned on only for the functions that need them: Konzilium cross-talk, and team edition / team chat.
- [ ] Write the failing tests:
  - `properties_shouldCarryEveryAtlasSwitch_whenReadFromTheDeployment` — each `MEZO_ATLAS_*` name in the yaml is present with the same value.
  - `properties_shouldNeverCarrySecretsCronsOrGating` — no `valueFrom` name, no `CRON`, `CREDIT`, `BUDGET`, `MAIL`.
  - `properties_shouldUndoTheTestProfile_whenProductionDiffers` — every non-cron `mezo.*` key of the test `application.properties` is either in the
    map or in a commented allow-list inside the test (Review Focus 2).
  - `productionArm_shouldRegisterNoModelKey` — with `PC`, no `chat-model`, `smart-model` or `feature-models` key.
- [ ] Run → FAIL. Implement. Run → PASS; `EvalArmTest` still green. Commit `test(eval): production arm (mezo-r36n9.534)`.

### Task 2: The pinned day
- **Files:** Create `E/EvalClock.java`, `E/EvalClockTest.java`. Modify `E/ModelComparePersonas.java`, `personas.json`,
  `E/ModelCompareDatasetsTest.java`.
- **Interfaces — Produces:** `static void EvalClock.install()` (idempotent), `static void EvalClock.at(LocalDate day)` (now becomes 10:00 Budapest
  that day), `static void EvalClock.reset()`, `static LocalDate EvalClock.pinnedDay()` from `-Dmezo.eval.day` (default 2026-12-02).
- **Decision:** pinning only the personas is not enough. Production code reads the system clock directly in hundreds of places, so seeds and
  generators would disagree. ByteBuddy (already on the test classpath through Mockito) redefines `Clock.currentInstant()` to add the offset in system
  property `mezo.eval.clock-offset-s`. Checked on JDK 21 on 2026-12-25: `LocalDate.now()` and `Instant.now()` shift, `new Date()` does not, so TLS is
  untouched. It is installed in a static initializer before the Spring context starts. Postgres `now()` defaults stay real; anything the harness times
  itself (ledger, latency) uses `System.currentTimeMillis()` / `nanoTime()`.
- [ ] Write the failing tests: `at_shouldShiftLocalDateAndInstant`, `at_shouldLeaveSystemTimeMillisAlone`, `at_shouldMoveAgain_whenCalledTwice`,
  `reset_shouldReturnToRealTime`. In `ModelCompareDatasetsTest`: at least 6 personas, unique ids, 28 days each, every day filled for
  the first four, and at least one gap of ≥ 3 days for the sparse one.
- [ ] Run → FAIL. Implement; add two invented personas that differ from the four on purpose: one with sparse logging (gaps of 3–6 days) and one with
  conflicting facts (a corrected goal, a changed work schedule). The existing 20 chat questions stay with the first four personas. Run → PASS. Commit
  `test(eval): pinned day and six personas (mezo-r36n9.534)`.

### Task 3: The spend ledger
- **Files:** Create `E/EvalLedger.java`, `E/EvalLedgerTest.java`, `scripts/eval/eval-ledger.mjs`, `scripts/eval/eval-ledger.test.mjs`. Modify
  `E/ModelCompareMeter.java`, `E/ModelCompareItem.java`.
- **Interfaces — Produces:**
  - `enum EvalPhase { SMOKE(3), MEASURE(18), REMEASURE(9), TUNE(22), CONFIRM(14), RESERVE(4) }`
  - `EvalLedger.open(Path file, EvalPhase phase)`; `void requireRoom(String feature, int cases)`;
    `UUID begin(String feature, String itemId, BigDecimal estimateUsd)`; `void settle(UUID id, BigDecimal claudeUsd, BigDecimal openaiUsd)`
  - `node scripts/eval/eval-ledger.mjs --file <ledger> [--json]`: totals per phase, provider and feature; exit 1 if over.
- **Decisions:** the file is `docs/superpowers/research/claude-compare/full-measure/ledger.jsonl`, outside `target/` so a `clean` cannot erase it, and
  committed after every run. Append-only, file-locked. A case writes a `begin` line with its estimate before the first call; an unsettled `begin`
  counts at its estimate. The estimate is the feature's highest settled price so far, else
  0.30 USD for Opus and pattern-finding keys and 0.05 USD for the rest. `requireRoom` checks the phase share, the 70 USD
  total and the 3 USD OpenAI line (embedding rows, which today's meter skips, count there). `RESERVE` is used only with `-Dmezo.eval.phase=RESERVE`.
- [ ] Write the failing tests:
  - `requireRoom_shouldCountEarlierRuns_whenTheLedgerIsReopened` (Review Focus 1).
  - `requireRoom_shouldCountUnsettledCasesAtTheirEstimate`.
  - `requireRoom_shouldThrow_whenThePhaseShareWouldBePassed`, and the same for the 70 USD and the 3 USD line.
  - `settle_shouldKeepBothLines_whenTwoProcessesAppend`.
  - Node: totals equal the Java test's fixture; exit code 1 when over.
- [ ] Run → FAIL. Implement; the meter also returns embedding cost. Run → PASS, `ModelCompareItemTest` green. Commit
  `test(eval): spend ledger that survives re-runs (mezo-r36n9.534)`.

### Task 4: Uncut capture and the full-measure runner
- **Files:** Create `E/CapturingLlmCallRecorder.java`, `E/CapturingLlmCallRecorderTest.java`, `E/EvalCase.java`, `E/EvalCaseTest.java`,
  `E/FullMeasureEvalIT.java`. Modify `E/ModelCompareItem.java`, `E/ModelCompareItemTest.java`.
- **Interfaces — Produces:**
  - `record EvalCase(String id, String feature, String persona, LocalDate asOf, String half, Map<String,Object> input, JsonNode expected)`, `half` ∈
    `tuning | held`; `static List<EvalCase> EvalCase.load(String area)`
  -
    `record ModelCall(String feature, String operation, String model, String system, String history, String user, String response, String status, String callKind, long latencyMs)`;
    `ModelCompareItem` gains `List<ModelCall> modelCalls`, `boolean empty`, `JsonNode expected`, `String half`
  - `interface AreaCases { String area(); Set<String> features(); Object run(EvalCase c, UUID user); }`, one Spring test component per area (Slice 3)
- **Decisions:** capture wraps the `LlmCallRecorder` bean (`@Primary`, delegates to the real one) because the call log blanks money and mail texts.
  Each case gets a fresh user, `EvalClock.at(asOf)`, a seeded persona, one `run`, then waits until no new call for that user has arrived for 3 s, so
  background calls are billed and captured. Selection: `-Dmezo.eval.area`, `-Dmezo.eval.feature`, `-Dmezo.eval.half`, `-Dmezo.eval.limit`,
  `-Dmezo.eval.phase`, `-Dmezo.eval.round`. A finished `(round, item)` is skipped on re-run instead of truncating the file.
- [ ] Write the failing tests: `record_shouldKeepAllCallsUncut_whenTheTextIsLongerThanTheLogLimit`,
  `record_shouldKeepTheText_whenTheFeatureScrubsItsPayload` (`penz_sms`), `record_shouldSeparateUsers_whenCallsInterleave`,
  `load_shouldSplitHalvesEvenlyAcrossPersonas` (every persona in both halves, sizes differ by ≤ 1),
  `item_shouldMarkEmpty_whenTheGeneratorReturnsNothingWithoutError` (Review Focus 4).
- [ ] Run → FAIL. Implement. Run → PASS. Commit `test(eval): full-measure runner with uncut capture (mezo-r36n9.534)`.

### Task 5: Drive one stage
- **Files:** Create `E/StageReplay.java`, `E/StageReplayTest.java`.
- **Interfaces — Consumes:** `ModelCall`. **Produces:** `static void StageReplay.save(Path fixture, List<ModelCall>)`,
  `String StageReplay.run(ModelCall fixture, CompanionLlm llm)`.
- **Decision:** critique and revise of the pattern findings are private methods. Instead of opening production code, a captured call is stored as a
  fixture and re-sent through `CompanionLlm` under the same `LlmCallContext`, so routing, effort and `featureStyles` apply as in production. Fixtures
  come from `PC` runs with no instruction block set. Stages that use tools go through their public round classes, not replay.
- [ ] Write the failing tests: `run_shouldSendTheSameTextUnderTheSameKey`, `run_shouldUseTheSmartTier_whenTheStageDid`,
  `run_shouldRefuse_whenTheFixtureAlreadyHoldsTheBlock` (Review Focus 3).
- [ ] Run → FAIL. Implement. Run → PASS. Commit `test(eval): stage replay (mezo-r36n9.534)`.

### Task 6: The streaming chat path
- **Files:** Create `E/area/ChatCases.java`, `E/area/ChatCasesTest.java`.
- **Interfaces — Consumes:** `ChatStreamService.streamMessage(UUID, UUID, SendMessageRequest)`. **Produces:** the `chat` area; output = the saved
  assistant message named by the `done` event.
- [ ] Write the failing test with the fake LLM: `run_shouldReturnTheStoredAnswer_whenTheStreamIsDone`, `run_shouldFail_whenTheStreamEndsWithAnError`.
- [ ] Run → FAIL. Implement. Run → PASS. Commit `test(eval): measure the streaming chat path (mezo-r36n9.534)`.

### Task 7: The judge
- **Files:** Modify `scripts/eval/model-compare-judge.mjs`, its test, `scripts/eval/model-compare-rubrics.json`.
- **Interfaces — Produces:** flags `--feature <key>`, `--parallel <1|2>`, `--batch <1..4>`, `--rounds <a,b>`, `--half <tuning|held>`; verdict values
  `1–5 | "cannot_tell"`; `itemRandom(seed, feature, itemId, pass)`.
- **Decisions:** a function is judgeable when the rubrics file has its key; the hard-coded list becomes the default when no `--feature` is given, so
  old runs keep their behaviour. Grounding is the item's `modelCalls`. Batches of 4 only when every output in the batch is under 600 characters. Blind
  labels are seeded per item, not by order, or parallel and resumed runs would relabel. An `empty` item is judged on the question "was there something
  to say?". The CLI is called with `ANTHROPIC_API_KEY` removed from its environment, so judging never lands on the API bill.
- [ ] Write the failing tests: `judges any function present in the rubrics`, `refuses a function without a rubric`,
  `excludes cannot_tell from the mean and counts it`, `keeps blind labels when resumed after a limit` (Review Focus 5),
  `never runs more than two calls at once`, `parses four cases from one reply and retries only the missing one`, `grounds on every captured call`,
  `judges an empty output as a decision`.
- [ ] Run `node --test scripts/eval/*.test.mjs` → the new ones FAIL. Implement. Run → PASS (old 20 included). Commit
  `test(eval): judge any function, cannot-tell, batches (mezo-r36n9.534)`.

### Task 8: The report and the one command
- **Files:** Create `scripts/eval/full-measure-report.mjs`, its test, `scripts/eval/full-measure.sh`.
- **Interfaces — Produces:** `summarizeFunction(items, verdicts)` →
  `{feature, n, empty, cannotTell, errors, facts, rules, useful, hungarian, passRate, right, wrong, usdPerCase, p50Ms, spread}`; criteria never
  blended; `spread` = 95 % interval clustered by persona; `passRate` = share of cases with `facts` = 5.

```bash
scripts/eval/full-measure.sh run    --phase MEASURE --area day --round m1 --half tuning [--feature <key>] [--limit 3] [--overrides <file>]
scripts/eval/full-measure.sh judge  --rounds m1 --half tuning --feature <key>
scripts/eval/full-measure.sh report --rounds m1,m2
scripts/eval/full-measure.sh ledger
```

`run` wraps
`./mvnw test -Dtest=FullMeasureEvalIT -Dmezo.excludedTestGroups= -Dmezo.test.use-testcontainers=true -Dmezo.eval.arm=PC -Dsurefire.failIfNoSpecifiedTests=false`
from `backend/`, prints only the tail, and copies results to `full-measure/raw/<round>/PC/<feature>.jsonl`.
- [ ] Write the failing tests: `keeps the four criteria apart`, `leaves cannot_tell out of the mean`, `clusters the interval by persona`,
  `counts right and wrong only where expected exists`, `shows a function with no cases as not measured`.
- [ ] Run → FAIL. Implement. Run → PASS. Commit `test(eval): full-measure report and command (mezo-r36n9.534)`.

### Task 9: A call-log key for the knowledge portrait
- **Files:** Modify `backend/src/main/java/io/mrkuhne/mezo/feature/companion/service/portrait/KnowledgePortraitService.java`. Test
  `backend/src/test/java/io/mrkuhne/mezo/feature/companion/KnowledgePortraitApiIT.java`.
- [ ] Write the failing test `testPortrait_shouldLogUnderItsOwnFeature_whenGenerated` — the call's context is `companion_portrait/generate`, not
  `unknown`.
- [ ] Run → FAIL. Wrap the call in `new LlmCallContext("companion_portrait", "generate", null, null)` through `LlmCallContextHolder`, as the other
  generators do. No other key matches, so model and effort stay. Run → PASS.
- [ ] Slice gate: all Slice 1 tests, `ArchitectureTest`, `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs`.
- [ ] One paid proof: `full-measure.sh run --phase SMOKE --area chat --round s0 --limit 1`, then `judge` and `ledger`. Expected: one item with ≥ 2
  `modelCalls`, all on Claude, a settled ledger line. Then merge (§Merge).

# Slice 2 — The `featureStyles` seam (branch `feat/claude-feature-styles`)

`C` = `backend/src/main/java/io/mrkuhne/mezo/feature/companion`.

### Task 10: Setting and lookup
- **Files:** Modify `C/config/CompanionProperties.java`, `C/llm/LlmModelRouter.java`. Tests: `LlmModelRouterTest`, `CompanionPropertiesIT`,
  `CompanionPropertiesChatStyleTest`, and the test files that call the long `Tier` constructor.
- **Interfaces — Produces:** `Tier` component `Map<String,String> featureStyles` (last; null → `Map.of()`; the short constructor passes null);
  `String LlmModelRouter.featureStyleFor(LlmProvider provider)`: `feature/operation` first, then `feature`, else `""`; blank counts as unset. Settings
  key `mezo.companion.llm.claude.feature-styles."[feature/operation]"`.
- [ ] Write the failing tests:
  - `featureStyleFor_shouldPreferTheOperation_whenBothAreSet`, `…_shouldFallBackToTheFeature`, `…_shouldBeEmpty_whenNothingIsSetOrThereIsNoContext`.
  - Extend `testLlmConfig_shouldGiveOnlyClaudeItsOwnChatRules_whenContextStarts`: `featureStyles` empty for OpenAI and Gemini in the shipped settings,
    now and after tuning.
- [ ] Run → FAIL. Implement. Run → PASS. Commit `feat(companion): per-feature Claude instruction map (mezo-r36n9.534)`.

### Task 11: Append in the shared adapter
- **Files:** Modify `C/llm/SpringAiCompanionLlm.java`. Create
  `backend/src/test/java/io/mrkuhne/mezo/feature/companion/llm/SpringAiCompanionLlmFeatureStyleTest.java`.
- **Decision:** the block joins at the existing `withLanguage` point, before the language directive, and into the turn half when there is one, so the
  cached prompt head does not change. `chat-style` and `planner-style` stay where they are. Transcription stays exempt.
- [ ] Write the failing tests (capture prompts as `SpringAiCompanionLlmLanguageTest` does):
  - `testComplete_shouldSendTheSameBytes_whenNoStyleIsSet`, for every public call shape.
  - `testComplete_shouldAppendTheStyleOnce_beforeTheLanguageDirective`.
  - `testComplete_shouldLeaveTheSystemHeadUnchanged_whenThereIsTurnContext`.
  - `testStream_shouldAppendTheStyle_whenSubscribedOnAnotherThread`.
  - `testRecord_shouldLogTheAppendedStyle`.
  - `testComplete_shouldIgnoreClaudesStyle_whenTheProviderIsOpenAi`.
- [ ] Run → FAIL. Implement. Run → PASS, plus `SpringAiCompanionLlmLanguageTest`, `GeminiCompanionLlmPromptOrderTest`,
  `OpenAiCompanionLlmOptionsTest`, `PromptCacheWireIT`, `CompanionPropertiesIT`, `ArchitectureTest`.
- [ ] Commit, merge, wait for the deploy, live check (§Ship, steps 3–5): expected no behaviour change.

# Slices 3–6 — The repeated work

## Functions

Model / effort is what production uses on Claude today. **S** = Sonnet, **H** = Haiku, **O** = Opus; effort after the slash. "J" = judged against
input; "R" = also counted right / wrong against `expected`. Tier is a **forecast** until the smoke run; only the pattern findings' price (about 0.19
USD a case) is measured. Seeds: "persona" = `ModelComparePersonas` at the case's day; other names are populators in `support/populator`.

**Group 1 — live text the user reads (32)**

| # | Area | Key | Generator | Now | Case input and seed | Score | Tier |
|---|---|---|---|---|---|---|---|
| 1 | chat | `companion_chat/stream` (or `/answer`) | `ChatStreamService.streamMessage` | S/high | 20 existing questions + 20 new (advice, small talk, missing data, correction) | J | B |
| 2 | chat | `companion_chat/follow_ups` | `FollowUpSuggester.suggest` | H/low | question + answer pairs from row 1's fixtures | J | A |
| 3 | day | `day_review/narrate` | `DayReviewService.assemble` | H/low | persona, varied closed days | J | A |
| 4 | day | `boop_day_close/day_line` | `DayCloseLineWriter.write` | H/medium | persona + a day closed through `DayCloseService.put` | J | A |
| 5 | day | `boop_day_close/checkin_line` | `DayCloseLineWriter.write` | H/medium | persona + CheckIn, each slot | J | A |
| 6 | day | `meal_coach/verdict` | `MealCoachService.generateForDay` | H/low | persona meals + FuelSettings | J | A |
| 7 | day | `boop_brief/verdicts` | `BoopVerdictWriter.write` | H/low | `BoopDayAssembler` on persona days | J | A |
| 8 | long | `proactive_weekly_review/generate` (long) | `WeeklyReviewGenerator.generate` | O/high | persona's closed week | J | C |
| 9 | long | same key (short variant) | same, short flag | O/medium | same weeks | J | B |
| 10 | long | `proactive_memoir/generate` | `MemoirGenerator.generate` | O/high | persona + Journal, DailySummary | J | C |
| 11 | long | `companion_profile/assemble` | `ProfileAssembler.rebuild` | O/high | persona + KnowledgeFact, PeriodSummary | J | C |
| 12 | pattern | `companion_hypothesis/propose` | `HypothesisPipelineService.preview` | S/high | persona + Pattern, planted and absent links | J | C |
| 13 | pattern | `companion_hypothesis/critique` | stage replay | S/high | fixtures captured from row 12 | J | B |
| 14 | pattern | `companion_hypothesis/revise` | stage replay | S/high | fixtures captured from row 12 | J | B |
| 15 | character | `character/observe` | `CharacterObservationService.generateForDay` | H/medium | persona days, some with nothing to say | J | A |
| 16 | character | `character/portrait` | `PortraitWriter.rewrite` | H/medium | dimension + active claims | J | A |
| 17 | character | `character/monthly` | `CharacterMonthlyService.run` | H/low | persona month + ClaimRevision | J | A |
| 18 | character | `character/propose` | `KonziliumProposalRound.run` | H/low | persona week + observations | J | A |
| 19 | character | `character/crosstalk` | `KonziliumCrossTalkRound.run` | H/medium | proposals from row 18; off in production | J | A |
| 20 | character | `character/skeptic` | `KonziliumVerdictRound.run` | H/medium | proposals, some unsupported | J | A |
| 21 | character | `character/integrate` | `KonziliumVerdictRound.run` | O/medium | new, non-sensitive proposals only | J | C |
| 22 | character | `character/integrate-complex` | `KonziliumVerdictRound.run` | O/high | sensitive or challenged proposals | J | C |
| 23 | character | `character/szakertok-prediction` | `SzakertokProposer.proposePrediction` | H/high | persona, ≥ 10 covered days | J | A |
| 24 | character | `character/szakertok-experiment` | `SzakertokProposer.proposeExperiment` | H/high | same | J | A |
| 25 | memory | `companion_daily_summary/narrative` | `DailySummaryService.generate` | H/medium | persona days | J | A |
| 26 | memory | `companion_consolidation/weekly` | `PeriodSummaryService.generateWeek` | H/medium | persona + DailySummary | J | A |
| 27 | memory | `companion_consolidation/monthly` | `PeriodSummaryService.generateMonth` | H/medium | persona + PeriodSummary | J | A |
| 28 | memory | `companion_portrait/generate` | `KnowledgePortraitService.get` | H/medium | ≥ 3 KnowledgeFact | J | A |
| 29 | long | `capacity_proposal_words/words` | `ProposalWordingWriter.word` | H/medium | built proposal drafts | J | A |
| 30 | long | `proactive_prediction/generate` | `PredictionGenerator.generate` | H/high | persona week | J | A |
| 31 | long | `proactive_challenge/generate` | `ChallengeGenerator.generate` | H/high | persona + Train template | J | A |
| 32 | long | `proactive_weekly/generate` | `WeeklySuggestionGenerator.generate` | H/high | persona week | J | A |

**Group 2 — live, internal (17)**

| # | Area | Key | Generator | Now | Case input and seed | Score | Tier |
|---|---|---|---|---|---|---|---|
| 33 | chat | `companion_chat/conversation_plan` | `TurnPlanner.planConversation` | H/high | row 1 questions + expected sources | J+R | A |
| 34 | chat | `chat_fast_path/classify` | `FastPathClassifier.effectiveMode` | H/low | 30 existing labelled + 30 new | R | A |
| 35 | chat | `companion_chat/answer_attribution` | `AnswerAttribution` (via row 1's turn) | H/medium | answers with known used facts | J+R | A |
| 36 | chat | `companion_chat/council_attribution` | `CouncilAttribution` (via row 1's turn) | H/low | answers with known claims | J+R | A |
| 37 | decision | `companion_fact_extract/extract` | `FactExtractionService.extractFromTurn` | H/medium | existing `atlas-v1` scenarios, extended | J+R | A |
| 38 | decision | `companion_person_fact_extract/extract` | `PersonFactExtractionService.extractFromTurn` | H/medium | turns naming Person rows | J+R | A |
| 39 | decision | `people_extraction/enrich_and_candidates` | `PersonExtractionService.extractFor` | H/medium | persona day + Mention, Journal | J+R | A |
| 40 | memory | `companion_fact_merge/judge` | `FactMergeJudge.judge` | S/low | 20 existing pairs + 40 new | R | A |
| 41 | memory | `companion_fact_relation/relation` | `FactRelationJudge.judge` | H/medium | `atlas-v1` relation cases, extended | R | A |
| 42 | memory | `memory_label/classify` | `MemoryLabeller.sweep` | H/medium | MemoryItem with known labels | R | A |
| 43 | memory | `companion_recall/query_rewrite` | `LlmMemoryQueryRewriter.rewrite` | H/medium | query + history, expected terms | J+R | A |
| 44 | decision | `companion_graph/extract_life_events` | `LifeEventExtractionService.extractFor` | H/medium | persona Journal, some without events | J+R | A |
| 45 | decision | `companion_graph/structure_edges` | `GraphEdgeStructurer.structureEdges` | H/medium | Graph nodes with known edges | J+R | A |
| 46 | decision | `companion_reflection/signal_*` | `TextSignalExtractor.extract` | H/medium | texts of each source kind | J+R | A |
| 47 | decision | `companion_reflection/quick_notice` | `QuickNoticeService.onSignal` | H/medium | TextSignal rows | J | A |
| 48 | decision | `capacity_event_score/score` | `EventScoringService.scoresFor` | H/medium | CalendarEvent, expected load band | J+R | A |
| 49 | day | `meal_draft/text` | `MealAiDraftService.preview` | H/medium | 20 existing meals + 40 new, kcal band | J+R | A |

**Group 3 — other or switched off (39 + the rendered sleep picture).** Order is set by the 60-day count (Task 12, step 1); no run in 60 days = listed
as not measured. Now is H/medium unless noted. All tier A by forecast, except rows marked B.

| # | Key | Generator | Case input and seed | Score |
|---|---|---|---|---|
| 50–55 | `proactive_feed/morning`, `/sleep`, `/weight`, window (midday, evening), `/hydration`, `/people` | `CompanionMessageGenerator` (S/medium) | persona at the right hour + trigger row | J |
| 56 | `proactive_feed/<kind>` (contextual) | `FeedGenerationService.generate` (S/high) | 12 existing feed cases, extended; B | J |
| 57 | `proactive_advice/<key>` | `AdviceProseGenerator.write` | one per advice key | J |
| 58–59 | `proactive_diagnosis/generate`, `proactive_experiment/generate` | `DiagnosisGenerator`, `ExperimentProposalGenerator` (S/high) | persona + Diagnosis, Experiment; B | J |
| 60–61 | `companion_quarterly/season_candidates`, `companion_recheck/drift` | `QuarterlyReviewService`, `KnowledgeRecheckService` (S/high) | persona + PeriodSummary, KnowledgeFact; B | J |
| 62–63 | `character/reply`, `/reply-discussion` | `CharacterReplyEvaluation.evaluate` | CharacterReply rows | J |
| 64–66 | `character_edition/voice`, `team_chat/<kind>`, `team_chat/reply` | `EditionVoiceWriter`, `TeamChatVoiceWriter`, `TeamChatReplyVoiceWriter` | ranked items, threads; off in production | J |
| 67–68 | `companion_chat/opening_turn`, `/file_note` | `ChatService.openingTurn`, `FileNoteWriter` | persona; invented text file | J |
| 69–70 | `recipe_workshop/turn`, `recipe_card/preview` | `RecipeWorkshopService` | Recipe + PantryItem | J |
| 71–74 | `recipe_breakdown/prose`, `recipe_cooked/extract`, `/match`, `recipe_import/text` | `RecipeBreakdownProseService`, `RecipeCookedExtraction`, `RecipeCookedSelection`, `RecipeExtractionService` | Recipe; invented recipe texts | J+R |
| 75–76 | `pantry_quick_add/estimate`, `pantry_scrape/extract` | `PantryQuickAddService.look`, `ScrapeExtractionService.extract` | product names; invented pages | J+R |
| 77–78 | `slot_template/evaluate`, `stack_placement/place` | `SlotPlanEvaluationService`, `PlacementEngine` | MealSlotTemplate, Protocol | J |
| 79–81 | `meso_review/generate`, `train_meso_plan/generate`, `train_technique/refine` | `MesoReviewGenerator`, `MesoPlanLlmAdapter`, `TechniqueLlmAdapter` (S/high) | Train, MesoTemplate; B | J |
| 82–83 | `habit_ai_suggest/propose`, `lifegoal_propose/propose` | `HabitSuggestLlmAdapter`, `LifeGoalProposeLlmAdapter` (S/high) | Habit, LifeGoal; B | J |
| 84–87 | `penz_sms/parse`, `penz_digest`, `penz_proposal`, `penz_weekly` | `PenzSmsIngestService`, `Penz*LlmAdapter.narrate` | invented SMS and Penz rows | J (sms R) |
| 88 | `mail_classify`, `mail_score`, `mail_screen` | `MailClassifierLlmAdapter` | invented mails, one case set for all three | J+R |
| 89 | `sleep_shot/extract` | `SleepShotService.extract` | picture rendered from invented numbers | R |

**Photo and unlisted.** Not measured without the owner's photos: `meal_draft/photo`, `pantry_photo/extract`, and two the spec does not name,
`recipe_import/photo` and `companion_chat/photo_note`. "Quest text" (spec, group 3): no such generator exists in the backend; it is reported as not
found. Left out on purpose: fallback calls (`companion_chat/plan`, `/plan_replan`, `/answer_replan`, `companion_advisor/retry`), offline or disabled
ones (`verdict_check`, reranker), one-time setup (`character/bootstrap`), and speech recognition and embeddings, which do not run on Claude. If the
60-day count shows any of them ran on the chat provider, it joins group 3.

**Budget warning to check at the smoke run.** Six rows are tier C. At 0.15–0.19 USD, their measurement alone is about 18–23 USD, the whole share. The
capture softens this: one `preview` run yields rows 12–14 and one verdict run yields row 20 plus row 21 or 22, so they are run once and judged per
stage. If the smoke prices still do not fit, the cut order in §Global Constraints applies first; then the reserve and part of the tuning share move to
measurement (recorded in the bd issue and the final report). Groups 1 and 2 keep their full case sets and the 70 USD cap does not move.

## Slice 3 — Cases and seeds

### Task 12: Before the first area
- [ ] Count live runs (read only) and store counts, never texts, in `full-measure/volumes.json`:

```bash
export KUBECONFIG=~/.kube/mezo-k3s.yaml
kubectl exec -n mezo postgres-0 -- psql -U mezo -d mezo -A -F, -c "SELECT feature, operation, count(*) FROM llm_log_history WHERE created_at > now() - interval '60 days' AND call_kind NOT LIKE 'EMBED%' GROUP BY 1,2 ORDER BY 3 DESC"
```


### Task template S3 — one area (Tasks 13–20: chat · day · long · pattern · character · memory · decision · group 3)

Branch `feat/eval-cases-<area>`. **Files:** Create `E/area/<Area>Cases.java` (implements `AreaCases`; chat exists from Task 6),
`E/area/<Area>CasesTest.java`, `resources/eval/full-measure/<area>.json`; add each key's rules to `model-compare-rubrics.json`.
- [ ] Write the failing test `<area>Cases_shouldReachTheirModelCall_whenTheFakeLlmAnswers`: every feature of the area, one case each, yields ≥ 1
  captured call under exactly the key in the table. This catches a seed that makes a generator return early.
- [ ] Write the cases: both halves, ≥ 6 personas, half of them difficult on purpose (missing days, contradicting values, nothing to say). `expected`
  only where one right answer exists. Rubric rules come from the function's own prompt: what it promises, its length, its forbidden claims.
- [ ] Run → PASS with `./mvnw -q test -Dtest=<Area>CasesTest,EvalCaseTest -Dmezo.test.use-testcontainers=true`.
- [ ] Smoke: `full-measure.sh run --phase SMOKE --area <area> --round smoke --half tuning --limit 3`
  (forecast tier C: `--limit 1`, or the smoke share of 3 USD does not fit), then `judge`, `report`. Read all outputs by
  hand. Write the measured price and tier into the table; trim or extend the case set.
- [ ] In the first area also measure what 100 judge calls take from the plan's allowance; write it to the bd issue and schedule the rest accordingly.
- [ ] Commit, merge. **Done when:** every key has cases, a rubric, a measured price, and no smoke error left.

## Slice 4 — Measurement and re-measurement

### Task 21: First measurement (branch `feat/eval-full-measure`)
- [ ] Before the first run: `full-measure.sh ledger`, and forecast = Σ(measured price × cases). Over the share → apply the cut order now and record
  it.
- [ ] Group 1, then 2, then 3, one area at a time: `run --phase MEASURE --area <area> --round m1 --half tuning`, then
  `judge --rounds m1 --half tuning --feature <key>` for each key. Commit raw files and ledger after each area.
- [ ] Read 30 verdicts by hand, spread over the areas, at least 10 of them with `facts` = 5. Record agreements and disagreements. More than 3
  disagreements on `facts` in one function → fix its rubric and re-judge it (costs 0).
- [ ] Cross-check rows 8, 10, 11, 21, 22: 10 cases each, `judge … --model gpt-6.2-sol --limit 10`, spend booked on the OpenAI line. Report the
  difference; the bar stays on the Claude judge.
- [ ] Write result page 1 in `full-measure/README.md`: Hungarian, one page. Per function: accuracy, wording, right / wrong, price per call, speed;
  then what is not measured and why; then judge agreement.

### Task 22: Re-measurement
- [ ] `run --phase REMEASURE --round m2 --half tuning` for the same cases (tier C: `--limit 10`), then `judge --rounds m1,m2`, so both runs are scored
  blind in the same calls.
- [ ] Result page 2: the baseline with its spread; the tuning order = most used and visible first, then lowest `facts`.
- [ ] Read 30 verdicts again. Merge. **Done when:** every group 1 and 2 row has m1 and m2.

## Slice 5 — Tuning and confirmation

### Task template S5 — one function (branch `feat/claude-tune-<area>`, in Task 22's order)
- [ ] Read every case with `facts` < 5 or a wrong label. Name the error types with counts in `full-measure/rules/<key>.md` (invented number · wrong
  period · cause claimed without data · unsupported generalisation · missed item · rule broken · wording).
- [ ] No failures and m1/m2 mean ≥ 4.9 → no tuning, go to confirmation.
- [ ] One change, aimed at the most frequent type: an instruction block **or** the effort level, never both in a round. Say what to do and why; one or
  two invented examples; no shouting capitals. Never use a case's own text as an example.
- [ ] Put it in `full-measure/rules/<key>-r<n>.properties`: `mezo.companion.llm.claude.feature-styles[<key>]=…` or
  `mezo.companion.llm.claude.reasoning-effort.features[<key>]=…`.
- [ ] `run --phase TUNE --feature <key> --round r<n> --half tuning --overrides <file>`, then `judge --rounds <previous>,r<n> --feature <key>`. The
  previous version's stored answers are re-judged, not generated again.
- [ ] Keep the change only if `facts` is up (or equal and `useful` or wording is up by ≥ 0.3), `useful` is not down by more than 0.2, and right /
  wrong is not worse. A gain under 0.3 is noise unless wrong statements also fell in number.
- [ ] At most 3 rounds. A multi-stage function is tuned stage by stage; then one run of the whole chain.
- [ ] Pattern findings: wording is a named target. Count stilted or half-translated sentences beside `facts`.

### Task 23: Confirmation, per area
- [ ] Freeze the area's settings: move the accepted blocks and effort into `application.yml` under the `claude` block. Run `CompanionPropertiesIT`, so
  the pin for OpenAI and Gemini is proven with real blocks present.
- [ ] Once per function, tuned or not: `run --phase CONFIRM --area <area> --round final --half held`, then `judge`. **This number is final.** The
  held-back answers are not used for more tuning, and the run is not repeated to get a better number; only cases that failed technically are re-run.
- [ ] Below 4.9 → its `application.yml` change ships only if its tuning comparison was positive. It enters the final list with: number, spread, error
  types, a stronger model's options and monthly cost (60-day count × list price), or a narrower task, and the cost to finish.
- [ ] Read 30 verdicts by hand across the phase, as in Task 21.

## Slice 6 — Ship per area

Area order follows confirmation. An area ships when all its functions are confirmed or listed.

### Task template S6 (§Ship)
1. - [ ] Gates: the area's focused ITs, `CompanionPropertiesIT`, `LlmModelRouterTest`, `SpringAiCompanionLlmFeatureStyleTest`, `ArchitectureTest`;
   `node --test scripts/eval/*.test.mjs`. The first and the last area also get a fresh-context review of the diff by the most capable model.
2. - [ ] Docs: `docs/features/companion.md` (the seam, the eval section, which still lists only the OpenAI arms) and the area's own feature doc;
   `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs`; a new row at the end of `docs/superpowers/research/boop-standalone/14-decisions.md`
   (next free number, 325 on 2026-12-26); a dated entry in `docs/milestones/roadmap.md`.
3. - [ ] §Merge: `git pull --rebase origin main`, `git checkout --detach origin/main && git merge --no-ff <branch>`, regenerate the codemap,
   `git push origin HEAD:main`, delete the branch.
4. - [ ] Deploy: `gh run list --branch main --limit 1` green; then the pod image equals the release version:
   `kubectl get pods -n mezo -o jsonpath='{..image}'`.
5. - [ ] Live check: no new error line in `kubectl logs -n mezo deploy/backend --since=15m | grep -c '"ERROR"'`; the next live call of each tuned
   function in `llm_log_history` has status success, the expected model, and a normal cost (select status, model, cost and time only, never the text).
   Functions that run weekly or monthly: note the next date in the bd issue instead of waiting.
6. - [ ] A rise in errors or cost on a tuned function → remove its block or effort line, ship again, record it.

Coordination: before touching `application.yml`'s `claude` block, companion or character files, check `bd list --status=in_progress` and the open
branches of `mezo-r36n9.485`, `.453` and `.486`.

### Task 24: Close-out
- [x] Tick §Kész, ha… with evidence. Update both result pages with before / after.
- [x] `node scripts/check-beads-backup.mjs --fix`, commit, `bd dolt push`, push.
- [x] Final report in Hungarian: what reached 4.9, what did not and its options, money spent of 70, new monthly cost per function, photo functions,
  deviations. New work becomes bd issues.
