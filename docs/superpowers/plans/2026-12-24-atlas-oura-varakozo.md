# Atlas: Oura ring data + the shared waiting tile — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline in the session that owns
> `mezo-r36n9.526` (project rule: one piece of work = one session; no execution-method question). Steps use checkbox
> (`- [ ]`) syntax for tracking.

> **Executed 2026-12-24** (`mezo-r36n9.526`): Tasks 1–8 are on main; the deviations and the follow-ups (`.527`–`.530`) are in the issue's notes. The checkboxes below were not ticked one by one.

**Goal:** What the ring already writes to Apple Health is counted correctly (night pulse, one workout once), and every
place that waits for data shows one shared waiting tile with the real rule's count.

**Architecture:** Two pure server rules (`PulseBasis`, `WorkoutOverlap`) applied in front of every reader; one additive
wire shape (`WaitProgress`) on five read models; one Porcelán kit element in two sizes (`PCWaitTile`, `PCWaitLine`)
that every waiting place maps onto. No new table, no migration, no new endpoint.

**Tech Stack:** Spring Boot backend (`backend/`, contract first under `api/`), SwiftUI app (`ios/Boop`, `ios/BoopKit`).

**Spec:** [`../specs/2026-12-23-atlas-oura-varakozo-design.md`](../specs/2026-12-23-atlas-oura-varakozo-design.md)
(approved 2026-12-24, decision #318). Research: `../research/oura/2026-12-23-oura-adatok-es-varakozo-allapotok.md`.
First cut: branch `spike/oura-varakozo-csempe` (`-pVarakozo collecting|nofinding|ready`).

## Global Constraints

- The repository is public: never a personal value (sleep, pulse, weight, score) in a commit, test fixture, doc or
  issue; fixtures use invented figures. Oura screenshots are never copied into the repo. No Oura account, token or
  cloud connection.
- Never „még X nap”, never a date, never a word about a missed day. A count is `have / need unit`, both from the
  real rule; `have` is capped at `need`.
- Where a result needs a pattern, the sentence says what is being watched, never what he will get; data complete
  without a result → „Megnéztem, egyelőre nem látok összefüggést.”
- No badge, streak, sound, haptic or notification on unlock. Reduced motion: an instant swap.
- The tile exists only in the Porcelán look. The classic screens keep today's texts, except: the false promise of
  row 11 goes from both, and the night-pulse row (Task 2) lands on both Alvás night sheets.
- No emoji, no „Mezo”, no SF Symbol except chevrons; icons through `PCSymbol` / `PCGlyphSeat`. Page cards edge to
  edge (#311), relief at half strength (#312): use `PCWell`, never a local shadow.
- The ready state of every touched screen is unchanged (parity).
- Wire changes are additive and optional; the phone decodes leniently (`decodeIfPresent`), so an old server or an old
  app keeps working.
- Experiments, patterns and the chat context keep reading `resting_hr` only.

## Review Focus

1. **A day whose pulse kind differs from most of its history** (first ring nights after weeks of watch data): the
   baseline holds only same-kind days, so the signal is `collecting` again rather than compared against the other
   kind. Test in Task 2.
2. **Three devices recorded one session** (watch app, ring app, phone): one row survives, and it is not the ring's.
   A long ring "walk" that merely touches a short gym session (overlap under half of the shorter) stays separate.
   Test in Task 1.
3. **A count above its target or a target of zero** from the server: the tile shows `need / need`, never `15 / 14`,
   never a division by zero. Test in Task 5.
4. **A sliding window that drops a day**: the count goes down by one and nothing else changes (no word, no colour, no
   reset animation). Test in Task 5 (`PCWaitWords`), eye check in Task 6.
5. **Ready on the server, waiting in the phone's cache** (offline or stale): the cached tile shows until fresh data
   lands; the „új” mark appears only when this phone saw the place waiting before. Test in Task 5.

---

### Task 1: One workout per overlapping window (A2)

**Files:**
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/wearable/service/WorkoutOverlap.java`
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/wearable/service/WorkoutOverlapTest.java`
- Modify (wrap the day read): `feature/boop/service/BoopDayAssembler.java` (`:179` burned energy, the session-load
  loop near `:482`), `feature/meal/service/KajaDayService.java:285`, `feature/wearable/service/DayMovementHealthAdapter.java:42-44`,
  `feature/wearable/service/WatchWorkoutEnergyAdapter.java:35`, plus every other caller of
  `WearableWorkoutRepository.findByCreatedByAndDeletedFalseAndDateBetween…` that reads a day for display or sums
  (grep it; ingestion, deletion and `WorkoutReconciler` stay untouched).

**Interfaces:**
- Produces: `public static List<WearableWorkoutEntity> WorkoutOverlap.distinct(List<WearableWorkoutEntity> rows)`:
  input order kept for the survivors; rows without `startAt` or `endAt` are never grouped.
- Rule: two rows belong together when `overlap >= shorter / 2`. Groups are transitive within a day. Keep one per
  group: a row whose `sourceBundle` is **not** a ring app first; then a row with `kcal`; then the longer; then the
  lower `id` for stability. Ring apps: bundle (lower-cased) contains `ouraring`, `ultrahuman` or `ringconn` (the same
  list as `SleepNightBuilder.sourceRank`, `ios/BoopKit/Sources/BoopCore/Health/SleepNightBuilder.swift:43-50`).

- [ ] **Step 1: failing unit tests** in `WorkoutOverlapTest`: `watchRowBeatsRingRow` (same 60 min window, ring row
  has more kcal → the watch row survives) · `threeSourcesOneSurvivor` · `touchingButUnderHalfStaysSeparate` (90 min
  ring walk, 40 min gym session overlapping 15 min → both stay) · `withEnergyBeatsWithout` · `longerBeatsShorter` ·
  `rowWithoutTimesIsKept` · `nothingIsMutated` (input list and entities unchanged).
- [ ] **Step 2: run, expect FAIL** — `./mvnw -q test -Dtest=WorkoutOverlapTest -Dmezo.test.use-testcontainers=true`
- [ ] **Step 3: implement `WorkoutOverlap.distinct`.**
- [ ] **Step 4: failing integration test** next to the existing brief/day test of `boop` (find it with
  `grep -rln "BurnedEnergy\|activeKcal" backend/src/test`): two overlapping rows (a watch bundle and
  `com.ouraring.oura`) on one day → the day's burned energy equals the watch row's kcal, the day's load holds one
  session, and both rows still exist in `wearable_workout`.
- [ ] **Step 5: wrap every reader** listed above with `WorkoutOverlap.distinct(...)`; remove
  `DayMovementHealthAdapter`'s own largest-energy tie-break only if the rule fully replaces it (else leave it behind
  the rule).
- [ ] **Step 6: run** `./mvnw -q test -Dtest='WorkoutOverlapTest,ArchitectureTest,*Boop*IT,*Kaja*IT,*Wearable*IT' -Dmezo.test.use-testcontainers=true` → PASS.
- [ ] **Step 7: commit** `fix(wearable): one workout per overlapping window, the watch's row wins (mezo-r36n9.526)`

### Task 2: Night pulse as the resting-pulse fallback (A1)

**Files:**
- Create: `backend/src/main/java/io/mrkuhne/mezo/feature/wearable/service/PulseBasis.java` (if `ArchitectureTest`
  refuses `capacity → wearable.service`, move it to the shared package that test allows and say so in the commit)
- Test: `backend/src/test/java/io/mrkuhne/mezo/feature/wearable/service/PulseBasisTest.java`
- Modify: `feature/boop/service/BoopDayAssembler.java:149-157` (history into `BoopRegeneracio`),
  `feature/boop/service/BoopRegeneracio.java` (the pulse contributor carries the kind),
  `feature/capacity/service/CapacityDayService.java:181-206`, the brief contract under `api/` (the Regeneráció
  block), the sleep-night read contract if it lacks `sleepingHr`
- Modify (phone): the Regeneráció contributor title in `ios/Boop/Porcelan/Ma/PScoreDetailPage.swift` and its classic
  twin; `ios/Boop/Porcelan/Test/PAlvasNightSheet.swift` and the classic night sheet; `BoopCore` models for the two
  new optional fields

**Interfaces:**
- Produces:
  ```java
  public final class PulseBasis {
      public enum Kind { RESTING, NIGHT }
      public record Reading(Kind kind, int today, List<Integer> history) {}
      /** resting: day → bpm (daily_metric.resting_hr); night: wake day → bpm (sleep_log.sleeping_hr). */
      public static Optional<Reading> pick(LocalDate day, Map<LocalDate, Integer> resting, Map<LocalDate, Integer> night);
  }
  ```
  `kind` = `RESTING` when `resting` has `day`, else `NIGHT` when `night` has `day`, else empty. `history` = the
  same kind's values on days before `day`, oldest first. Callers keep their own minimums (7 in `BoopRegeneracio`,
  5 in `CapacityDayService`) and their own windows.
- Wire: the Regeneráció block gets optional `pulseKind: "resting" | "night"`; a sleep night gets optional
  `sleepingHr: int`.
- Visible: with `night`, the contributor is named „Éjszakai pulzus”; the night sheet gets one row „Éjszakai pulzus”
  with `NN /perc`, absent when the night has none.

- [ ] **Step 1: failing unit tests** `PulseBasisTest`: `restingWinsWhenTheDayHasBoth` · `nightWhenNoResting` ·
  `historyHoldsOnlyTheSameKind` (20 resting days then 3 night-only days → reading for the last day has kind `NIGHT`
  and a history of 2) · `emptyWhenTheDayHasNeither` · `historyExcludesTheDayAndLaterDays`.
- [ ] **Step 2: run, expect FAIL.**
- [ ] **Step 3: implement `PulseBasis.pick`.**
- [ ] **Step 4: failing integration tests**: (a) brief of a user with 8 nights carrying `sleeping_hr` and no
  `resting_hr` → the Regeneráció breakdown contains the pulse contributor and `pulseKind == "night"`; with 6 nights
  it does not; (b) capacity day of a user with 5 such earlier nights → the pulse factor is present. Use invented bpm.
- [ ] **Step 5: contract first** (`api/…`), regenerate, then wire `BoopDayAssembler` and `CapacityDayService`
  through `PulseBasis`. Check the reader of `DayRead.restingHr` in the season load model: keep it on `resting_hr`.
- [ ] **Step 6: phone**: decode the two optional fields; contributor title by kind (pure function + XCTest:
  `night → "Éjszakai pulzus"`, `nil`/`resting` → today's title); the night-sheet row in both looks, with a
  VoiceOver label „Éjszakai pulzus, NN ütés percenként”.
- [ ] **Step 7: run** backend `-Dtest='PulseBasisTest,ArchitectureTest,*Boop*IT,*Capacity*IT'` and
  `xcodebuild test` for BoopKit → PASS.
- [ ] **Step 8: commit** `feat(boop): the night pulse feeds Regeneráció and the capacity when no resting pulse exists (mezo-r36n9.526)`

### Task 3: Two phone fixes (A3)

**Files:**
- Modify: `ios/BoopKit/Sources/BoopCore/Health/HealthKitReader.swift:136-146` (mindful minutes),
  `ios/BoopKit/Sources/BoopCore/Health/HealthSync.swift:211, 329` (re-read window)
- Test: the existing `BoopCoreTests` files of those two (`grep -rln "mindful\|HealthSync" ios/BoopKit/Tests`)

**Interfaces:**
- Produces: `static func unionMinutes(_ intervals: [DateInterval]) -> Int` (pure, in `BoopCore/Health`), used for
  mindful minutes. Re-read window constant `HealthSync.rereadDays = 7` for daily rows; heart-rate buckets keep 2
  days unless the query count stays flat (decide by reading the code; say which in the commit).

- [ ] **Step 1: failing tests**: `unionMinutes` of `[10:00–10:10, 10:05–10:20, 11:00–11:05]` is `25`; of an empty
  list `0`; `HealthSync` re-reads daily rows from `mark − 7 days` (with the existing stub reader).
- [ ] **Step 2: run, expect FAIL** — `xcodebuild test -scheme BoopKit-Package …` (command in `ios/README.md:33`).
- [ ] **Step 3: implement both.**
- [ ] **Step 4: run → PASS. Step 5: commit** `fix(ios): mindful minutes as a union, daily Health rows re-read for 7 days (mezo-r36n9.526)`
- [ ] **Merge Tasks 1–3 to main** (they stand on their own; deploy follows the push).

### Task 4: The waiting progress on the wire (B3)

**Files:**
- Modify: the OpenAPI parts under `api/feature/…` of season overview, capacity day, capacity week, the boop brief
  (follow `docs/features/_platform-api-backend.md` §7: contract first, then regenerate)
- Modify: `feature/season/service/SeasonOverviewService.java:57-58` (row 9), `feature/season/service/SeasonInsights.java:43-44`
  (row 14), `feature/capacity/service/CapacityDayService.java:166-206` + `LearningState.java` (row 10), the capacity
  week read model next to `CapacityPatterns.java:39-41` (row 13), `feature/boop/service/BoopTerheles.java:38-40`
  (row 12), `feature/boop/service/BoopRegeneracio.java:41` (row 3)
- Test: the unit test of each touched rule class

**Interfaces:**
- Produces one shared schema, reused by reference in every contract part:
  ```yaml
  WaitProgress:
    type: object
    required: [state, counts]
    properties:
      state:  { type: string, enum: [collecting, noFinding] }
      counts: { type: array, items: { $ref: '#/…/WaitCount' } }   # empty for noFinding
  WaitCount:
    type: object
    required: [have, need, unit]
    properties:
      have: { type: integer, minimum: 0 }
      need: { type: integer, minimum: 1 }
      unit: { type: string, enum: [night, day, closedDay, trainingDay, weighIn, measurement, repetition, prediction, week, shortNight, otherNight] }
  ```
  The field is **absent when the result is ready**.
- Fields (all optional): season overview `weight.paceWait` (4 weigh-in days in 21) · season overview
  `shortNightWait` (`shortNight` have/5, `otherNight` have/10; `noFinding` when both are met and no insight was
  produced) · capacity day `learningWait` (`day` have/14, `closedDay` have/5) · capacity week `patternsWait`
  (`collecting` with the day's two counts while the capacity still learns; `noFinding` when it has learned and the
  pattern list is empty) · brief `terheles.weekWait` (`trainingDay` have/6) · brief `regeneracio.pulseWait`
  (`night` or `day` have/7 by `PulseBasis.Kind`).
- Every target number is read from the constant or property the rule itself uses, never typed again.

- [ ] **Step 1: failing unit tests**, one per rule, each asserting the field in three situations: below the
  threshold (`collecting`, exact counts) · at the threshold (absent, or `noFinding` for rows 13 and 14 when nothing
  was found) · above it (`have` never exceeds `need`).
- [ ] **Step 2: run, expect FAIL. Step 3: contract, regenerate, implement. Step 4: run** the touched unit tests +
  `ArchitectureTest` + the focused ITs of season, capacity and boop → PASS.
- [ ] **Step 5: commit** `feat(api): the waiting progress of five rules on their read models (mezo-r36n9.526)` and merge.

### Task 5: The tile in the kit (B1)

**Files:**
- Keep from the spike: `ios/BoopKit/Sources/BoopDesign/Porcelan/PCWait.swift` (`PCWaitCount`, `PCWaitStrip`,
  `PCWaitLine`, `PCWaitTile`, `PCNewMark`, `PCWaitWords`), as approved at the look OK
- Create: `ios/BoopKit/Sources/BoopCore/Wait/WaitProgress.swift`, `ios/BoopKit/Sources/BoopCore/Wait/NewMarkStore.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/WaitProgressTests.swift`, `ios/BoopKit/Tests/BoopDesignTests/PCWaitWordsTests.swift`
  (or the existing design test target's folder)
- Modify: the kit gallery (`-previewKit YES`) gets the tile's states; `.claude/skills/atepites/kanon.md` §10 gets
  one row („Waiting slot”, `PCWaitTile` / `PCWaitLine`, this issue)

**Interfaces:**
- Produces (BoopCore):
  ```swift
  public struct WaitProgress: Equatable, Sendable, Decodable {
      public enum State: String, Sendable, Decodable { case collecting, noFinding }
      public struct Count: Equatable, Sendable, Decodable { public let have: Int; public let need: Int; public let unit: Unit }
      public enum Unit: String, Sendable, Decodable { case night, day, closedDay, trainingDay, weighIn, measurement, repetition, prediction, week, shortNight, otherNight, unknown }
      public let state: State; public let counts: [Count]
      public init(state: State, counts: [Count])
      public static func collecting(have: Int, need: Int, _ unit: Unit) -> WaitProgress   // phone-computed rows
  }
  public func waitUnitWord(_ unit: WaitProgress.Unit) -> String
  ```
  Words: `night` „éjszaka” · `day` „nap” · `closedDay` „lezárt nap” · `trainingDay` „edzésnap” · `weighIn` „mérés” ·
  `measurement` „mérés” · `repetition` „ismétlés” · `prediction` „jóslat” · `week` „hét” · `shortNight` „rövid
  éjszaka” · `otherNight` „többi éjszaka” · `unknown` „” (an unknown unit from a newer server decodes to `unknown`
  and shows the bare `have / need`).
- Produces (BoopCore): `@MainActor public final class NewMarkStore` over `UserDefaults`, keyed per signed-in user:
  `func sawWaiting(_ place: String)` · `func isNew(_ place: String) -> Bool` (true only after `sawWaiting` and until
  `seen`) · `func seen(_ place: String)`. A screen calls `sawWaiting` when it draws the tile, shows `PCNewMark` on the
  ready card while `isNew`, and calls `seen` in `onDisappear`.
- Produces (Boop target): `extension PCWaitTile.State { init(_ w: WaitProgress) }` and
  `extension PCWaitCount { init(_ c: WaitProgress.Count) }`, in `ios/Boop/Porcelan/Keret/PWait.swift`.

- [ ] **Step 1: failing tests**: decoding `{"state":"collecting","counts":[{"have":15,"need":14,"unit":"day"}]}`
  gives have 14 · `need: 0` decodes to need 1 · an unknown unit decodes to `.unknown` · `PCWaitWords.spoken` for one
  count, two counts and `noFinding` (exact Hungarian strings; no „még … nap”) · `NewMarkStore`: not new before
  `sawWaiting`, new after it, not new after `seen`, separate per user.
- [ ] **Step 2: run, expect FAIL. Step 3: implement. Step 4: run BoopKit tests → PASS.**
- [ ] **Step 5: commit** `feat(ios): the shared waiting tile and its progress model (mezo-r36n9.526)`

### Task 6: The existing waits move onto the tile (B2 rows 1–11)

**Files (Porcelán screen · today's text or drawing):**

| Row | File | Size | Count | Sentence |
|---|---|---|---|---|
| 1 | `Porcelan/Ma/PMaParts.swift` (`PMaEgeszsegDoor`) · the vitals on `Porcelan/Test/PTestPage.swift` / `PTestParts.swift` | inline | `have / 7 nap` | door: none (the headline „Még tanulom a szokásodat” stays) · Test, once for the group: „Hét nap után látom, mi nálad a szokásos.” |
| 2 | Test, body composition (`PTestPage` / `PTestParts`) | inline | `have / 5 mérés` | „Öt mérés után mutatom, merre tart a tested összetétele.” |
| 3 | `Porcelan/Ma/PScoreDetailPage.swift` (Regeneráció, the pulse contributor's waiting line) | inline | server `pulseWait` | „Hét mérés után a saját szokásos pulzusodhoz mérlek.” |
| 4 | `Porcelan/Ritmus/PCheckinInfo.swift:66-80` | slot (it is already a well) | `done / needed nap` | „Figyelem, együtt jár-e a kettő.” replaces „Még X nap, és megmondom.” |
| 5 | `Porcelan/Testadatok/PTestadatokPage.swift:229, 370` · `Porcelan/HetiTanulas/` | inline | `min(usable, 10) / 10 nap` | „Tíz jól felírt nap után a saját égetésedből számolok.” |
| 6 | `Porcelan/Szakertok/PSzakertokToday.swift:238` and the hit rate | inline | `have / 4 nap` · `have / 10 jóslat` | „Tíz lezárt jóslat után mutatom, hányszor találtam el.” |
| 7 | `Porcelan/Szokasok/` (formation estimate) | inline | `reps / 5 ismétlés` | „Öt ismétlés után megbecsülöm, mikor válik szokássá.” |
| 8 | `Porcelan/Edzes/PEdzesParts.swift:181-193` (the dial stays, „Tanulom” becomes the count) | inline | `have / 3 hét` | „Három hét után a saját szokásos terhelésedhez mérlek.” |
| 9 | `Porcelan/Rutin/PRutinDetail.swift` (`suly`, „Az utad”) | inline | server `paceWait` | „Négy mérés után megmondom, tartod-e a tempót.” |
| 9b | `Porcelan/Test/PSuly…` weekly pace | inline | `have / 2 mérés`, only while there is no number | „Két mérésből már látom a heti tempót.” |
| 10 | the day capacity card (`grep -rn "mennyit bírsz" ios/Boop`) | slot | server `learningWait` (two counts) | „Addig az alvásodból és a naptáradból becsülök.” |
| 11 | `Porcelan/Indulas/PElsoLepesek.swift:161-181` (`PMaTanulas`) and the classic twin's sentence | slot | only when row 4 has a hypothesis; else no count | „Figyelem, hogyan függ össze az alvásod a napjaiddal.” (the „A 14. éjszaka után…” sentence goes from both looks) |

**Interfaces:** Consumes Task 5's kit and `WaitProgress`; rows 3, 9, 10 consume Task 4's fields and fall back to
today's text when the field is absent (older server).

- [ ] **Step 1:** for each row, a pure builder test where a builder exists (`CheckinInsights`, `NapEmptyState`,
  `Vitals`, the Testadatok lines): the waiting input gives the count above; the ready input gives no wait.
- [ ] **Step 2:** move each row onto `PCWaitLine` / `PCWaitTile`; every sentence above is checked once more against
  `elso-valtozat.md` rule 6 before it ships; a row whose file turns out to be owned by another in-progress issue
  (`bd list --parent mezo-r36n9 --status in_progress`, „Owns:”) is agreed with that session, the rest goes on.
- [ ] **Step 3:** one VoiceOver element per tile; the largest text sizes checked on rows 1, 4 and 10.
- [ ] **Step 4:** `xcodebuild test` (BoopKit + Boop) → PASS; one eye round in the simulator on fixtures, light and
  dark, smallest iPhone width for rows 1 and 10.
- [ ] **Step 5: commit per screen group**, then merge.

### Task 7: The waiting places that show nothing useful today (rows 12–14)

**Files:**
- Modify: `ios/Boop/Porcelan/Ma/PScoreDetailPage.swift` (row 12: the „Az elmúlt 7 nap” well; in the new look it is
  a well with „–” and a note today, so it takes the **inline** size), `ios/Boop/Ma/ScoreDetailContent.swift`
  (`Value` gets `wait: WaitProgress?`), the capacity page's „Ebből tanulok” (`ios/Boop/Kapacitas/AtrendezesPage.swift:104`
  and its Porcelán twin if one exists; row 13: slot), `ios/Boop/Porcelan/Rutin/PRutinDetail.swift` (row 14: slot, on
  the Alvás part page, where `short_night_intake` lands)
- Remove: the spike's `-pVarakozo` hooks in `PRutinDetail.swift`, `PScoreDetailPage.swift`, `PMaParts.swift`

**Interfaces:** Consumes `terheles.weekWait`, capacity week `patternsWait`, season `shortNightWait`, `NewMarkStore`
(places `terheles.week`, `capacity.patterns`, `rutin.shortNight`).

- [ ] **Step 1: failing tests**: `ScoreDetailContent` with `weekWait` 4/6 gives a week value with `wait` and no
  note text; with a week result gives no `wait` · the Rutin part page's pure line builder returns the tile for
  `shortNightWait` collecting, the `noFinding` line, and nothing when the insight is present.
- [ ] **Step 2: implement the three places**, sentences: row 12 „Hat edzésnap után a szokásos hetedhez mérlek.” ·
  row 13 „Figyelem, mi szokott sok lenni neked.” · row 14 „Figyelem, másképp eszel-e egy rövid éjszaka után.”
- [ ] **Step 3: the „új” mark** on the three ready cards through `NewMarkStore`; reduced motion → no transition.
- [ ] **Step 4:** tests → PASS; eye round on fixtures (`-pMaOpen rutin -pRutinPart alvas -evadQuiet YES`, the
  Terhelés page, the capacity page); commit and merge.

### Task 8: Docs, review, ship

- [ ] `docs/features/boop-ios.md` (the waiting tile, the night pulse, the two Health fixes; fix the wrong endpoint
  name at `:1765`), the touched backend feature docs (`wearable`, `capacity.md`, `season.md`, the boop brief),
  feature-index rows, `docs/IZLES.md` (one line: the waiting tile, his words), `docs/milestones/roadmap.md` (dated
  entry), `.claude/skills/atepites/kanon.md` §10.
- [ ] `node scripts/gen-codemap.mjs` · `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] Full gates once on the final code: backend `./mvnw clean test -Dmezo.test.use-testcontainers=true` (background),
  `xcodebuild test` BoopKit + Boop.
- [ ] One fresh-context review on the most capable model over the whole diff, with the spec and this plan's Review
  Focus; Critical and Important fixed with a failing test first, minors filed under `mezo-r36n9`.
- [ ] Merge, push, deploy green for the commit, the version live.
- [ ] File the follow-up issue: raised respiratory rate → a kímélő-mód proposal (non-goal here).
- [ ] A4, when ring rows first appear in production: a read-only presence check (which measurements carry the
  ring's bundle; no value copied), then correct research note §1.1 and `boop-ios.md`.
- [ ] Hungarian report + notification; the coordinating session installs on the phone on the owner's word.

## Kész, ha…

- [ ] With nights that carry heart rate but no resting heart rate, Regeneráció shows a pulse signal named „Éjszakai
      pulzus” after 7 such nights and the capacity uses it after 5 (unit tests + one IT each).
- [ ] A baseline never mixes the two pulse kinds (unit test).
- [ ] Two overlapping workouts from a watch app and a ring app count once in burned energy, in the day's movement
      and in Terhelés; the watch's row is kept; no row is deleted (unit + IT).
- [ ] Mindful minutes of overlapping sessions equal the union (unit test).
- [ ] Rows 1–14 show the tile in their waiting state with the count from the real rule; pattern-gated places show
      the `noFinding` line when the data is complete without a result.
- [ ] No visible sentence promises a result at a number the code does not use (row 11, both looks).
- [ ] The ready state of every touched screen is unchanged: every control, input, route and data field.
- [ ] Largest Dynamic Type sizes, one VoiceOver element per tile, reduced motion, smallest iPhone width, light and
      dark; no emoji, no „Mezo”; smooth scroll on the heaviest touched page (Ma).
- [ ] Gates: backend focused ITs + `ArchitectureTest` (Testcontainers); `xcodebuild test` BoopKit + Boop;
      `gen-codemap`; `lint-docs` 0 errors / 0 stale.
- [ ] Docs as in Task 8.
- [ ] Shipped: merged to main, deploy green, the version live.

## Amire most adsz engedélyt

- **Merge a főágra** lépésenként (Task 3, 4, 6, 7, 8 után), és vele a **szerver frissítése** (a főágra kerülés
  magától élesít).
- **Éles adat nem változik**: nincs új tábla, nincs adatmódosítás, semmit nem törlünk. Az élő adatbázisból csak
  olvasok (ellenőrzés, és a gyűrű első éjszakája utáni egyszeri megnézés, értékek másolása nélkül).
- **Pénzbe nem kerül**, Oura-fiókhoz, tokenhez, felhős összekötéshez nem nyúlok.
- **Telefonra nem én telepítek**: a kész változatot a koordináló session teszi fel, a te szavadra.
- **Más munkák fájljai**: ha egy érintett oldal épp más nyitott munkáé, azzal a sessionnel egyeztetek, a többi
  lépés addig megy tovább.
- **A te lépéseid** (a munkán kívül): megosztás bekapcsolása az Oura appban (Beállítások → Adatmegosztás → Apple
  Health), élő Oura-tagság, gyűrű éjjel az ujjadon.
