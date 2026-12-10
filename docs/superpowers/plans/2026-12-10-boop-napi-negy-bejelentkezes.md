# Boop — a napi négy bejelentkezés újratervezése · Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (inline, this session — munkamenet frame).
> Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship the redesigned four daily check-ins: the server-decided question sets, full-screen question screens
with a moving figure per item, the Boop-mood summary with chart and info pagers, the evening close storing the full
evening set with the 1–10 „A nap mérlege", and the Napló „Mai négy" strip.

**Architecture:** The server keeps deciding *which* items are asked per slot (config). It switches the adaptive
item off, stores the full evening set, and gives the check-in line the whole check-in plus a 7-day context. The phone
caches the slot plan's item list. The summary's logic (mood state, why sentence, per-item series, learning progress,
suggestion) is built as pure, tested BoopCore functions. The screens are ported from the approved spike
(`ios/Boop/Spike/`), which is then deleted.

**Tech Stack:** Spring Boot / Java, no schema change, OpenAPI-first; SwiftUI iOS 18+,
BoopKit (BoopCore, BoopDesign), XCTest.

**Spec:** `docs/superpowers/specs/2026-12-10-boop-napi-negy-bejelentkezes-design.md` (§5.7 overrides §5.3/§5.4).
Handover to the calculation sessions: `docs/superpowers/handovers/2026-12-10-bejelentkezes-adatok-handover.md`.

**Issue / branch:** `mezo-r36n9.340` · `feat/boop-napi-negy-bejelentkezes` · own simulator `BD1E27C0-707B-4EEB-81A9-55248E12C69D`.

## Global Constraints

- No schema change; `day_close.day_rating` stays 1–5 (derived `ceil(dayBalance / 2)`); old phones keep working.
- The load / recovery **calculation** is not touched (capacity, ReadinessAssessor, Forma maths, MetricSeriesService).
- Visible strings in Hungarian; never emoji; never „Mezo"; no SF Symbols except chevrons/arrows.
- Every touched control has a VoiceOver label; Dynamic Type up to AX5 does not clip question/buttons (scroll allowed).
- Reduce Motion → figures and Boop show their value state with no time loop; no gradient drift.
- No personal health values in commits, docs, Notion or tests (invented values only).
- Item ids (wire): `energy mood stress body mental motivation hunger craving rested soreness pain digestion connection day`.
- Slot ids: `06:30` Reggel · `10:00` Délben · `14:00` Délután · `20:00` Este.
- Don't edit files another in-progress issue owns: `ios/Boop/Ma/**` (.342), `mezo.companion.patterns.*` + `MetricKey` (.321).
  `api/openapi.yml` and `BoopAPI/openapi.yaml` are shared hot spots: regenerate after `git rebase origin/main` right before the merge.

## Review Focus

1. **A day saved by an old build** (day files with no `items` in the cached plan, or a server row with
   `adaptiveItem`): must decode and ask the built-in set; Task 4 pins it.
2. **The evening close with „Most csak ennyi" after 2 items, then offline**: goal and *A nap mérlege* still required.
   The outbox payload carries only the answered items, `quickExit: true`; on reconnect the server merges without
   wiping the slot's other fields. Tasks 2 + 5 pin it.
3. **Pain „Igen" with no region picked** must still save intensity and `painRegions: []`. Going back after „Nem"
   must restore the gate, not a stale intensity. Task 8 pins it via `QuestionFlowModel`.
4. **A slot opened twice in a day** (catch-up or re-entry): the dial starts at today's last answer, and the summary
   charts show both points, not a duplicate. Tasks 4 + 6 pin it.
5. **Summary with no history** (first day, offline, no hypotheses, no readiness): the hero still has a state and a
   why. Charts show today's point with no week line. The info pager drops empty cards and never shows an empty
   pager. Task 6 pins it.

---

### Task 1: Server — the question sets per slot, adaptive item off

**Files:**
- Modify: `backend/src/main/resources/application.yml` (`mezo.checkin.plan`, ~l.2929–2955)
- Modify: `backend/src/main/java/io/mrkuhne/mezo/feature/biometrics/checkin/config/CheckInPlanProperties.java` (`Adaptive` gains `boolean enabled`, default `true`)
- Modify: `…/checkin/service/CheckInPlanService.java` (skip `storedChoice`/`chooser` when `!adaptive.enabled()`)
- Modify: `…/checkin/service/CheckInItem.java` (`BODY` copy: label „Fizikai fáradtság", question „Mennyire fáradt a tested?", anchors „Nagyon fáradt" / „Egyáltalán nem")
- Test: `backend/src/test/java/…/checkin/CheckInPlanServiceIT.java`, `CheckInPlanApiIT.java`

**Interfaces:** Produces: `GET` slot plan returns `items` in exactly this order and `adaptive: null`:
`06:30` = `[energy, mood, stress, body, mental, motivation, hunger, craving, rested, soreness, pain]`;
`10:00` = the 8 always-items + `digestion`; `14:00` = 8 + `digestion, pain`; `20:00` = 8 + `digestion, connection, day`.

- [ ] Update `CheckInPlanServiceIT`: one test per slot asserting the list above, plus `adaptive` is null, even with
      a saved row carrying `adaptiveItem`. Run the focused IT and see it fail.
- [ ] Add `enabled` to `Adaptive`, set `enabled: false` in yml, write the four lists, update `BODY` copy. Keep the
      `only-in-slot` / why keys (unused while off).
- [ ] Run `./mvnw -q test -Dtest='CheckInPlanServiceIT,CheckInPlanApiIT,ArchitectureTest' -Dmezo.test.use-testcontainers=true` → PASS.
- [ ] Commit `feat(checkin): server question sets per slot, adaptive item off (mezo-r36n9.340)`.

### Task 2: Server — evening close stores the full evening set + „A nap mérlege"

**Files:**
- Modify: `api/feature/dayclose/dayclose.yml` (`DayCloseRequest`: optional `eveningCheckIn` object {`values` map item→1..10, `pain` bool, `painRegions` [string], `painIntensity` 1..10, `cravingKinds` [string], `askedItems` [string], `quickExit` bool}; optional `dayBalance` 1..10; `dayRating` becomes optional, exactly one of `dayRating` / `dayBalance` required)
- Modify: `…/dayclose/service/DayCloseService.java` (validation l.~129; save l.~265)
- Modify: `…/checkin/service/CheckInService.java` (`mergeEvening` overload taking `EveningSet`)
- Test: `backend/src/test/java/…/dayclose/DayCloseApiIT.java` (or the existing day-close IT), `CheckInServiceIT`

**Interfaces:**
- Produces: `CheckInService.mergeEvening(UUID owner, LocalDate date, EveningSet set, Integer dayBalance10, Instant capturedAt)`,
  where `record EveningSet(Map<CheckInItem,Integer> values, Boolean pain, List<String> painRegions, Integer painIntensity, List<String> cravingKinds, List<String> askedItems, boolean quickExit)`.
  The old `mergeEvening(owner, date, energy, dayRating10, capturedAt)` stays and delegates to it.
- Rules: with `dayBalance`, `day_close.day_rating = ceil(dayBalance/2)` and the 20:00 slot `day_rating = dayBalance`.
  The slot gets every given value (unknown ids → 400 `VALIDATION_INVALID_VALUE`). `askedItems` comes from the
  payload plus `day`. **Values absent from the payload are left as they are** (no overwrite with null).

- [ ] Tests (fail first):
  - `closeWithDayBalanceDerivesRating`: 7→4, 10→5, 1→1.
  - `eveningSetLandsInEveningSlot`: values for energy, mood, digestion and connection, plus pain, all on the 20:00 row.
  - `quickExitKeepsEarlierSlotFields`: a row with mood=6, then a close carrying only energy → mood stays 6.
  - `oldPhoneDayRatingStillWorks`: dayRating 4 → slot 8.
  - `bothOrNeitherRatingIs400`.
- [ ] Contract → `(cd api/generate && npm run generate:api)` then `ios/scripts/sync-openapi.sh`, implement, run
      the focused ITs + `ArchitectureTest` → PASS.
- [ ] Commit `feat(dayclose): evening close stores the full evening set and the 1–10 day balance (mezo-r36n9.340)`.

### Task 3: Server — the check-in line sees the whole check-in + 7 days

**Files:**
- Modify: `…/dayclose/service/DayCloseLineWriter.java` (`checkInPrompt`, l.~111)
- Modify: `…/dayclose/service/DayCloseService.java` (`checkInLine`, l.~225: also pass the last 7 days' check-ins)
- Test: `backend/src/test/java/…/dayclose/DayCloseLineWriterTest.java` (unit, no Spring)

**Interfaces:** `checkInPrompt(CheckInResponse current, List<CheckInResponse> earlier, List<CheckInResponse> lastSevenDays)`.
It renders every answered item of `current` and of each `earlier` through `CheckInText`, the single renderer of all
14. Then a „Az elmúlt 7 nap:" block with one line per item answered on ≥ 3 of those days: `<item> átlag X,Y`. Last
comes the item whose current value differs most from its week average (`legnagyobb eltérés: …`). The block is
capped at 14 lines, about 300 tokens; the model stays the cheap one.

- [ ] Tests:
  - `promptListsAllAnsweredItems`: 11 items in → 11 labels in the prompt.
  - `earlierCheckInsCarryAllItems`.
  - `weekBlockOnlyItemsWithThreeDays`.
  - `biggestDeviationNamed`.
  - `noHistoryNoWeekBlock`.
- [ ] Implement → PASS (`-Dtest=DayCloseLineWriterTest`), then the existing check-in-line IT.
- [ ] Commit `feat(dayclose): check-in line reads every answered item and a 7-day context (mezo-r36n9.340)`.

### Task 4: BoopCore — the plan's item list and the question set

**Files:**
- Modify: `ios/BoopKit/Sources/BoopCore/Ritmus/DayLedger.swift` (`CheckInPlanLite.items: [String]?`, decodes absent as nil)
- Modify: `ios/BoopKit/Sources/BoopCore/Ritmus/CheckInQuestions.swift`
- Modify: wherever `planSource` maps the server plan into `CheckInPlanLite` (grep `CheckInPlanLite(`), to fill `items`
- Test: `ios/BoopKit/Tests/BoopCoreTests/CheckInQuestionsTests.swift`, `DayLedgerTests.swift`

**Interfaces:**
- Produces:
  - `CheckInQuestions.builtIn: [String: [String]]`, keyed by slot, holding exactly Task 1's lists.
  - `CheckInQuestions.questions(slot: String, today: CheckInPlanLite?, lastForSlot: CheckInPlanLite?) -> [CheckInQuestion]`.
    The source order is: `today.items` → `lastForSlot.items` → `builtIn[slot]`. Unknown ids are skipped and `day`
    is excluded when `slot == "20:00"`. Every question has `isQuestionOfDay == false`, `label` = the item's own
    label, and pain/craving options as today.
  - `DayLedger.lastCachedPlan(slot: String, before date: String) -> CheckInPlanLite?`.
- `body` copy = Task 1's copy. The old `questions(plan:)` is removed and its callers move to the new function.

- [ ] Tests:
  - `todayPlanOrderWins`.
  - `fallsBackToLastPlanForSlot`.
  - `fallsBackToBuiltIn`: a nil plan for `06:30` gives 11 keys in order.
  - `unknownIdSkipped`.
  - `eveningExcludesDay`.
  - `oldDayFileDecodesWithoutItems`: JSON with no `items` decodes as nil.
  - `bodyCopyIsFizikaiFaradtsag`.
- [ ] Implement → `xcodebuild test -scheme BoopKit -only-testing BoopCoreTests/CheckInQuestionsTests …` PASS.
- [ ] Commit `feat(boop): check-in questions follow the server's slot plan (mezo-r36n9.340)`.

### Task 5: BoopCore + flow — evening payload and the evening steps

**Files:**
- Modify: `ios/BoopKit/Sources/BoopCore/Ritmus/RitmusPayloads.swift` (`DayClosePayload`: `dayRating: Int?`, new `dayBalance: Int?`, `eveningCheckIn: EveningCheckInPayload?`)
- Modify: `ios/Boop/Ritmus/EsteFlow.swift` (step machine)
- Sync: `ios/BoopKit/Sources/BoopAPI/openapi.yaml` (contract sync script)
- Test: `ios/BoopTests/EsteFlowTests.swift`, `ios/BoopKit/Tests/BoopCoreTests/DayLedgerTests.swift`

**Interfaces:**
- `public struct EveningCheckInPayload: Codable { values: [String: Int]; pain: Bool?; painRegions: [String]; painIntensity: Int?; cravingKinds: [String]; askedItems: [String]; quickExit: Bool }`.
- The `EsteFlow` steps are `.checkIn(index)` → `.goal` → `.dayBalance` → `.tell` → `.done`.
  - `quickExit()` during `.checkIn` jumps to `.goal`.
  - `.dayBalance` has no skip; `canClose` requires `dayBalance != nil`.
  - The questions come from `CheckInQuestions.questions(slot: "20:00", …)`.
- The closed day's ledger stores the evening values like a check-in on slot `20:00`, so the Napló strip and the
  charts see them.

- [ ] Tests:
  - `eveningStartsWithCheckInEnergyFirst`.
  - `quickExitJumpsToGoalKeepingAnswers`.
  - `dayBalanceRequired`.
  - `payloadCarriesDayBalanceNotRating`.
  - `quickExitPayloadOnlyAnswered`.
- [ ] Implement → `xcodebuild test -scheme Boop -only-testing BoopTests/EsteFlowTests` PASS.
- [ ] Commit `feat(boop): evening close asks the evening set and the 1–10 day balance (mezo-r36n9.340)`.

### Task 6: BoopCore — summary logic (mood, why, series, learning, suggestion)

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Ritmus/CheckinMood.swift`
- Create: `ios/BoopKit/Sources/BoopCore/Ritmus/CheckinSeries.swift`
- Create: `ios/BoopKit/Sources/BoopCore/Ritmus/CheckinInsights.swift` (learning progress + suggestion + most-moved)
- Test: `ios/BoopKit/Tests/BoopCoreTests/CheckinMoodTests.swift`, `CheckinSeriesTests.swift`, `CheckinInsightsTests.swift`

**Interfaces:**
- `public enum CheckinMood: String, CaseIterable` with the 15 states of spec §5.7 (`fajos … kiegyensulyozott`), plus
  `title: String` and `static func pick(values: [String: Int], painIntensity: Int?, slot: String) -> CheckinMood`.
  The priority order and thresholds are exactly spec §5.7 1–15; `soreness`/`rested` count only in `06:30`, and
  `day`/`connection` only in `20:00`.
- `public static func why(mood:values:weekAverage:) -> String`. It names the deciding answers, plus „magasabb/alacsonyabb
  a heti X-es átlagodnál" when a week average exists and differs by ≥ 1. Copy per state is taken from the spike's
  `SpikeMood.why` and adjusted to real values.
- `public struct ItemSeries { key; todayPoints: [(minute: Int, value: Int)]; weekAverage: Double?; trend: String }`
  and `CheckinSeries.build(key:checkIns today:[LedgerCheckIn], week:[String: [LedgerCheckIn]]) -> ItemSeries`.
  - `weekAverage` needs ≥ 3 days, else nil.
  - `trend` is one of „a heti átlagod felett" / „a heti átlagodon" / „a heti átlagod alatt" / „ma ez az első" (±0.5 band).
  - For stress the copy stays neutral (the same phrase, no good/bad judgement).
- `CheckinSeries.pagerOrder = ["mood","stress","energy","mental","body","motivation","hunger","craving"]`, start `"energy"`.
- `CheckinInsights.mostMoved(week:) -> (key: String, sentence: String)?`: gated ≥ 3 days, association language only,
  e.g. „A feszültséged 3 napja csökken".
- `CheckinInsights.learning(from patterns: [PatternLite]) -> LearningCard?`.
  - It keeps patterns with status `proposed|monitoring`, a non-nil `testPlan`, and `seriesA` or `seriesB` starting
    `checkin-`.
  - Progress = `min(hits+misses, minN)/minN`; it picks the highest progress below 1.
  - A title with no Hungarian letters (á é í ó ö ő ú ü ű) and no Hungarian stop words is skipped.
  - `LearningCard { title; done: Int; needed: Int; ready: Bool }`.
- `CheckinInsights.suggestion(readiness: ReadinessLite?, proposals: [KapacitasProposal], today: String) -> Suggestion?`.
  Readiness with `suggest && state == "OFFER"` → `.lighten(reasons)`; else the first `open` proposal whose `day == today` → `.capacity(p)`; else nil.

- [ ] Tests (fail first), with invented values:
  - one test per mood rule, 15 in all, including a priority clash (pain 6 + stress 8 → `fajos`);
  - `soreLateDayIgnored` (soreness 8 at `14:00` ≠ izomlazas);
  - `whyMentionsWeekAverage`;
  - `seriesNoHistoryHasNoWeekLine`;
  - `twoCheckInsSameSlotTwoPoints`;
  - `mostMovedNeedsThreeDays`;
  - `learningPicksClosestToGate`;
  - `learningSkipsEnglishTitle`;
  - `learningNoneWhenNoCheckinSeries`;
  - `suggestionReadinessBeforeCapacity`;
  - `suggestionNilWhenNothingOpen`.
- [ ] Implement → BoopCoreTests PASS.
- [ ] Commit `feat(boop): check-in summary logic — Boop mood, series, learning, suggestion (mezo-r36n9.340)`.

### Task 7: BoopCore clients + environment wiring

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Ritmus/CheckinExtrasClient.swift` (hand-written lenient JSON, `Session.raw` pattern like `PlanClient`)
- Modify: `ios/Boop/Ritmus/RitmusEnvironment.swift` (sources + cached last values per date)
- Test: `ios/BoopKit/Tests/BoopCoreTests/CheckinExtrasClientTests.swift` (StubTransport)

**Interfaces:**
- `CheckinExtrasClient`:
  - `readiness() async throws -> ReadinessLite` (`GET /api/train/readiness/today`), where
    `ReadinessLite { suggest: Bool; state: String; reasons: [(item: String, value: Int)] }`;
  - `choose(_ choice: String) async throws` (`POST` same path, body `{choice}` `LIGHTENED|KEPT`);
  - `patterns() async throws -> [PatternLite]` (`GET /api/companion/pattern`), where
    `PatternLite { id; title; status; hits; misses; testPlan: (seriesA, seriesB, minN)? }`.
- `RitmusEnvironment`:
  - `func summaryExtras(date: String) async -> SummaryExtras`, where
    `SummaryExtras { readiness: ReadinessLite?; proposals: [KapacitasProposal]; patterns: [PatternLite] }`.
    Every failure gives an empty or nil field and never throws. The last good value is cached in memory per date.
  - `func weekCheckIns(endingBefore date: String) -> [String: [LedgerCheckIn]]`, read from the ledger.
  - Capacity proposals reuse `KapacitasClient.week(monday:)`.

- [ ] Tests:
  - `readinessDecodesOffer`;
  - `patternsDecodeWithAndWithoutTestPlan`;
  - `unknownFieldsIgnored`;
  - `serverErrorThrowsTyped`.
- [ ] Implement → PASS. Commit `feat(boop): readiness + patterns clients for the check-in summary (mezo-r36n9.340)`.

### Task 8: Question screens — figures, mesh ground, dial, back, pain gate, chips

**Files:**
- Create: `ios/Boop/Ritmus/Checkin/CheckinFigure.swift` (from `Spike/CheckinSpikeFigures.swift`: `CheckinFigure(kind:value:hue:variant:)`, all 16 kinds as in the spike, 14 in use)
- Create: `ios/Boop/Ritmus/Checkin/CheckinPalette.swift` (per-item hue triple + figure kind, from `SpikeItems.all`)
- Create: `ios/Boop/Ritmus/Checkin/CheckinMeshGround.swift`, `CheckinDial.swift` (spike `dialView`: `VKDialRing` + drag + tap-to-value, start 135°, sweep 270°, soft haptic per step)
- Create: `ios/Boop/Ritmus/Checkin/QuestionFlowModel.swift` (observable: `index`, `value`, `painYes`, `picked`, `answers`, `advance()`, `back()`, `quickExit()`, `restore()` — logic of the spike's `SpikeQuestionFlow`)
- Modify: `ios/Boop/Ritmus/CheckinView.swift` (screen = the spike layout), `CheckinFlow.swift` (feeds `QuestionFlowModel`, builds `CheckInPayload` with `askedItems` = shown keys, `adaptiveItem: nil`)
- Test: `ios/BoopTests/QuestionFlowModelTests.swift`, `CheckinFlowTests.swift` (update)

**Interfaces:**
- Consumes `CheckInQuestions.questions(slot:today:lastForSlot:)` (Task 4).
- Produces `QuestionFlowModel(questions: [CheckInQuestion], startValues: [String: Int])` with
  `answers: [String: Answer]`, where `struct Answer { value: Int?; painYes: Bool?; picked: [String]; skipped: Bool }`.

- [ ] Tests:
  - `backRestoresPreviousAnswer`;
  - `backAfterPainNoShowsGate`;
  - `painYesNoRegionSavesIntensity`;
  - `cravingChipsKept`;
  - `skipMarksSkippedNoValue`;
  - `quickExitFromSecondOnly`;
  - `startValueFromToday`.
- [ ] Port the views, drop the spike-only debug pieces (`-spikeItem`, mood cycling). VoiceOver: dial label =
      item label + value, adjustable action ±1. Figures are `accessibilityHidden(true)`. Back button label
      „Vissza az előző kérdésre". Left-edge swipe = back.
- [ ] `xcodebuild test -scheme Boop -only-testing BoopTests/QuestionFlowModelTests -only-testing BoopTests/CheckinFlowTests` PASS.
- [ ] Simulator check, smallest width (iPhone SE 3rd gen sim or 375 pt), AX5, Reduce Motion: screenshots in scratchpad.
- [ ] Commit `feat(boop): check-in question screens with a moving figure per item (mezo-r36n9.340)`.

### Task 9: Summary screen

**Files:**
- Create: `ios/Boop/Ritmus/Checkin/BoopMoodView.swift` (from `Spike/CheckinSpikeBoop.swift` drawing; state = `CheckinMood`)
- Create: `ios/Boop/Ritmus/Checkin/CheckinChartPager.swift`, `CheckinInfoPager.swift`
- Modify: `ios/Boop/Ritmus/CheckinDone.swift` (rewrite to the spike's `SpikeSummary` layout)
- Test: `ios/BoopTests/CheckinDoneModelTests.swift` (the view model only)

**Interfaces:**
- Consumes everything from Tasks 6–7: `CheckinMood.pick/why`, `CheckinSeries.build/pagerOrder`, `CheckinInsights.*`,
  `RitmusEnvironment.summaryExtras/weekCheckIns/checkInLine`.
- Layout, top to bottom:
  1. Hero on `VKHeroPanel(tone:)`, with tones mapped as in the spike's `heroTone`. It shows the four-moment pills
     (just-saved one filling, a success haptic when all four are done), „DÉLBEN · 12:40", Boop 104 pt, title, why.
  2. The Boop line card, shown only when the line arrives.
  3. The chart pager: 8 pages from `pagerOrder`, opening on `energy`; `containerRelativeFrame` 0.84,
     `viewAligned`, neighbours at 0.32 opacity and 0.9 scale. The energy page draws the predicted curve. Under it,
     the name strip.
  4. The info pager: *Amit most kiszámoltunk* (`terheles` from the cached brief, Regeneráció score, `mostMoved`),
     then *Boop tanul rólad* (`learning`), then *Javaslat* (`suggestion`). Accept on *Javaslat* calls
     `choose("LIGHTENED")` / `KapacitasStore.accept`, and *Hagyjuk* calls `choose("KEPT")`. Empty cards drop out;
     with none left there is no pager and no head.
  5. Then „Mondj hozzá egy mondatot", then *Kész*.

- [ ] Tests:
  - `noHistoryStillHasMoodAndWhy`;
  - `emptyInfoPagerHidden`;
  - `suggestionAcceptSendsLightened`;
  - `allFourDoneTriggersCelebrate`.
- [ ] Implement, check in the simulator (the same three conditions as Task 8 + offline), commit
      `feat(boop): check-in summary — Boop mood, chart pager, info pager (mezo-r36n9.340)`.

### Task 10: Evening close screens

**Files:** Modify `ios/Boop/Ritmus/EsteView.swift` (steps from Task 5: question screens via `CheckinView`
components, the goal as today, then *A nap mérlege* on `CheckinDial` with the scale figure and no skip, then
*Mesélj*, then *Lezárom a napot*).

- [ ] `EsteFlowTests` still PASS; simulator walk-through of the full evening incl. „Most csak ennyi" and offline.
- [ ] Commit `feat(boop): evening close in the new question style (mezo-r36n9.340)`.

### Task 11: Napló — „Mai négy" strip

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Ritmus/DayFour.swift`
- Modify: `ios/Boop/Naplo/NaploCards.swift` (`NaploCheckinCard` → `NaploFourStrip`), the check-in call site in `ios/Boop/Naplo/NaploPage.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/DayFourTests.swift`, `ios/BoopTests/NaploPageTests.swift` (update)

**Interfaces:**
- `DayFour.build(date:checkIns:closed:now:eveningFrom:) -> [Moment]`, where `Moment { slot; title; state: .done(time, energy) | .missed(catchUp: Bool) | .upcoming(opensAt) | .now }`.
- Windows come from `CheckInMoment.moment`: Délben from 10:00, Délután from 14:30, Este from the evening close's
  time. Este is `.done` when the day is closed.
- Past days are read-only. Missed moments carry `catchUp` true inside the existing 7-day window.

- [ ] Tests:
  - `morningDoneShowsTimeAndEnergy`;
  - `middayMissedAfterAfternoonOpens`;
  - `afternoonUpcomingBefore1430`;
  - `eveningDoneWhenClosed`;
  - `pastDayNoNow`;
  - `catchUpOnlyWithinSevenDays`.
- [ ] Strip UI: each column has the small figure of the moment's energy, *Pótlom* (existing `NaploCatchUp`), and
      *Most kitöltöm* on the current moment. Tapping a done column opens the existing detail. Check at the
      smallest width and AX5; at large type the four columns may wrap 2 × 2.
- [ ] Commit `feat(boop): Napló shows the day's four check-ins (mezo-r36n9.340)`.

### Task 12: Clean-up, docs, contract sync

- [ ] Delete `ios/Boop/Spike/` and the `checkinSpike` branch in `ios/Boop/BoopApp.swift`.
      `git grep -n "Spike\|checkinSpike" ios/Boop` returns nothing for these.
- [ ] Docs:
  - `docs/features/boop-ios.md`: check-in, summary and Napló sections;
  - the check-in and day-close feature docs (`docs/features/*checkin*`, `*dayclose*`): sets, evening payload,
    line prompt;
  - the feature-index row and a dated milestone entry;
  - the handbook pages under `docs/boop-handbook/` for the check-in, the evening close and Napló;
  - `_dontesek.json` gets the owner decisions of this series (14 questions in every moment, figures, the Boop mood
    hero, the pagers, *A nap mérlege* 1–10, back navigation);
  - `14-decisions.md` mirrors those decisions;
  - the handover `.md`: say what shipped and that the contract is unchanged for the calc sessions (or note the
    delta).
- [ ] `node scripts/gen-codemap.mjs` · `node scripts/lint-docs.mjs` → 0 errors / 0 stale for the touched docs.
- [ ] Commit `docs(boop): daily check-ins redesign — features, handbook, decisions (mezo-r36n9.340)`.

### Task 13: Gates, review, ship

- [ ] Backend:
  - `./mvnw -q test -Dmezo.test.use-testcontainers=true` on the checkin + dayclose + companion packages and
    `ArchitectureTest`;
  - the full suite once, since the 128 GB machine can run it.
- [ ] iOS: `xcodebuild test` for BoopKit and Boop (README commands), all green.
- [ ] Final fresh-context review on the most capable model over the branch diff. Fix Critical/Important with a
      failing test first; file minors under `mezo-r36n9`.
- [ ] Merge:
  1. `git fetch && git rebase origin/main`, then regenerate the contract (`api/openapi.yml`, sync `BoopAPI/openapi.yaml`) and the codemap; re-run the touched tests.
  2. Detached-HEAD `--no-ff` merge, then `git push origin HEAD:main`.
  3. Fast-forward the primary checkout's `main`.
- [ ] Deploy: wait for `deploy` green on the merge commit; the pod tag = the release version. Then
      `GET` the slot plan in production for `06:30` returns 11 items and `adaptive: null` (read-only check).
- [ ] Install on the phone (`ios/scripts/install-on-phone.sh`) and walk through one live check-in, its summary and
      the Napló strip. A locked phone means the install is the one item named as remaining.
- [ ] Notion and tracker:
  - `_kiadasok.json` gets a row (merge sha); `_funkciok.json` rows: readiness and patterns now in the app;
  - one Notion sync through the `boop-notion-sync` worker (`check` exits 0), then commit `_notion-state.json`;
  - `node scripts/check-beads-backup.mjs --fix` and commit; `bd close mezo-r36n9.340`; `bd dolt push`; `git push`.
- [ ] `xcrun simctl delete BD1E27C0-707B-4EEB-81A9-55248E12C69D`; worktree branch deleted after the merge.
- [ ] Hungarian report to the owner + notification.

---

## Kész, ha…

- [ ] **What the owner sees:**
  - every question screen as in the spike: own moving figure, gradient ground, big dial with swipe and tap,
    back arrow and edge swipe, the pain Igen/Nem gate with regions, craving kinds;
  - the summary: the Boop mood (all 15 states reachable in tests), why sentence, chart pager opening on Energia
    with peeking neighbours, info pager with no empty cards;
  - the evening close: the evening set, then goal, then *A nap mérlege* 1–10 (required), then *Mesélj*;
  - the Napló „Mai négy" strip with done / missed + *Pótlom* / upcoming / *Most kitöltöm*;
  - empty, offline and first-day states; smallest iPhone width; Reduce Motion;
  - never emoji, never „Mezo".
- [ ] **UX/UI + performance:**
  - AX5 with no clipped controls;
  - VoiceOver labels on the dial (adjustable), back, chips, pager pages and strip columns;
  - smooth paging and figure motion on the summary (Instruments Animation Hitches over one pager swipe:
    no hitch > 1 frame);
  - the summary appears instantly from the ledger, with the Boop line, *Javaslat* and *Boop tanul* loading
    behind it;
  - no new work at app launch.
- [ ] **Parity:**
  - the voice note, *Kihagyom*, „Most csak ennyi", start-at-today's-value, the catch-up, the check-in detail view
    and the evening goal and *Mesélj* steps are all still there;
  - old phones' day-close still accepted.
- [ ] **Server:**
  - production slot plans return the §5.1 lists with `adaptive: null`;
  - an evening close stores the full set in the 20:00 row with `day_close.day_rating = ceil(dayBalance/2)`;
  - the check-in line prompt lists every answered item.
- [ ] **Gates:**
  - focused ITs + `ArchitectureTest` (testcontainers) green;
  - `xcodebuild test` BoopKit + Boop green;
  - codemap regenerated;
  - lint-docs 0 errors / 0 stale on touched docs.
- [ ] **Docs:** boop-ios.md, check-in + day-close feature docs, feature index, milestone, handbook pages, decisions,
      handover note.
- [ ] **Shipped:**
  - merged to main and `deploy` green, version live;
  - installed on the phone and walked through;
  - Notion synced, beads backup committed, own simulator deleted.

## Amire most adsz engedélyt

- **Összefésülés a fő ágba** (merge to main) a kapuk után, kérdés nélkül.
- **Szerver-élesítés:** a kérdéssor beállításai, az esti zárás új mezői, Boop rövid mondatának bővebb adatai.
  Nincs adatbázis-szerkezet változás, és nincs éles adat módosítás vagy törlés.
- **Telepítés a telefonodra** a végén.
- **Közös fájlok:** a szerver és az app közös leírófájlja (`api/openapi.yml`, `BoopAPI/openapi.yaml`). Ezeket
  az összefésülés előtt frissítem a fő ág legújabb állapotára. Más munkamenet fájljához nem nyúlok.
- **Notion-frissítés** egyszer, a sorozat végén.
