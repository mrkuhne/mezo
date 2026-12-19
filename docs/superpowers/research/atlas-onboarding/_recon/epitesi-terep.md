<!-- Raw recon report of the investigator sub-agent (sonnet), 2026-12-19, build terrain for the new flow, code at main d0aa4fa75, mezo-r36n9.421.18. Model output; path:line anchors to be re-checked when used. -->

## Recon report: BUILD terrain for the new Porcelán onboarding (from code, worktree onboarding-atalakitas-06a93b)

Paths below are under `ios/` unless noted. K = `BoopKit/Sources/BoopDesign/Porcelan` (the Porcelán kit). App = `Boop/`.

### A. Porcelán kit
- **PCSheetPage** (K/PCSheet.swift:12). `init(_ title, scene: String? = nil, closeLabel = "Bezárom", figureShown = true, onClose:, content:, foot:)`. A ScrollView on `PCGround(lean:.pale)`. It always draws a round X in the head, which is mandatory because `onClose` is required. The foot sits in a bottom safeAreaInset. A second init has no foot.
- **PCSheetHead** (:59). `init(_ title, scene:, closeLabel:, onClose:)`. The title is 30 pt; the scene figure is 128 pt tall, `melts: true`.
- **PCSheetFoot** (:92). `init(_ label, symbol = "checkmark", busy = false, disabled = false, problem: String? = nil, action:)`. One 56 pt filled round button on the right, with a red `problem` line above it. This is the only error line in the kit, and it is not tied to a field.
- **pcSheetStyle(_ detents)** (K/PCCalendar.swift:153). It only applies to `.sheet`: detents, ground, corner radius, drag indicator, `.vkScheme()`. It is no use for a full-screen cover. Use `.vkScheme()` there, as `RutinWizardCover` does.
- **PCChoiceTiles<Option, Art>** (:301). `init(_ options, selected:, name:, hint: = nil, onPick:, art:)`. Raised tiles in a row (a stack at accessibility sizes); the chosen one is pressed in with a tick.
- **PCScale** (K/PCScale.swift:24). `init(label:, value: Double, step:, range:, hue: PCHue, format:, onChange:, onSet: = nil)`. The ruler sits in a well; tapping the number opens the keyboard (onSet). The maths is `VKScale`'s.
- **PCStepper** (:240). `init(label:, value: String, onDown:, onUp:)`.
- **PCSwitchRow** (:276). `init(_ title, line:, symbol:, hint:, isOn: Binding<Bool>)`.
- **PCWhenPicker** (:157). It is built for "which day or time to log", with chips Ma / Tegnap and a calendar drop-down, and a `range` that PWeightSheet and similar sheets set to the last week. It carries the footnote "Egy hétre visszamenőleg tudsz rögzíteni.", so **it cannot serve a date of birth**.
- **PCTile / PCWell / PCTray / PCRule / PCChip / PCGlyphSeat / PCGroupHead / PCStatusPill / PCShelfRow / PCBone** (K/PCSurfaces.swift).
  - `PCTile(padding:, radius:, tint: PCHue?, lead: Bool, content)` is raised and tappable.
  - `PCWell(padding: 14, radius:, tint:, lead:, content)` is pressed in and read-only.
  - `PCChip(_ title, selected:, action:)`.
  - `PCShelfRow(symbol:, hue: = .neutral, title:, line:, opens:)`.
- **PCPrimaryButton** (:166). `init(_ title, symbol: = nil, compact = false, action:)`. A teal pill that is full width by default. **PCSecondaryButton** (:197) takes `destructive:`. **PCRoundButton** (:229). `init(_ symbol, label:, filled = false, size = 44, weight:, action:)`. There is a `PCPress` ButtonStyle (:152).
- **PCSceneCard<Content, Foot>** (K/PCScene.swift:48). `init(hue:, scene:, object:, fallback:, height: 178, share: 0.44, zoom:, rise:, objectSize:, figureShown:, footShown:, content:, foot:)`. It is the one coloured card of a page.
- **PCFigure** (:11).
  - `name(_ scene, sex: String?, look: Bool = PCLook.on) -> String?`. With look off it returns nil. With sex nil it uses the "p" (pair) picture: `pc-fig-<scene>-p`.
  - `shows(_ scene, sex:, typeSize:)` (:250, internal to the kit; visible in the app only through the public extension). It is false at accessibility sizes.
  - `wholeBody(scene)`.
- **PCFigureView** (:153), `PCHeadFigure(_ scene, height: 132, maxWidth: 132, melts:)` (:179), `PCBeside`, `PCPageLead`.
- **PCCheckinFigure(_ scene, height:, fallback:)** (K/PCCheckinScene.swift:36). This is the full-screen character piece used by the old flows through `FlowFigure` (Onboarding/OnboardingFlow.swift:107). It has a Reduce Motion transition.
- **PCAtlasNote** (K/PCSurfaces.swift:386). `init(title:, text:, stamp:, door:, doorSymbol:, onOpen:)`. It is the pearl, and it is flat when `onOpen` is nil. `PCAtlasMark(size:)` is the pearl mark alone.
- **PCDial** (K/PCData.swift:26). `init(value: Double?, max: 100, hue:, band:, size: 120, valueText:, unit:, over:, accessibilityName:)`.
- **PCBar(fraction:, hue:, height: 8)** (:105) is a groove bar. **PCSpark(values: [Double?], hue:, target:)** (:130) is a quiet trend line. **PCStat**, **PCDots(count:, index:)** (:212) are page dots. **PCCarousel**.
- **PCSymbol(_ symbol, size:, weight:, quiet:)** (K/PCIcons.swift:64). The clay icon where one exists, otherwise the SF Symbol.
- **PCSkin and PCHue** (K/PCTokens.swift). Skins are `.ma .etel .naplo .edzes .test`, injected with `\.pcSkin`, and the **default is `.ma`**. They differ only in `hue`; the ground and tiles are shared. Hues are `.recovery .load .food .sky .lavender .action` (:117) and **`.neutral`** (:118).
- **Neutral skin (decision #274, "Mehet, semleges")** is documented in kanon.md:133. A feature with no main page, "later chat, sign-in and first run", wears no area hue: white tiles, the action colour only, wells for what is read.
  - In code there is **no `PCSkin.neutral`**. `Keret/PAccountSheet.swift` simply injects no skin, so it falls back to `.ma`, whose ground is the same. It uses only `PC.action`, `PCHue.neutral` and `PCHue.action`.
  - For widgets that need a hue (PCScale, PCBar, PCDial) a neutral run passes `.action` or `.neutral`.
  - There is no pre-built neutral token and no `PCSkin` factory (`page(_:)` is private). If the foot's background (`skin.ground`) needs it, it is already the shared ground.
- **Text field**: there is **no PC text-field style**. The chat composer (Porcelan/Chat/PChatComposer.swift:65) uses a bare `TextField("", text:, prompt: Text(prompt).foregroundStyle(PC.ink3), axis: .vertical)` with `.font(.body).foregroundStyle(PC.ink)` inside a `PCRaised(radius: 28, floating: true)` tray. PChatDrawer.swift:48 and :118 do the same, and PCScale's keyboard entry is at PCScale.swift:77.
- **Progress** is only `PCBar` and `PCDots`. There is no wizard progress component. The button style is `PCPrimaryButton`.

**What is MISSING for the new flow** (everything has to be built):
- A full-screen step page: a PCSheetPage replacement with a back chevron and progress bar (PCBar), without the X and without the sheet detents. That includes the foot (PCSheetFoot is the only existing foot).
- A text field with an error line: no component exists; it needs a pressed-in `PCWell` wrapper.
- A date-of-birth picker: none. The PCWhenPicker range and footnote are wrong. Use `DatePicker` in a PCWell with `Locale(identifier: "hu_HU")`, as PCWhenPicker does at :185.
- An interstitial with a drawn chart: `PCSpark`, `PCBar` and `PCDial` exist. Nothing combines them, and nothing animates a chart "drawing" itself (PCDial and PCBar do animate on appear, with Reduce Motion handled).

### B. Hosting outside the tab shell
- `RootView.swift:112-124` is the switch on `session.state` inside `shell`: `.signedOut: AuthFlow()`, `.needsOnboarding(let me): OnboardingFlow(me: me)`, `.ready: ShellView`. There is no look check there at all.
- The root stores `@AppStorage(PCLook.key) private var newLook` at :9. The shell choice is inside `ShellFace` in `Porcelan/PorcelanShell.swift:15-25`: `if stored && PorcelanLook.on { PorcelanShell() } else { VilagosShell() }`. That is the only place the switch picks the shell.
- `PorcelanLook.on` is an app-side alias for `PCLook.on` (PorcelanShell.swift:9).
- **`pcFigureSex`** is injected at `RootView.swift:97`: `.environment(\.pcFigureSex, figureSex)`. `figureSex` (:101-109) returns nil unless `newLook`, then DEBUG `pcSex`, then `testadatok?.profile?.sex`.
  - During onboarding the profile has no sex yet, so the figure is the neutral pair picture.
  - `OnboardingFlow.swift:21-23` overrides it with `pickedSex ?? profileSex`; the new flow has to do the same with its own @State.
- **Storage of the switch**: `PCLook.key = "porcelan"` (UserDefaults.standard, default false). `PCLook.on` is cached at launch. `PCLook.set(_)` writes it. A `-porcelan YES` launch argument wins.
- **Settings row "Új kinézet"** is in both looks. Old look: `Shell/UjKinezetCard.swift`, inside `Shell/AccountSheet.swift:26`. New look: `Porcelan/Keret/PAccountSheet.swift:43`, a `PCSwitchRow`. The sheets are opened from ShellView.swift:237.
- **Smallest RootView change**: in `shell`, two cases. Replace `case .signedOut: AuthFlow()` (line 115) with `if newLook { PAuthFlow() } else { AuthFlow() }`, and replace `case .needsOnboarding(let me): OnboardingFlow(me: me)` (line 117) the same way, with `POnboardingFlow(me: me)`.
  - Use `newLook` (stored) in these two lines.
  - Inside the new views use `PCLook.on`.
  - **RootView.swift is shared**, so keep the diff to those two cases.
- `.signedOut` and `.needsOnboarding` are already inside the `.environment(...)` stack, so `HealthLink`, `TestadatokStore`, `RutinHub` and `SulyStore` are available. `updateLink` builds them for `.needsOnboarding` too (RootView.swift:171-175).
- If the user flips the switch off mid-flow, `AuthFlow` or `OnboardingFlow` comes back. `OnboardingModel` restarts and resumes by server state.

### C. Short body-data engine
- Everything is **internal to the App target** (not BoopKit): `TDActivity` (DESK/MIXED/PHYSICAL), `TDTrajectory` (cut/maintain/bulk) and `TDTempo` are in `Testadatok/TDShared.swift:12,29`. `TDTempo` (kimelet/kozepes/gyors) is public, in `BoopKit/.../Testadatok/TestadatokLogic.swift:27`.
- `TDWizard` (`Testadatok/TDWizard.swift:43`): `init(store: TestadatokStore, suly: SulyStore?, first: Int, onClose:)`. Its state is private `@State`, so **it cannot be driven from another view**.
- `TestadatokStore` is the public driver (BoopKit/.../Testadatok/TestadatokStore.swift):
  - `loadProfile()`, `load()`.
  - `saveProfile(_ edit: TDProfileEdit) async throws(PlanFetchError)` (:195). It reads the profile fresh, merges, and PUTs the whole. It needs sex, height and birth date, otherwise `.rejected("PROFILE_INCOMPLETE")`.
  - `TDProfileEdit(sex:, heightCm:, birthDate: "yyyy-MM-dd", bodyFatPct:, clearBodyFat:, activityLevel: "DESK|MIXED|PHYSICAL", stepsPerDay:)` (TestadatokWire.swift:69).
  - `tempoPreviews(trajectory:, targetKg:) -> [TDTempo: Result<EvadPreview, PlanFetchError>]` (:228).
  - `applyGoal((EvadDraft) -> EvadDraft) async throws(TDGoalError)` (:268), with `tdGoalDraft(base:, trajectory:, targetKg:, tempo:, anchor: EvadSleepAnchor?)` (TestadatokLogic.swift:55).
  - `EvadSleepAnchor(anchor: "WAKE"|"BED", time: "HH:mm")`.
- **The proposal is computed by the server**, not locally. `tempoPreviews` calls `baseDraft()` (GET `/api/seasons/active/overview`, or `getFirstSeasonDraft` GET `/api/seasons/draft`), then per tempo either `previewSeason` (POST `/api/seasons/{id}/preview`) or **`previewSeasonDraft` (POST `/api/seasons/draft/preview`)** when no season exists.
  - The result is `EvadPreview.after: EvadNumbers` (EvadWire.swift:149): `trainDayKcal`, `restDayKcal?`, `proteinG`, `sleepNeedMin`, `bedtime`, `targetDate`, `paceVerdict`, `kgPerWeek` and more.
  - Nothing is saved.
  - The endpoints are in `Evad/EvadClient.swift:26-58`.
  - **There is no pure local function** for the preview plan. The only pure parts are `tdGoalDraft` and `EvadNumbers`'s decoding.
- **A weight is mandatory server-side.** `SeasonPreviewService.goalFields` (backend `feature/season/service/SeasonPreviewService.java:158-164`) takes the season goal's weight, else the latest weigh-in (`weightLogRepository`, SeasonMetricsAdapter.java:41), else the live goal's start weight, else `orElseThrow(profileRequired)` (also :248).
  - So with no weight log and no goal, **both `firstDraft` and the preview fail**, and `tempoPreviews` returns `.failure` for every tempo. A skipped weight means no kcal proposal.
  - I did not verify whether Health body-mass samples feed `weightLogRepository`. Treat it as unverified.
  - A plan without a weight needs either a "log a weight" step later, or a local fallback calculation. Do not assume the server can do it.
- What `TDWizard.save()` writes (:478): only `store.applyGoal` (season draft: trajectory, target, tempo/rate, sleep anchor). The profile and activity are saved earlier, step by step, through `saveProfile` (the lifestyle step writes `TDProfileEdit(activityLevel:)`). Sleep need is read from `store.sleep?.targetMinutes ?? store.season?.season.sleepNeedMin` (:57). The summary reads `p.after.trainDayKcal`, `restDayKcal` and `targetDate` (:431-441).
- **OnboardingModel changes** (`BoopKit/Sources/BoopCore/OnboardingModel.swift`):
  - `start()` (:24-40) goes profile → weight; if `listWeightLogs()` is empty it sets `.weight`, otherwise it calls the private `finish()` (:71), which calls `completeOnboarding`, sets `.finishing` and awaits `onFinished`.
  - `saveWeight` (:55) calls `finish()` after the log.
  - To allow skipping, with the old flow unchanged:
    - Add an init parameter such as `deferCompletion: Bool = false`. The default keeps today's behaviour byte for byte.
    - With the flag: in `start()`, when profile exists, do not call `finish()` or require weights; set a new step case (e.g. `.body`) or `.finishing` without completing.
    - `saveWeight` must not call `finish()`.
    - Add `public func skipWeight()`, which just advances the step.
    - Add `public func complete() async throws`, which wraps `finish()`.
    - The idempotent `weightSaved` flag (:15, :58) must stay.
  - `saveProfile` sets `step = .weight` (:47) and must not be relied on.
  - Existing tests are `BoopKit/Tests/BoopCoreTests/OnboardingModelTests`, which pin the old order.
  - Completing only at the end also fixes the kill-mid-onboarding problem, because `.needsOnboarding` persists until `completeOnboarding`.
  - **Trap**: a resumed user who has sex set but no weight would land on `.weight` again in the old model, and this must not change when the flag is off.
  - `onFinished` in OnboardingFlow.swift:96 waits for `hello.showing` and sleeps 2.4 s, then `session.markOnboarded()`. The new flow supplies its own closure.

### D. Health data on the phone
- `HealthSync` (`BoopKit/.../Health/HealthSync.swift`) **does not keep the nights, days or workouts**. They are local variables in `pipeline()` (:154-205), sent in batches, and only counted in `Summary(nights:, days:, workouts:, events:, samples:)` (:41), stored in UserDefaults along with the id sets. `pending: Summary?` (:63) is read before sending; `phase: Phase = .idle | .running(progress:) | .done(Summary) | .failed(SyncError)` (:59); `calendarFailed` (:65); `totals` (:102); `lastSummary`; `lastSyncedAt`.
- **Types** (Health/HealthReader.swift):
  - `DayTotals` (:27): `date` as a "yyyy-MM-dd" String; `steps, activeKcal, restingHr, avgHr, minHr, maxHr, distanceM, basalKcal, exerciseMin, walkingHr, mindfulMin, daylightMin` as Int?; `hrvMs, respRate, spo2Pct, wristTempC, vo2max` as Double?.
  - `WorkoutSample` (:61): `uuid, activity` (HKWorkoutActivityType case name as String), `start, end, kcal, avgHr, maxHr, distanceM, source, bundle`.
  - `SleepSample` (:9): `start, end, stage, source, bundle, device`. **A night** is `NightDraft.night: Components.Schemas.SleepNightIn` (Health/SleepNightBuilder.swift:6): `date` (wake day), `bedtime`, `wakeup`, `durationH`, `inBedMin, awakeMin, lightMin, remMin, deepMin`, `hypnogram`, `sourceApp`, `sleepingHr`.
  - `buildNights(samples, calendar:)` (:39) and `buildNightDrafts` (:20) are public pure functions.
- **Cheapest way** for a pure builder: re-query `HealthKitReader` (the protocol `HealthReader`). `VitalsStore(reader:)` (Vitals/VitalsStore.swift) already does exactly this: `reader.dayTotals(from:to:calendar:)` for 90 days and `reader.sleepSamples` for 31 nights, kept in memory (`days: [DayTotals]`, `nights: [NightMinutes]`; `NightMinutes` has only `date` and `minutes`), cached for 10 minutes. It is built in RootView.swift:315 (`VitalsStore(reader: HealthKitReader())`) and is an environment object. For 60 nights and workouts, call `HealthReader` directly: `sleepSamples(from:to:)` → `buildNights`, `dayTotals`, `workoutChanges(anchor: nil, from:)`.
  - A hook inside `HealthSync.pipeline` would mean changing a shared file with batch-sync logic; I do not recommend it.
  - The server endpoints that return nights or daily metrics are not exposed to iOS by name. I found none in BoopCore. Server read-back is not a path the app uses.
- **Preview mode**: `Boop/Connect/PreviewTransport.swift` (`#if DEBUG`, line 1 to 1797) answers the wearable endpoints. `Ma/PreviewVitalsReader.swift` (also DEBUG) invents 30 nights of about 7 h and 90 days of daily rows, with `-previewVitals none|calibrating|off`. **Its workouts are empty** (`workoutChanges` returns nothing), and its night samples have no stages, only `.core`. Insights over workouts or sleep stages need new fixtures. `HealthKitReader.isAvailable` is false in the simulator.

### E. Calendar and notifications separately
- `HealthLink` (Connect/HealthLink.swift:35) `requestPermissions()` asks Health (`health.requestAuthorization()` if `HealthKitReader.isAvailable`), then `calendar.requestAccess()`, then sets `connected = true` and stores `boop.health.connected.<userId>`. Both readers are `private`.
- **To split**: add `requestHealth()` and `requestCalendar()` to HealthLink, leave `requestPermissions()` calling both, so `PermissionsStep.swift:35` stays untouched. `connected` should flip after the Health step. `CalendarKitReader.requestAccess() -> CalendarAccess` (BoopKit/.../Calendar/CalendarKitReader.swift:19) is public and does `requestFullAccessToEvents`. `refreshCalendarAccess()` re-reads the state.
- Notification ask: `SystemReminderCenter().request()` (`Nap/BedtimeReminder.swift:58-62`), which is `UNUserNotificationCenter.requestAuthorization([.alert, .sound])`. In DEBUG it returns false when the `preview` launch argument is set. `status()` gives `.notDetermined/.denied/.allowed`.
- After permission: `RitmusReminders.refresh(ledger:, bedtimeTarget:, askPermission:)` (Ritmus/RitmusReminders.swift:80-90) schedules the check-ins, and it is triggered by RootView's task around :428 with `askPermission: p.saved`. Defaults (`BoopKit/.../Reminders/BoopReminderSettings.swift:17-23`): morning 7:30, noon 12:30, afternoon 16:00, evening close on at 75 min before bed, **bedtime reminder off**. `SzokasReminders.refresh(askPermission:)` is a second asker (Szokasok/SzokasReminders.swift:34).
- A separate notification page: call `SystemReminderCenter().request()`, then the refreshes find `.allowed` and schedule. Under `Session.debugPreview` it never prompts.

### F. Ma page
- The order is decided by `maSections(isToday:, hasBrief:, hasTanulasCard:, rutin: RutinCardState?, hasProblem:, hasSzakertok:, hasSzokasok:) -> [MaSection]` (`Ma/MaSections.swift:13`). The enum is `MaSection: rutinCard, problem, boop, szakertok, szokasok, tanulas, rutinScene, napCarousel, timeline`. Shipping order without a brief: `[problem?, tanulas?, szokasok?, rutinCard, szakertok?]`. `PMaPage.swift:229-236` builds it and then moves `.boop` to the top. The renderer is `section(_:)` (:239). Both looks share the builder. `MaSectionsTests` (BoopTests/MaSectionsTests.swift) pin the arrays, so **a new case or a new argument must default so the existing expectations hold**.
- The empty card is separate from the sections. `NapEmptyState` (BoopKit/.../NapEmptyState.swift) `from(connected:, syncProgress:, nights:, calendarRows:, online:, syncFailed:)`; `nightsNeeded = 14`; `.learning(nights:)`. It is shown in `PMaPage.swift:344 emptyTile`. Copy is `napCopy(_:)` at `Nap/NapView.swift:321-346`; `syncFraction` (:353) gives nights/14. `napEmptyState(link)` (:213) feeds it `link.sync.totals?.nights`. So a "n / 14 nights" indicator exists already as `learning(nights)`, and `totals.nights` is what says "nights seen so far".
- **RutinMaCard decides its state** with `RutinCardState.of(season:, week:, saved:, today:)` (BoopKit/.../Rutin/RutinCardState.swift:12): `.halfDone(step:)` if there is a saved draft, otherwise `.none`, `.planned`, `.active`, `.ended` by season dates. It is gated by `RutinFeature.enabled` (Rutin/RutinHub.swift:9).
- **"First steps" signals**: no one store has all three.
  - First meal today: `KajaStore.day?.meals` (`KajaDay.meals`, Etel/KajaModels.swift:17). **KajaStore is a local `@State` of KajaPage (Kaja/KajaPage.swift:18)**, not an environment object. Alternatives are `ritmus.food` (FoodOutbox) and a new read.
  - First check-in done: `ritmus.ledger.ledger(for: dateKey).checkIns` (`LedgerStore`, `Ritmus/DayLedger.swift:197`; `LedgerCheckIn.slot`). `RitmusEnvironment` (Boop/Ritmus/RitmusEnvironment.swift:13) is an environment object.
  - Evening close: `.close` (`LedgerClose?`) on the same `DayLedger`.
  - Remember that a check-in is the first answer saved anywhere in time, not "today" only, if the card should say "first ever".
- Tests: `BoopTests/MaSectionsTests.swift`, `BoopTests/NapCopyTests.swift`, `BoopTests/NapScreenTests.swift`, `BoopKit/Tests/BoopCoreTests/NapEmptyStateTests.swift`.

### G. Rutin offer
- `RutinHub` (Rutin/RutinHub.swift:25): `startLaunch() -> RutinLaunch` (:40; `saved ?? RutinDraft()`), `model(_ draft) -> RTModel` (:37), `reload()`, `saved: RutinDraft?`. The launch is a `RutinLaunch` (Identifiable, `draft`, `startAt`).
- **To start the Rutin from another screen**: copy `PMaPage.swift:94`, `.fullScreenCover(item: $rutinLaunch) { l in if let rutin { RutinWizardCover(launch: l, hub: rutin) } }`. `RutinWizardCover(launch:, hub:, finished:)` is at RutinHub.swift:72. Its `RTWizard(model:, plan:, startAt:, close:, done:)` (RutinSteps.swift:19) needs `plan.orPreview` from the `\.planClient` environment.
- "Later": the Rutin draft is autosaved on every change (`RutinModel.swift:11`). If the wizard is never opened, no draft exists, so `RutinCardState` is `.none` and the Ma card reads **"Építsük fel a Rutinod"**. If opened and left, it reads "Folytasd (n / 22)". No code is needed for "later" except not opening the wizard.
- Note the old flow runs the Rutin after the onboarding-complete flag. In the new flow, the offer can sit before `complete()`.

### H. Replay with sample data
- `Session.debugPreview(_:)` (BoopKit/.../Session.swift:92) is inside **`#if DEBUG`**. It creates `Me(...)` and sets `.needsOnboarding`. The preview client is made in `RootView.updateLink` (:~207): `makeClient(tokens: MemoryTokenStore("preview"), transport: PreviewTransport(), photos:)`.
- `PreviewTransport`, `PreviewVitalsReader` and `PlanPreviewTransport` are DEBUG only, so **a release build contains none of them**.
- A replay from the Porcelán settings sheet would need, in a release build: (1) a non-DEBUG fake `ClientTransport` or fakes at the store level (OnboardingModel takes a `Client`, so a stub client would work); (2) stores with no writes, injected through `.environment(...)`; (3) a presentation from `PAccountSheet` (it already has `.fullScreenCover(isPresented: $tudasOpen)` at the end, so one more cover fits). The DEBUG-only transport cannot be reused as it is. A replay therefore either ships as DEBUG-only, or needs its own fixtures outside `#if DEBUG`.

### I. Strings and tests
- "Never Mezo" test: `BoopTests/AuthFormTests.swift:44`, `for s in AuthCopy.all { #expect(!s.contains("Mezo")) }`. **It checks "Mezo" only**; `AuthCopy` (Auth/AuthFlow.swift:6) still says "Boop". A new `P…Copy` enum would need its own `all` list and test.
- Hungarian copy enums: `AuthCopy` (Auth/AuthFlow.swift:6); `NapCopy`/`napCopy` (Nap/NapView.swift:329); `onboardingText(_:)` and `hungarianText(AuthError)` in BoopCore (OnboardingModel.swift:85, APIErrorText.swift:24-33); `BoopTests/ConnectCopyTests.swift`, `MaiCopyTests.swift`.
- Porcelán screens are tested through pure static helpers with Swift Testing and `@testable import Boop`: e.g. `PAccountSheet.footnote`, `PCsengoSheet.hue`, `PCapturePanel.symbol` (BoopTests/KeretPorcelanTests.swift), and the switch tests (BoopTests/PorcelanSwitchTests.swift, which pass `look:` in rather than flipping the global).
- Stills: README launch args (README.md:52, 67, 112): `-porcelan YES`, `-pcSex M|F`, `-pcIcons NO`, `-pcStill YES` (animations frozen; `PorcelanStill.on`, PorcelanShell.swift:35), `-preview onboarding|shell`, `-previewStep weight|hello|connect|wizard|<else profile>` (OnboardingFlow.swift:27-34, DEBUG), `-holdLoading YES`. A new flow needs its own `-previewStep` branch.
- Accessibility: `@Environment(\.dynamicTypeSize) typeSize` with `typeSize.isAccessibilitySize` (PCChoiceTiles :308, PCSheetHead, PAccountSheet). Reduce Motion: **no shared helper**; each view reads `@Environment(\.accessibilityReduceMotion)` (PCWhenPicker :155, PCDial :24) and chooses `PCMotion.fade` or `PCMotion.component` (PCTokens.swift:192-206).

### J. Project file
- `Boop.xcodeproj/project.pbxproj` uses `objectVersion = 77` with `PBXFileSystemSynchronizedRootGroup` for Boop, BoopTests, BoopWidgets and BoopLive (lines 56-61). **New Swift files under `ios/Boop/Porcelan/<Folder>/` need no pbxproj edit.** New BoopKit files are SwiftPM sources, also automatic.
- **Purpose strings** are `INFOPLIST_KEY_*` build settings in the pbxproj, **twice** (two configurations): lines 227-231 and 254-258 — `NSCameraUsageDescription`, `NSCalendarsFullAccessUsageDescription`, `NSHealthShareUsageDescription`, `NSMicrophoneUsageDescription`, `NSSpeechRecognitionUsageDescription`. The AlarmKit text is in `Boop-Info.plist:7`. All say "A Boop…". Changing them to "Az Atlas…" edits the shared project file in both configurations and in one more plist, and it changes the live app's system dialogs for the old look too.
- `ios/Rpg/` (Rpg.xcodeproj, RpgKit and so on) is a tracked parallel copy of the same sources. A repo-wide grep returns hits in both. Edit only `Boop/` and `BoopKit/`, and I did not establish what Rpg is for.

### K. Constraints in code comments
- `mezo-r36n9.288.29` (Testadatok és célok): TDWizard `first:` skips steps already asked in onboarding; "nothing asked twice" (OnboardingFlow.swift:5, :75-77). `saveProfile` never wipes untouched fields and never saves defaults over unseen data (TDWizard.prepare guard :97-98; OnboardingModel `.failed` comment :38).
- `mezo-r36n9.381` (Auth/AuthFlow.swift:152): the sign-in screen shows `LoginExpiredNote`, "Lejárt a belépésed. Lépj be újra – minden adatod megvan.", when `session.loginExpired`. A new sign-in must keep it.
- Decision #274 (kanon.md:133): first run and sign-in wear no area hue. Kanon §2: raised = tappable, pressed-in = read-only, one hero and one coloured card per page, Atlas speaks only in the pearl. §5: no eyebrow and no subtitle in sheet heads ("szövegdiéta").
- Rutin comment: first run builds the first Rutin, and leaving goes on to the hello; the Ma card offers it again (OnboardingFlow.swift:68-69).
- No emoji and no "Mezo" in visible strings (CLAUDE.md).

### Traps for the builder
- RootView.swift and the Boop.xcodeproj project file are shared. Keep the RootView diff to the two switch cases (lines 115 and 117). Keep the old `OnboardingModel` behaviour exact when the new flag is off.
- No weight means **no kcal preview**: the server's `goalFields` throws `profileRequired` without any weight log or goal. A skippable weight needs a local fallback or a later weight step. The "base plan" screen cannot be built on the existing preview calls in that case.
- `TDWizard`, `TDActivity` and `TDTrajectory` are internal to the App target and TDWizard keeps private state. Reuse `TestadatokStore` and `tdGoalDraft` directly.
- `HealthSync` keeps no nights or days. Use `VitalsStore` or call `HealthReader` directly (60 days). `PreviewVitalsReader` gives no workouts and no sleep stages.
- `PCSheetPage` forces an X button and only fits sheets; the full-screen step page, the text field with error line and the date-of-birth picker do not exist. `PCWhenPicker` cannot be reused for a birth date.
- There is no neutral skin object: the default `pcSkin` is `.ma`, and "neutral" is a convention (white tiles, `PCHue.action`/`.neutral`). Do not inject an area skin.
- `pcFigureSex` is nil during onboarding until the profile is saved; follow OnboardingFlow's `pickedSex` pattern, otherwise the pair picture shows.
- `PreviewTransport`, `PreviewVitalsReader` and `Session.debugPreview` are `#if DEBUG` only. A release replay needs its own non-DEBUG stubs.
- KajaStore is a local @State of KajaPage, not an environment object. The "first meal today" signal needs a different source.
- `MaSectionsTests` pin the arrays of `maSections`. Add new parameters with defaults and a new `MaSection` case only where the old expectations stay identical. The CODEMAP freshness gate and a CODEMAP regeneration also apply (`node scripts/gen-codemap.mjs`).
- Splitting Health and calendar asks: keep `HealthLink.requestPermissions()` (PermissionsStep.swift:35 uses it) and add two new methods; `connected` must still flip so `syncIfStale` runs.
