# Boop per-day records — Implementation Plan

> **STATUS: APPROVED by the owner on 2026-12-01** in the plan session („Jóváhagyom", #163). The OK came after a summary
> that listed what it covers: one merge of server and app, the `.15`/`.113` permission (only the files and functions each
> step lists), and the three points in „What the owner would see". The points were not answered one by one.
>
> **For agentic workers:** REQUIRED SUB-SKILL: `superpowers:executing-plans`, **inline** (recommended: every step uses the
> previous step's types). One step = one al-session, `Edzés n/4 · …`. Read this file down to „Steps", then only your own
> step, plus the spec sections it names. Close with `munkamenet` lezárás, not `finishing-a-development-branch`.

**Goal:** An exercise on several days of a block has its own record, last time and recommended weight on each day, and
gold means a real best.

**Architecture:** One new server reader loads the history of all the day's exercises in a fixed number of queries. For
each exercise it decides the scope, the source and the records. The recommendation, last time, weekly review and the new
`recordBaseline` field all use that one answer. The phone judges gold from the stored baseline with pure functions in
`BoopCore`, and freezes the result on each gold set.

**Tech stack:** Spring Boot 4 / JPA, OpenAPI, SwiftUI, Swift Testing. **No migration, stored records or production write.**

**Spec:** [`2026-11-30-boop-napi-rekord-design.md`](../specs/2026-11-30-boop-napi-rekord-design.md) (approved; look §5.9).
**Issue:** `mezo-r36n9.235`, decisions #144–#147. Pictures: `docs/superpowers/specs/assets/napi-rekord/1…5-*.png`.

## Global constraints

- Slot = (template day id, `ExerciseHistoryResolver.identityKey`). Never weekday, `order_index`, the instance's label or
  `exercise.id`. Resolve identity with deleted **exercise rows** included; never count deleted **instances or sets**.
- `day-max-lag-days: 28`: 28 days is not stale, 29 is. `same-range-max-age-days` stays 56.
- Only completed instances count. The open workout never raises the server bar. Every read is limited to the owner.
- Best = heaviest, then most reps. A missing weight is never a record; 0 kg is a weight. A tie is not gold.
- Rationales, exactly: „Ezen a napon most csinálod először, ezért a közös előzményedből indulunk." and „Ezen a napon rég
  csináltad, ezért a frissebb edzésedből indulunk."
- Phone copy, exactly: „Hétfői rekord" (weekday from `TrainWeekdays`; without a weekday label, „Napi rekord"),
  „Összesített csúcs", „Az eddigi hétfői legjobb 80 × 8 volt.", „Az eddigi legjobb 85 × 8 volt.", „még nincs", „ez a nap",
  „Ezen a napon ez az első alkalmad. A mai edzésed lesz az alap.", „Ezek most nem töltődtek be."
- Contract additions are optional, and new fields on saved phone types decode from older data. No emoji, no „Mezo".
- Shared, unchanged: `ExerciseRecordService`, `MedalService`, `PartialsBest`, `TechniqueWeights`, `WeightGapService`,
  `SubstituteReads` and `GET /exercise-records`. `latestCompletedWorkingSets` keeps its meaning.
- The spike `origin/spike/boop-napi-rekord` at `abe782379` is for reading only (`git show abe782379:ios/Boop/Edzes/NapiRekordSpike.swift`).
  **Never merge or cherry-pick it.** Retype the views without `NapiDemo`, `NapiScroll` and their launch flags.

## Review focus

1. A first time on a day with an **upward** rep-range conversion: the weight stays converted, but there is no step up,
   mission or „Könnyített nap" → step 1, `firstOnDayKeepsAnUpwardConversion`.
2. A new server value the app doesn't know: only that exercise loses its baseline, and the plan still opens → step 2,
   `unknownScopeDropsOnlyTheBaseline`.
3. Two swaps on one row (A → B → C): each set keeps its own exercise's name and never counts for C → step 2,
   `twoSwapsKeepEachSetsOwnName`.
4. Correcting an earlier set turns a later gold set ordinary, or the other way round → step 2, `editRejudgesLaterSets`.
5. `GET /exercise-records` fails once: reopening the sheet retries, and a failure is never shown as „no history" → step 3,
   `failedRecordsRetry`.

---

# What was checked for this plan (2026-12-01, `origin/main` at `10d17f0a1`, main CI green)

## Other tickets

Read from tickets, comments, remote branches and dirty worktrees. **This is not permission to build. Every step repeats it.**

| Ticket | State now | Effect on us |
|---|---|---|
| `.15` B5 | **Blocks the phone steps and the contract.** Its 2026-11-16 comment owns `ios/Boop/Edzes/**`, `BoopCore/Train/**`, `BoopTests/Edzes*`, `api/openapi.yml`, the generator config and `BoopAPI`. The app part merged (`ceef35928`); the ticket is still open and no release was found. Today's owner permission covers **only** `.240` steps 2–5 | The owner's OK to this plan includes the permission below |
| `.113` | Owns `train.yml` generate/evaluate/candidates + year-plan schemas, openapi regeneration, and `EdzesRoom` (flow, entry, Következik). S1–S4 merged, `allapot:var-rad` | We change other schemas, but regenerate the same bundle and pass one argument in `EdzesRoom`: same permission |
| `.125` rest pause | Merged, `allapot:var-rad`; no Owns list in ticket or comments. Technique rules must not change | Not blocking |
| `.150` phone install | `allapot:var-rad`; no Owns list. An install and owner check task | Not blocking; tell that session before our install |
| `.240` ceremony | Step 1 merged. **Step 2 is under way:** `WorkoutSession.postpone`, `EdzesStore`/`EdzesRoom` (covers, finish, note), `WorkoutPlayer` (`.finish`, postpone row), `WorkoutActivityController.run`, tests. Steps 3–5 rebuild `WorkoutCeremony.swift` | See „Order with `.240`" |
| `.232` / `.233` | On main, waiting for the phone check. `.232` owns `WorkoutSession.swift`, two test suites and set-index readers; `.233` owns the notification route. Our fő session, which runs both tickets, gave its yes for steps 2–3 on 2026-12-01, only for what those steps list. It has no unmerged work there | Conditions: `plan(at:)` stays the only set-to-plan mapping, `specialAt` is kept (also in saved workouts), and a tap never reopens a workout that is closing. We don't edit `resumeAsked()`, `covered`, the close setters or the notification route. This yes doesn't cover `.15` or `.113` |
| `.230` | Owns the head buttons in `WorkoutBriefing`/`WorkoutPlayer` and six `Napkelte` files. Worktree `serene-snyder-a48204` has uncommitted changes in both screens | Don't touch those buttons or kit files; keep our diff away from them |
| `.234` video | Spec approved, spike next; no product code | See „`catalogId`" |
| `.243` | Open | Not fixed here. `.240` step 5 covers the closing-page half |
| `.87`, `.88`, `mezo-za09c` and others | Open, not started, name some of our server files | Not in scope; recheck that nobody has claimed them |

**Permission in the plan's OK:** `.235` steps 1–4 may change **only the files and functions each step lists**, despite
the `.15` and `.113` claims. Both tickets stay open with the same Owns lists; if their work resumes, it adapts to ours.
Every other claim still applies.

## Order with `.240`

- **Step 1** (server and contract) doesn't overlap with `.240`, so it can start once the owner has approved.
- **Step 2 starts only after `.240` step 2 has merged.** Read the changes it recorded in bd, especially the closing freeze.
  Both change `WorkoutSession`, `EdzesStore` and the player. If step 2 of `.240` is stuck, stop and report; don't work around it.
- **Closing-screen rows (step 3).** Both approved documents say neither waits for the other. Before editing, tell `.240`'s
  fő session (`local_4a745424-c578-460a-b0ae-10b25c1628a3`) the exact lines and record its answer:
  - steps 3–5 not started: we change the rows in today's `WorkoutCeremony`, and its step 3 moves them unchanged;
  - merged: we change `WorkoutRecordRows` and the `records` values in `WorkoutCeremonyFacts`, nothing else;
  - in progress: edit only with its written yes. Without one, **our merge waits** for its step 5, because merging without
    the rows would show „előtte" from the wrong value.
- Whoever merges second compares the rows with `3-piheno-es-zaras` and `5-legnagyobb-betu`.

## `catalogId`: this ticket adds it, `.234` reuses it

`.235` is built first. `.234` product code starts only after `.235` has merged; its spike may run now. **Step 1 adds**
optional `TodayExercise.catalogId` (the server row already has the id) and syncs the phone contract. **Step 2 adds**
`PlannedExercise.catalogId` and `SessionExercise.catalogId`, and sets them on every entry: start, `apply(plan:)` and both
swap paths. **`.234` then rebases, reuses all three names, and adds only** `SessionExercise.videoURL`, its offline rule for
filling missing ids, and its video screens, calls and catalog-retry fix. It doesn't add the field again.

If `.234` product code has somehow merged first, keep its field, skip ours and run our tests against it. Check at the
start of step 1:
`awk '/^    TodayExercise:/{f=1;next} f&&/^    [A-Za-z]/{exit} f' api/feature/train/train.yml | grep catalogId`
(no output = not there yet).

## Code facts that shape the steps

| Fact | Where | Consequence |
|---|---|---|
| History is read per exercise; last time uses another read | `SetRecommendationService:98`, `WorkoutService:769` | One batch per request, passed in |
| `convert` returns `WEIGHT` with a delta, or `HOLD` | `ProgressionDecider:127` | On a no-step source, relabel it as a hold afterwards |
| Generated Swift enums reject unknown values | Swift OpenAPI generator behaviour; not run here | In the contract, `scope` and `source` are plain strings with documented values. Server and phone use their own enums |
| `findByCreatedByAndMesocycleIdIn…` filters by block id only, and instances carry it too | `WorkoutSessionRepository`, `newInstance` | Keep only rows with `templateSessionId == null` |
| Day labels are short („Hét", „Csü") | `WorkoutService:85` | Use `TrainWeekdays.name` / `.adjective` |
| `loadRecords` marks itself loaded before the request and turns a failure into `[]` | `EdzesStore:552` | Needs loading, loaded and failed states, with a retry |
| There is no logged-set delete in `WorkoutSession` | search of the file | Edits use one re-judge function that a future delete can call; no delete control is added |
| Server-restored sets come back as `.onTarget` | `WorkoutSession.init` | They move the bar but don't become gold by themselves |

## What the owner would see beyond the approved look (covered by the plan OK)

1. On the briefing, the sentence under the missions also changes: „Amit elengedsz, a legutóbbi számaival megy — a
   gyakorlat marad." Today it says „múlt heti", which would no longer be true.
2. While the all-time rows load, the „Összesen" card shows its three labels with a „—" for each value. When they arrive,
   the values replace the dashes without animation. The spike didn't show this state.
3. Gold sets saved by the old app stay gold, titled „Rekord" without a level or „eddigi legjobb". We don't know what
   they beat. This can only affect a workout that is running during the update.

---

# Every step

**Start:** `gh run list --branch main --workflow ci.yml --limit 1` (red: stop and report), `git fetch`, repeat the Owns
check above and record it in bd. Create and claim a child issue of `.235` with the step's **Owns** and *Kész, ha…* items,
and add its `_jegyek.json` row. Write each test first, see it fail for the expected reason, implement, see it pass, and
commit: `feat(train|boop): … (<child-id>)`.

**Branch:** all four steps share `feat/napi-rekord`. Step 1 cuts it from fresh `origin/main`. Steps 2–4 rebase it on main
first; if that rewrites pushed commits, use `git push --force-with-lease` **on this branch only**. **Nothing merges before
step 4.** A merge to main deploys the server, and the old app would give gold too easily until the phone update (spec
§5.6). One merge keeps that gap short. Steps 1–3 push the branch and hand off.

```bash
# BACKEND: focused tests and architecture
(cd backend && ./mvnw clean test -Dmezo.test.use-testcontainers=true -Dtest='<suites>,ArchitectureTest' 2>&1 | tail -30)
# CONTRACT: after a fragment edit
(cd api/generate && npm run generate:api) && ios/scripts/sync-openapi.sh && ios/scripts/sync-openapi.sh --check && node scripts/check-ios-contract.mjs
# PHONE: own simulator only; never the panel's detach
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
UDID=$(xcrun simctl create "Boop · <child-id>" "iPhone 17 Pro Max") && xcrun simctl boot "$UDID"
(cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination "id=$UDID" -skipPackagePluginValidation -derivedDataPath ../build/kit 2>&1 | tail -30)   # KIT
(cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination "id=$UDID" -skipPackagePluginValidation -derivedDataPath build/app 2>&1 | tail -30)   # APP
```

Pass = `BUILD SUCCESS` / `** TEST SUCCEEDED **` with a non-zero test count. For one Swift suite, add `-only-testing:BoopCoreTests/<Suite>`
or `BoopTests/<Suite>`. Delete your simulators at the end.

# Steps

| n/4 | Step | Depends on | Result |
|---|---|---|---|
| 1 | Server: per-day history, weight and contract | plan OK | Tested server, on the branch |
| 2 | Phone rules: gold, swaps, saved data, missions | 1; `.240` step 2 merged | Tested rules, on the branch |
| 3 | Phone screens: Rekordok, rest, closing rows | 2; `.240` answer on the rows | All screens, on the branch |
| 4 | Check, review, ship | 3 | Merged, deployed, on the phone; **series may go on with `.234`** |

## Step 1/4: Server — per-day history, weight and contract

**Spec:** §5.1–§5.4, §5.6, §5.7, §7, §8 (traps), §10 Server.

**Owns:** in `backend/src/main/java/io/mrkuhne/mezo/feature/train/`: new `service/SlotHistoryResolver.java`,
`service/SlotHistory.java`; `service/{ExerciseHistoryResolver,SetRecommendationService,ProgressionDecider,LoadLinePreview}.java`;
`service/WorkoutService.java` (`getToday`, `lastWeekRefs`, `toLastWeekRef` only); `repository/ExerciseSetRepository.java`
(one new query); `config/TrainStyleProperties.java`. `application.yml` (one line); `api/feature/train/train.yml`
(`TodayExercise`, `LastWeekRef`, new `RecordBaseline`, `RecordBaselineDay`); the regenerated `api/openapi.yml` and
`ios/BoopKit/Sources/BoopAPI/openapi.yaml`. Tests: new `SlotHistoryResolverIT`, `WorkoutTodayBaselineIT`,
`LoadLinePreviewDayIT`; the existing suites in spec §8 and `TrainStylePropertiesIT`.

**Produces (Java):**
- `SlotHistory` record: `Scope scope` (`DAY, SHARED`), `Source source` (`SHARED, DAY, FIRST_ON_DAY, DAY_STALE`),
  `List<Instance> shared`, `List<Instance> day` (newest first by date, then `createdAt`), `Best allTimeBest` (nullable),
  `List<DayBest> days`, `Map<UUID, int[]> rangeByRow`. Methods: `List<Instance> reference()` (`day` for `DAY`, else
  `shared`) and `boolean noStepUp()` (`FIRST_ON_DAY`, `DAY_STALE`).
  Nested records: `Instance(UUID id, LocalDate date, List<ExerciseSetEntity> sets)`,
  `Best(BigDecimal weightKg, int reps, LocalDate date)`,
  `DayBest(UUID templateSessionId, String dayLabel, boolean current, Best best)`.
- `SlotHistoryResolver.Slot(WorkoutSessionEntity templateDay, ExerciseEntity row)` and
  `Map<UUID, SlotHistory> load(UUID createdBy, List<Slot> slots)`, keyed by row id. Every slot gets a value. A day with
  no block or with origin `custom` is `SHARED`. An empty input runs no queries.
- `ExerciseHistoryResolver.reference(SlotHistory h, ExerciseEntity ex, LocalDate today, int sameRangeMaxAgeDays)`. It
  shares its selection code with the existing `reference(...)`, whose results don't change. Technique sets are removed
  here only: they still count for records and last time.
- `PrescribeOptions` gains a last component, `SlotHistory history`; `null` = today's shared behaviour. All production
  callers (`getToday` ×2, `LoadLinePreview`) pass a value.
- `ProgressionDecider.repeat(RefSet ref, int repMin, int repMax, String rationale) -> Decision`: `HOLD`, the same weight,
  clamped reps, null deltas. Also `FIRST_ON_DAY_RATIONALE` and `DAY_STALE_RATIONALE` (exact text above).
- `TrainStyleProperties.dayMaxLagDays` (`@NotNull @Positive`, 28).

**Produces (contract, all optional):** `TodayExercise.catalogId` (uuid, nullable), `TodayExercise.recordBaseline`,
`LastWeekRef.date`. `LastWeekRef`'s description becomes the §5.3 rule. `RecordBaseline` requires `scope` and `source`
(strings; list the values in the description, **no enum**) and `days`; it has a nullable `allTimeBest` (`RecordSetRef`).
`RecordBaselineDay` requires `templateSessionId` and `isCurrent`; `dayLabel` and `best` are nullable. No new operation,
so the generator filter doesn't change.

- [x] **Property:** add `dayMaxLagDaysIs28` to `TrainStylePropertiesIT`; add the component and the yml line.
- [x] **Scope and slots.** `SlotHistoryResolverIT`, using `TrainPopulator`; dates relative to `LocalDate.now()` in whole days:
  - `sameRangeDaysStayApart`: Monday 80×8, Thursday 70×8, same range, each trained last once → each day's `reference()`,
    best and scope `DAY` come from its own sets.
  - §5.1, one test per row: `dayEditKeepsTheRecord` (also removed and re-added), `reorderKeepsTheRecord`,
    `rearrangedDayKeepsIt`, `copiedDayIsFirstOnDay`, `droppedDayIsSharedHistoryOnly` (not in `days`, still in the
    all-time best), `newBlockIsFirstOnDay` (generated, duplicated, rerun, restarted), `movedAndOtherDaySessionsBelongToTheirTemplate`,
    `customCountsOnlyForAllTime`, `dayWithoutBlockIsShared`, `swapForTodayUsesTheTemplateDay` (the row's
    `workoutSessionId` is the instance), `swapForBlockHasItsOwnSlot`, `sameIdentityTwiceSharesTheSlot`,
    `renameWithoutCatalogIsNew`.
  - §5.2: `oneDayIsShared`, `staysDayAfterTheOtherRowIsRemoved`, `staysDayAfterTheOtherDayIsDropped`,
    `splitIsLimitedToItsOwnBlock`.
- [x] **Sources.** `firstOnDay`, `lag28IsDay`, `lag29IsStale`, `equallyOldDaysAreNotStale` (both 90 and 92 days old),
      `trainedAgainIsDay`, `missingInstanceDateIsNotStale`.
- [x] **Records.** `heaviestThenReps`, `equalBestKeepsTheEarlierDate`, `zeroKgCountsMissingWeightDoesNot`,
      `techniqueMainPartCounts`, `staleDayKeepsItsRecord`, `dayBestNeverExceedsAllTime`,
      `openDeletedAndForeignDataNeverCount` (open workout; deleted instance; deleted set; another user), `skippedAndWarmupsNeverCount`.
      A `Best`'s date is the instance's; if that is missing, the set's own date, as in `ExerciseRecordService.setDate`.
- [x] **Fixed query count.** `queryCountDoesNotGrowWithExercises`: with Hibernate `Statistics` on, clear the persistence
      context and statistics, then compare `getPrepareStatementCount()` for `load` with 1 and 8 exercises: equal, and at
      most 4 (identity rows; block days; live rows of those days; one set query). Turn `Statistics` off again in
      `finally`. Implement `load` so the §5.2, §5.3 and §5.4 rules use those four reads. The set query returns the set
      plus the instance's `date`, `createdAt`, `templateSessionId` and `mesocycleId`, with the filters and order of
      `findCompletedWorkingHistoryDated`. Commit.
- [x] **Weight.** Add to `SetRecommendationServiceIT`:
  - `dayWinsOverAnotherDaysSameRange`; `sharedMatchesTheOldResult` (a `SHARED` history and `null` give the same prescription);
  - `firstOnDayRepeatsTheWeight` (ready for a step up → same kg, clamped reps, `HOLD`, null deltas, first-day sentence)
    and `firstOnDayNeverLowersAGrind`; `staleDaySaysWhy`;
  - `firstOnDayKeepsAnUpwardConversion` and `…ADownwardConversion` (converted kg, `HOLD`, null deltas, first-day
    sentence, no „Könnyített nap");
  - `firstOnDayRepeatsBodyweightReps` (weightless and 0 kg, no +1); `deloadStillLowers` and `comebackStillLowers` (their
    own sentences, also after a conversion); `lightenedConversionKeepsItsOwnReason`; `noHistoryStillAsksForAWeight` and the anchor case.
- [x] Implement in `prescribe`, in this order: converted or repeated base → deload → `capAtHold` if `hold` → load factor →
      gap snap. **Last:** if `noStepUp()` and none of those changed the converted or repeated base, set `HOLD`, null
      deltas and the source sentence, keeping the base and reps. Weightless: reps are clamped to the range. If `hold`'s
      own `min(reps, repMax)` is different, keep that value and its sentence. Commit.
- [x] **Today.** `WorkoutTodayBaselineIT`, through the API where the contract matters:
  - `baselineIsAlwaysSent` (no history; a custom workout; with the recommendation engine off, following the repo's
    existing switch-off ITs); `daysAreInBlockOrderAndOnlyOneIsCurrent`; `sharedHasNoDays`;
  - `labelIsTheTemplateDays` (moved instance); `lastTimeFollowsTheSource` with its date, for all four sources;
    `lastTimeIsEmptyWhenTheNewestHasNoFullSet` (it doesn't fall back to an older instance or another day);
  - `refreshMidWorkoutDoesNotRaiseTheBar`; `swapResponseCarriesTheBaseline`; `bookedAsPlannedUsesTheDay`;
  - `catalogIdForLinkedUnlinkedSwappedAndRunning` (null when unlinked). `.234` also relies on this test.
- [x] Implement: call `load` once in `getToday`, outside the recommendation switch, with the **resolved template day**
      `day` and never `row.getWorkoutSessionId()`. Last time = the newest instance of `reference()`, then today's top-set
      rule (heaviest set with weight, reps and RIR) plus its date. Edit the fragment, run CONTRACT. The mapper fills
      `catalogId` by name; the test proves it.
- [x] **Weekly review.** `LoadLinePreviewDayIT`: `lineMatchesTheNextWorkout` (the same two-day exercise: each day's target
      and „from" equal that day's `getToday`), `firstOnDayMakesNoLine`, `convertedFirstOnDayMakesNoLine`. Implement with
      one `load` in `lines(...)`, using each row's own template day, and pass the same `SlotHistory` to the prescription
      and „from". A failed load gives no lines and a log entry, as now; one bad row still loses only its own line.
- [x] **Gates:** BACKEND with the new suites plus `ExerciseHistoryResolverRangeIT`, `WorkoutTodayPrescriptionIT`, `WorkoutServiceIT`,
      `WorkoutTodayProgressionIT`, `SetRecommendationServiceIT`, `WorkoutExerciseChangeIT`, `ExerciseRecordServiceIT`,
      `MedalApiIT`, `PartialsBestIT`, `ExerciseSubstitutesIT`, `TrainStylePropertiesIT`, `WorkoutContractIT`,
      `WorkoutAsPlannedIT`. Build `BoopAPI` from the synced contract (a KIT run). Update `docs/features/train.md`, run
      `node scripts/gen-codemap.mjs` and `node scripts/lint-docs.mjs`, commit, push, hand off.
      Note: lint-docs: 0 errors, 1 stale (`boop-ios.md`, caused by b5a1e47bd; step 4).

## Step 2/4: Phone rules — gold, swaps, saved data, missions

**Spec:** §5.1 (swap row), §5.5, §5.6 (phone rules), §5.7 (missions, last time), §10 Phone. **Starts only when** `.240`
step 2 is on main. Keep the `.232`/`.233` conditions in „Other tickets”: every plan lookup, also when re-judging an edit,
goes through `plan(at:)`.

**Owns:** in `ios/BoopKit/Sources/BoopCore/Train/`: new `RecordBaseline.swift`, new `RecordJudge.swift`;
`WorkoutSession.swift` (`SetVerdict` comment, `SessionSet`, `SessionExercise`, `WorkoutSession.init`, `log`,
`completeTechnique` (reading only), `edit`, both `swap`s, `apply(plan:)`, `verdict`); `TrainModels.swift` (`LastWeekSet`,
`PlannedExercise`); `TrainClient.swift` (`map(_: TodayExercise)`); `Missions.swift`. `ios/Boop/Edzes/EdzesStore.swift`
(the `missions` line). Tests in `BoopCoreTests`: new `RecordJudgeTests`, `RecordBaselineCodingTests`; `WorkoutSessionTests`,
`MissionsTests`, `TrainClientReadTests`.

**Consumes:** step 1's contract. **Produces (Swift, public, `Codable, Equatable, Sendable`):**
- `RecordBaseline { scope: RecordScope, source: RecordSource, allTimeBest: RecordSet?, days: [RecordDay] }`,
  `RecordDay { templateSessionId: UUID, dayLabel: String?, isCurrent: Bool, best: RecordSet? }`. Both enums use the wire
  names and have an `.unknown` case that their decoders fall back to. `usable: RecordBaseline?` is nil if either is `.unknown`;
  `currentDay: RecordDay?`.
- `LastWeekSet.date: String?`; `PlannedExercise.catalogId: UUID?` and `.recordBaseline: RecordBaseline?` (stored only as
  `usable`, added to the hand-written decoder); `SessionExercise.catalogId: UUID?` and `.recordBaseline: RecordBaseline?`.
- `RecordLevel { day, allTime }` and `RecordMark { level: RecordLevel, previousKg: Double, previousReps: Int, dayLabel: String? }`.
  The label is frozen too, so a swap or plan refresh can't rename an old record. `SessionSet.recordMark: RecordMark?` and
  `SessionSet.carriedFrom: String?` (the old exercise's name; nil = this exercise's own set).
- `RecordJudge.mark(kg: Double?, reps: Int, kind: SetKind, before: [SessionSet], baseline: RecordBaseline?) -> RecordMark?`
  (nil = not gold; `before` = earlier sets of this exercise in logged order).
- `recordTitle(_ mark: RecordMark) -> String` and `recordLine(_ mark: RecordMark) -> String` (exact copy above).
- `swap(_:forId:name:muscle:catalogId:)`: new last argument, `catalogId: UUID? = nil`; nil clears the old id.
- `trainMissions(_ workout: TodayWorkout?) -> [TrainMission]`: no `records` argument.

- [x] **Judge.** `RecordJudgeTests`, one test per §5.5 row: `dayRecord`, `dayRecordThatIsAlsoAllTime`,
      `firstTimeBelowAllTimeIsSilent`, `firstTimeAboveAllTimeIsAllTime`, `sharedUsesAllTime`, `noBarNeverGold` (no
      baseline; no all-time best; unknown scope; still not gold after an earlier set today). Plus `tieIsNotGold`,
      `sameWeightMoreRepsIsGold`, `warmupNeverGoldAndNeverMovesTheBar`, `missingWeightNeverGold`, `zeroKgCanBeGold`,
      `techniqueMainPartIsJudged`, `repeatIsNotGoldAgain`, `barsMoveSeparately` (day 80×8, all-time 85×8: 82×8 day, 86×8
      all-time with previous 85×8, 86×8 nothing), `firstTimeBarStaysAllTimeUntilBeaten`, `carriedSetsNeverCount`.
      Copy: `weekdayCopy` („Hét" → „Hétfői rekord", „Csü" → „Az eddigi csütörtöki legjobb …"), and
      `noWeekdayFallsBack` („Napi rekord", „Az eddigi napi legjobb …").
- [x] Implement the judge: without `allTimeBest`, it returns nil. Otherwise each bar is the larger of the baseline's
      value and the own working sets in `before` that have a weight. With a day record, gold means beating the day bar;
      the level is `allTime` if it also beats the all-time bar. Without one, only beating the all-time bar is gold, at
      level `allTime`. `previous` is the bar of the chosen level. Commit.
- [x] **Session.** Add to `WorkoutSessionTests`:
  - `goldFreezesItsBar`, `lastTimeIsOnlyThePrefill` (a set above `bestKg` but below the bar isn't gold; the prefill still
    uses it), `ordinaryVerdictsAreUnchanged` (above, on target, below);
  - `editRejudgesLaterSets` (both directions; sets before the edited one don't change; a replaced mark gets the new
    bar), and `editLeavesCarriedSetsAlone`;
  - `swapKeepsVerdictsAndNames` (both swap paths, also with a technique set finishing during the swap: it is judged
    against the old exercise first), `twoSwapsKeepEachSetsOwnName`, `swapTakesItsOwnBaselineAndCatalogId`;
  - `freshPlanReplacesEmptyValues` (with a baseline, an empty `lastWeek`, `allTimeBest` and catalog id clear the old
    ones), `missingBaselineKeepsTheStoredValues` (baseline, last time and catalog id), `freshPlanKeepsShownVerdicts` and
    `freshPlanAppliesToLaterSets`;
  - `serverRestoredSetsMoveTheBarOnly`; every existing `.232` and `WorkoutTechniqueTests` test still passes as written.
- [x] Implement: `log`, `edit` and the main part of a technique set call the judge. A mark gives `.record`; otherwise
      today's target rules apply. `edit` re-judges its own sets from the edited one to the end through one private
      function. Both swaps set `carriedFrom` only where it is nil. Editing a **carried** set changes its numbers but
      keeps its verdict and mark. Correct the `bestKg`/`bestReps` comment: they are the last-time prefill only. Commit.
- [x] **Saved data.** `RecordBaselineCodingTests`, with JSON from the previous app version: `oldPlanStillOpens` and
      `oldWorkoutStillOpensWithoutNewGold` (saved gold stays `.record` with no mark), `unknownScopeDropsOnlyTheBaseline`
      (every other exercise and field stays; also for an unknown source, from the wire, the plan cache and a saved
      workout), `roundTrip`. `TrainClientReadTests`: `mapsBaselineDateAndCatalogId`, `missingFieldsAreNil`.
- [x] **Missions.** `MissionsTests`: `recordUsesTheDaysBar` (day record beaten but not the all-time best → record
      attempt; `SHARED` uses the all-time best), `noBaselineIsNeverARecordAttempt`, `firstAndStaleDaysMakeNoMission`
      (even if an old server sends a lever), `firstTimeWithoutARecordUsesNoDayBar`, `releasedMissionUsesLastTime`.
      Update the old name-matched record tests. Implement with the table's bar only (no sets from today), and change
      `EdzesStore.missions`. Commit.
- [x] **Gates:** full KIT and APP, codemap, doc lint. Push and hand off. **Do not merge:** the screens still read `bestKg`.

## Step 3/4: Phone screens — Rekordok, rest and closing rows

**Spec:** §5.5 (copy), §5.7, §5.8, §5.9; all five pictures. Ask `.240` about the rows before you start (see „Order with `.240`").

**Owns:** new `BoopCore/Train/RecordsSheetModel.swift` and `ios/Boop/Edzes/RecordsSheet.swift`; `WorkoutPlayer.swift`
(`verdictCard`, `verdictEyebrow`, `verdictLine`, `recordsSheet`, `recordRow`, the sheet's height, the records input, the
DEBUG `previewEdzesSheet` hook); `EdzesStore.swift` (`records`, `loadRecords`); `EdzesRoom.swift` (the player's records
arguments only); `WorkoutBriefing.swift` (`fromText` and the sentence under the missions); the closing rows agreed with
`.240` and their values only; `Connect/PreviewTransport.swift` (training preview data only: `.227` owns this file, so get
its yes, or keep the demo data in `RecordsSheet.swift` under DEBUG); `ios/README.md` (new flags; `.227` owns this too, so same rule).
Tests: new `RecordsSheetModelTests`, new `RecordsSheetTests`, `EdzesStoreTests`.

**Consumes:** step 2's types. **Produces:**
- `RecordsLoad { loading, failed, loaded([ExerciseRecord]) }` in `BoopCore`; `EdzesStore.recordsLoad`; `loadRecords()`
  retries after a failure, never runs twice at once, and never clears loaded records.
- `RecordsSheetModel(exercise: SessionExercise, records: RecordsLoad, today: String)` with `hero: Hero`
  (`.best(title:set:)`, `.firstTime(title:)`, `.none`), `allTime: RecordSet?` (`DAY` scope only), `days: [DayRow]`
  (`name`, `best`, `isCurrent`), `scale: (low: Double, high: Double)?`, `totals` (`loading`, `failed`, `empty`,
  `rows(ExerciseRecord)`) and `legacy: Bool` (no baseline).
- `RecordsSheet(name:hue:model:onAppearLoad:)`.

- [ ] **Model.** `RecordsSheetModelTests`: `dayWithRecord`, `firstTimeHasNoNumber`, `sharedHeroIsAllTimeWithoutDays`,
      `todaysSetsShowAtOnce` (hero, all-time row, current day; date = `today`; also a first-time day's first set),
      `carriedSetsAreLeftOut`, `warmupsAreLeftOut`, `dayWithoutARecord` („még nincs"), `scaleIsFiveKgAround` (75 and 82.5
      → 70 and 87.5; one value; no values → nil), `matchesByCatalogIdThenName` (ids on both sides: only the id counts,
      even if the names match; one missing: the name, ignoring case), `legacyWithoutBaseline`, `noHistoryAtAll` (hero
      `.none`, today's empty state), `failedIsNotEmpty`, `loadingIsNotEmpty`. Implement, commit.
- [ ] **Loading.** `EdzesStoreTests`: `failedRecordsRetry`, `recordsLoadOnceAtATime`, `loadedRecordsSurviveAnOfflineReopen`.
      Opening the sheet calls `loadRecords()`. Nothing new runs at app launch. Leave `loadCatalog` to `.234`. Commit.
- [ ] **Sheet.** Build `RecordsSheet` from the spike's `NapiRekordSheet` in §5.9's order: 30 pt between cards, full height,
      the same fonts, sizes, opacities, orbs and text limits. Dates read like „nov. 23." (Hungarian, month and day). Keep
      today's data fields, and leave out „A legnehezebb szett" only when there is a baseline. Without a baseline, keep
      today's sheet (rows, date format and empty state), with the same loading and error text in place of a false
      „no history". Loading: the three „Összesen" labels with „—", read by VoiceOver as „betöltés". `RecordsSheetTests`
      hosts each state at the smallest width and largest text, and checks that its main text is shown and nothing is
      wider than the screen. Commit.
- [ ] **Rest card.** Title: `recordTitle`, or `set.verdict.hungarian` without a mark. Line: `recordLine`, or the plan
      comparison. The first line wraps at accessibility sizes. Use `carriedFrom` as the name for a carried set. The medal
      and the table's short „rekord" mark don't change. The view no longer reads `bestKg`.
- [ ] **Closing rows.** Each gold set is one row: name (`carriedFrom` or the exercise), the `recordTitle` label in gold
      below it, then „előtte" from the mark. An old gold set has no label or „előtte". At accessibility sizes the new value
      goes below the label, above „előtte". Each row is one VoiceOver element. Neither `.240`'s star rules nor the record
      count changes. Test `closingRowsUseTheFrozenMark` in whichever file holds the rows' values, after a plan refresh
      and after a swap.
- [ ] **Briefing:** „legutóbb 80 × 8"; the sentence under the missions as approved. `EdzesBlokk`'s „múlt héten" is a
      weekly set count, so leave it.
- [ ] `git grep -nE 'bestKg|bestReps' -- ios/Boop` finds nothing, and in `BoopCore` only the last-time prefill is left.
- [ ] **DEBUG flags**, invented numbers only: `-previewEdzesSheet records` with `-previewRekord nap|elso|kozos|tolt|hiba|regi|ures`
      and `-previewRekordVerdict nap|ossz` on the rest screen. For the closing rows, use the existing ceremony preview
      with both labels. Compare **every** state with pictures 1–5 on the Pro Max and the SE, at normal and largest text.
      List any difference in bd; only differences the spec allows may stay.
- [ ] **VoiceOver labels:** each day row reads day, „ez a nap" if it is this day, and weight and reps or „még nincs". Hero
      and all-time rows read title, weight, reps and date. The scale is hidden. No motion is added.
- [ ] **Gates:** full KIT and APP, codemap, doc lint. Push and hand off; don't merge.

## Step 4/4: Check, review, ship

**Owns:** the docs below, plus fixes inside steps 1–3's Owns. If a fix needs another file, stop and ask.

- [ ] Rebase. Run BACKEND with every step 1 suite, then the **full** backend suite once
      (`cd backend && ./mvnw clean test -Dmezo.test.use-testcontainers=true`, in the background, waiting for its result).
      Run CONTRACT, the full KIT and APP. Record the counts and commit.
- [ ] **Simulator, real taps:** log a day record, an all-time record, a repeat, an edit that changes a later verdict, a
      swap with earlier gold sets, and a plan refresh; minimise and kill the app mid-workout; finish. Offline from the
      cache; a failed records request followed by a retry; the loading rows. Check that `.232` (an added set goes before
      the special one), `.233` (the notification returns to the running player, but never reopens a closing workout) and `.240`'s merged finish routes still work.
      The firewall blocks the simulator's live calls, so use the preview or stubbed transport.
- [ ] **System** Reduce Motion on (not a preview flag): the sheet, rest card and closing rows add no movement. Accessibility
      audit of the same three. **Every state at the largest text** on the SE and the Pro Max. Pictures go next to 1–5.
- [ ] **Performance:** sheet scrolling and the player checked with Instruments in a Release build on the phone (no hitch
      from our views). From the diff: no new work at app launch, and gold is judged without the network.
- [ ] Fresh-context review on the most capable model, with the spec, this plan and the diff. Fix Critical and Important
      findings with a failing test first; file minors under the epic. Rerun the affected gates.
- [ ] **Docs:** `train.md` (§4, §5, §10 as touched), `boop-ios.md`, `_platform-api-backend.md` (contract note), the
      feature-index rows, a dated milestone entry in `roadmap.md`, and the handbook pages `03-edzeslejatszo`,
      `04-progresszio-motor`, `06-gyakorlatok-elozmenyek` and `13-eligazitas`. Update the affected `_funkciok.json` rows and the
      boop skill's §6 block. CODEMAP is regenerated **after** the merge; doc lint 0 errors, 0 stale.
- [ ] **Ship:** look at main's CI, then do one local `--no-ff` merge from a detached HEAD and push. Regenerate the codemap
      and check for conflict markers. Add the `_kiadasok.json` row (key = the merge commit's short sha), push, and
      fast-forward the primary checkout (boop skill §3). Wait for `deploy` to go green **for that commit**, and check that
      the pod runs the new version. Watch that commit's CI too: if it goes red, fix it first.
- [ ] **Production, read-only:** for the active block, compare the number of repeated exercises and days with a record
      with what today's response shows. Counts only, never his values, in bd or docs.
- [ ] **Phone:** tell the `.150` session and the fő session first. Run `ios/scripts/install-on-phone.sh` only once the
      server is live, with the owner's phone connected and unlocked. If that isn't possible, label the ticket
      `allapot:var-rad` and leave these boxes unticked. Walk through it on the phone: a repeated exercise on one of its
      days, the weight and „legutóbb", the Rekordok sheet (and its loading rows on a slow connection), a first-time day
      if there is one, the rest card, the closing rows, **VoiceOver on with someone listening to all three screens, and
      system Reduce Motion on**. The owner's own workout is the live check. Never log a made-up set in their account
      without their OK.
- [ ] Tell `.234` and `.240` the merge commit and the final `catalogId` names, in their bd notes. Close the child issues.
      Close `.235` only when every box below is ticked. Refresh the tracker backup, run `bd dolt push`, and push. **Push
      Notion only if this session also ends the series.** While `.234` is open, it doesn't: list the waiting sources in
      the záró blokk. Report in Hungarian, with the záró blokk.

---

# *Kész, ha…* (also the ticket's acceptance)

Every item needs evidence in bd. The type of evidence is in italics.

**A. Server rules**
- [ ] A1 Two days at the same rep range each keep their own record, last time and weight, whichever was trained last. *Step 1 tests.*
- [ ] A2 Every §5.1 row, §5.2 scope rule and source (28 and 29 days) behaves as written. *`SlotHistoryResolverIT`.*
- [ ] A3 A first-time or stale day never steps up, and conversions keep their weight; deload, comeback, anchor and no
      history work as before. *`SetRecommendationServiceIT`.*
- [ ] A4 Open workouts, deleted data and other users' data never count; `recordBaseline` is always sent. *Tests.*
- [ ] A5 The weekly review matches the next workout for that day. *`LoadLinePreviewDayIT`.*
- [ ] A6 Shared readers are unchanged, and the new queries don't grow with the number of exercises. *Existing suites + count test.*
- [ ] A7 `TodayExercise.catalogId` is right for a linked, unlinked, swapped-in and running exercise, and `.234` has the
      final names. *Test + `.234` note.*

**B. What the owner sees**
- [ ] B1 Every screen matches the approved look (#147): Rekordok (day, first time, shared, offline, no baseline), both
      rest cards, both closing labels. *Pictures next to 1–5.*
- [ ] B2 Every §5.5 row, plus ties, warm-ups, the moving bar, edits, swaps and plan refreshes; gold text never changes
      later. *Step 2 tests + real taps.*
- [ ] B3 **All-time rows while loading** (not shown on the spike): dashes, then values, never „no history"; checked in the
      simulator and on the phone. *Pictures + note.*
- [ ] B4 Empty, error and offline states work; a failed load retries when the sheet is opened again. *Tests + pictures.*
- [ ] B5 A plan or running workout saved by the previous version opens without false gold; an unknown value loses only
      that exercise's baseline. *`RecordBaselineCodingTests`.*
- [ ] B6 Missions use the day's bar; a first-time or stale day has none; the briefing says „legutóbb". *Tests + picture.*
- [ ] B7 No emoji or „Mezo" in any visible string; gold is only for records. *Search + pictures.*

**C. Accessibility and performance**
- [ ] C1 Every state at the largest text and the smallest width: nothing cut off, sheet rows stacked, scale hidden. *SE +
      Pro Max pictures.* (The closing screen's sky is `.243`, not this ticket.)
- [ ] C2 **VoiceOver** (nobody listened on the spike): labels on every touched control, and someone listened to all three
      screens **on the phone**. *Audit + phone note.*
- [ ] C3 **System Reduce Motion** (not checked on the spike): no added movement on the three screens, in the simulator
      and **on the phone**. *Notes.*
- [ ] C4 **A real phone** (not used for the spike): smooth sheet and player in a Release build; cached content shows at
      once and fresh data loads behind it; nothing new at app launch. *Instruments note + diff.*

**D. Parity and neighbours**
- [ ] D1 Every control and data field on the touched screens is still there, apart from what the spec replaces and the
      three points approved with this plan. *Ticked parity list.*
- [ ] D2 `.232`, `.233` and `.125` behave the same, and `.240`'s merged work and the closing rows are intact. *Their tests +
      real taps + pictures.*
- [ ] D3 No migration or production write, and nothing from the spike. *Empty Liquibase diff; `git grep -nE
      'NapiDemo|NapiRekordSpike|NapiScroll' -- ios` is empty.*
- [ ] D4 Each step recorded its Owns check, the permission used and any answers from other sessions. *Bd notes.*

**E. Gates, docs and shipping**
- [ ] E1 Focused ITs, `ArchitectureTest` and the full backend suite are green with Testcontainers; BoopKit and Boop
      `xcodebuild test` are green from the final commit; contract checks pass. *Counts.*
- [ ] E2 Codemap regenerated after the merge; doc lint 0 errors, 0 stale; no conflict markers. *Output.*
- [ ] E3 Fresh review: Critical and Important findings fixed, minors filed. *Bd ids.*
- [ ] E4 Feature docs, index rows, milestone, handbook pages, `_funkciok.json`, `_kiadasok.json` and the boop skill block. *Commit.*
- [ ] E5 Merged to main, main's CI looked at, `deploy` green for that commit and its version live; production shows the
      expected counts. *Run links + counts.*
- [ ] E6 Installed **after** the server is live, and **walked through on the phone**. *Note.*
- [ ] E7 Tracker backup pushed. Notion pushed once at the end of the series (`check` 0, unlocked), or its sources listed
      in the záró blokk if the series goes on. Hungarian report with the záró blokk.

# Where each unchecked point of spec §5.9 goes

| Not shown or checked on the spike | Where |
|---|---|
| All-time rows while loading | Step 3 model and sheet tests; steps 3 and 4 pictures; step 4 phone (B3) |
| VoiceOver | Step 3 labels; step 4 audit, and listening on the phone (C2) |
| Reduce Motion | Step 4, system setting, simulator and phone (C3) |
| A real phone | Step 4 install, Instruments and walk-through (C4, E6) |
| Closing-screen sky and large-text values | Not here: `.243`, with the closing page in `.240` step 5 |
