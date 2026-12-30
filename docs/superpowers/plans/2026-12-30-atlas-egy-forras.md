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
5. **An empty or brand-new day:** no invented facts and no AI call only because the day began. Task 10, Task 16.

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
  in `upsert` a dormant row returns to the status it had (`monitoring` only if the owner had chosen it, else `proposed`).
- [ ] Check every reader of `KIND_STATISTICAL` rows (`grep -rn KIND_STATISTICAL R`) filters dormant. Green, commit.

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
- [ ] `sportStamp` gains time, rpe and typed kcal. The new form makes stored sport days of the last 14 days look changed
  once: at most 5 rewrites a night on the cheap model, accepted. Planned runs come from `WorkoutWindowQueryService`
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
- [ ] Fetch, rebase, merge `--no-ff` through a detached HEAD, push, watch the deploy, check the live version and one
  read-only production check per defect. Save the state in the issue. **The same steps close every slice.**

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

**Files:** Create `R/lifelog/context/{ContextProfile,Window,RenderedContext}.java`, `R/lifelog/service/LifeContext.java`;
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
`meal.breakdown`, `day_close.boop_line`, `day_close.boop_line_hash`, `mention.tone`. `owner_day(timestamptz)` holds the
zone.

- [ ] **Failing tests**, parameterised over every `FACT` table of the registry: `insertSignals`, `editSignals`,
  `softDeleteSignals`, `hardDeleteSignals`, `moveSignalsBothDays`, `sameValuesAreSilent`. Then single ones:
  `mealItemSignalsTheMealsDay` · `coachProseIsSilent` · `openRecoverySignalsAnOpenRange` · `goalChangeIsStanding` ·
  `importOfThirtyDaysWritesOneRowPerDayAndType` · `rolledBackSaveLeavesNoSignal` · `twoParallelSavesDoNotBlock` ·
  `zoneInSqlEqualsTheSetting`.
- [ ] Implement the scripts, then the dispatcher: every 5 seconds takes unprocessed rows, groups them per user, publishes
  `FactsChangedEvent`, marks them; a throwing listener is logged and does not stop the others; nightly compaction of rows
  older than 30 days to the newest per day and type. Registry entry: `NEUTRAL`.
- [ ] Measure a full health sync on the test database with and without triggers; record both numbers. Commit.
