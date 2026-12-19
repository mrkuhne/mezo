# Atlas új indulás Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans, inline, in the session that owns
> `mezo-r36n9.421.18` (project rule: one piece of work = one session; `munkamenet` §After the plan OK). Steps use
> checkbox (`- [ ]`) syntax for tracking.

**Goal:** A new person goes from the welcome page to a filled first day in the new look: 19 short pages (sign-in,
four chapters), a base plan, two or three true findings from their own 60 days, and a Ma page that leads them on.

**Architecture:** The pages (`ios/Boop/Porcelan/Indulas/`, first cut already on the branch) talk only to
`IndulasModel`, and the model only to `IndulasDriver`. This plan adds the live driver (session, stores, Health,
calendar, notifications), the pure insight builder in `BoopCore`, the device memory (resume and the waiting plan), the
replay from Settings on the sample driver, and the first days on the Ma page. The „Új kinézet" switch picks the new
flow at the area's two doors (`Auth/AuthFlow.swift`, `Onboarding/OnboardingFlow.swift`); switch off = today's code
path, untouched.

**Tech Stack:** Swift 6, SwiftUI, Observation, Swift Testing; `BoopKit` (SwiftPM: `BoopCore`, `BoopDesign`), the app
target `Boop`. No server change, no migration, no new dependency.

**Spec:** `docs/superpowers/specs/2026-12-19-atlas-indulas-design.md` (OK ① 2026-12-19). Terrain:
`docs/superpowers/research/atlas-onboarding/_recon/epitesi-terep.md`. The approved look: the first cut on
`feat/atepites-30-onboarding` and its stills in `docs/superpowers/research/atlas-onboarding/kepek/`.

## Global Constraints

- Switch off (`PCLook`): today's sign-in and first run byte-for-byte, the existing tests pass **without edits**.
- No change to `OnboardingModel`, `Session`, `RootView.swift`, `PorcelanShell.swift`, existing kit files, the Rutin
  wizard's files, `PreviewTransport.swift`, the project file, or anything on the server.
- Every visible string Hungarian; „Atlas", never „Boop" or „Mezo"; no emoji; no system glyph in a content row
  (`PCSymbol` icons that have a drawn icon; arrows, ticks and chevrons are controls); no arrow inside a sentence.
- Neutral skin: no area skin injected; `PCHue.action` / `.neutral` only (the welcome's four area seats excepted).
- One scene per page; scenes leave at accessibility sizes and while typing.
- Texts: no sub-line that only fills space (`docs/IZLES.md` „Soha"); a sub-line stays only where it says why we ask.
- The interstitial's number is the cited one: 385 kcal, 11 studies, 172 people, Al Khatib et al. 2017.
- No write to production data by hand, no account created or changed on the production server, no sign-out on the
  owner's phone, **no phone install in this run**, **no further paid picture call** (the owner's 3 USD for the four full-screen scenes is used: 8 pictures, 0.54 USD deducted, ceiling 13).
- The weight is logged at most once by the flow; the server's „onboarded" mark is set only at the flow's end.
- Commits: `feat(ios): … (mezo-r36n9.421.18)` with the trailer `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`.
- Test commands (own simulator `16BD7B8B-169E-4611-8EEE-5A327F03FF9C`, `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`):
  kit `cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,id=<udid>' -skipPackagePluginValidation -derivedDataPath ../build/kit`;
  app `cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,id=<udid>' -skipPackagePluginValidation -derivedDataPath build/app [-only-testing:BoopTests/<Suite>]`.
  Known flaky, not ours: `EsteFlowTests` (`mezo-r36n9.501`), kit timing tests (`mezo-r36n9.217`).

## Review Focus

1. **The net drops at a write point** (profile, weight, lifestyle, plan, the final mark): the page stays, the problem
   line shows, the answers are kept, a retry works, and the weight is never logged twice. → Task 3.
2. **Health was allowed but gives nothing** (read denial cannot be told apart from no data): the import ends as
   „empty", the flow goes on without the findings page, nothing claims data that is not there. → Tasks 1, 3.
3. **The app is killed after a write but before the next page**, or the final mark fails: on return the person is
   on the right page, nothing is asked twice, the shell does not open half-way. → Task 4.
4. **Stale or foreign device memory** (another account signed in on the phone, a reinstall, a memory that points past
   what the server has): memory is per user and the start page is clamped to what the server confirms. → Task 4.
5. **Bedtimes around midnight and thin data** in the findings (23:50 and 00:20 are 30 minutes apart; a group with
   too few nights says nothing): no finding without its own data, no absurd spread. → Task 1.

---

## File map

| File | Responsibility |
|---|---|
| `ios/BoopKit/Sources/BoopCore/Indulas/IndulasInsights.swift` (new) | Pure: nights + day rows → at most three findings (numbers only) |
| `ios/BoopKit/Tests/BoopCoreTests/IndulasInsightsTests.swift` (new) | Every kind at, under, over its floor; ranking; fallback; low data |
| `ios/Boop/Porcelan/Indulas/IndulasModel.swift` | Pages, answers, moves (exists); + memory, failing `finish` |
| `ios/Boop/Porcelan/Indulas/IndulasInsightText.swift` (new) | Finding → sentence + chart (`IndulasInsight`) |
| `ios/Boop/Porcelan/Indulas/IndulasSample.swift` | Sample driver (exists); findings come from sample data through the builder |
| `ios/Boop/Porcelan/Indulas/IndulasLive.swift` (new) | Live driver: client, `TestadatokStore`, `HealthLink`, `HealthReader`, reminders |
| `ios/Boop/Porcelan/Indulas/IndulasMemory.swift` (new) | Per-user device memory: page, answers, waiting plan, finished-at; the resume rule |
| `ios/Boop/Porcelan/Indulas/IndulasRutin.swift` (new) | Answers → pre-filled `RutinDraft` |
| `ios/Boop/Porcelan/Indulas/PIndulasFlow.swift` + page files | The door (live / sample), states, the Rutin cover, the replay's close |
| `ios/Boop/Porcelan/Indulas/PElsoLepesek.swift` | First steps: the visibility rule and the card (exists as first cut) |
| `ios/Boop/Connect/HealthLink.swift` | + `requestHealth()`, `requestCalendar()` (additive; the old method calls both) |
| `ios/Boop/Porcelan/Keret/PAccountSheet.swift` (Keret run's) | + the row „Indulás megnézése" and its cover |
| `ios/Boop/Porcelan/Ma/PMaPage.swift` (Ma run's) | The first-steps card and the learning indicator wired to real state |
| `ios/BoopTests/Indulas*Tests.swift` | Model, text, memory, Rutin mapping, first steps |

---

### Task 1: The findings builder (pure, `BoopCore`)

**Files:** Create `ios/BoopKit/Sources/BoopCore/Indulas/IndulasInsights.swift`; Test
`ios/BoopKit/Tests/BoopCoreTests/IndulasInsightsTests.swift`.

**Interfaces (produces):**

```swift
public struct IndulasNight: Equatable, Sendable {   // one main sleep, keyed by its wake day
    public let day: String          // "yyyy-MM-dd"
    public let minutes: Int         // asleep
    public let bedMinute: Int       // minutes after local midnight, 0..<1440
}
public struct IndulasDayRow: Equatable, Sendable {
    public let day: String; public let steps: Int?; public let restingHr: Int?; public let trained: Bool
}
public enum IndulasFinding: Equatable, Sendable {
    case weekdayWeekend(weekdayMin: Int, weekendMin: Int, nights: Int)
    case shortSleepSteps(limitMin: Int, shortSteps: Int, otherSteps: Int, shortNights: Int, otherNights: Int)
    case afterTraining(afterMin: Int, otherMin: Int, workouts: Int)
    case bedtimeSpread(spreadMin: Int, usualMinute: Int, nights: Int)
    case restingPulse(from: Int, to: Int, series: [Double?], days: Int)
    case activeWeekday(weekday: Int, steps: Int, mean: Int)        // weekday 1 = Monday … 7 = Sunday
    case averages(sleepMin: Int, steps: Int, nights: Int, days: Int)
}
public func indulasFindings(nights: [IndulasNight], days: [IndulasDayRow], calendar: Calendar) -> [IndulasFinding]
```

Rules (spec §7, values verbatim): weekday/weekend ≥ 10 weekday and ≥ 4 weekend nights, difference ≥ 20 min ·
short sleep ≥ 8 nights in each group, difference ≥ 10 %; the limit is the first of 6 h, 6 h 30, 7 h that leaves ≥ 8
nights on both sides · after training ≥ 6 workouts with a following night, difference ≥ 15 min · bedtime spread ≥ 14
nights; spread = the span holding the middle 80 % of bedtimes on a circular clock, usual = the circular mean rounded
to 10 min · resting pulse ≥ 10 days in each half, change ≥ 2; series = 15 buckets of 4 days · active weekday ≥ 4 of
every weekday, top ≥ 15 % above the mean · averages ≥ 7 nights and ≥ 7 days. Order: cross-area kinds first
(`shortSleepSteps`, `afterTraining`), then by relative size of the difference; at most three; `averages` only when
nothing else passes; `[]` under the fallback's floor.

- [ ] **Step 1: failing tests.** One `@Test` per kind with three inputs (under, at, over the floor) built by a local
  `fixture(nights:…)` helper; `ranksCrossAreaFirstAndKeepsThree`; `fallbackOnlyWhenNothingElse`;
  `emptyUnderSevenNights`; `bedtimesAroundMidnight` (`[23*60+50, 20, 23*60+40, 10, …]` × 14 → `spreadMin <= 60`,
  `usualMinute` within 23:50…00:10); `aNightWithoutADayRowIsSkipped` (steps nil never counted as 0).
- [ ] **Step 2: run** the kit tests `-only-testing:BoopCoreTests/IndulasInsightsTests` → FAIL (symbols missing).
- [ ] **Step 3: implement** the types and `indulasFindings`.
- [ ] **Step 4: run** → PASS. **Step 5: commit.**

### Task 2: Finding → sentence and chart; the sample plays through the builder

**Files:** Create `ios/Boop/Porcelan/Indulas/IndulasInsightText.swift`; Modify `IndulasSample.swift`,
`PIndulasAdatok.swift` (chart summary); Test `ios/BoopTests/IndulasInsightTextTests.swift`.

**Interfaces:** Consumes Task 1. Produces `func indulasInsight(_ f: IndulasFinding, id: Int) -> IndulasInsight`
(sentence, `IndulasInsight.Chart`, `basis`) and `enum IndulasSampleData { static func nights() -> [IndulasNight];
static func days() -> [IndulasDayRow] }` (60 deterministic invented days that pass three kinds).

Sentences (the look round's wording; „átlagosan", never a cause, never advice):
`weekdayWeekend` „Hétvégén átlagosan ‹52 perccel› többet alszol, mint hétköznap." (or „kevesebbet") ·
`shortSleepSteps` „A ‹6 óránál› rövidebb éjszakáid utáni napokon átlagosan ‹2 100 lépéssel› kevesebbet mentél." ·
`afterTraining` „Edzésnapok után átlagosan ‹25 perccel› többet alszol." · `bedtimeSpread` „Legtöbbször ‹23:10›
körül fekszel le, ‹1 ó 50 p›-en belül ingadozva." · `restingPulse` „A nyugalmi pulzusod 60 nap alatt ‹61›-ről
‹58›-ra ment le." (or „fel") · `activeWeekday` „A ‹szombatod› a legmozgékonyabb: átlagosan ‹11 200› lépés." ·
`averages` „Átlagosan ‹6 ó 52 p›-et alszol, és napi ‹8 300› lépést mész." Steps rounded to 100, minutes to 1,
thousands with `piThousands`. Charts: two columns with the difference as badge (`weekdayWeekend`, `shortSleepSteps`,
`afterTraining`, `averages` without badge), seven columns with the top marked (`activeWeekday`), the line
(`restingPulse`), and for `bedtimeSpread` two columns are not honest: add `Chart.band(fromMinute:toMinute:usual:)`
drawn as a pressed groove with the span filled and a bead at the usual time. Every chart's VoiceOver label is the
sentence.

- [ ] **Step 1: failing tests** `sentenceFor…` for each kind with the exact strings above, both directions where
  there are two; `sampleDataGivesThreeFindings` (`indulasFindings(IndulasSampleData…)` has 3, the first is
  `shortSleepSteps`); `noSentenceContainsAnArrowOrAdvice` (no „→", „↔", „kellene", „érdemes", „miatt").
- [ ] **Step 2: run** `-only-testing:BoopTests/IndulasInsightTextTests` → FAIL. **Step 3: implement**;
  `IndulasSample.insights()` returns `indulasFindings(sample).enumerated().map(indulasInsight)`.
- [ ] **Step 4: run** → PASS, and `IndulasModelTests` still PASS. **Step 5: commit.**

### Task 3: The live driver

**Files:** Create `ios/Boop/Porcelan/Indulas/IndulasLive.swift`; Modify `ios/Boop/Connect/HealthLink.swift`
(additive), `IndulasModel.swift` (`finish` may fail); Test `ios/BoopTests/IndulasLiveTests.swift`,
`IndulasModelTests.swift`.

**Interfaces:**
- `IndulasDriver.finish()` becomes `async throws(IndulasProblem)`; the model keeps the page and shows the problem,
  `onDone` is called only on success.
- `HealthLink`: `func requestHealth() async -> Bool` (asks Health, sets `connected` and stores it exactly as
  `requestPermissions()` does; false when Health is unavailable) and `func requestCalendar() async` (asks, refreshes
  `calendarAccess`). `requestPermissions()` keeps its behaviour by calling both.
- `@MainActor final class IndulasLive: IndulasDriver` — `init(client: Client, testadatok: TestadatokStore, link:
  HealthLink, reader: any HealthReader, reminders: SystemReminderCenter, calendar: Calendar = .current)`.
  - profile: `testadatok.saveProfile(TDProfileEdit(sex:heightCm:birthDate:…))`; weight: `client.logWeight` with the
    local day and one decimal, as `OnboardingModel.saveWeight` does; lifestyle: `saveProfile(TDProfileEdit(activityLevel:))`.
  - offers and plan: `testadatok.tempoPreviews(trajectory:targetKg:)` mapped by the pure
    `indulasOffers(_ previews: [TDTempo: Result<EvadPreview, PlanFetchError>]) -> [IndulasTempoOffer]` and
    `indulasPlan(_ p: EvadPreview) -> IndulasPlan` (`trainDayKcal`, `restDayKcal`, `sleepNeedMin`, `bedtime`; `ok` =
    `paceVerdict != "aggressive"`, as the short setup's tempo step). Tartás uses the `.kozepes` preview, as today.
  - apply: `testadatok.applyGoal { tdGoalDraft(base: $0, trajectory:targetKg:tempo:anchor:) }`, the short setup's save.
  - import: `link.sync` driven as `BackfillStep` drives it; `HealthSync.Phase` and `Summary` mapped to
    `IndulasImport` (`.done` with 0 nights and 0 days = `.empty`; `.failed` = `.failed`).
  - insights: `reader.sleepSamples` → `buildNights` → `[IndulasNight]`, `reader.dayTotals` + `workoutChanges` →
    `[IndulasDayRow]`, 60 days back from today, then Task 1 and Task 2; a read error = `[]`.
  - calendar `link.requestCalendar()`; notifications `reminders.request()`; finish `client.completeOnboarding()`.
  - errors: `IndulasProblem(text:)` from the existing Hungarian texts (`onboardingText`, `evadErrorText`,
    `PlanFetchError`'s); an expired session signs out through the session as every other call does.

- [ ] **Step 1: failing tests.** `IndulasLiveTests`: `planShowsTheShortSetupsNumbers` (an `EvadPreview` fixture →
  `indulasPlan` equals `after.trainDayKcal` / `restDayKcal` / `sleepNeedMin` / `bedtime`); `aggressivePaceIsOfferedButNotChoosable`;
  `aFailedPreviewIsNoOffer`; `importPhaseMapping` (done with nights → `.done`, done with nothing → `.empty`, failed →
  `.failed`). `IndulasModelTests` with a scripted failing driver (`FailingDriver`, test-local):
  `aFailedWeightStaysAndIsLoggedOnceOnRetry` (first call throws: page `.suly`, `problem` set, `hasWeight` false;
  second succeeds: exactly one successful log, page `.miert`); `aFailedProfileKeepsTheAnswers`;
  `anEmptyImportSkipsTheFindings` (driver reports `.empty` → `next()` from `.behuzas` lands on `.naptar`);
  `aFailedFinishDoesNotOpenTheShell` (`onDone` not called, page `.rutin`, `problem` set; retry calls it once).
- [ ] **Step 2: run** → FAIL. **Step 3: implement.** **Step 4: run** both suites → PASS; run
  `-only-testing:BoopTests/ConnectCopyTests` → PASS (the old step untouched). **Step 5: commit.**

### Task 4: Device memory, resume, the waiting plan, the door

**Files:** Create `IndulasMemory.swift`; Modify `IndulasModel.swift`, `PIndulasFlow.swift` (`PIndulasDoor`),
`PIndulasAuth.swift`; Test `ios/BoopTests/IndulasMemoryTests.swift`.

**Interfaces:**

```swift
struct IndulasSaved: Codable, Equatable {       // what the device remembers, per user
    var page: IndulasPage; var sex: String?; var birth: Date; var heightCm: Double; var weightKg: Double
    var weightLogged: Bool; var weightSkipped: Bool; var trajectory: String; var targetKg: Double; var tempo: Int
    var activity: String; var wake: Bool; var anchorMinute: Int; var healthSkipped: Bool; var planApplied: Bool
}
struct IndulasWaitingPlan: Codable, Equatable { var trajectory: String; var targetKg: Double; var tempo: Int; var wake: Bool; var anchorMinute: Int }
struct IndulasMemory {                           // UserDefaults, keys "atlas.indulas.<userId>.…"
    init(userId: UUID, store: UserDefaults = .standard)
    var saved: IndulasSaved? { get nonmutating set }
    var waitingPlan: IndulasWaitingPlan? { get nonmutating set }
    var finishedAt: Date? { get nonmutating set }
    func clearFlow()                             // at the flow's end: `saved` goes, `waitingPlan` and `finishedAt` stay
}
/// Where the flow opens. `saved` is trusted only as far as the server confirms it.
func indulasStart(saved: IndulasSaved?, hasProfile: Bool, hasWeight: Bool, hasGoal: Bool) -> IndulasPage
```

`indulasStart`: no profile → `.nem` whatever the memory says · a memory whose page is at or before what the server
confirms opens on that page · no memory: profile and no weight → `.suly`; profile and weight and no goal → `.cel`;
a goal → `.egeszseg`. The model writes `saved` after every move; `acceptPlan()` without a weigh-in writes
`waitingPlan`; `finish()` writes `finishedAt` and calls `clearFlow()`. `PIndulasDoor`: a real session builds
`IndulasLive`, reads profile / weight logs / goal once (loading = the ground with a spinner; failure = „Most nem érem
el az adataidat." + „Újra próbálom", scene `nincsnet`), then opens the flow at `indulasStart(…)`; the DEBUG preview
session keeps the sample driver. On done: `session.markOnboarded()`.

- [ ] **Step 1: failing tests** `IndulasMemoryTests`: `roundTripsPerUser` (two user ids do not see each other);
  `startIsNemWithoutAProfileEvenWithMemory`; `startHonoursMemoryWithinWhatTheServerHas` (pages 6, 12, 14, 17 come
  back: `.suly`, `.terv`, `.behuzas`, `.atlas`); `startWithoutMemoryFollowsTheServer` (three cases above);
  `memoryPastTheServerIsClamped` (memory `.terv`, server has no weight and the memory says it was logged → `.suly`);
  `theWaitingPlanSurvivesTheFlowsEnd`; and in `IndulasModelTests`: `everyMoveIsRemembered`,
  `theMarkIsSetOnlyAtTheEnd` (a counting driver: `finish` called 0 times until `.rutin`'s end).
- [ ] **Step 2: run** → FAIL. **Step 3: implement.** **Step 4: run** → PASS. **Step 5: commit.**

### Task 5: Page 18 opens the Rutin pre-filled

**Files:** Create `IndulasRutin.swift`; Modify `PIndulasFlow.swift`, `PIndulasAtlas.swift`; Test
`ios/BoopTests/IndulasRutinTests.swift`.

**Interfaces:** `func indulasRutinDraft(trajectory: TDTrajectory, targetKg: Double, tempo: TDTempo, activity:
TDActivity, wake: Bool, anchor: Date, calendar: Calendar) -> RutinDraft` — `goal` (.cut / .maintain / .leanBulk for
Tömegnövelés), `paceIndex` 0 / 1 / 2, `targetWeightKg` (nil for Tartás), `activity` = `TDActivity.level - 1`,
`anchor` "WAKE" / "BED" with `wake` or `bed` in minutes; every other field the draft's default. The flow presents
`RutinWizardCover(launch: RutinLaunch(draft:…), hub:)` as `PMaPage` does; leaving or finishing it calls
`model.finish()`. In the replay `onBuild` is nil and the button ends the flow.

- [ ] **Step 1: failing tests** `mapsEveryAnswer` (cut · gyors · physical · bed 22:45 → `.cut`, 2, 2, "BED", 1365),
  `maintainHasNoTarget`, `bulkIsLeanBulk`. **Step 2: run** → FAIL. **Step 3: implement** (if `RutinLaunch` has no
  public init, start from `hub.startLaunch()` and replace its draft through the hub's existing API; the wizard's files
  are not edited). **Step 4: run** → PASS; walk it once in the simulator preview. **Step 5: commit.**

### Task 6: „Indulás megnézése": the replay from Settings

**Files:** Modify `ios/Boop/Porcelan/Keret/PAccountSheet.swift` (one row, one `fullScreenCover`),
`PIndulasFlow.swift`, `PIndulasAuth.swift`, `BoopDesign/Porcelan/PCStep.swift` (optional `onClose`: a round „Bezárom"
on the bar's right); Test `ios/BoopTests/IndulasReplayTests.swift`.

**Interfaces:** `struct PIndulasReplay: View { let name: String; let onClose: () -> Void }` — the welcome page (its
two buttons both go on), then pages 3–18 on `IndulasSample()`, a close button on every page, the last page's buttons
close. No session, no store, no system dialog is reachable from it.

- [ ] **Step 1: failing tests** `theReplayNeedsNothingLive` (`IndulasSample()` and `IndulasModel` are built with no
  client, store or link, and walk `.nem` → `.rutin` → `finish` with `onDone` called once);
  `PAccountSheet.replayRowTitle == "Indulás megnézése"`. **Step 2: run** → FAIL. **Step 3: implement.**
  **Step 4: run** → PASS; stills of the row and of the replay's first and last page. **Step 5: commit.**

### Task 7: The first days on the Ma page

**Files:** Modify `PElsoLepesek.swift`, `ios/Boop/Porcelan/Ma/PMaPage.swift`; Test
`ios/BoopTests/ElsoLepesekTests.swift`.

**Interfaces:**

```swift
extension ElsoLepesek {
    /// nil = no card: the first run was not done in the new flow on this device, everything is done, or three days passed.
    static func of(finishedAt: Date?, now: Date, calendar: Calendar, skippedWeight: Bool, hasWeight: Bool,
                   hasMeal: Bool, hasCheckIn: Bool, hasClose: Bool) -> ElsoLepesek?
}
/// The waiting plan is applied once, when the first weigh-in exists. Returns true when it was applied and cleared.
@MainActor func applyWaitingPlan(memory: IndulasMemory, hasWeight: Bool, apply: (IndulasWaitingPlan) async throws -> Void) async -> Bool
```

`of`: the card shows from `finishedAt` until the end of the third calendar day after it; `merleg` is the first step
only when `skippedWeight`; a done step stays ticked for the card's life (done flags are remembered in `IndulasMemory`
so yesterday's meal does not untick). Signals read in `PMaPage` from what it already holds: meals from its own food
read, check-ins and the close from the day ledger (`RitmusEnvironment`), the weight from `SulyStore`. Rows open the
doors `PMaPage` already has: the meal capture, the check-in cover, the evening close, the weight sheet. The learning
indicator stays as in the first cut (it reads `.learning(nights:)`); the stills-only `previewNightsTop` branch is
removed. Chat's empty-page text (spec §11): agreed with the chat session before touching it; if they hold the file,
it becomes their issue with the exact text.

- [ ] **Step 1: failing tests** `noCardWithoutTheNewFlow`, `threeStepsThenGoneAfterTheThirdDay`,
  `theWeighInComesFirstForSomeoneWhoSkippedIt`, `aDoneStepStaysDone`, `goneWhenAllDone`,
  `theWaitingPlanIsAppliedExactlyOnce` (two calls with a weight: `apply` runs once, memory cleared; a throwing
  `apply` keeps the plan for the next try), `MaSectionsTests` untouched and PASS.
- [ ] **Step 2: run** → FAIL. **Step 3: implement.** **Step 4: run** → PASS; stills light and dark. **Step 5: commit.**

### Task 8: The verification round, the review, the books, the merge

- [ ] **Step 1: one full round against the *Kész, ha…* list below**, in the own simulator, with stills: every page
  light and dark; the states (weight skipped, plan failed, import running / empty / failed, low data, sign-in error,
  login expired, loading, cannot reach); the largest accessibility size (`-UIPreferredContentSizeCategoryName
  UICTContentSizeCategoryAccessibilityXXXL`) on `nem`, `szuletes`, `terv`, `latom`, registration; the smallest iPhone
  the runtime offers; Reduce Motion; VoiceOver labels read through the accessibility tree; switch off: one still per
  old screen.
- [ ] **Step 2: gates.** Kit tests, app tests (full), `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs`
  → 0 errors / 0 stale.
- [ ] **Step 3: one fresh-context review on the most capable model** of `git diff origin/main...HEAD` against the
  spec, this plan's Review Focus and `kanon.md`; fix what it finds, re-check only what a fix touched.
- [ ] **Step 4: books.** `terkep.md` row 30 `kész` + the „Állás" line (re-read after merging main); `kanon.md` §10:
  the step page with chapter bar, the field tray, the columns chart and the informative page, the finding card on
  Atlas's surface; `kepek.md` only if a scene's use changed; `docs/features/boop-ios.md`; roadmap + milestone; the
  decision in `14-decisions.md` (next free number); issues under `mezo-r36n9` for: sign-in comfort (forgotten
  password, Face ID, passkey), account deletion, Atlas-written finding, a first-week programme, the „A Boop…"
  system-dialog texts (under `.421`), the preview user's name.
- [ ] **Step 5: merge.** `git fetch && git merge origin/main` on the branch, gates for what the merge touched, then
  `git checkout --detach origin/main && git merge --no-ff feat/atepites-30-onboarding && git push origin HEAD:main`;
  delete the branch and the own simulator; `node scripts/check-beads-backup.mjs --fix`, commit, `bd dolt push`,
  push; fast-forward the primary checkout. Close `mezo-r36n9.421.18`; Hungarian final report with the záró blokk.

---

## Kész, ha…

- [ ] **Flow:** switch on, a new account goes from the welcome to the Ma page through every page; each state has a still.
- [ ] **Parity:** every row of the spec's §13 is *megvan*, with a still or a test.
- [ ] **Switch off:** today's sign-in and first run unchanged; the existing tests pass without edits; one still a screen.
- [ ] **Findings:** every kind at, under and over its floor, the ranking, the fallback, low data; no sentence without its own data.
- [ ] **Plan page:** the short setup's numbers for the same answers (test); weight skipped: the waiting plan is kept,
      shown honestly, applied exactly once after the first weigh-in (tests); the Rutin opens pre-filled (test).
- [ ] **Resume:** pages 6, 12, 14 and 17 come back after a kill (test of the rule + one simulator kill each); the
      server mark only after page 18 (test).
- [ ] **Permissions:** Health, calendar, notifications at three separate moments, each after its own page; none in the replay.
- [ ] **Replay:** „Indulás megnézése" in the new look's settings, works in a Release build, writes nothing (test).
- [ ] **Looks:** light, dark, the largest text size (scenes leave, nothing clips), the smallest iPhone, Reduce Motion;
      VoiceOver: every control labelled, every chart reads its sentence, figures hidden.
- [ ] **Speed:** pages open at once, nothing heavy at app launch, the findings are counted off the main thread's frame.
- [ ] **Canon:** neutral skin, one scene a page, drawn icons, Hungarian, „Atlas", no emoji; `kanon.md`, `IZLES.md` checked.
- [ ] **First days:** the first-steps card and the learning indicator on the new Ma page with tests for their rules; the old Ma page unchanged.
- [ ] **Gates:** kit and app tests green, codemap regenerated, lint-docs 0 errors / 0 stale.
- [ ] **Books:** map row 30, canon §10, feature doc, roadmap and milestone, decision, issues for what was left out.
- [ ] **Shipped:** merged to main and pushed. Not in this run: the phone install.

## Amire most adsz engedélyt

| Mire | Pontosan |
|---|---|
| **Beolvasztás a fő ágba** | Az új indulás és az első napok a Ma oldalon, a kapcsoló mögött. Kikapcsolt kapcsolóval az app pontosan a mai. Szerver, adatbázis, telepítés a szerverre: nincs. |
| **Más munkák két fájlja** | A Ma oldal (egy kártya és a tanulás kijelzője) és a beállítások lapja (egy sor: „Indulás megnézése"). Mindkét munka lezárt, a változás csak hozzáad. |
| **A beszélgetés üres oldalának szövege** | Csak az ott dolgozó munkamenettel egyeztetve; ha náluk van a fájl, jegyet kapnak róla, én nem nyúlok bele. |
| **Könyvelés** | Térkép 30. sora és az „Állás", a kánon új mintái, döntésnapló, mérföldkő. |
| **Képek** | Jóváhagyva („Rajzolt, 3 dollár”, 2026-12-19): a négy „Mit tud Atlas” oldal nyolc teljes képernyős képe elkészült, a fiókról 0,54 dollár ment le (a nyilvántartás óvatosan 1,50-et könyvelt). Több fizetős kép ebben a körben nincs. |
| **Éles adat** | Semmi. Nem jelentkeztetlek ki, nem hozok létre és nem módosítok fiókot. |
| **Telefon** | **Nincs telepítés** ebben a körben; a végén megnevezem maradék teendőként. |
| **Tőled** | Semmi menet közben. |

## Eltérések a leírástól (a tervben eldöntve)

- **Négy „Mit tud Atlas” oldal** (tulajdonos, 2026-12-19): a két oszlopos ábrás oldal helyett teljes képernyős, rajzolt képek; a 7. oldal (kutatási tény) mellé új oldal „A célod”, „Az adataid” végére és Atlas bemutatkozása után (egyben látja a napod · emlékszik rád · beszélgetésből épít). Új kit-minta: `PCShowPage`; a kánon §10-be kerül.

- A közös indulási modell **nem** kap új beállítást: az új indulásnak saját feje van, a régi kódhoz nem nyúlok
  (kisebb kockázat, mint a leírás §10 „additive option"-je).
- A kapcsoló a terület két saját ajtajában ül (belépés, első indulás), nem a gyökérben: a megosztott gyökérfájl
  érintetlen.
- A tempó oldalán az ikon helyett rajzolt, emelkedő sávok; az Atlas oldalon a jelenet helyett maga a gyöngy; a 12.
  oldal jelenete az ünneplő, nem a tervező (az a 18.-on áll).
- „Folytatjuk": külön képernyő nélkül, az app a megjegyzett oldalon nyílik.
- A visszajátszás az üdvözlő oldallal kezd, és a regisztrációs űrlapot kihagyja (gépelés nélkül nincs mit mutatnia).
