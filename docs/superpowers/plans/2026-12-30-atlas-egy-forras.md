# Atlas: one source of the day for every AI feature — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline in the session that owns
> `mezo-r36n9.585` (project rule: one piece of work = one session; no execution-method question). Steps use checkbox
> (`- [ ]`) syntax for tracking.

**Goal:** Every logged fact reaches every personal AI feature through one path, a late or changed log refreshes what was
built on it, and nothing new can be merged without joining that path.

**Architecture:** A new backend slice `feature/lifelog` owns the fact registry, the reader ports, the assembler and the
change signal; domains implement the ports, AI features call the assembler. Database triggers fill an append-only
`fact_change` table; `FreshnessGate` compares fingerprints and rewrites only what really changed. On the phone one
`DayChanges` hub replaces the hand-wired ticks.

**Tech Stack:** Spring Boot 4, PostgreSQL 16 (statement triggers with transition tables), Liquibase SQL scripts, ArchUnit,
Testcontainers; SwiftUI + BoopKit.

**Spec:** [`../specs/2026-12-29-atlas-egy-forras-design.md`](../specs/2026-12-29-atlas-egy-forras-design.md) (OK 1 given
2026-12-29). Read §5 and §6 before any task.

## Global Constraints

- `feature/lifelog` imports no other feature. What it needs from one (learning pause) comes in through a port in
  `lifelog/port`, implemented there.
- Everything is included by default; an exclusion carries a written reason. `PRIVATE` types are in no profile.
- A finding is never evidence and never makes a text stale.
- A failing change signal, dispatcher or reader never breaks a save or a whole answer.
- Rewrite window 14 days; debounce 10 minutes; a rewrite changes the text only (no notification, no bought credits, no
  second learning, one memory entry).
- Stored `llm_log_history` labels keep their values. Model, effort, style and throttle settings keep working.
- Schema: additive only, `backend/src/main/resources/db/changelog/1.1.0/script/YYYYMMDDHHMM_mezo-r36n9.585_<name>.sql`,
  changeSet in `1.1.0_master.yml` (author `daniel.kuhne`, `sqlFile`, `rollback`); functions and triggers with
  `splitStatements: false` on both; no bare `?` in SQL.
- New tables join the TRUNCATE list in `support/ResetDatabase`; new populators join the `@Import` list of
  `support/AbstractIntegrationTest`; every new `@Scheduled` / listener class gets a `LearningPauseRegistryTest` entry.
- Tests: `cd backend && ./mvnw test -Dmezo.test.use-testcontainers=true -Dtest='<classes>'`. No personal value in tests,
  docs, commits or tickets. `[mezo-r36n9.585]` in every commit subject.
- `#TBD` for the decision number until the final rebase of the last slice.

## Review Focus

1. **Many days change at once** (a health import of weeks): one signal per day and type, rewrites capped, newest first.
   Pinned in Task 11 and Task 16.
2. **A log changes while the model is writing:** the old answer is not saved over the new facts. Task 5, Task 16.
3. **A log around midnight, or for a day in another month:** it lands on its own local day in every reader. Task 9.
4. **A deleted source:** the fact disappears from context, series and texts, and a forgotten finding never returns.
   Task 10, Task 16.
5. **An engine that writes a fact because a fact changed** (the replan writes a day adjustment, the habit check ticks a
   habit): it never wakes itself in a circle. Task 19.

---

# Slice 1 — the concrete defects

Ships by itself. `R` = `backend/src/main/java/io/mrkuhne/mezo/feature`, `T` = the same under `src/test/java`.

### Task 1: The recipe workshop knows the forbidden ingredients (D1)

**Files:** Modify `R/recipe/service/RecipeWorkshopService.java:110-113` (`turn`) · Test `T/recipe/RecipeWorkshopApiIT.java`

- [ ] **Failing test** `turnPromptCarriesForbiddenIngredients`: a user whose sensitivity profile forbids one ingredient
  calls `turn`; assert the prompt captured by the fake model contains that ingredient and the same instruction
  `preview` sends. Second test `turnWithoutSensitivityIsUnchanged`.
- [ ] Run it, see it fail on the missing ingredient.
- [ ] Append `forbidden(userId)` (existing, `:171`) to the prompt in `turn`, exactly as `preview` (`:143`) does.
- [ ] Run `RecipeWorkshopApiIT,RecipeLanguageTest` green; commit `fix(api): recipe workshop knows the forbidden ingredients`.

### Task 2: Training load counts every training and no walk (D2, D3)

**Files:** Modify `R/companion/service/MetricSeriesService.java:277-305, 634-647` · Test: the existing series IT of that
class (create `T/companion/MetricSeriesLoadIT.java` if none covers `COMBINED_LOAD_MIN`)

**Rules:** a day's load = non-walk sport minutes + run minutes + gym volume / `loadGymKgPerMin`. Running logged both as a
run and as sport `running` on one day counts once: the larger of the two sums. A done gym session with **zero volume**
counts with its minutes: `activeSeconds / 60`, else `finishedAt − startedAt`, else `durationEst`. `GYM_VOLUME_KG` itself
stays as it is.

- [ ] **Failing tests:** `walkAddsNoLoad` (40 min walk → 0.0) · `runAddsItsMinutes` (30 min run → 30.0) ·
  `sameRunTwiceCountsOnce` (run 30 + sport running 35 → 35.0) · `bodyweightSessionCountsItsMinutes`
  (`activeSeconds` 2400, all sets weight null → 40.0) · `gymWithWeightsUnchanged`.
- [ ] Implement in `sportLoad` (add `!SportWorkoutKinds.isWalk(s.getSport())`) and `dailyLoad`.
- [ ] Run with the consumers: `LoadFuelMismatchRule`, `HydrationShortfallProbe`, `DiagnosisRecipe`, `MesoContextAssembler`
  tests green; the 50.0 threshold stays.
- [ ] Before the deploy, count in production how many of the last 60 days change load and whether a flag day appears or
  goes (read only, counts only); the numbers go into the final report. Commit.

### Task 3: „Effect of training” sees every training (D4)

**Files:** Modify `R/companion/reflection/service/EffectLinkService.java:278` · Test `T/companion/reflection/EffectLinkServiceIT.java`

- [ ] **Failing tests:** `skiDayIsATrainingDay`, `runDayIsATrainingDay`, `walkDayIsNot`.
- [ ] `workoutDays` = gym days ∪ non-walk sport dates ∪ run dates
  (`findByCreatedByAndDeletedFalseAndDateBetweenOrderByDateDesc` on both repositories). Green, commit.

### Task 4: A pattern without data goes to sleep (D5)

**Files:** Modify `R/companion/service/PatternDetectionService.java:95-160` · Test `T/companion/PatternDetectionServiceIT.java`

- [ ] **Failing tests:** `patternBelowTheGateTurnsDormant` (detected once, then its logs are deleted → status `dormant`) ·
  `dormantPatternRevivesWithData` (→ `proposed`, new r/n) · `confirmedAndRejectedStayFrozen` ·
  `dormantStatisticalPatternIsNotOffered` (not in the pattern list, the chat's pattern block or the hypothesis input).
- [ ] On a non-LIVE verdict set an existing `proposed` / `monitoring` statistical row to `PatternEntity.STATUS_DORMANT`;
  the switch writes a `PatternEventEntity.KIND_DORMANT` event that holds the status it had, and `upsert` puts that status
  back when the data returns (a monitored pattern comes back as monitored: test `monitoredPatternComesBackMonitored`).
- [ ] `PatternService.list` (`:80-91`) filters forgotten and trivial only: leave out dormant **statistical** rows too. Check
  that every other reader of `KIND_STATISTICAL` rows (`grep -rn KIND_STATISTICAL R`) leaves them out. Green, commit.

### Task 5: The meal verdict: the right weight, the right plate (D6, D7)

**Files:** Modify `R/meal/service/MealCoachContextReader.java:112-119`, `MealCoachService.java:235,274,376`,
`MealCoachStore.java:88` · Test `T/meal/MealCoachServiceIT.java`, `T/meal/MealCoachSingleFlightIT.java`

**Produces:** `MealCoachStore.writeProse(..., String mealFingerprint)`; `static String MealCoachStore.fingerprint(LoadedMeal)`
= SHA-256 over sorted (food key, amount, unit) and the deterministic score.

- [ ] **Failing tests:** `importedOldWeightIsNotCurrent` (old date, newest `createdAt` → the newest **date** wins, within
  30 days) · `editDuringGenerationDropsTheOldVerdict` · `editDuringGenerationStartsANewVerdict` (`inFlight` is keyed by
  meal id + fingerprint) · `timeOnlyEditKeepsTheVerdict` (owner decision, `mezo-r36n9.486`).
- [ ] Weight: `findFirstByCreatedByAndDeletedFalseAndDateLessThanEqualOrderByDateDescCreatedAtDesc`, then the 30-day
  filter. Verdict: `writeProse` returns empty when the stored meal's fingerprint differs. Green, commit.

### Task 6: An edited session refreshes the daily summary; runs exist in the chat's day (D9, D10)

**Files:** Modify `R/companion/service/DailySummaryService.java:199-216` (`sportStamp`),
`R/companion/service/BoopDayContext.java:140-162, 539-592` · Test `T/companion/DailySummaryServiceIT.java`, `T/companion/BoopDayContextIT.java`

- [ ] **Failing tests:** `effortEditRewritesTheSummary`, `timeEditRewritesTheSummary`, `kcalEditRewritesTheSummary`
  (typed kcal only, not an estimate) · `runOnlyDayIsNoRestDay` · `yesterdaysRunIsListed`.
- [ ] `sportStamp` gains time, rpe and typed kcal. The digest gets a form version (`"2:"` + 62 hex characters, the column is
  `varchar(64)`); a stored digest of another form is stocked again, not treated as late data, so the deploy rewrites
  nothing (test `olderDigestFormIsStockedNotRewritten`). Planned runs come from `WorkoutWindowQueryService`
  windows of kind `"run"`; past runs from the run-log repository. Green, commit.

### Task 7: Deleting a meal and editing a sport are heard (D11, first half)

**Files:** Modify `R/meal/service/MealService.java:160`, `R/train/service/SportService.java:100,126,179` · Test
`T/capacity/service/LiveReplanListenerIT.java`

- [ ] **Failing tests:** `deletedMealReplans`, `editedSportReplans`, `movedSportReplansBothDays`, `deletedSportReplans`,
  `restoredSportReplans`.
- [ ] `MealService.delete` publishes `MealSavedEvent`; sport update / delete / restore publish `SportSessionLoggedEvent`,
  on a date change for both dates. Flags follow in Task 19. Green, commit.

### Task 8: Ship slice 1

- [ ] Focused ITs of Tasks 1–7 + `ArchitectureTest`; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs`;
  `docs/features/` pages of recipe, companion, train and meal updated in the same change.
- [ ] Fresh-context review of the slice's diff (this slice, 3, 5 and 6: `model: "sonnet"`; 2 and 4: the most capable
  model, because of the triggers and the automatic rewrites; the whole work once more in Task 22). Fix Critical and
  Important findings, test first.
- [ ] Fetch, rebase, merge `--no-ff` through a detached HEAD, push, watch the deploy, check the live version and one
  read-only production check per change. Save the state in the issue. **These three steps close every slice.**

---

# Slice 2 — the base (nothing changes for the owner yet)

### Task 9: Fact types, readers and the table registry (G1)

**Files:** Create `R/lifelog/fact/{FactType,StandingType,LifeFact,StandingFact,Measure,Privacy,FactStatus}.java`,
`R/lifelog/port/{FactReader,StandingReader,LearningPausePort}.java`, one `<Domain>FactReader` per type in the owning
domain's `service` package · Test `T/lifelog/TableRegistryTest.java`, `T/lifelog/FactReadersIT.java`; new populators
`DayClose`, `DayMarker`, `ExperimentDay`, `DayAdjustment`, `ExerciseDiscomfort`

**Produces:**
```java
public enum FactType { MEAL, WATER, SUPPLEMENT, MEDICATION, WEIGHT, SLEEP, CHECK_IN, SPORT, GYM, RUN, WATCH_WORKOUT,
    DAILY_METRIC, CALENDAR_EVENT, SPORT_EVENT, PLANNED_SESSION, SKIP, RECOVERY, JOURNAL, GRATITUDE, DECISION, INTENTION,
    HABIT, RITUAL, DAY_CLOSE, DAY_MARKER, NEEDS, MENTION, EXPERIMENT_DAY, DAY_ADJUSTMENT;
    public String label(); public Privacy privacy(); public Set<String> tables(); }
public enum StandingType { PROFILE, GOAL, TARGETS, SEASON, MESOCYCLE, RUNNING_BLOCK, PROTOCOL, SLEEP_GOAL, LIFE_GOALS, CAPACITY; … }
public interface FactReader { FactType type(); List<LifeFact> read(UUID user, LocalDate from, LocalDate to); }
public interface StandingReader { StandingType type(); List<StandingFact> read(UUID user, LocalDate asOf); }
public record LifeFact(FactType type, UUID sourceId, LocalDate day, LocalTime at, FactStatus status, String headline,
    String detail, Map<Measure, Double> measures, Instant recordedAt) {}
public record StandingFact(StandingType type, UUID sourceId, String headline, String detail) {}
```
`Measure` constants carry their unit and `derived()`: a value the app computed and may recompute by itself (meal score).
A derived measure reaches the context and the series, never the fingerprint.

**Reader sources** (finder · wording to move, never copied: the old place calls the new one):

| Type | Finder | Wording today |
|---|---|---|
| MEAL | `MealRepository:77` (items fetched) | `DailySummaryService.addFuel`, `FuelTools.appendMeal` |
| WATER | `WaterLogRepository`: new range finder (sums only today) | new: „Víz: 2,1 l” |
| SUPPLEMENT | new `…TakenDateBetween…` | new |
| MEDICATION | new `…AdministeredDateBetween…` | `DailySummaryService.addMedication` |
| WEIGHT · SLEEP · CHECK_IN | existing `…DateBetween…` finders | `addWeight` · `DayReviewService.sleepLine` · `CheckInText.render` |
| SPORT · RUN | existing | `LoggedMovements.line` · `TrainTools.renderRunLog` |
| GYM | `findDoneInstancesBetween` + `findWorkingSetsInSessions` + feedback, discomfort | `DailySummaryService.addTrain`, `ToolText.gymLine` |
| WATCH_WORKOUT · DAILY_METRIC · CALENDAR_EVENT | existing; these tables have **no** `@SQLRestriction`, keep `DeletedFalse` | new · `DailyMetricReader.label` · `DayTools.calendar` |
| SPORT_EVENT · SKIP · RECOVERY | existing; `RecoveryPeriodService.protectedDays` | `ToolText.sportLine` · `FuelModeText.skips` · new |
| PLANNED_SESSION | `EffectivePlanService.plannedSessions` (gym) + `WorkoutWindowQueryService` (sport, run) | `ToolText.gymLine` |
| JOURNAL · GRATITUDE · DECISION · INTENTION | existing range finders | new · new · `MemoryEmbeddingWriter.decisionContent` · `addIntention` |
| HABIT · RITUAL · DAY_CLOSE · DAY_MARKER · NEEDS | existing range finders | new; the AI line `day_close.boop_line` is **not** a fact |
| MENTION | `ts` range, day in the owner's zone | `DailySummaryService.addMentions` |
| EXPERIMENT_DAY | new `…DayBetween…` | new |
| DAY_ADJUSTMENT | `day_adjustment` + `workout_day_adjustment`, accepted ones only | new |

Standing: `BiometricProfileService.getProfile`, `GoalRepository…Status…`, `FuelDayService.dailyTargets(user, date)`,
`SeasonRepository.findActive`, `MesocycleRepository…Status…`, `RunningBlockRepository…Status…`, `ProtocolService.getView`,
`SleepGoalService.getGoal`, `LifeGoalService.list` (active only), `CapacityDayService.day(owner, date)`.

- [ ] **Failing test G1** `everyOwnedTableIsClassified`: every table with `created_by` in the test schema is in
  `TableRegistry` as `FACT(type)`, `STANDING(type)`, `FINDING`, `AI_OUTPUT`, `SETTING(reason)`, `TECHNICAL(reason)` or
  `PRIVATE(reason)`; stale entries fail too. `penz_*` and `mail_*` are `PRIVATE`; `b1_backup_*` `TECHNICAL`.
- [ ] **Failing tests** per reader in `FactReadersIT`: the seeded record comes back with its day, headline and measures; a
  deleted one does not; a record outside the range does not. `mentionJustAfterMidnightIsOnItsLocalDay`.
- [ ] Implement in three commits: food and body · movement and plan · mind and day. After each: the old formatter
  delegates to the reader's wording and its existing tests stay green (the prompts do not change yet).
- [ ] `everyTypeHasExactlyOneReader` (Spring context test).

### Task 10: The assembler (`LifeContext`)

**Files:** Create `R/lifelog/context/{ContextProfile,Window,Detail,RenderedContext}.java`, `R/lifelog/service/LifeContext.java`;
`LearningPausePort` implemented in `R/auth/service` · Test `T/lifelog/LifeContextIT.java`, `T/lifelog/LifeContextTest.java`

**Produces:**
```java
RenderedContext LifeContext.assemble(UUID user, ContextProfile profile, LocalDate anchorDay);
String          LifeContext.fingerprint(UUID user, ContextProfile profile, LocalDate anchorDay);   // watched facts only
record RenderedContext(String text, String fingerprint, Map<FactType,Integer> included, List<String> omitted) {}
ContextProfile.of("day_review").window(Window.TODAY, Detail.FULL).window(Window.lastDays(7), Detail.HEADLINE)
    .exclude(FactType.CALENDAR_EVENT, "reason").watchOnly(Set.of(…), "reason").learns().budgetChars(n)
```

- [ ] **Failing tests:** `everythingIsInByDefault` · `exclusionNeedsAReason` (blank → exception) ·
  `privateTypesNeverAppear` · `overBudgetOlderDaysShrinkFirstAndSayHowMany` („+3 étkezés”) ·
  `sameFactsSameFingerprint` (order of rows does not matter) · `clockAloneDoesNotChangeTheFingerprint` ·
  `unwatchedFactIsShownButNotInTheFingerprint` · `deletedFactLeavesTextAndFingerprint` ·
  `emptyDaySaysNothingWasLogged` · `failingReaderSaysUnavailableAndBlocksTheFingerprint` ·
  `pausedDaysAreSkippedOnlyForLearningProfiles` · `outsideTextIsQuoted` (calendar names).
- [ ] Implement; fingerprint = SHA-256 over sorted (type, sourceId, day, at, status, headline, detail, measures). Commit.

### Task 11: The change signal (G2)

**Files:** Create `…_fact_change.sql`, `…_fact_change_triggers.sql`; `R/lifelog/entity/FactChangeEntity.java`,
`R/lifelog/repository/FactChangeRepository.java`, `R/lifelog/service/FactChangeDispatcher.java`,
`R/lifelog/event/FactsChangedEvent.java` · Test `T/lifelog/FactChangeSignalIT.java`, `T/lifelog/FactChangeDispatcherIT.java`

**Produces:** `record FactsChangedEvent(UUID userId, LocalDate from, LocalDate to, Set<FactType> types, boolean standing)`.

**SQL:** `fact_change(id bigint identity, created_by uuid, day_from date, day_to date, fact_type varchar(40), changed_at
timestamptz default now(), processed_at timestamptz)`. One function
`fact_change_attach(table, fact_type, day_expression, parent_table, parent_key, ignored_columns text[])` creates three
statement triggers (insert / update / delete, `referencing old table … new table …`). Update rows count only where
`to_jsonb(old) - ignored` is distinct from `to_jsonb(new) - ignored`; `updated_at` is always ignored. Ignored besides:
`meal.breakdown`, `meal.score`, `day_close.boop_line`, `day_close.boop_line_hash`, `mention.tone`.
`owner_day(timestamptz)` holds the zone. **One-time fill of the new table:** for every fact table the newest `created_at`
per user, day and type, already marked processed, so that late logs from before the deploy keep their mark on the weekly
review. Rollback: drop the triggers, the functions and the table; no existing row is touched.

- [ ] **Failing tests**, parameterised over every `FACT` table of the registry: `insertSignals`, `editSignals`,
  `softDeleteSignals`, `hardDeleteSignals`, `moveSignalsBothDays`, `sameValuesAreSilent`. Then single ones:
  `mealItemSignalsTheMealsDay` · `coachProseIsSilent` · `openRecoverySignalsAnOpenRange` · `goalChangeIsStanding` ·
  `importOfThirtyDaysWritesOneRowPerDayAndType` · `rolledBackSaveLeavesNoSignal` · `twoParallelSavesDoNotBlock` ·
  `zoneInSqlEqualsTheSetting`.
- [ ] Implement the scripts, then the dispatcher: every 5 seconds takes unprocessed rows, groups them per user, publishes
  `FactsChangedEvent`, marks them; a throwing listener is logged and does not stop the others; nightly compaction of rows
  older than 30 days to the newest per day and type. Registry entry: `NEUTRAL`.
- [ ] Measure a full health sync on the test database with and without triggers; record both numbers. Commit.

### Task 12: Every AI call has a name, a profile and a policy (G3)

**Files:** Create `R/lifelog/ai/{AiFeature,FreshnessPolicy,DerivedOperation}.java`; Modify
`R/llmlog/context/LlmCallContext.java`, the 114 `new LlmCallContext` sites in 92 classes, `SpringAiCompanionLlm:264,283`,
`MemoryContextBlock:88`, `FeedContextTools:35`, `ForgetVetoVectors:49,104` · Test `T/lifelog/AiFeatureRegistryTest.java`

**Produces:**
```java
public enum AiFeature { CHAT("companion_chat", LIVE, profile, "stream", "send", …), …;
    public String feature(); public Set<String> operations(); public ContextProfile profile(); public FreshnessPolicy policy(); }
public sealed interface FreshnessPolicy { record Live(); record Rewrite(int days, Trigger trigger); record Snapshot(String reason);
    record Recomputed(); record OnDemand(); record Extraction(String reason); }   // Trigger: ON_READ · BACKGROUND
LlmCallContext.of(AiFeature feature, String operation, String entityKind, UUID entityId)   // the only public way
LlmCallContext derived(DerivedOperation op)      // SECOND_LOOK "+second_look" · MEMORY "_memory" · MEMORY_READ "_memory_read"
```

- [ ] **Failing tests:** `everyStoredLabelIsAConstant` (the 59 pairs production used, listed in the test) ·
  `everySettingsKeyMatchesAConstant` (feature-models, reasoning-effort, request-timeouts, feature-styles, throttled,
  exempt, leading-system-messages) · `unknownOperationIsRefused` · `adviceOperationsEqualTheFlagKeys` (also team chat,
  konzilium, mail) · `everyPersonalConstantHasAProfile` · `extractionAndSnapshotNameTheirReason` ·
  `forgottenMemoryCheckIsNamed` (no `unknown` label).
- [ ] Declare all constants with the policies of spec §5.5; replace the sites package by package; remove the free-text
  constructor and `UNKNOWN` from main code (an unbound call logs an error and is stored as `unbound`; the test suite fails
  on it).
- [ ] The label strings, models, efforts and styles in use stay byte-identical: a test compares them with a snapshot
  taken before the change. Commit.

### Task 13: The „ski test” and the lists of what still has to move (G4, G5, G6)

**Files:** Create `T/lifelog/SkiTest.java`, `T/lifelog/FactSamples.java`, `T/lifelog/PromptCaptureIT.java`,
`T/support/RecordingCompanionLlm.java`; Modify `ArchitectureTest.java`

- [ ] **G4** `everyFactReachesEveryPersonalFeature`: `FactSamples` saves one record per `FactType` and `StandingType`
  through its populator; for every personal `AiFeature` its headline is in the assembled context or the type is excluded
  with a reason. A type without a sample fails. `everyMeasureHasASeries` starts with a list of missing series.
- [ ] **G5** `RecordingCompanionLlm` is a decorator over the `CompanionLlm` bean that records **every** method (text,
  smart, image, audio, both streams). `PromptCaptureIT` runs a scenario per personal feature and finds the whole
  assembled context in the recorded prompt. It starts with all features on the to-do list `STILL_TO_MOVE`; a listed
  feature that already passes fails the test, so the list can only shrink.
- [ ] **G6** ArchUnit, `FreezingArchRule`: a class that uses `LlmCallContext`, and any class of `companion`, `proactive`,
  `character`, `boop`, `capacity`, may not depend on a repository of a `FACT` table of another feature. The frozen list is
  the debt.
- [ ] Prove the guards once, by hand, and record the output: an unregistered table, an AI call without a constant and a
  type without a reader each break the build. Ship slice 2 (Task 8 steps).

---

# Slice 3 — chat, Ma and the shared snapshot

### Task 14: Chat and Ma read the shared day

**Files:** Modify `R/companion/service/ChatService.java:723-729`, `R/companion/controller/CompanionDayContextController.java:32`,
`R/boop/service/BoopBriefService.java:113,154,310-375`, `R/boop/service/SessionTimeService.java:40`,
`R/companion/tools/{FuelTools,TrainTools,DayTools,ToolText}.java`; Delete `BoopDayContext`, `BoopDayAssembler` · Test
`T/companion/ChatDayParityIT.java`, `T/boop/BoopBriefParityIT.java`

- [ ] **Failing parity tests:** a full seeded day (every type) → every fact line of the old chat day and the old Ma brief
  is in the new context; and the ones the old did not have (water, supplement, planned run, watch workout) are there too.
- [ ] Chat: profile today = detail, 7 days = headline, tomorrow = plans; it stays at the same place among the messages, so
  the prompt cache is kept. The read tools of the chat return `LifeFact` wording for any day asked.
- [ ] Ma brief: `inputHash` becomes `LifeContext.fingerprint`; its profile does not watch steps, pulse and other values
  that move with every sync, nor the clock; the three times of day stay a separate part of the key; `ON_READ`, as today.
  Tests: `stepsAloneDoNotRewrite`, `editedNightRewrites`, `lateWalkRewrites`.
- [ ] Delete both old builders; both features leave the lists of G5 and G6. Measure opening Ma and the first chat token
  before and after on the same data. Commit.

### Task 15: The shared snapshot becomes a thin caller

**Files:** Modify `R/companion/service/ContextSnapshotAssembler.java` (its day, week and plan sections), `MeWeekService`,
`WeekContextRenderer` · Test `T/companion/ContextSnapshotAssemblerIT.java`, `T/proactive/FeedPromptParityIT.java`

- [ ] **Failing parity tests** per entry point (`render`, `renderWithoutBiometrics`, `renderStanding`, `renderRecovery`,
  `renderBoopBackground`): every old fact is in the new text; the one-off sport event and the planned run appear.
- [ ] The fact and standing sections come from `LifeContext` with the calling feature's `AiFeature` profile; the finding
  sections stay until Task 20. The signature takes the `AiFeature`, so messages, predictions, challenges, experiments,
  suggestions and decisions get their own profile without a new builder.
- [ ] Quality round for the features moved in this slice (see Task 22, *AI quality*). Ship slice 3.

---

# Slice 4 — the texts that refresh themselves

### Task 16: `FreshnessGate`

**Files:** Create `…_ai_output_state.sql`, `R/lifelog/entity/AiOutputStateEntity.java`, its repository,
`R/lifelog/port/{RewritableText,RewritePermit}.java`, `R/lifelog/service/{FreshnessGate,FreshnessRunner}.java` · Test
`T/lifelog/FreshnessGateIT.java`

**Produces:**
```java
public interface RewritableText {            // implemented by the feature that owns the text
    AiFeature feature();
    List<LocalDate> periodsTouching(LocalDate from, LocalDate to);
    boolean exists(UUID user, LocalDate periodStart);
    Optional<Runnable> write(UUID user, LocalDate periodStart, RenderedContext context); }   // calls the model; the Runnable saves
```
`ai_output_state(id, created_by, ai_feature, period_start, fingerprint, prompt_version, suspect_since, written_at,
failures)`, unique on (created_by, ai_feature, period_start). Settings `mezo.lifelog.freshness`: `days: 14`,
`debounce: 10m`, `rewrites-per-day: 20`.

- [ ] **Failing tests:** `sameFactsNoCall` · `lateFactRewritesOnce` · `threeLogsInARowOneCall` · `withinTenMinutesNothing` ·
  `unwatchedFactNothing` · `fifteenDaysOldNothing` · `capLeavesTheRestForTomorrowNewestFirst` ·
  `factChangedWhileWritingIsNotSaved` · `failedCallKeepsTheOldText` (three failures → next night) ·
  `failingReaderDoesNotRewrite` · `deletedFactRewrites` · `noTextNoRewrite` (an empty or new day starts no call) ·
  `goalChangeRewritesNoClosedDay` · `noCreditNoRewrite`, `boughtCreditsAreNeverSpent` ·
  `textFromBeforeTheDeployIsStockedNotRewritten` · `pausedDayIsLeftAlone`.
- [ ] Implement: a `FactsChangedEvent` marks the touched periods suspect; the runner (every minute, behind
  `mezo.techcore.cron`, registry `NEUTRAL`) assembles, compares, asks `RewritePermit` (credit gate, adapter in `credit`),
  writes, compares again, saves. Commit.

### Task 17: The day and period texts move (D8, memoir part of D12)

**Files:** Modify `DayReviewService`, `DayCloseService`, `DayCloseLineWriter`, `DailySummaryService`, `PeriodSummaryService`,
`SummaryRefreshService`, `WeeklyReviewGenerator`, `WeeklyReviewService`, `MemoirGenerator`, `WeeklySuggestionGenerator`,
`LogFreshnessProbe` · Test the IT of each, plus `T/lifelog/RewriteSideEffectsIT.java`

| Text | How it refreshes |
|---|---|
| Day-close line, check-in line, today's day review | `ON_READ`, as today, with the shared fingerprint |
| Closed day's review | `BACKGROUND`; the exact sleep length is not watched |
| Daily, weekly, monthly summary | stays with `SummaryRefreshService` (forget lock, ladder, 5 a night); only its digest comes from the shared fingerprint |
| Weekly review, memoir, weekly suggestion | `BACKGROUND` |
| Meal verdict | its own fingerprint from Task 5; the policy is declared, nothing else changes |

- [ ] **Failing tests** `rewriteTouchesTheTextOnly` per text: no notification, no new learned fact, open weekly lessons
  untouched, one memory entry, no extra manual-refresh use. `shortReviewNeverReplacesAFullOne`.
- [ ] **Failing tests** for the defects: `sundayEveningLogReachesTheMemoir` · `editedOldMealMarksTheWeeklyReview` and
  `deletedSportMarksTheWeeklyReview` (`LogFreshnessProbe` asks `fact_change` for every type, for any age, so weeks older
  than 14 days still show the mark and the owner's own refresh button).
- [ ] Each text leaves G5's list. Quality round. Ship slice 4; close `mezo-r36n9.583` and `mezo-hszs`. After the deploy:
  one real late log on production → exactly the expected texts are rewritten, counted from `llm_log_history`.

---

# Slice 5 — the phone

### Task 18: `DayChanges` (D13)

**Files:** Create `api/feature/lifelog/`, `R/lifelog/controller/LifelogController.java`,
`ios/BoopKit/Sources/BoopCore/Ritmus/DayChanges.swift`; Modify `Outbox.swift`, `RitmusEnvironment.swift:138-171,446-473`,
every reader of a `*Tick` (`PMaPage`, `PNaploPage`, `NapView`, `EtelRoom`, `EdzesRoom`, `RootView`, `CreditTriggers`,
`TestPage`, `CsengoModel`, `PorcelanShell`) · Test `T/lifelog/LifelogApiIT.java`, BoopKit `DayChangesTests`, `RitmusTickTests`

**Produces:**
```swift
public enum DayKind: CaseIterable, Sendable { case meal, water, supplement, weight, sleep, checkIn, movement, plan, journal,
    habit, dayClose, goal, capacity, money, health, texts }
extension OutboxKind { public var dayKinds: Set<DayKind> }        // exhaustive switch, no default
@MainActor @Observable public final class DayChanges {
    public func changed(_ day: Date, _ kinds: Set<DayKind>)
    public func stamp(_ day: Date, ignoring: Set<DayKind> = []) -> Int }
```
`GET /api/lifelog/versions?from&to` → `[{ date, version }]`, version = newest of `fact_change.changed_at` and
`ai_output_state.written_at` for the day; at most 62 days per call.

- [ ] **Failing tests:** server `versionMovesOnLogAndOnRewrite`, `versionIsOnlyMine`; phone `deliveredAsPlannedBumpsMovement`
  (`mezo-r36n9.582`), `chatSportMealWaterBumpTheirDay`, `editedSportBumps`, `moveBumpsBothDays`, `healthSyncBumps`,
  `burstOfTenSetsIsOneReload`, `ignoredKindDoesNotReload`, `hiddenPageReloadsWhenItAppears`, `dayCloseLineRereads`.
- [ ] Every route reports to the hub on **delivery** (the server has it); a page names its day and re-reads on its stamp;
  changes within 500 ms count as one. The versions are asked when the app comes to the front and after a chat answer.
  Remove the thirteen ticks; money keeps its own kind. The cached content stays on screen while it loads.
- [ ] `xcodebuild test` for BoopKit and Boop. In the simulator, on the smallest iPhone and at the largest text size: log
  from card, chat and page, edit, delete; Ma, Étel, Edzés, Napló follow without a manual reload, no jump or flicker.
  VoiceOver focus stays where it was after a reload.
- [ ] Ship slice 5 with the phone install; close `mezo-r36n9.582`.

---

# Slice 6 — the engines that look for connections

### Task 19: One signal for flags, capacity and life goals; observations of a changed day (D11, D12)

**Files:** Modify `R/companion/flags/service/FlagEvaluationListener.java`, `R/capacity/service/LiveReplanListener.java:89-128`,
`LifeGoalTriggerListener`, `LifeGoalProgressService.java:110-127`, `CharacterObservationService.java:85-90` and its run log ·
Test the listener ITs, `T/character/CharacterObservationServiceIT.java`

- [ ] **Failing tests:** `mealWeightAndSportEvaluateFlagsAtOnce` · `waterAndSupplementToo` ·
  `oldDaysDoNotReplanToday` (only today and yesterday do) · **`replanDoesNotWakeItself`** (the replan ignores
  `DAY_ADJUSTMENT`; the habit check ignores `HABIT`; ten seconds after one log the queue is empty and each engine ran once) ·
  `lateLogRescoresThatLifeGoalDay` (up to 14 days back) · `changedDayIsObservedAgain`, `unchangedSignalsMakeNoCall`,
  `observationsAlreadyDiscussedStay` (only new signals go to an expert).
- [ ] The three listeners take `FactsChangedEvent`; publishers and events whose last listener is gone are deleted;
  events that carry their own meaning (`NightArrivedListener`, meal coach, timing profile) stay. Update
  `LearningPauseRegistryTest`. Commit.

### Task 20: Series from the facts, and the findings shelf

**Files:** Modify `R/companion/service/{MetricKey,MetricSeriesService}.java`, `EffectLinkService`, `CharacterSignalReads`;
Create `R/lifelog/port/FindingReader.java`, `R/lifelog/fact/{FindingType,LifeFinding,Certainty}.java`, `R/lifelog/service/FindingShelf.java`
and one reader per finding type; Modify `AlreadySaid`, the finding sections of `ContextSnapshotAssembler` · Test
`T/companion/MetricSeriesParityIT.java`, `T/lifelog/FindingShelfIT.java`

**Produces:** `record LifeFinding(FindingType type, UUID sourceId, String headline, String source, LocalDate from,
LocalDate to, Certainty certainty)`; `String FindingShelf.render(UUID user, ContextProfile profile, LocalDate anchorDay)`.

- [ ] **Failing parity test:** 60 seeded days, every `MetricKey` gives the same series as before (Task 2's changes
  included). Then each plain metric is one line of data on its constant (type, measure, how a day adds up); the derived
  ones (ACWR, monotony, trend) compute from them. The missing-series list of `everyMeasureHasASeries` goes to zero.
- [ ] **No new fixed pairs.** New series are offered to the hypothesis engine only, through its existing gates; a test
  pins the number of fixed pairs.
- [ ] Detectors and effect subjects read through the readers; their results on the seeded data do not change.
- [ ] **Failing tests** for the shelf: `mutedForgottenRejectedAndDormantNeverAppear` · `eachLineNamesSourcePeriodCertainty` ·
  `findingsAreNotInTheFingerprint` · `twoFeaturesDoNotConfirmEachOther` (ArchUnit: engine packages cannot use
  `FindingReader`). Recall of memories (`MemoryContextBlock`) is not touched; it belongs to the Atlas memory work.
- [ ] Quality round for the features that got the shelf. Ship slice 6.

---

# Slice 7 — advice everywhere, and the end of the old ways

### Task 21: The helpers that knew little about the day (covers `mezo-eq85.12`)

**Files:** Modify the prompt builders of recipe workshop and card, meso planner and review, habit, life goal, quest,
supplement placement, slot plan, people, diagnosis · Test their ITs through `PromptCaptureIT`

- [ ] Each gets `LifeContext.assemble(user, AiFeature.<X>.profile(), day)`. Planning helpers exclude the `INTIMATE` types with a reason;
  each other exclusion too. Remove their private fact reads. One commit per area.
- [ ] Input size per feature before and after from `llm_log_history` and the captured prompts: over +25 % the profile is
  tightened. G5's list is empty except named exceptions with a reason; so is G6's.

### Task 22: Close

- [ ] **AI quality.** Baseline: the final round in `research/claude-compare/full-measure/README.md` (same people, same
  models). After each of slices 3, 4, 6 and 7 the moved functions run once on the held cases (`--via subscription` where the
  call is plain). Kept when `facts` is not down by more than 0.2; otherwise the profile is tightened and that function runs
  once more. Ledger limit **5 USD** in all.
- [ ] Final independent review of the whole work on the most capable model, with the spec, this plan and the diff.
- [ ] Full backend suite, `ArchitectureTest`, BoopKit and Boop suites, `gen-codemap`, `lint-docs`.
- [ ] Docs: `docs/features/lifelog.md` with „Új adat vagy új AI-funkció” (what fails and what to add), the touched pages, the
  feature index row, the milestone entry, an ADR, the decision log (`#TBD` → the next free number after the last fetch).
- [ ] Merge, deploy, install if iOS changed since slice 5, one real log through the whole chain on production.
- [ ] Before / after table: load numbers, flags, prompt size, cost per day. Close `mezo-r36n9.585`, `.582`, `.583`,
  `mezo-hszs`, `mezo-eq85.12`; tracker backup; brief `Állapot: kész`; Hungarian report.

---

## Amire most adsz engedélyt

- **Beolvasztás és élesítés hét lépésben.** Minden lépés magában is kész, és mindegyik után élőben ellenőrzöm.
- **Telepítés a telefonodra** az 5. lépés végén, és ha utána még változik az app, akkor a végén is. Ehhez a telefon legyen
  feloldva; ha nem az, minden mást befejezek, és ezt az egyet jelzem.
- **Az éles adatbázis bővítése:** két új technikai tábla, és egy automatikus jelzés minden naplózott adatra. Az új jelzőtáblát
  egyszer feltöltöm a meglévő bejegyzések dátumaival. A te adataid közül semmi nem változik és nem törlődik. Ha vissza
  kell vonni, a két tábla és a jelzés elhagyható, adatvesztés nélkül.
- **Pénz:** legfeljebb **5 dollár** az átállás ellenőrzésére. Utána kb. **havi 1–2 dollár** az utólagos újraírásokra; naponta
  legfeljebb 20 szöveg íródhat újra, megvásárolt kreditet nem költ.
- **A szövegek maguktól újraíródnak két hétig**, ha utólag logolsz, javítasz vagy törölsz. Értesítés erről nem jön, és ami egyszer
  elment neked üzenetben, az nem változik.
- **Az AI több helyen látja, amit írsz.** A naplód, a háláid, a bejelentkezéseid megjegyzései és a szükségleteid ma csak néhány
  szöveghez jutnak el (például a heti értékeléshez); ezután a többi személyes szöveghez is, így a memoárhoz, a napi
  értékeléshez, a kísérletekhez és a jóslatokhoz. Új céghez nem kerül adat. A pénz és a levelek kimaradnak.
- **Néhány szám változhat:** a futás és a súly nélküli edzés beleszámít a terhelésbe, a séta nem. Emiatt egy-egy jelzés
  megjelenhet vagy eltűnhet; megmutatom, mennyi. Az a mintázat, amihez már nincs elég adat, eltűnik a listából, amíg újra lesz.
- **Más jegyek munkája:** ezzel négy nyitott feladat is lezárul (`mezo-r36n9.582`, `mezo-r36n9.583`, `mezo-hszs`,
  `mezo-eq85.12`). Ha közben más munka dolgozik ugyanazon a részen, egyeztetek vele.

## Kész, ha…

- [ ] Every fact type has a reader; the old builders are deleted or are thin callers of `LifeContext`
- [ ] G1–G6 green; an unregistered table, AI call and outbox kind each shown to fail
- [ ] D1–D13 each fixed with a test that failed first, or shown not to be a defect
- [ ] Insert, edit, delete and move signal on every fact table, in the test and once in production after a real log
- [ ] Unchanged facts cause no AI call; a late log rewrites the page texts for 14 days, nothing else changes with it
- [ ] Chat, card, page and watch entries refresh the open Ma, Étel, Edzés and Napló without a manual reload
- [ ] AI quality before / after recorded, not worse; prompt size and daily cost before / after recorded; ledger ≤ 5 USD
- [ ] Full health sync not measurably slower; Ma and chat open as fast as before; app launch does no new work
- [ ] Touched screens checked on the smallest iPhone, at the largest text size, with VoiceOver, offline and empty
- [ ] Backend and iOS suites, `ArchitectureTest`, `gen-codemap`, `lint-docs` green; feature docs, ADR, decision log, milestone done
- [ ] Merged, deployed, live check on production, installed on the phone and walked through
