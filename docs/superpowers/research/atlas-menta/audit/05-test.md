# Audit 05 - Test (body) main tab

Read-only functional audit. Paths are relative to the worktree; `ios/Boop/...` is the app target, `BoopKit/...` is `ios/BoopKit/Sources/...`. Doc anchors: `docs/features/boop-ios.md` (`doc:` + line).

## 1. Entry

- Root view: `struct TestTab: View` (`ios/Boop/Test/TestPage.swift:6`). It builds a `TestState` and hands it to the dumb view `TestPage` (`TestPage.swift:100`).
- Init (memberwise): `TestTab(onSleep: () -> Void, onWeight: () -> Void, onTestadatok: () -> Void = {})` (`TestPage.swift:7-10`).
  - `onSleep`: push the Alvás room on the Test stack. The shell does `open(.room(RoomEntry(.alvas), over: .test))` (`ios/Boop/Shell/VilagosShell.swift:95`).
  - `onWeight`: same for the Súly room, `RoomEntry(.suly)` (`VilagosShell.swift:96`).
  - `onTestadatok`: `push(.testadatok(.page))`, which mounts `TestadatokRoot` (`VilagosShell.swift:97,112-113`).
- Mount: `VilagosShell.tabPage(.test)` (`VilagosShell.swift:94-97`). It sits in the 4th `Tab` of a `TabView`, inside its own `NavigationStack(path: paths[.test])` (`VilagosShell.swift:50-62`). The nav bar is hidden, `BarFloor()` overlays the bottom, and destinations get `.vkZoomPage(p).vkPage()`.
- `ShellPage` (`VilagosShell.swift:226-232`): `.room(RoomEntry) .score .chat .testadatok(TDLayerStart) .aHeted`. Pages are pushed, never presented (doc 9, and the file header `VilagosShell.swift:5`).
- Tab id: `VKTab.test` (`BoopKit/BoopDesign/Vilagos/VKChrome.swift:4`). The shell persists the selection in `@SceneStorage("vtab")`.
- `@Environment` read by `TestTab` (`TestPage.swift:12-20`), all optional types:

| Type | Injected at | Used for |
|---|---|---|
| `TestadatokStore?` | `ios/Boop/RootView.swift:115` | Testadatok scene, nudge, wizard |
| `VitalsStore?` | `RootView.swift:126` | Health readings, today string, nights |
| `SulyStore?` | `RootView.swift:114` | weight snapshot |
| `RitmusEnvironment?` | `RootView.swift:105` | `weightTick` observer (refresh after a weigh-in) |
| `MorningStore?` | `RootView.swift:104` | today's brief (`.brief`) and `brief(for:)` for a past day |
| `HealthLink?` | `RootView.swift:103` | `userId` (nudge key) and `connectCover` |
| `RutinHub?` | `RootView.swift:116` | `startLaunch()` for the Rutin wizard cover |
| `\.openPick` | `ios/Boop/Shell/ShellView.swift:173` | opens the "+" quick sheets (`CapturePick`) |
| `\.scenePhase` | system | reload Health on foreground |

- Also in play: `\.openCapture`, `\.openDestination` (`ShellView.swift:166-171`). `\.dynamicTypeSize` is read by `TestPage`.
- Under DEBUG, `RootView.swift:222` injects `VitalsStore(reader: PreviewVitalsReader())`.

## 2. Screen inventory (top to bottom)

`TestPage.body` (`TestPage.swift:119-146`) is `ScrollView > VStack`: `hero`, then a 16 pt-padded column of `TestSceneCarousel`, `summaryCard`, an optional `TDNudgeCard`, and one `TestGroupCarousel` per `state.groups`. Bottom padding is 170 pt for the floating bar. Background is `VK.ground`.

### 2.1 Hero head (`TestPage.hero`, `TestPage.swift:162-184`)

- `VKCalendarButton(action: onCalendar)`, the title "Test" (header trait), and `dateLine`, e.g. "december 10., csütörtök" (`EdzesFulBuild.dateLine(selected)`).
- `NaploWeekStrip` (only if `week` is non-empty): Mon-Sun of the shown day, `hue: .regeneracio`, `markWords: ("Volt mérlegelés.","Nem volt mérlegelés.")`.
  - The mark per day comes from `TestWeek.days(today:selected:weighIns:)` (`TestPage.swift:352-355`). `weighIns` is `Set(suly.snapshot.logs.map { date.prefix(10) })` (`TestPage.swift:93`).
  - Day model `NaploWeekDay` (`ios/Boop/Naplo/NaploRows.swift:11`): `id yyyy-MM-dd, letter, number, isToday, isSelected, isFuture, hasEntry`. Future days are never marked.
- Panel behind it: `VKHeroPanel(tone: state.hero.tone)`. Tone is `.regeneracio` (all normal), `.terheles` (something off) or `.nodata` (loading, learning, no Health, no reading).

### 2.2 Scene carousel (`TestSceneCarousel`, `ios/Boop/Test/TestScenes.swift:61-203`)

`VKSceneCarousel(items: TestScene.allCases, height: 450, fullBleed: true)`. The order is fixed: `.sleep, .weight, .body` (`TestScenesModel.swift:4`). Each scene is a `TestSceneTile` (gradient from two hues, a blurred circle, a drawn asset `kaja-ikon-sleep|weight|target` bleeding off the corner). Each tile is tagged `.vkZoomSource(ShellPage...)`. At accessibility Dynamic Type sizes the carousel stacks vertically (`VKScene.swift:26`).

**Alvás scene** (`sleepTile`, `TestScenes.swift:85-112`), from `state.sleep`:
- Eyebrow "Alvás · tegnap éjjel".
- Big text `lastNight`, e.g. "7 ó 12 p", computed in `testSleep` (`TestData.swift:204`) from `SleepReading.lastNight` minutes. Empty state: "Nincs éjszaka".
- `times` "23:10 – 06:22" = the brief's `day.sleep.bedtime/wakeup`. It is nil unless `brief.date == today`.
- `VKStatus` chip from `TestStatus`:
  - `normal`: "Normál tartomány".
  - `worse("Rövidebb a szokásosnál")`.
  - `longer`: "Hosszabb a szokásosnál".
  - `learning(have, need)`: "Még tanulom · h/7 nap".
  - `none`: "Nincs mérés".
- `score`: "N pont" = `dailyScores(brief).first{.alvas}.percent`.
- `TestNightBars(nights: [Double?] (14 nights, minutes, oldest first, nil = gap), band: ClosedRange<Double>? (usual length), hue, light)` (`TestPage.swift:253-299`). A Canvas draws a band strip and rounded bars. The last night is lit and glows, an out-of-band bar uses the light hue, a gap is a dotted stub. Shown only if at least one night is non-nil.
- `TestActionRow` (`TestPage.swift:210-251`): "Részletek" (primary, `onSleep`) and "Rögzítés" (secondary, `onSleepLog`).

**Súly scene** (`weightTile`, `TestScenes.swift:114-157`), from `state.weight` (built by `testWeight`, `TestData.swift:217-246`):
- Eyebrow "Súly".
- `goal`: "Cél: 78 kg · fogyás|izomépítés|súlytartás", or "Rutin: <szó>" when no target. Present only with a season.
- Big `kg`, the trend weight "82,4" with unit "kg" (en dash if nil).
- `pace`: "Trend · −0,4 kg / hét", coloured by the verdict (`better` = `VK.better`, `worse` = `VK.worse`, `neutral` = `VK.ink2`). The arrow `arrow.up.right` or `arrow.down.right` comes from `paceUp`. `paceUp` is nil when |rate| < 0.05, so there is no arrow.
- `latestWhen` + `latestKg`: "Ma mérve: 81,6 kg" ("Tegnap mérve", "N napja mérve"). `latestKg` is the mean of that day's weigh-ins. `latestDelta` is "+1,3 kg a trendhez", "−…", or "pont a trenden".
- `toGoal`: flag icon plus "Még 2,1 kg a célig" or "Elérted a célt". Needs a season target and a trend. It is signed by course (cut / bulk / maintain).
- `note`: "A súlyodat most nem érem el." when Súly failed and there is no trend, or "<age> adat, nincs net" for a cached snapshot.
- `series: [Double]` (30-day trend) exists in `TestState.Weight` but is NOT drawn on the tile.
- Actions: "Részletek" (`onWeight`) and "Mérés" (`onWeightLog`).

**Testadatok scene** (`bodyTile`, `TestScenes.swift:159-202`), from `TestadatokStore` through `testBodyScene(...)` (`TestScenesModel.swift:22-34`):
- Eyebrow "Testadatok és célok".
- With data (`store.profile != nil || store.energy != nil`):
  - "Napi alap" plus big `base` kcal (`energy.baseKcal`, formatted by `tdKcal`, thin-space grouping; "–" before it exists).
  - `TDPill(goal.pill, icon: goal.trajectory.symbol)`, from `TDGoalSummary(season:)` (`ios/Boop/Testadatok/TestadatokCards.swift:9-37`).
  - `sourceLine` "Tanult alap · mai keret 2 049 kcal" ("Képlet szerint" when `baseSource != "learned"`).
  - `TDSpark` of 12-week `history.weeks[].appliedBaseKcal`, if there are at least 2 weeks.
  - `footnote`, joined by " · ": "Még nincs célod", "alvásigény 7 ó 30 p" (`store.sleep.targetMinutes` or `season.sleepNeedMin`), "N adat hiányzik" (`tdMissing(...)`), and the offline age text.
- Loading with no data: a 54 pt skeleton bar ("Betöltés"). Otherwise an intro sentence: "Itt adod meg a testadataidat, a célodat és az alvásod időpontját...".
- Primary button: `m.wizard ? onWizard : onTestadatok`. The label is "Kitöltöm lépésről lépésre" when `missing > 0`, else "Megnyitom".

### 2.3 Egészségfigyelő summary card (`summaryCard`, `TestPage.swift:189-243`)

- Eyebrow "EGÉSZSÉGFIGYELŐ", then `hero.headline` and `hero.sentence`. Logic is `testHero` (`TestData.swift:152-174`) with `bodySummaryText` (`BoopKit/BoopCore/Vitals/Body.swift:311`). Examples: "Minden a megszokott tartományban" / "9 mért érték, mind a saját szokásos sávodban."; or "Nyugalmi pulzus magasabb, HRV alacsonyabb..." with advice text.
- Dial `VKDialRing(value: normal, max: checked, word: "normál", valueText: "N/M", size: 96)`. It shows only with `hero.dial`, `(normal, checked)` from `BodySummary`. At accessibility sizes the dial goes under the words.
- `hero.off`: red capsule chips, one per off-direction item name (e.g. "Nyugalmi pulzus", "HRV"). They are hidden from VoiceOver, which reads the combined label.
- Connect button "Kapcsold össze" (hint "Megnyitja az Egészség app összekapcsolását") when `hero.connect` is true.
- States (`testHero`):
  - Loading: skeleton, headline "Betöltöm…" (`loading = true`).
  - No Health permission or unavailable: "Nem látom az Egészség adataidat", `connect = true`, `tone = .nodata`. This wins even if an older scale picture would count.
  - Learning: "Még tanulom a szokásodat" / "Egy hét mérés után látom...".
  - No fresh reading: "Ma még nincs friss mérés".

### 2.4 Nudge card (conditional, `TDNudgeCard`, `TestadatokCards.swift:53`)

- Shown when `TDNudge.shouldShow(profile:hasGoal:seasonKnown:loaded:offline:done:)` (`ios/Boop/Testadatok/TDShared.swift:67-76`). The conditions are: loaded, not offline, not yet answered, a profile exists, and either (no goal and the season read answered live) or `profile.activityLevel == nil`.
- Buttons: "Beállítom" (`onNudgeStart`: marks it done, opens the wizard) and "Most nem" (`onNudgeLater`: marks it done). "Done" is stored in `UserDefaults` under `testadatok.nudge.done.<userId>`.

### 2.5 Metric groups (`TestGroupCarousel`, `TestScenes.swift:9-31`)

Three groups from `testGroups` (`TestData.swift:248-262`). Each is a `VKSectionTitle(group.title)` plus a `VKSceneCarousel(widthFraction: 0.82)` of `VKTrendCard`. If no metric in the group has `measured`, one `VKCard` with `group.empty` is shown instead.

| id | Title | Metrics (id, icon, unit, hue) | Empty text |
|---|---|---|---|
| `comp` | Testösszetétel | `bodyFat` "Testzsír · 90 nap" (`drop.fill`, %, `VK.regen`); `leanMass` "Izomtömeg · 90 nap" (`figure.strengthtraining.traditional`, kg) | "A mérleged testzsír- és izomtömeg-mérései itt jelennek meg." |
| `heart` | Szív és légzés | `restingHr` "Nyugalmi pulzus · 30 nap" (`heart.fill`, /perc, `VK.terheles`); `hrv` "HRV · 30 nap" (`waveform.path.ecg`, ms); `respRate` "Légzésszám · 30 nap" (`lungs.fill`, /perc, `VK.alvas2`); `spo2` "Véroxigén · 30 nap" (`drop.degreesign.fill`, %) | "Az órád éjszakai mérései itt jelennek meg." |
| `other` | Erőnlét és hőmérséklet | `wristTemp` "Csuklóhőmérséklet · 30 nap" (`thermometer.medium`, °C, `VK.terheles2`); `vo2max` "VO₂max · 90 nap" (`figure.run`, ml/kg/perc) | "A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri." |

- `TestState.Metric` fields: `id, icon, title, value: String?, unit, status: TestStatus?, series: [Double?], band: ClosedRange<Double>?, hue: Color, accessibility, measured`.
- Value formatting (`TestData.swift:293-297`): resting HR, HRV, SpO2 and VO2max are integers; respiratory rate and wrist temperature use one Hungarian decimal.
- Wrist temperature is shown as a signed deviation from the typical value ("+0,1", `testSigned`); the series and band are shifted by `baseline`. While learning it is shown as measured.
- Status (`vitalMetric`, `sparseMetric`):
  - `.calibrating` gives "Még tanulom · h/7 nap". A sparse reading needs 5 earlier measurements before a usual range exists (`SparseKind.needed`); overnight values need `vitalsDaysNeeded = 7` (`BoopKit/BoopCore/Vitals/Vitals.swift:84`).
  - `.missing` gives "Ma nincs mérés".
  - A stale sparse value (`!fresh`) gives `stale("N napja mérve")`. Stale after 7 days (body fat, lean mass) or 21 days (VO2max).
  - Otherwise `verdict()`: "Normál tartomány", "A szokásosnál jobb", or "Magasabb|Alacsonyabb a szokásosnál".
- Nothing here is tappable. The cards are read-only; there is no per-metric detail page.

### 2.6 Global states

- Past day (calendar or strip): the whole page is judged for that day from data already read (see section 4).
- Offline: only the Súly note and the Testadatok footnote say so (`ageText`). Everything else reads cached data silently.
- No Health: hero connect offer, empty group cards, "Nincs éjszaka".
- No explicit page-level error or skeleton exists apart from the hero loading state and the Testadatok skeleton bar.

## 3. Interactions

| Control | Effect | Symbol to call |
|---|---|---|
| Calendar button | opens the date sheet | `calendarOpen = true` -> `VKCalendarSheet(selected:hue:.regeneracio, latest: Date()) { pick(date) }.vkSheetStyle()` (`TestPage.swift:85-91`) |
| Week-strip day | switch the day | `pick(testNoon(day))` |
| Strip swipe or VoiceOver week action (+/-1) | switch week | `pick(testNoon(NaploWeek.shift(selected, weeks: n, today: today)))`. Clamped at today. |
| Alvás scene body or "Részletek" | push Alvás room | `onSleep()` -> `open(.room(RoomEntry(.alvas), over: .test))` |
| Alvás "Rögzítés" | "+" sheet for a night by hand | `openPick(.quick(.sleep))` -> `SleepLogSheet` (`ShellView.swift:113`) |
| Súly scene body or "Részletek" | push Súly room | `onWeight()` -> `RoomEntry(.suly)` |
| Súly "Mérés" | weight sheet | `openPick(.quick(.weight))` -> `WeightSheet` |
| Testadatok body | push Testadatok page | `onTestadatok()` -> `push(.testadatok(.page))` |
| Testadatok primary button | wizard when data is missing, else the page | `wizard = true` (full-screen cover) or `onTestadatok` |
| "Kapcsold össze" | Health connect flow | `connecting = true` -> `.connectCover(link, isPresented: $connecting)` |
| Nudge "Beállítom" / "Most nem" | see 2.4 | `answerNudge()`; `wizard = true` |
| Pull-to-refresh | none on this tab | reads on appear, foreground and weightTick only |

- Wizard cover (`TestPage.swift:61-69`): if `RutinFeature.enabled` (default true, `ios/Boop/Rutin/RutinHub.swift:7`) and a `RutinHub` exist, it presents `RutinWizardCover(launch: rutin.startLaunch(), hub: rutin) { Task { await testadatok?.load() } }`. Otherwise it presents `TDWizard(store:suly:first:1,onClose:)`.
- Presenting a quick sheet: `openPick` is `ShellView.handle` (`ShellView.swift:64-86`). It sets `quick = kind` and the shell shows `.sheet(item: $quick) { quickSheet(kind).vkSheetStyle([.large]) }` (`ShellView.swift:176-178`). A hidden-area guard applies: `HiddenAreas.isHidden(pick)`.
- Tab-bar behaviour: scrolling down folds the tab bar (`.tabBarMinimizeBehavior(.onScrollDown)`, `VilagosShell.swift:67`). The "Kérdezd Boopot" accessory is hidden while a page is pushed.

## 4. Data sources

**Selection state** (all in `TestTab`): `@State pastDay: String?` (nil = today), `pastBrief: Brief?`, `calendarOpen`, `wizard`, `connecting`, `nudgeDone`.
- `today` (`TestPage.swift:93-ish`): `vitals.today` if non-empty, else `testDay(Date())`.
- `pick(_ date: Date?)`: a day >= today clears `pastDay`; a past day sets it, clears `pastBrief`, and fetches `morning.brief(for: day)` into `pastBrief` (guarded against a stale answer). The strip's selected day is `pastDay ?? today`.

**Load triggers**: `.task(id: vitals != nil) { await vitals?.load() }`, `.task(id: testadatok != nil)` (reads the nudge flag, then `testadatok.load()`), `.task(id: suly != nil) { await suly?.load() }`, `.onChange(ritmus?.weightTick) { suly.load(force: true) }`, `.onChange(scenePhase == .active) { vitals.load() }`. Nothing runs at app launch (header comment, `TestPage.swift:3`).

**`state` pipeline** (`TestPage.swift:107-118`) -> `bodyInputs(vitals:suly:brief:today:past:)` + `testLoad(vitals)` -> `testState(...)` (`TestData.swift:140-150`).

**Stores and builders:**
- `VitalsStore` (`BoopKit/BoopCore/Vitals/VitalsStore.swift`, `@MainActor @Observable`):
  - Properties: `readings: [VitalKind: VitalReading]`, `vo2: [BodyMeasurement]`, `nights: [NightMinutes]` (31 days), `today: String`, `days: [DayTotals]` (90 days), `unavailable`, `loaded` (all `private(set)`).
  - `init(reader: HealthReader?, calendar:, clock:)`.
  - `load(force: Bool = false) async`: a 10-minute throttle. On failure it keeps the old readings and sets `unavailable = true` only if nothing was ever read.
  - `readings(on: String)`: today's stored readings, or re-judged from `days` for a past day (no new Health read).
- `VitalReading` (`Vitals.swift:40`): `kind, today: Double?, series: [Double?], normal: ClosedRange?, calibrating: {have, need}?, baseline: Double?`, plus `deviation`. The usual range is the 20th-80th percentile of the earlier days.
- `SulyStore` (`BoopKit/BoopCore/Suly/SulyStore.swift`):
  - Properties: `snapshot: SulySnapshot?`, `age`, `offline`, `problem: PlanFetchError?`, `loading`.
  - Computed: `course`, `score: Int?` (pace score), `head: SulyHead`, `bmi`, `ageText`.
  - `load(force:)`: cache-first; four unstructured tasks, never `async let`.
  - `SulySnapshot`: `season: EvadOverview?`, `trend: SulyTrend?` (`ewmaSeries[{date,trendKg}]`, `latestTrendKg`, `weeklyRateKgPerWeek`, `last4wRateKgPerWeek`, `dataSufficiency`), `logs: [SulyLog{id,date,kg,note}]`, `fatPct`/`leanKg: [SulyBodySample{date,value,source}]` (90 days, read from HealthKit), `heightCm`, `fetchedAt`.
- `TestadatokStore` (`BoopKit/BoopCore/Testadatok/TestadatokStore.swift`):
  - Properties: `profile: TDProfile?`, `energy: TDDayEnergy?`, `sleep: TDSleepGoal?`, `history: TDHistory?`, `card: TDWeeklyCard?`, `explanation: TDExplanation?`, `season: EvadOverview?`, `offline`, `problem`, `loading`, `seasonKnown`, `hasGoal`, `ageText`, `today`.
  - Methods: `load()` (cache-first, 7 parallel reads), `loadCard()`, `loadExplanation()`, `usableLast28()`, `saveProfile(TDProfileEdit) throws(PlanFetchError)` (read-merge-PUT; throws `.rejected("PROFILE_INCOMPLETE")` when sex, height or birth date are missing), `baseDraft()`, `tempoPreviews(...)`, `applyGoal(_:) throws(TDGoalError)`, `days(weekStart:)`, `mark(_:complete:)`.
- `MorningStore.brief` (today) and `.brief(for: day) async throws -> Brief` (a past day). Fields used: `day.sleep.{totalMin,bedtime,wakeup}`, `date`, `dailyScores(brief)`.
- `HealthReader` protocol (`BoopKit/BoopCore/Health/HealthReader.swift:186`): `dayTotals(from:to:calendar:) -> [DayTotals]` (HR, HRV, respiratory rate, SpO2, wrist temperature, VO2max, steps, active kcal, ...), `sleepSamples(from:to:)`, `readSamples(_:from:to:)`.

**Pure builders** (all in `ios/Boop/Test/TestData.swift` unless noted):
- `bodyInputs(...)` -> `BodyInputs{vitals, sleep: SleepReading?, sparse: [SparseKind: SparseReading], weight: WeightReading}` plus `.summary: BodySummary?`.
- `sulyAsOf(_:day:)`: re-cuts the Súly snapshot to a past day (the 4-week rate is recomputed from the trend; the season is kept undated).
- `testLoad` -> `.loading | .unavailable | .ready`.
- `testHero`, `testSleep`, `testWeight`, `testGroups`, `vitalMetric`, `sparseMetric`, `verdict`.
- Formatting helpers: `testNum`, `testKg`, `testSigned`, `testAge`, `testDay`, `testNoon`.
- Core (`BoopKit/BoopCore/Vitals/Body.swift`): `sleepReading(nights:serverLastNight:today:shown:14)`, `sparseReading(kind,measurements,today)`, `weightReading(snapshot,today)` -> `WeightReading{trendKg, kgPerWeek, verdict, course, hasSeason, targetKg, series, lastWeighInDaysAgo, latestKg}`, `weightVerdict`, `bodySummary(vitals:sleep:sparse:)` -> `BodySummary{checked, normal, off: [BodyFlag], meaningful}`, `bodySummaryText`, `BodyItem.name`.
- Ma's Egészségfigyelő card reuses the same builders (`maHealthSummary`, `maHealthSub`, `TestData.swift:119-129`).

## 5. Reusable building blocks

**Presentable as-is (self-contained init):**
- `TestadatokRoot(start: TDLayerStart, onClose: () -> Void)` (`Testadatok/TestadatokPage.swift:15`). It reads `TestadatokStore`, `SulyStore`, `RutinHub`, `EvadStore` from the environment. Starts: `.page`, `.het`, `.wizard`.
- `TestadatokPage(store:suly:onClose:onHeti:onWizard:)`, `HetiTanulasPage(store:suly:onClose:)`, `TDWizard(store:suly:first:onClose:)`. Full pages, but they use the `VK*` look.
- `SulyRoom()` (no params; environment `SulyStore`, `openPick`, `closeRoom`, `openDestination`) and `AlvasRoom(brief:ctx:onLink:)` (needs `MaiContext`, mounted only through `NapView`). Reach both through the shell: `open(.room(RoomEntry(.suly|.alvas), over:))`.
- `WeightSheet(onDone: (String?) -> Void)` and `SleepLogSheet(onDone:)` (`ios/Boop/Capture/QuickSheets.swift:136,184`). Environment: `RitmusEnvironment`. Use through `openPick(.quick(.weight|.sleep))`.
- `VKCalendarSheet(selected:hue:marks:latest:onPick:)` (`BoopKit/BoopDesign/Vilagos/VKCalendar.swift:24`), `NaploWeekStrip(days:onPick:onWeek:hue:markWords:)` (`ios/Boop/Naplo/NaploRows.swift:68`), `TestNightBars(nights:band:hue:light:)`.
- `TDSpark(values:hue:)`, `TDPill(text:color:icon:)`, `TDNudgeCard(onStart:onLater:)`, `TDGoalSummary(season:)`, `TestActionRow`.

**Coupled to the current `VK*` look (restyle):** `TestPage`, `TestSceneTile` (private), `TestSceneCarousel`, `TestGroupCarousel`, `VKTrendCard`, `VKSceneCarousel`, `VKHeroPanel`, `VKGlass*`, `VKDialRing`, `VKStatus`, `VKEyebrow`, and all of `Testadatok/TD*.swift` and `Suly/SulyTabs.swift` (`VKList`, `VKStatRow`, `VKTintCard`).

**Display-ready model types (use as the data contract for a new design):**
- `TestState` (`Test/TestState.swift:7-58`):
  - `Hero{headline, sentence, dial:(normal,checked)?, off:[String], tone: VKHeroTone, connect, loading}`.
  - `Sleep{lastNight, times, score, nights:[Double?], band, status}`.
  - `Weight{kg, pace, paceColor, goal, series:[Double], lastWeighIn, paceUp, latestKg, latestWhen, latestDelta, toGoal, note}`.
  - `Metric{id, icon, title, value, unit, status, series:[Double?], band, hue, accessibility, measured}`.
  - `Group{id, title, empty, metrics}`.
  - `TestStatus{text, color, icon}` with `.normal/.better/.worse/.learning/.stale/.none`.
- `TestBodyScene{base, sourceLine, footnote, wizard, primaryLabel}` (`TestScenesModel.swift:11`).
- `TDDayEnergy{baseKcal, plannedMovementKcal, extraMovementKcal, balanceKcal, targetKcal, pendingMovementKcal, baseSource, formulaBaseKcal, baseSdKcal, baseConfidence}`.
- `TDWeek{weekStart, status, confidence, formulaBaseKcal, posteriorBaseKcal, posteriorSdKcal, appliedBaseKcal, stepKcal, usableDays, weighInDays}`, `TDWeeklyCard`, `TDExplanation`, `TDIntakeDay`.

**Sex and body-figure preference:** it exists only as `TDProfile.sex: String?`, `"M"` or `"F"` (`BoopKit/BoopCore/Testadatok/TestadatokWire.swift:12-13`). It is the biometric profile of the server, read from `TestadatokStore.profile` (nil until loaded or when no profile exists; the wizard defaults `male = p.sex != "F"`, `TDWizard.swift:94`). Editing goes through `TDEditor.sex` / `TDSexChoice` (`TestadatokSheets.swift:9,166`) and `store.saveProfile(TDProfileEdit(sex:))`. There is no separate "figure preference" field, and no male/female body illustration or muscle map in the Test tab. The only muscle graphic is `ios/Boop/Edzes/EdzesMuscleBars.swift` (the Edzés room, bars not a figure). Other profile fields: `heightCm`, `birthDate`, `bodyFatPct`, `activityLevel` (`DESK|MIXED|PHYSICAL`), `stepsPerDay`.

## 6. Sub-pages reachable from this screen

| Page | How opened |
|---|---|
| Alvás room (`AlvasRoom`: head with score dial + `VKSegments["Ma","Hét","Előzmények"]`; Ma = night card -> `SleepSheet`, 3 stats, hypnogram, icon grid, ask-Boop; Hét = deep-sleep week bars; info sheet `ScoreInfoSheet(.alvas)`; round `info.circle` button) | `onSleep` push (`open(.room(RoomEntry(.alvas), over:.test))`); content `ios/Boop/Nap/AlvasRoom.swift` (mounted through `NapView.swift:86`) |
| Súly room (`SulyRoom`, `ios/Boop/Suly/SulyRoom.swift`): hero dial = pace score; segments `Ma` / `Test` / `Napló`; "+" round button = `openPick(.quick(.weight))`; pull-to-refresh `store.load(force:true)`; info sheets `sulyRuleInfo` / `sulyBodyInfo` | `onWeight` push |
| - `SulyMa` (`Suly/SulyTabs.swift:9`): "Ami ma számít" card + "Súly rögzítése"; 3 stats (trend, goal/band, weekly rate vs plan); plan curve `VKPlanCurve` (`sulyCurve`); this week's weigh-ins; "A cél" row (-> Évad room, only when Évad is not hidden); rule row; "Kérdezd meg Boopot a súlyodról" -> `openDestination(.chat)` | segment "Ma" |
| - `SulyTest` (`SulyTabs.swift:~150`): stats testzsír / izomtömeg / BMI (`store.bmi`, needs `heightCm`); 90-day curves; "A Feelfit mérleg" note when empty; info row | segment "Test" |
| - `SulyNaplo` (`SulyTabs.swift:~235`): weigh-ins by week with weekly average (12 weeks, `sulyWeeks`) | segment "Napló" |
| Testadatok és célok page (`TestadatokPage`): hero = "Napi alapod" kcal + confidence pill + `TDBuildBar` (base + movement + balance = target) or a missing-data prompt; cards: Cél (`TDRutinOwned`, with Rutin on it points to the Rutin), Tanult alap (-> Heti tanulás), Testem (Nem / Születési dátum / Magasság / Súly + "Mérés rögzítése" -> `openPick(.quick(.weight))` / Testzsír + "Átveszem" from Health / Életmód), Alvás (anchor, need), Kaja beállítások (+ Koffein-stop, Napi ritmus), "Megnyitom a Rutint" / "Végigmegyek a beállításon" -> wizard | `onTestadatok` push; `ios/Boop/Testadatok/TestadatokPage.swift:85` |
| - Editor sheets (`TDEditSheet`, `TDEditor`: sex, birth, height, bodyFat, activity, anchor; `TDGoalSheet` (goal, tempo previews, stale-preview handling); diet and rhythm sheets) | `TDSheet` state inside the page (`TestadatokSheets.swift`) |
| Heti tanulás (`HetiTanulasPage`: week picker, day strip `TDDayStrip` with mark complete/incomplete via `store.mark`, "Miért" card, gauge, last-12-weeks chart `TDWeeksChart`, explainer) | `onHeti` -> `navigationDestination(isPresented:)` inside `TestadatokRoot`; or directly via `TestadatokRoot(start: .het)` from Ma (`push(.testadatok(.het))`) |
| Guided setup | full-screen cover: `RutinWizardCover` (Rutin on) or `TDWizard` (8 steps: welcome, basics sex+birth+height, weight+fat, lifestyle, goal, tempo, sleep anchor, summary; steps 2-4 save at their own "Tovább", 5-8 are one season change saved at step 8; `first` = 1 or 4; a new user from onboarding starts at 4) |
| Calendar sheet | `VKCalendarSheet` |
| Health connect cover | `.connectCover(link, ...)` (`ios/Boop/Connect/`) |
| Weight quick sheet | `WeightSheet` (see 7 below) |
| Sleep quick sheet | `SleepLogSheet` |

**Weight flow detail (representative data-entry):**
- `WeightSheet` (`Capture/QuickSheets.swift:136-176`), inside `VKSheetFrame(tone:.regeneracio, eyebrow:quickEyebrow, title:"Súly")`:
  - A `VKScale(label:"Súly", value:kg, step:0.1, range:30...250, ...)` finger-dragged ruler, with a typed-value fallback through `onSet` (comma accepted, clamped to 30-250).
  - `VWhenRow(title:"Melyik nap", choice:$when)` (`Capture/WhenRow.swift`).
  - A hint: "Reggel, étkezés előtt a legjobb. Egy napra a legutóbb beírt mérés számít."
  - `VKSheetFoot(title:"Rögzítem", busy:, error:)`.
- Opening value: `UserDefaults "quick.weightKg"`, else 80.
- `save()`: `ritmus.captureWeight(kg:at:)` (`RitmusEnvironment.swift:281`) rounds to 0.1, enqueues an `OutboxItem(.weightLog, date, payload: WeightLogPayload)` with `rollbackOnFailure: true`, bumps `weightTick`, and calls `sendSoon()`. It then stores `quick.weightKg`, and `onDone(whenToast("Súly 81,6 kg rögzítve", ...))` shows a toast.
  - Failure text: "Nem tudtam eltenni a telefonra - próbáld újra." If there is no `ritmus`: "Most nem tudom eltenni."
  - It is offline-first: queued on the phone and sent when the net allows.
- Refresh chain: `weightTick` -> `TestTab.onChange` -> `suly.load(force: true)` -> the Test tab, Ma and the Súly room all update. The scale's own morning weigh-in arrives through the Health sync and bumps no tick; opening the Súly room therefore reloads (`SulyRoom.swift` `.task { load(force:true) }`).
- `SleepLogSheet`: two compact `DatePicker`s (bed default 23:00, wake default 07:00), computed length (`sleepDurationHours`; the save is disabled when equal), `VKStepper` quality 1-10 (optional), `VWhenRow("Melyik reggel ébredtél")`. Payload `SleepLogPayload(date: morning, bedtime, wakeup, durationH, quality)` goes through `ritmus.captureSleep`.

## 7. Simulator preview

Launch form: `xcrun simctl launch <sim> io.mrkuhne.boop -preview shell <flags>` (`ios/README.md:42,52`). `-preview shell` makes `PreviewTransport` answer the brief, Health and Testadatok endpoints with invented data. The DEBUG preview store is `VitalsStore(reader: PreviewVitalsReader())` (`RootView.swift:222`) and `SulyPreview.store(cache:)`.

| Flag | Effect |
|---|---|
| `-vtab test` (also `ma|naplo|edzes`) | selects the Test tab (`VilagosShell.swift:204`) |
| `-previewTest default|off|empty|nohealth` | replaces `TestState` with `TestState.preview(mode)` (`TestState.swift:78`): all in range / resting HR and HRV off + short night ("Rövidebb a szokásosnál") / learning (2/7) with empty groups / no Health (connect button) |
| `-previewVitals none|calibrating|off` | steers `PreviewVitalsReader` (`Ma/PreviewVitalsReader.swift`): `none` = Health denied / no nights; `calibrating` = 4 days; `off` = resting HR +9, so the live path produces the off state. Default: 90 invented days, all in range, one night missing (day 9). |
| `-testDay yyyy-MM-dd` | opens a past day; `-testCalendar YES` opens the calendar sheet (`TestPage.swift:93-ish`) |
| `-testScroll sleep|comp|heart|other` | scrolls to a section (`TestPage.swift:136-143`; note the `sleep` id is on the scene carousel) |
| `-previewTestadatok page|wizard|het|macard|nudge|empty` | `page`, `wizard`, `het` open the Testadatok layer over Test; `nudge` shows the nudge card; `empty` = new user (with `-evadState empty`); `-tdOpen page` with `empty|nudge` opens the page; `PreviewTransport.swift:1654` serves a set-up user (178 cm, 18 %, learned base) |
| `-tdScroll body|sleep|kaja|gauge|history|explainer`, `-tdSheet goal|diet|<TDEditor raw>`, `-tdStep 1-8`, `-tdTarget kg`, `-tdWeek N`, `-tdDay N`, `-tdExplainer YES` | Testadatok page / Heti tanulás / wizard states |
| `-holdLoading YES` | keeps Testadatok in its skeleton look (`ReviewSwitch.holdLoading`, `ios/README.md:56`) |
| `-previewHome suly -sulyTab Ma|Test|Napló -sulyState full|noseason|empty|offline|error` | the Súly room on invented figures (`ios/README.md:76`; fixtures `Suly/SulyPreview.swift`) |
| `-previewRoom alvas|suly -previewRoomSub ...` / `-previewRoomTab` | opens a room pushed on the visible tab (`VilagosShell.swift:216-221`); `-previewRoomTab Ma|Hét|Előzmények` picks the Alvás segment |
| `-previewOffline YES` | offline answers (`PreviewTransport`) |
| `-previewOpen weight|sleep` | not verified for these two sheets; check `Connect/PreviewTransport.swift` / `ShellView.swift` if you need the quick sheets open on launch (uncertain) |

## 8. Traps

1. **Pages are pushed, not presented** (`VilagosShell.swift:5-6`; doc 2015). Sheets and covers hang on the shell or on the page itself (`TestTab` owns the wizard cover, calendar sheet and connect cover; the page reads the flag in `body`). Presenting from a subview that does not read the flag in its body can leave it unpresented. The same rule applies to `.connectCover` (see the `NapEmptyView` note, doc 2015).
2. **`.refreshable` leaks into every sheet below it** (doc 1976). `SulyRoom` applies `.refreshable` outside its `.sheet`; do not move a new `ScrollView` sheet under it without checking.
3. **Never use `async let` for more than a few reads** (doc 1977: ten `async let`s abort the app on Swift 6.2). `SulyStore.read` uses unstructured `Task`s; `TestadatokStore.performLoad` uses 7 `async let`s, so treat any new reads there with care.
4. **A past day is judged from what is already read**: `bodyInputs(past: true)` calls `sulyAsOf`, and `vitals.readings(on:)` re-judges from `days`. Today's brief is not valid for a past day (`pastBrief` is fetched; `times` and the score are nil until it arrives). The season target is undated.
5. **The Súly "Ma" values are not the trend**: `latestKg` is the mean of the latest weigh-in day; the trend is the headline; `delta = latest - trend`. Two weigh-ins on one day are averaged.
6. **Sleep for today = server night over Health's** (`sleepReading`, `serverLastNight` replaces Health's, including a hand-logged night). Health nights are keyed by wake day. The usual range comes from the 30 earlier nights and needs at least 7.
7. **No-Health check order**: the connect offer wins even if an older scale picture could produce a summary (`testHero` comment). Ma's summary uses `maHealthSummary` (nil unless `.ready`) so it never reads "all normal" next to a connect offer.
8. **`load()` of `VitalsStore` is throttled to 10 minutes** and keeps the last readings after a failed read. `unavailable` is true only when nothing was ever read. Foreground reload uses the same throttle.
9. **Nudge flag is per account in `UserDefaults`** (`testadatok.nudge.done.<uuid>`); `seasonKnown` must be true before "no goal" may be claimed (a failed season read must not read as "no goal"). `-previewTestadatok nudge` resets it in DEBUG.
10. **Rutin owns goal and sleep editing** when `RutinFeature.enabled` (default on): the Test-tab wizard cover becomes `RutinWizardCover`, and the Testadatok goal and sleep cards say "A Rutinban módosítod" and open the Rutin (doc 97). `TDWizard` and `TDGoalSheet` are the fallback only; keep both paths.
11. **Wizard safety**: `TDWizard.prepare()` fills from the server before any button is enabled (`filled`); it never saves placeholder defaults over unseen data (`loadFailed` blocks). `saveProfile` is read-merge-PUT; the server needs sex, height and birth date.
12. **Writes need the net** on the Testadatok page ("Megnézni lehet, módosítani csak nettel"); the weight and sleep quick logs are queued offline-first. Do not collapse these two behaviours.
13. **Carousel cards and accessibility sizes**: `VKSceneCarousel` switches to a vertical stack at accessibility Dynamic Type. The scene tile height is fixed at 450 pt, so check the largest sizes. Trend card labels are built in `vitalMetric` / `sparseMetric` (`accessibility` string); keep them in a redesign.
14. **Wrist temperature is relative** (`value - baseline`, signed, °C); do not show the raw value with the band. Sparse values older than 7 / 21 days are shown grey with their age and excluded from the summary.
15. **Zoom transition**: each scene is `.vkZoomSource(ShellPage...)` and its page `.vkZoomPage(p)`; a new card that pushes a page needs the matching source id (doc 56, 62: `BoopKit/BoopDesign/Vilagos/VKTransition.swift`).
16. **Copy rules** (CLAUDE.md): Hungarian only, no emoji, no "Mezo" in visible strings, no real personal health values in docs or fixtures (the previews use invented numbers). The chat card name for this tab is `"test"` (`openScreen`, `VilagosShell.swift:152`); the deep link `"testadatok"` pushes the page.
17. **Dead data**: `TestState.Weight.series` and `lastWeighIn` are built but not drawn on the current tile, so a new design can use them without new plumbing.

Open uncertainty: the `-previewOpen` value for the weight/sleep quick sheets, and the exact line of `today` in `TestPage.swift` (approximate where marked "ish").
