# Audit: the **Test** main tab (Body: sleep, weight, body data, health trends)

Read-only audit, 2026-12-13. Paths are relative to `ios/` unless noted. `B/` = `Boop/`, `Core/` = `BoopKit/Sources/BoopCore/`, `Kit/` = `BoopKit/Sources/BoopDesign/Vilagos/`.
Everything below was verified in code unless marked UNVERIFIED. Visible strings are Hungarian; kept verbatim where a new view must reproduce them.

## 0. One-paragraph picture

`TestTab` (stateful wrapper, owns day selection + presentation) builds one immutable `TestState` from the stores and hands it, with ~12 closures, to `TestPage` (stateless view). **A new look can replace `TestPage` + `TestSceneCarousel` + `TestGroupCarousel` and keep `TestTab` as the data/wiring layer unchanged**: all business logic (judging vs. your own usual range, pace/verdict, wording, units, empty/learning/stale states) is already computed into `TestState` before any view code runs (`B/Test/TestData.swift:110` `testState(...)`). The page has three scene tiles (Alvás, Súly, Testadatok) in a full-bleed carousel, an Egészségfigyelő summary card with dial, an optional nudge card, and three carousels of trend cards. Deep pages (Alvás room, Súly room, Testadatok, wizard, Heti tanulás) are pushed/presented by the shell, not by `TestTab`.

---

## 1. Entry & wiring

### 1.1 Construction
`B/Shell/VilagosShell.swift:94-97` (inside `tabPage(.test)`):
```swift
TestTab(onSleep:  { open(.room(RoomEntry(.alvas), over: .test)) },
        onWeight: { open(.room(RoomEntry(.suly),  over: .test)) },
        onTestadatok: { push(.testadatok(.page)) })
```
Signature `B/Test/TestPage.swift:7-11`: `let onSleep: () -> Void`, `let onWeight: () -> Void`, `var onTestadatok: () -> Void = {}`.
- `open(.room(e, over: .test))` (`VilagosShell.swift:167-176`) selects the Test tab and pushes `ShellPage.room(e)` on the Test tab's stack. `push(.testadatok(.page))` (`:181`) pushes onto the *visible* tab's stack (Test). Same page twice in a row is not stacked.
- The Test tab is one of 4 tabs `VKTab` (`ma, naplo, edzes, test`); each tab is a `NavigationStack(path:)` of `ShellPage` (`VilagosShell.swift:45-57`); visited tabs stay alive (state of `TestTab` survives tab switches). `ShellPage` (`:227`): `.room(RoomEntry) .score(ScoreKind) .chat .testadatok(TDLayerStart) .aHeted`. `ShellPage` values double as zoom-transition ids (`vkZoomSource`/`vkZoomPage`, `:55,:50`).
- Chat deep link `openScreen("test")` (`:149`) selects this tab; `openScreen("alvas"/"suly"/"testadatok")` pushes the same pages (`:150-154`). `shellPlace(for:)` (`B/Shell/HiddenAreas.swift:~75`) routes `.alvas`/`.suly` hues to `.room(e, over: .test)`.

### 1.2 Environment dependencies of `TestTab` (`B/Test/TestPage.swift:13-20,28`)
All are **optional** (`Type?`) and injected app-wide in `B/RootView.swift:106-126` (`.environment(x)`); created in `RootView.swift:245-270` (live) or the `-preview` branch (`:180-240`). They are nil until the signed-in session is ready, and reset to nil on sign-out (`RootView.swift:172`).

| Env value | Type (file:line) | Created | Use on this tab |
|---|---|---|---|
| `TestadatokStore` | `Core/Testadatok/TestadatokStore.swift:17` | `RootView.swift:253` | Testadatok scene, nudge |
| `VitalsStore` | `Core/Vitals/VitalsStore.swift:7` | `RootView.swift:270` (`HealthKitReader`), preview `PreviewVitalsReader()` `:222` | all Health readings, sleep nights, `today` |
| `SulyStore` | `Core/Suly/SulyStore.swift:35` | `RootView.swift:252` | weight, body fat, lean mass, weigh-in marks |
| `RitmusEnvironment` | `B/Ritmus/RitmusEnvironment.swift:13` | `RootView.swift:~246` | only `weightTick` (reload trigger) |
| `MorningStore` | `Core/Morning/MorningClient.swift:17` | `RootView.swift:245` | `brief` (last night times, Alvás score), `brief(for:)` for past days |
| `HealthLink` | `B/Connect/HealthLink.swift:10` | `RootView.swift:~242` | `userId` (nudge key), connect flow |
| `RutinHub` | `B/Rutin/RutinHub.swift:25` | `RootView.swift:~262` | wizard cover when `RutinFeature.enabled` |
| `\.openPick` | `B/Capture/CaptureSheet.swift:54` `(CapturePick) -> Void` | `B/Shell/ShellView.swift:173` | opens quick sheets |
| `\.scenePhase` | SwiftUI | – | reload on return to foreground |

`@State` in `TestTab`: `connecting`, `pastDay: String?`, `pastBrief: Brief?`, `calendarOpen`, `wizard`, `nudgeDone = true` (`TestPage.swift:21-30`).

### 1.3 `TestPage` init surface (`TestPage.swift:124-143`) — the contract the old view consumes
`state: TestState`, `onCalendar`, `dateLine: String`, `week: [NaploWeekDay]`, `onPickDay: (String)->Void` (id = yyyy-MM-dd), `onWeek: (Int)->Void` (−1/+1 week), `onSleep`, `onSleepLog`, `onWeight`, `onWeightLog`, `onConnect`, `testadatok: TestadatokStore?`, `showNudge: Bool`, `onTestadatok`, `onWizard`, `onNudgeStart`, `onNudgeLater`. A new view can keep exactly this signature and be dropped into `TestTab.body` (`TestPage.swift:45-53`).

---

## 2. Data sources

### 2.1 When loading happens (all in `TestTab`)
- `.task(id: vitals != nil) { await vitals?.load() }` (`:54`) — on appear / when the store appears. **Never at launch** (the tab is created lazily; doc says "reads when the tab appears and when the app comes back").
- `.onChange(of: scenePhase)` → `.active` → `vitals.load()` (`:71`). `VitalsStore.load()` is throttled to once per 600 s unless `force` (`VitalsStore.swift:34`); `inFlight` guards double calls.
- `.task(id: testadatok != nil)` (`:55-61`): reads `nudgeDone` from `UserDefaults` key `TDNudge.key(link.userId)` = `"testadatok.nudge.done.<uuid>"` (`TDShared.swift:~68`), then `await testadatok?.load()`.
- `.task(id: suly != nil) { await suly?.load() }` (`:69`) — `SulyStore.load(force:false)` reads once, and again only while `snapshot == nil && retryable` or `offline` (`SulyStore.swift:99-105`).
- `.onChange(of: ritmus?.weightTick) { suly.load(force: true) }` (`:70`) — a weigh-in was queued/arrived (`RitmusEnvironment.swift:234,281-288`).
- Brief: **not loaded by `TestTab`.** `MorningTriggers` hangs on the shell (`VilagosShell.swift:66`) and loads on appear/foreground/midnight/`sleepTick`/`checkInTick` (`B/Nap/NapView.swift:259-272`). `TestTab` just reads `morning.brief`.
- Past day: `pick()` (`:96-107`) fetches `try? await morning.brief(for: day)` into `pastBrief` (not stored in `MorningStore`); failure leaves `pastBrief = nil`.

### 2.2 `VitalsStore` (`Core/Vitals/VitalsStore.swift`, `@MainActor @Observable`)
| Property | Type | Meaning |
|---|---|---|
| `readings` | `[VitalKind: VitalReading]` | today's judged vitals (30-day window) |
| `vo2` | `[BodyMeasurement]` | VO₂max estimates, 90 days |
| `nights` | `[NightMinutes]` (`date`, `minutes`) | Health asleep minutes per wake day, 31 nights |
| `today` | `String` yyyy-MM-dd | local day readings were made for ("" before first load) |
| `days` | `[DayTotals]` | Health daily rows, 90 days (past-day judging) |
| `unavailable` | `Bool` | read failed and nothing ever read (no permission / no Health) |
| `loaded` | `Bool` | first load attempt finished |
Methods: `load(force: Bool = false) async` (`:31`), `readings(on day: String) -> [VitalKind: VitalReading]` (`:62`; today = stored, past = re-judged from `days`, no new Health read).
`VitalKind` (`Core/Vitals/Vitals.swift:6`): `restingHr, hrv, respRate, spo2, wristTemp, steps, activeKcal`; `watched` = first five. `VitalReading` (`:40`): `kind, today: Double?, series: [Double?] (30 d, oldest first, gaps nil), normal: ClosedRange<Double>? (p20–p80 of earlier days; needs 7 = vitalsDaysNeeded), calibrating: {have, need}?, baseline: Double? (median), deviation, status: VitalStatus (.inRange .better .worse .calibrating .missing)`. Overnight vitals fall back to last night's row if today's is missing (`vitalReadings`, `Vitals.swift:96-120`).

### 2.3 `SulyStore` (`Core/Suly/SulyStore.swift:35`)
`snapshot: SulySnapshot?` (`:14`: `season: EvadOverview?`, `trend: SulyTrend?`, `logs: [SulyLog]` (id,date yyyy-MM-dd,kg,note), `fatPct/leanKg: [SulyBodySample]` (Date,value,source; from Health, 90 d), `heightCm`, `fetchedAt`), `age: TimeInterval?`, `offline`, `problem: PlanFetchError?`, `loading`; computed `course: SulyCourse` (.cut/.bulk/.maintain), `score: Int?` (pace score 0–100), `head: SulyHead {headline, sentence}`, `bmi: Double?`, `ageText: String?` ("5 órás adat", only while offline). `load(force:) async`. `SulyTrend` (`Core/Suly/SulyWire.swift:12`): `ewmaSeries [{date,trendKg}]`, `latestTrendKg`, `weeklyRateKgPerWeek`, `last4wRateKgPerWeek`, `dataSufficiency "none|provisional|full"`.
Four server reads + 2 Health reads run as unstructured Tasks; success → cache `suly/snapshot`; offline → cached snapshot with age (≤14 d).

### 2.4 `TestadatokStore` (`Core/Testadatok/TestadatokStore.swift:17`)
Read on this tab: `profile: TDProfile?` (sex "M|F", heightCm, birthDate, bodyFatPct, activityLevel DESK|MIXED|PHYSICAL, stepsPerDay), `energy: TDDayEnergy?` (`baseKcal, plannedMovementKcal, extraMovementKcal, balanceKcal, targetKcal, baseSource "formula|learned", baseSdKcal, baseConfidence`), `sleep: TDSleepGoal?` (`targetMinutes, anchor WAKE|BED, anchorTime HH:mm, isSet`), `history: TDHistory?` (`weeks:[TDWeek]` → `appliedBaseKcal` sparkline), `card`, `explanation`, `season: EvadOverview?`, `offline`, `problem`, `loading`, `seasonKnown`, computed `hasGoal` (`season != nil`), `ageText`, `today`. `load() async` (`:97`) = cache first (`primeFromCache`), then 7 parallel reads, 14-day cache max-age; concurrent calls join the running task.
Other methods (used deeper): `saveProfile(_ edit: TDProfileEdit) async throws(PlanFetchError)` (`:185`), `baseDraft()`, `tempoPreviews(trajectory:targetKg:)` (`:218`), `applyGoal(_:) async throws(TDGoalError)` (`:258`), `days(weekStart:)` (`:295`), `mark(_:complete:)` (`:318`), `dismissCard()` (`:336`), `loadCard()` (`:147`), `loadExplanation()` (`:159`), `usableLast28()` (`:169`).

### 2.5 `MorningStore.brief: Brief?` (Core/Morning)
Used fields: `brief.date` (must equal selected day for sleep to apply), `brief.day.sleep: Brief.Sleep?` (`bedtime?, wakeup?: String "HH:mm"`, `totalMin: Int`, `deepMin/remMin/lightMin/awakeMin: Int?`, `hypnogram: [Segment{stage:Int, minutes:Int}]`), `dailyScores(brief)` (`Core/Scores/DailyScores.swift:42`) → `ScoreRing` with `.kind == .alvas`, `.percent`.

### 2.6 Pure derivation layer (the part a new view should NOT re-implement)
`B/Test/TestData.swift`:
- `bodyInputs(vitals:suly:brief:today:past:) -> BodyInputs` (`:17`): merges Health nights + brief night (`serverNight`, replaces Health's last night; includes hand-logged nights), sparse readings (body fat %, lean kg from Súly snapshot; VO₂max from `vitals.vo2`), vitals `readings(on: today)`, `weightReading(suly, today:)`. `past:true` first cuts the snapshot with `sulyAsOf(_,day:)` (`:35`).
- `testLoad(vitals) -> TestLoad` (`.loading` until `vitals.loaded`; `.unavailable` if `vitals.unavailable`; else `.ready`) (`:93`).
- `testState(_ inputs, load:, brief:, today:, sulyProblem:, sulyAge:) -> TestState` (`:110`) → `testHero`, `testSleep`, `testWeight`, `testGroups`.
- Helpers: `testNum` (hu_HU decimals), `testKg`, `testSigned` ("+0,1"/"−0,2"/"±0,0"), `testAge` ("ma/tegnap/N napja"), `testDay(Date)`, `testNoon(String)`.
- Core readings: `Core/Vitals/Body.swift`: `SleepReading` (`:117`: `lastNight: Int?` minutes, `nights: [Double?]` 14, `normal`, `calibrating`, `status`), `WeightReading` (`:168`), `SparseReading` (`:52`; stale after 7 d, VO₂max 21 d; usual range from ≥5 earlier measurements), `BodySummary` (`:244`: `checked, normal, off:[BodyFlag], meaningful`), `bodySummaryText` (`:311`).

---

## 3. Content inventory (on-screen order)
Root: `ScrollViewReader > ScrollView > VStack(VK.gap)` with `.padding(.bottom, 170)`, background `VK.ground` (`TestPage.swift:145-176`). Ids for scroll: `"sleep"` (carousel), `"summary"`, group ids `"comp" "heart" "other"`.

### 3.1 Hero head (`TestPage.hero`, `:180-201`) — lit panel `VKHeroPanel(tone: state.hero.tone)`
- `VKCalendarButton` (44 pt glass circle, a11y "Naptár"/"Nap választása") → `onCalendar` → sheet (§6).
- Title "Test" (`.title2` bold, header trait) + `dateLine` (`EdzesFulBuild.dateLine(selected)` e.g. „december 10., csütörtök", `EdzesFul/EdzesFulBuilder.swift:60`) — shows the *selected* day, not only today.
- `NaploWeekStrip` (`Naplo/NaploRows.swift:68`) if `week` non-empty: Mon–Sun of the selected day, hue `.regeneracio`, `markWords: ("Volt mérlegelés.","Nem volt mérlegelés.")`. Tap day → `onPickDay(id)`; swipe/VoiceOver action → `onWeek(±1)`. Future days disabled/dimmed. See §5.
- Hero tone: `.regeneracio` (all fresh values normal), `.terheles` (something off), `.nodata` (loading/unavailable/learning/no fresh) — `testHero` `TestData.swift:118-141`.

### 3.2 Scene carousel (`TestSceneCarousel`, `B/Test/TestScenes.swift:57-203`)
`VKSceneCarousel(items: TestScene.allCases (.sleep,.weight,.body), height: 450, fullBleed: true)` — one tile per screen width, paging, dots under it; **folds to a vertical stack at accessibility Dynamic Type sizes** (`Kit/VKScene.swift:26-27`). Each tile: `TestSceneTile` = gradient + blurred circle + drawn art image bleeding off the corner (`kaja-ikon-sleep` / `kaja-ikon-weight` / `kaja-ikon-target`, hidden from a11y), `vkSceneFade()`; each tile has `.vkZoomSource(ShellPage…)` (zoom into the pushed page).
Each tile = a big tappable "content" button (`.accessibilityElement(children: .combine)` + hint) + action row below.

**A. Alvás tile** (`sleepTile`, `:87-112`; hues `VK.alvas`/`VK.alvas2`) — data `state.sleep` (`TestState.Sleep`, `TestState.swift:18`):
- `VKEyebrow("Alvás · tegnap éjjel")` (static text, **also shown for a past day**).
- Big number `lastNight` "7 ó 12 p" (60 pt rounded; formatted `"\(m/60) ó \(m%60) p"`, `TestData.swift:158`) or „Nincs éjszaka".
- `times` "23:10 – 06:22" (only when `brief.date == selected day` and both bedtime & wakeup present, `TestData.swift:144-148`).
- Status pill `VKStatus(text,color,icon)` from `TestStatus`: `.normal` "Normál tartomány"; `.worse("Rövidebb a szokásosnál")`; longer "Hosszabb a szokásosnál" (grey); calibrating "Még tanulom · have/need nap"; missing/none "Nincs mérés"; nil while `.loading`. Rule: usual range = p20–p80 of the 30 nights before last night (needs 7).
- `"\(score) pont"` — the Alvás score from `dailyScores(brief)` (nil → hidden).
- `TestNightBars` (`TestPage.swift:305-348`): 14 nights as bars, usual-length band strip, last night lit with glow; missing night = dotted stub; bars outside band use `light` colour; **hidden if no night has a value**; 120 pt tall; `accessibilityHidden(true)` (no label of its own).
- Tap content → `onSleep` (Alvás room). Action row (`TestActionRow`, `TestPage.swift:269`): primary "Részletek" (arrow icon, white capsule) → `onSleep`; secondary "Rögzítés" (plus icon) → `onSleepLog` = `openPick(.quick(.sleep))` → `SleepLogSheet`.

**B. Súly tile** (`weightTile`, `:114-158`; hues `VK.terheles2`/`VK.terheles`) — data `state.weight` (`TestState.Weight`, `:26`):
- `VKEyebrow("Súly")`.
- `goal` headline: "Cél: 78 kg · fogyás|izomépítés|súlytartás" if a season with target; "Rutin: <word>" season without target; hidden without season (`testWeight` `TestData.swift:168-171`).
- Big `kg` = **trend** weight (EWMA, "82,4") + unit "kg", or "–".
- `Trend · −0,4 kg / hét` with arrow `arrow.up.right`/`arrow.down.right` (hidden if |rate|<0.05), coloured by verdict: better=`VK.better`, worse=`VK.worse`, neutral=`VK.ink2`. Rate = `last4wRateKgPerWeek ?? weeklyRateKgPerWeek`; verdict by course (cut: down = better; bulk: up = better; maintain/none: neutral; `weightVerdict` `Body.swift:159`).
- Latest weigh-in block: `"\(when): \(latestKg) kg"` ("Ma mérve"/"Tegnap mérve"/"N napja mérve"; kg = mean of the latest weigh-in *day*) + delta line "+1,3 kg a trendhez" / "−0,2 kg a trendhez" / "pont a trenden". Both hidden without a log.
- `toGoal` row (flag.checkered): "Még 2,1 kg a célig" / "Elérted a célt" (needs season + target + trend; signed by course; <0.1 = reached).
- `note`: "A súlyodat most nem érem el." (Súly problem and no trend) or "\(ageText) adat, nincs net" (offline cached).
- Tap content → `onWeight` (Súly room). Actions: "Részletek" → `onWeight`; "Mérés" → `onWeightLog` = `openPick(.quick(.weight))` → `WeightSheet`.
- **Not rendered although in state:** `Weight.series` (30-day trend), `Weight.lastWeighIn` ("ma"/"3 napja"), `pace` raw text only used in "Trend · …". No chart on this tile (owner-approved, `docs/features/boop-ios.md` .337). A new look may use `series` for a sparkline without any new data.

**C. Testadatok tile** (`bodyTile`, `:160-202`; hues `VK.regen`/`VK.alvas`) — data comes **directly from `TestadatokStore`** (not from `TestState`), via `testBodyScene(...)` (`TestScenesModel.swift:22`):
- `VKEyebrow("Testadatok és célok")`.
- If `hasData` (`profile != nil || energy != nil`): "Napi alap" + big `base` kcal (`tdKcal` NNBSP grouping, "2 183", or "–" before energy arrives) + goal pill `TDPill(goal.pill, VK.terheles, trajectory.symbol)` ("Fogyás · 78,0 kg" / "Tartás") if season; `sourceLine` "Tanult alap · mai keret 2 049 kcal" or "Képlet szerint · mai keret …" (only with `energy.targetKcal`).
- Else while `store.loading`: grey 54 pt placeholder, a11y "Betöltés". Else onboarding copy "Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet."
- `TDSpark` (90 pt) of `history.weeks.map(appliedBaseKcal)` when ≥2 weeks.
- Footnote (only with data): joined by " · ": "Még nincs célod" (no season) · "alvásigény 8 ó 0 p" (`sleep.targetMinutes ?? season.sleepNeedMin`) · "N adat hiányzik" (`tdMissing(profile:hasGoal:sleep:)`: sex/height/birthDate/activity/goal) · `store.ageText` (offline age).
- Tap content → `onTestadatok` (push Testadatok page). Bottom capsule button: label **"Kitöltöm lépésről lépésre"** → `onWizard` when `missing > 0`; else **"Megnyitom"** → `onTestadatok`.

### 3.3 Egészségfigyelő summary card (`summaryCard`, `TestPage.swift:204-253`, `VKGlassCard(padding: 20)`) — data `state.hero`
- Eyebrow "EGÉSZSÉGFIGYELŐ" (hue regeneracio light).
- Loading (`hero.loading`): `VKSkeleton` bones (`VKBone` 210×18, full×12, 160×12, shimmer), a11y = `h.sentence`.
- Else `headline` (`.title3` semibold) + `sentence`.
  - Normal: "Minden a megszokott tartományban" / "9 mért érték, mind a saját szokásos sávodban."
  - Off: "Nyugalmi pulzus magasabb, HRV alacsonyabb a szokásosnál" (up to 3 names + " és még N") / either "N / M érték a saját szokásos sávodban." or, with ≥2 strain signals clearly off (resting HR up, HRV down, breathing up, wrist temp), "Ez gyakran fáradtság, kevés alvás vagy készülő betegség jele. Pihenj többet, és figyeld a következő napokat." (`bodySummaryText` `Body.swift:311`).
  - Learning: "Még tanulom a szokásodat" / "Egy hét mérés után látom, mi a szokásos neked." Nothing fresh: "Ma még nincs friss mérés" / "Ha az óra szinkronizált, itt látod, a szokásos sávodban vagy-e." Unavailable: "Nem látom az Egészség adataidat" / "Kapcsold össze az Egészség appal, és az órád méréseit itt látod a saját szokásodhoz mérve."
- Dial `VKDialRing(value: normal, max: checked, word: "normál", hue: .regeneracio, size: 96, endLabels: false, valueText: "n/m", accessibilityName: "Egészségfigyelő")` — only when `hero.dial != nil`. HStack with Spacer; at accessibility sizes VStack with dial under text.
- Off chips (`h.off: [String]` item names; red dot + name capsule `VK.worse` 18 %), `ViewThatFits` row/column, `accessibilityHidden(true)` (names are in the combined label).
- `h.connect` → capsule button "Kapcsold össze" (44 pt min; hint "Megnyitja az Egészség app összekapcsolását") → `onConnect` → `connecting = true` → `ConnectFlow` full-screen cover.
- Whole text/dial block is one a11y element: "Egészségfigyelő. <headline>. <sentence>[ n a m értékből normál.]" (`:233`).
- What counts toward `checked/normal` (`bodySummary`, `Body.swift:258`): the 5 overnight vitals (restingHr, hrv, respRate, spo2, wristTemp) + last night's length + *fresh* body fat / lean mass / VO₂max. Same function feeds Ma's Egészségfigyelő card (`maHealthSummary`, `TestData.swift:100`) → counts match.
- **Without Health permission the connect offer wins over any old scale-based summary** (`testHero` order, `TestData.swift:120`).

### 3.4 Nudge card (`TDNudgeCard`, `B/Testadatok/TestadatokCards.swift:53`) — conditional
Shown iff `TDNudge.shouldShow(profile:hasGoal:seasonKnown:loaded:offline:done:)` (`TDShared.swift:~69`): profile loaded, not loading, not offline, not already answered, and (`!hasGoal && seasonKnown` or `profile.activityLevel == nil`). Content: Boop dot, "Pontosabb napi keret pár perc alatt", "Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél." Buttons "Beállítom" (`onNudgeStart` = `answerNudge(); wizard = true`) and "Most nem" (`onNudgeLater` = `answerNudge()` → writes UserDefaults key, `nudgeDone = true`). Transition opacity+scale 0.97. Answer is per account per phone.

### 3.5 Trend groups (`ForEach(state.groups)` → `TestGroupCarousel`, `TestScenes.swift:9-29`)
Three groups, fixed order, each `VKSectionTitle(title)` (with scroll id) then either `VKSceneCarousel(items: metrics, widthFraction: 0.82)` of `VKTrendCard`s tinted `vkTint(m.hue, 0.30)`, or — if **no metric in the group has any measured value** — one `VKCard` with `group.empty` text. A card in a group appears even when its own value is nil (shows "Nincs mérés"/"Ma nincs mérés").
`VKTrendCard(icon,title,value,unit,status:(text,color,icon)?,series:[Double?],band:ClosedRange<Double>?,hue,accessibility)` (`Kit/VKChart.swift:84`): head icon+title, big value+unit, status line, sparkline of the series with the usual-range band; chart needs >1 value; whole card is one a11y element with `accessibility` label.

| Group (id, title, empty text) | Metric id · title · icon · unit · hue | Source / rule |
|---|---|---|
| `comp` "Testösszetétel" — „A mérleged testzsír- és izomtömeg-mérései itt jelennek meg." | `bodyFat` "Testzsír · 90 nap" `drop.fill` `%` `VK.regen`; `leanMass` "Izomtömeg · 90 nap" `figure.strengthtraining.traditional` `kg` `VK.regen` | `SulySnapshot.fatPct/leanKg` (Feelfit scale via Apple Health), same-day averaged, last 90 d; value = latest, 1 decimal; status: >stale days → grey "N napja mérve" (7 d) ; calibrating "Még tanulom · have/need nap" (5 needed); else `Normál tartomány`/`A szokásosnál jobb`/`Magasabb|Alacsonyabb a szokásosnál` (fat ↑ worse, lean ↑ better) |
| `heart` "Szív és légzés" — „Az órád éjszakai mérései itt jelennek meg." | `restingHr` "Nyugalmi pulzus · 30 nap" `heart.fill` "/perc" `VK.terheles`; `hrv` "HRV · 30 nap" `waveform.path.ecg` "ms" `VK.regen`; `respRate` "Légzésszám · 30 nap" `lungs.fill` "/perc" `VK.alvas2` (1 decimal); `spo2` "Véroxigén · 30 nap" `drop.degreesign.fill` "%" `VK.alvas2` | `VitalsStore.readings(on: day)`; integer rounding except respRate; status incl. "Ma nincs mérés" (grey, `minus.circle`) |
| `other` "Erőnlét és hőmérséklet" — „A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri." | `wristTemp` "Csuklóhőmérséklet · 30 nap" `thermometer.medium` "°C" `VK.terheles2`: value = signed deviation from your median ("+0,1"), series & band shifted by the median; while learning shown as measured; `vo2max` "VO₂max · 90 nap" `figure.run` "ml/kg/perc" `VK.regen` (integer; stale after 21 d) | wrist temp polarity neutral: out of range = worse in either direction |

Per-metric a11y label e.g. "HRV, 55 ms, Normál tartomány" / "…, nincs mai adat" (`vitalMetric` `TestData.swift:235`).

---

## 4. States
| State | Trigger | What the page shows |
|---|---|---|
| Health loading | `vitals == nil` or `!vitals.loaded` | hero `loading` (skeleton, "Betöltöm…"), tone `.nodata`; sleep status nil (no pill); trend cards without status |
| No Health permission / unavailable | `vitals.unavailable` (first read failed, nothing cached) | hero „Nem látom az Egészség adataidat" + **Kapcsold össze** button; Súly + Testadatok tiles still work (server-based); body-fat/lean still from Súly snapshot |
| Learning (<7 days) | `calibrating != nil` | "Még tanulom a szokásodat"; each metric "Még tanulom · have/need nap", no band |
| No fresh reading today | ready but no verdict | "Ma még nincs friss mérés" |
| No night | `sleep == nil` / `lastNight == nil` | "Nincs éjszaka", status "Nincs mérés", no bars |
| Súly failed, no cache | `suly.problem != nil && trend nil` | note „A súlyodat most nem érem el." |
| Súly offline with cache | `suly.offline` | `ageText` → note "5 órás adat, nincs net" (only when on today; `sulyAge` is nil for past day) |
| Testadatok loading / empty / offline | `store.loading`, no data / `offline` | placeholder bar / onboarding text / footnote with age. `store.problem` is **not** shown on the tab tile (only on the page) |
| No season | `suly.snapshot.season == nil` | no goal line, no "toGoal"; Testadatok footnote "Még nincs célod"; nudge may show |
| Env store missing (signed out) | `testadatok/suly/vitals/morning == nil` | page still renders with nil-safe defaults (`state` falls back to loading hero) |
| Group with nothing measured | no metric `measured` | one quiet card with `empty` text |
| Reduce motion / a11y sizes | env | scene carousel stacks vertically (`VKSceneCarousel`), dial moves under text, button rows stack (`ViewThatFits`) |
| Feature flag `RutinFeature.enabled` (default **on**, UserDefaults `rutinEnabled`, `B/Rutin/RutinHub.swift:7-13`) | – | wizard cover = `RutinWizardCover(launch: rutin.startLaunch(), hub:) { reload testadatok }` instead of `TDWizard` (`TestPage.swift:62-68`) |
| Hidden areas | `HiddenAreas` (`B/Shell/HiddenAreas.swift:12`) | Évad, Pénz, Levél, Energia(Pulzus), Forma, Kapacitás, Emlékeztetők hidden; Test tab itself not hidden. In rooms reached from Test: Alvás room hides its „Pulzus" icon; Súly room's goal row shows „Nincs évad" and goes nowhere |
| Offline | – | Test tab has **no** banner of its own; only the Súly note and Testadatok footnote reflect age. Vitals are on-device. |

---

## 5. Date handling
- Selected day: `pastDay ?? today`; `today = vitals.today` if non-empty else `testDay(Date())` (`TestPage.swift:90`). Day strings are `yyyy-MM-dd` in device zone.
- Components: `VKCalendarButton` + `VKCalendarSheet` (`Kit/VKCalendar.swift:24`: month grid, Mon-first, Hungarian letters, "Ma" jump) and `NaploWeekStrip` (week). `NaploWeekDay` (`Naplo/NaploRows.swift:11`): `id, letter, number, isToday, isSelected, isFuture, hasEntry`. Built by `TestWeek.days(today:selected:weighIns:)` (`TestPage.swift:352`) → `NaploWeek.days`; `weighIns = Set(suly.snapshot.logs.map { $0.date.prefix(10) })`. Mark under a day = weigh-in that day (only `day <= today`). `NaploWeek.shift(_,weeks:today:)` clamps to today.
- **The calendar sheet is created without `marks:`** (`TestPage.swift:74`: `VKCalendarSheet(selected:hue:latest:)`) → no weigh-in dots in the month calendar, only in the strip.
- `pick(_ date: Date?)` (`:96`): today or later → `pastDay = nil` (live); a past day → `pastDay = day`, `pastBrief = nil`, async `morning.brief(for:)` (ignored if the user already moved on). Guard `next != pastDay`.
- What a past day changes (all from already-read data, no new Health read): vitals via `vitals.readings(on:)` (judged against the 30 days before it); Súly via `sulyAsOf` (trend/logs/fat/lean up to that day; trend = that day's EWMA; rate from EWMA 28 d earlier; the season is not dated so stays); sleep length from Health nights for that wake day, **times and score only when `pastBrief` has arrived and `pastBrief.date == day`**; `sulyAge` note suppressed; Testadatok tile and nudge are **not day-dependent**; Alvás/Súly rooms opened from a past day still open **today's** room (the callbacks carry no day).
- Eyebrow "Alvás · tegnap éjjel" and the weight "Ma mérve" wording are not date-aware beyond `testAge` (relative to the selected day via `lastWeighInDaysAgo` computed against `today = selected`).
- Midnight/day change: `vitals.today` only updates on the next `vitals.load()` (≥10 min throttle, foreground). UNVERIFIED whether a tab left open past midnight refreshes before the next foreground event.

---

## 6. Reachable routes
| Route | View · file | Presentation | Inputs / how opened |
|---|---|---|---|
| Alvás room | `AlvasRoom` `B/Nap/AlvasRoom.swift:10`, hosted by `NapView(initialRoom: .alvas, onHome: pop)` → `MaiView` drill → `AlvasRoom(brief:ctx:onLink:)` (`B/Nap/NapView.swift:86`; `VilagosShell.swift:133-138`) | pushed `ShellPage.room(RoomEntry(.alvas))` on Test's stack, zoom from the Alvás tile, `.vkPage()`, env `closeRoom=pop`, `roomEntry`, `nkFloatingPlus` + `VKFloatingPlus` overlay | `onSleep` (tile body or "Részletek"); chat `openScreen("alvas")`. Shows brief-based screens only if `napScreen` = `.mai` (needs `morning.brief`; else Nap loading/problem/empty page) |
| Súly room | `SulyRoom` `B/Suly/SulyRoom.swift:7` via the same `NapView(initialRoom: .suly)` (`NapView.swift:81`) | same push | `onWeight`; chat `openScreen("suly")` |
| Testadatok page | `TestadatokRoot(start: .page, onClose: pop)` → `TestadatokPage` `B/Testadatok/TestadatokPage.swift:15,70` | pushed `ShellPage.testadatok(.page)`, zoom from the body tile | `onTestadatok`, body tile; chat `openScreen("testadatok")`. `TDLayerStart` = `.page .het .wizard` (`:9`) |
| Heti tanulás | `HetiTanulasPage(store:suly:onClose:)` `B/Testadatok/HetiTanulasPage.swift:10` | `navigationDestination(isPresented:)` inside `TestadatokRoot`, or directly as `.testadatok(.het)` from Ma's Monday card / A heted | "Tanult alap" card on Testadatok page |
| Setup wizard | `TDWizard(store:suly:first:1,onClose:)` `B/Testadatok/TDWizard.swift:11` (or `RutinWizardCover`) | `fullScreenCover` on `TestTab` (`wizard`) and on `TestadatokRoot` | body tile "Kitöltöm lépésről lépésre", nudge "Beállítom"; Testadatok page buttons |
| Calendar | `VKCalendarSheet` | `.sheet` + `.vkSheetStyle()` | `VKCalendarButton` |
| Connect Health | `ConnectFlow(link:showsBack:)` via `.connectCover(link,isPresented:)` (`B/Connect/ConnectCard.swift:52`) | `fullScreenCover` | "Kapcsold össze" |
| Weight entry | `WeightSheet(onDone:)` `B/Capture/QuickSheets.swift:136` | shell-level sheet (`ShellView.quickSheet`, `ShellView.swift:98-114`) via `openPick(.quick(.weight))` | "Mérés" button; Súly room "+" ; Testadatok "Mérés rögzítése" |
| Sleep entry | `SleepLogSheet(onDone:)` `QuickSheets.swift:184` | same, `.quick(.sleep)` | "Rögzítés" |
| Sleep detail sheet | `SleepSheet(brief:)` `B/Nap/SleepSheet.swift:44` in `DetailSheetView` | sheet with medium/large detents from `NapView` (`DetailSheet.sleep`) | Alvás room "Az éjszaka részletei" (`onLink(.sleep)`); Boop-mondja phrases |
| Pulse sheet | `PulseSheet` `B/Nap/PulseSheet.swift` | same | `DetailSheet.pulse` (Alvás room opens `ctx.drill(.pulzus)` instead, hidden) |
| Score info | `ScoreInfoSheet(kind: .alvas)` | `.sheet` from Alvás room "i" | info button |
| Chat | `BoopTabView` | `openDestination(.chat)` → pushed | "Kérdezd meg Boopot …" rows in rooms |
| Evad/Rutin | `openDestination(.room(RoomEntry(.evad, tab:"Terv")))` | hidden → nothing opens | Súly room goal row |
The Test tab itself has no navigation of its own: it only calls its three closures + `openPick`.

### 6.1 Deep pages in short
- **Alvás room** (`AlvasRoom`): lit head (`VKPageHead("Alvás", line:"Tegnap éjjel")`, `VKDialRing` 190 pt with the Alvás score, headline+sentence from `maiCopy(brief,.alvas)`), segments **Ma · Hét · Előzmények**. *Ma*: night card (headline, `nightSub`, button `DrillText.sleepDetail` → `SleepSheet`), `VKStatRow` (alvás h:m, mély alvás p with trend vs week, nyugalmi pulzus bpm = `brief.day.restingHrWeek.last`), hypnogram card `VKHypnogram(segments:)` 110 pt with bed/wake times (only if `!hypnogram.isEmpty`, else a note in "Mit tehetsz"), `VKIconGrid` (Lefekvés reminder toggle `ctx.toggleReminder`, Előzmények, Pulzus (hidden), Mi hat rá), `VKAskRow`. *Hét*: `VKWeekBars` 7-day deep sleep (`brief.day.deepSleepWeek`), week numbers (avg / best / today), observations list (`brief.day.observations`), ask. *Előzmények*: `VKDayList` of `drillDays(.alvas, brief)`. Below all: "Mit tehetsz" `PathBuilder.steps(for:.alvas…)` timeline incl. bedtime reminder switch (`BedtimeReminder` in `MaiContext.reminder`, `Nap/MaiPath.swift:17`). Back via `closeRoom ?? dismiss`, `RoomSwipeBack`.
- **Súly room** (`SulyRoom` + `SulyMa/SulyTest/SulyNaplo` in `B/Suly/SulyTabs.swift`): head dial = `store.score` (pace), headline/sentence = `store.head`; segments **Ma · Test · Napló** (`@SceneStorage("suly.tab")`); toolbar "+" (a11y "Súly rögzítése") → `openPick(.quick(.weight))`; `.refreshable` + `.task { load(force:true) }` (re-reads on every open); sheet `VKSheetFrame` for `SulyInfo`. *Ma*: highlight card ("Ma 81,6 kg — a trend 82,4." / "A héten még nem mértél" / "Ma még nem mértél"; button „Súly rögzítése"), `VKStatRow` (trend kg, goal/band, weekly rate vs plan), `VKPlanCurve` weight line with target and "now" marker (`sulyCurve(season,trend:)`; "Két mérés után megjelenik a trended vonala." otherwise) + stats (eddig lement/feljött, van még hátra, hány hét), week's weigh-ins `VKList`, goal row, rule-info row. *Test*: `VKStatRow` testzsír % / izomtömeg kg / BMI, 90-day `VKPlanCurve` lines, Feelfit note. *Napló*: weeks of weigh-ins (`sulyWeeks(logs,…,weeks:12)`) with weekly averages.

---

## 7. Existing subviews to embed or restyle
| Name | File:line | Inputs | Notes |
|---|---|---|---|
| `TestNightBars` | `B/Test/TestPage.swift:305` | `nights:[Double?]` (14, minutes), `band:ClosedRange<Double>?`, `hue`, `light` | Canvas, pure; fixed frame by caller; a11y hidden |
| `VKTrendCard` | `Kit/VKChart.swift:84` | see §3.5 | embed as-is; glow line chart inside |
| `VKDialRing` | `Kit/VKDialRing.swift:71` | `value:Double?, max:100, word:String?, hue:VKHue, band:, state:VKDialState(.normal/.nodata/.learning), size, endLabels, valueText, accessibilityName, over, followsTouch` | the app's one dial |
| `VKSceneCarousel` | `Kit/VKScene.swift:8` | `items: [Identifiable], widthFraction, height, fullBleed, page` | a11y-size stack fold built in |
| `NaploWeekStrip` | `B/Naplo/NaploRows.swift:68` | `days, onPick, onWeek, hue: VKHue, markWords` | restylable through `hue`/words only |
| `VKCalendarSheet` / `VKCalendarButton` | `Kit/VKCalendar.swift:24/5` | `selected: Date, hue: VKHue, marks: Set<String>, latest: Date?, onPick` | can pass `marks:` (currently unused here) |
| `VKHypnogram` / `VKHypnogramLegend` | `Kit/VKArea.swift:97`; `SleepSheet.swift:94` | `segments:[(stage:Int, minutes:Double)]` | the **sleep stage chart**; stage index 0–3 rows (lower = deeper) |
| `sleepLegend(deep:rem:light:awake:hypnogram:)` | `B/Nap/SleepSheet.swift:17` | minutes + segments → `[SleepLegendRow{stage,label,time,share}]` | stage legend logic |
| `VKWeekBars` | `Kit/VKArea.swift:39` | `values:[Double?], labels, unit, hue, average` | 7-day deep sleep |
| `VKPlanCurve` | `Kit/VKArea.swift:425` | `values:[Double], labels:[String], hue, target:Double?, now:Int?, planAfterNow:Bool` | weight curve/line (Súly room); `sulyCurve(season,trend:)` (`Core/Suly/SulyRows.swift:77`) builds its inputs |
| `VKStatRow`/`VKStat` | `Kit/VKArea.swift:184/152` | `[VKStat(value:unit:label:trend:hot:upIsGood:)], hue` | |
| `TDSpark`, `TDBuildBar`, `TDCourse`, `TDNightBar`, `TDPill`, `TDRow`, `TDLevelBars`, `TDRuler` | `B/Testadatok/TDShared.swift:263,…` ; `TestadatokPage.swift` (`TDBuildBar`) | values/Ints | Testadatok drawings (kcal build bar, goal course bar, sleep window bar, weight ruler) |
| `TestActionRow` | `TestPage.swift:269` | `primary,onPrimary,secondary,onSecondary` | two-pill row |
| `VKHeroPanel(tone:)`, `VKGlassCard`, `VKStatus`, `VKEyebrow`, `VKSectionTitle`, `VKSkeleton/VKBone/.vkShimmer()` | Kit | | |
| `TestState` + `testState(...)` | `B/Test/TestState.swift:7`, `TestData.swift:110` | | **the best seam**: a new view takes `TestState` and nothing else |
No body-figure (silhouette) drawing exists on the Test tab or its rooms (UNVERIFIED across the whole app; none found under `B/Test`, `B/Suly`, `B/Testadatok`, `B/Nap/AlvasRoom.swift`). The Edzés tab has `NKBodyMap` (muscle heat), unrelated.

---

## 8. DEBUG preview flags (launch arguments, `#if DEBUG` only)
- App/shell: `-preview shell` (fixture client; stores built with preview transports, `RootView.swift:180-240`), `-vtab test` opens the tab (`VilagosShell.swift:200`), `-previewRoom alvas|suly` pushes the room, `-previewRoomSub`, `-previewRoomTab <seg>` (Alvás room segment), `-sulyTab Test|Napló`, `-sulyState full|noseason|empty|offline|error` (`B/Suly/SulyPreview.swift:14`), `-previewSheet sleep|heart|day` (+`-previewDetent large`), `-previewVitals none|calibrating|off` and default (real-data path with `PreviewVitalsReader`: 30 nights + VO₂max rows), `-holdLoading YES` (`B/ReviewSwitch.swift`: Testadatok stays in first-load; Ma/Kaja too).
- Test tab: `-previewTest default|off|empty|nohealth` returns a **static** `TestState.preview(mode)` and bypasses all stores (`TestPage.swift:111`, `TestState.swift:78-149`): default = all normal, 9 values, 82,4 kg, 7 ó 12 p; `off` = resting HR/HRV off + short night + "fáradtság" sentence; `empty` = learning; `nohealth` = connect offer + "A súlyodat most nem érem el." `-testDay yyyy-MM-dd` (open a past day), `-testCalendar YES` (calendar sheet), `-testScroll sleep|summary|comp|heart|other` (scrolls after 900 ms).
- Testadatok: `-previewTestadatok page|wizard|het|macard|empty|nudge` (+`-tdOpen page`, `-evadState empty`), `-tdStep N`, `-tdTarget`, `-tdScroll body|sleep|kaja|gauge|history|explainer`, `-tdSheet goal|sex|birth|height|bodyFat|activity|anchor|diet`, `-tdWeek N`, `-tdDay N`, `-tdExplainer YES`. `PreviewTransport` answers all Testadatok endpoints.
- Preview data: `TestState.preview` (static) and `PreviewVitalsReader`, `SulyPreviewTransport` (invented 56-day weigh-ins, trend 84,1 kg, −0,336 kg/week, season 84,1→82) , `EvadPreviewFixtures`. Tests: `BoopTests/TestTabTests.swift`, `TestScenesModelTests.swift`, `TestWeekTests.swift`, `TestadatokPathTests.swift`; `BoopKitTests` `VitalsBodyTests`, `VitalsTests`, `TestadatokLogicTests`, `TestadatokStoreTests`.

---

## 9. Accessibility already present (keep)
- Title "Test" has `.isHeader`; dateLine plain text. Calendar button label "Naptár", hint "Nap választása".
- Week strip: each day reads "<letter> <n>. Ma. Volt mérlegelés./Nem volt mérlegelés./Még nem jött el."; swipe-week has VoiceOver actions (`onWeek`).
- Scene carousel: each page `.accessibilityElement(children: .contain)` label "i. / n"; dots hidden; fold to stack at accessibility sizes.
- Scene tiles: content button `.combine` + hints "Megnyitja az éjszaka részleteit" / "Megnyitja a Súly részleteit" / "Megnyitja a testadatokat és a célokat"; art images hidden; night-bars hidden (the text carries the facts); arrows/flag icons hidden; "Betöltés" label on the Testadatok placeholder; wizard button hint "Elindítja a vezetett beállítást".
- Summary card: one combined label (headline+sentence+"n a m értékből normál"), dial `accessibilityName "Egészségfigyelő"`, chips hidden, connect button hint.
- Trend cards: single element with the composed sentence ("HRV, 55 ms, Normál tartomány").
- Dynamic Type: 60 pt number `minimumScaleFactor 0.6`/`lineLimit 1`; `ViewThatFits` for button rows and chips; dial moves under text at accessibility sizes; `VKCalendarButton` capped `.xxLarge`; touch targets ≥44 pt (connect button, TestActionRow min 50, wizard button 46).
- Status is never colour-only: every `TestStatus` has a text and an SF glyph.
- Reduce Motion handled inside `VKSceneCarousel`, `VKSkeleton`, wizard transitions.
- Rooms: dial labels ("Alvás pontszám: 86 a százból" / "nincs mai adat"; "Ütem: …"), hypnogram label "Alvásszakaszok", toolbar buttons labelled, observations combined.

---

## 10. Traps / non-obvious behaviour
1. **Two data worlds on one screen.** Sleep length, vitals, VO₂max come from on-device Apple Health (`VitalsStore`, works offline, needs permission); weight/trend/season come from the server via `SulyStore` (cache-first, 14 d); body fat/lean come from Health but through `SulyStore.snapshot` (so a failed Súly read empties the "Testösszetétel" group too); Testadatok tile from `TestadatokStore`; last-night **times and the Alvás score** only from the Morning brief.
2. **Brief is app-wide, not tab-loaded.** If `morning.brief` is nil (still loading/failed) the sleep tile has no times/score but still shows Health's length. A hand-logged night (`SleepLogSheet`) appears in the Test tile only after the brief reloads (`sleepTick` handled in `MorningTriggers`, `NapView.swift:267`); weight logs reload Súly via `weightTick`. Do not add your own reload for these; do keep `suly.load(force:true)` on `weightTick`.
3. **Past day ≠ full history.** Only vitals/Súly/sleep-length re-judge; times+score need `pastBrief` (async, may stay nil); the Testadatok tile, nudge, and the *rooms opened from the tiles* are always "now". `pick` ignores an `Optional` equal to the current selection; a stale `pastBrief` task is dropped by the `pastDay == next` check.
4. **Hero precedence:** a computed summary is used only when `load != .unavailable` (`TestData.swift:120`), so the connect offer beats any older scale-based summary. Ma's card uses `maHealthSummary` (nil unless `.ready`).
5. **`testDay(Date())` vs `vitals.today`:** `today` prefers the store's day; `pick` compares against `testDay(Date())`. They differ only around midnight before the next read.
6. **Sparse "fresh" rule:** body fat/lean/VO₂max older than 7/21 days stay visible as grey "N napja mérve" but are excluded from the dial count.
7. **Wrist temperature unit semantics:** the card value is a *signed deviation* ("+0,1 °C"), while `series`/`band` are shifted by the median; only when `baseline` exists. A new chart must use the shifted series/band as given.
8. **Optional environment stores** are `nil` in previews and sign-out; every read in `TestTab`/`TestadatokPage` is nil-safe, and `TestadatokRoot` shows an error line if `TestadatokStore` is nil. A new view must stay nil-safe.
9. **`vkZoomSource` ids** are `ShellPage` values (`.room(RoomEntry(.alvas))`, `.room(RoomEntry(.suly))`, `.testadatok(.page)`); a new tile must use the same ids or the zoom transition silently degrades to a plain push (`TestScenes.swift:71-73`). The three `onXxx` closures push via the shell; pushes are only valid inside the tab's `NavigationStack` (`navigationDestination` outside a stack does nothing).
10. **Page-level presentations:** `fullScreenCover`/`sheet` are attached on `TestTab`, not on `TestPage`/subviews; presenting from inside a carousel item or a `ScrollView` child has broken presentations before (boop-ios.md §9). Keep them on `TestTab`.
11. **Rooms depend on `NapView`'s state machine** (`napScreen`, `NapView.swift:284`): Alvás and Súly rooms render only when the brief exists; otherwise the user sees Nap's loading/problem/empty page (and Súly's `.task` reload never runs). `SulyRoom` re-reads (`force: true`) every time it opens and has pull-to-refresh.
12. **Wizard ownership:** with `RutinFeature.enabled` (default on) goal/sleep live in the Rutin; `TDWizard` is the fallback. The Testadatok page then shows Cél/Alvás read-only with "A Rutinban módosítod". Keep both branches (`TestPage.swift:62-68`, `TestadatokPage.swift:~40-45`).
13. **Data-entry safety:** `WeightSheet` (range 30–250 kg, step 0.1, default last typed `quick.weightKg` else 80) queues via `ritmus.captureWeight(kg:at:)` (`RitmusEnvironment.swift:281`, outbox `weightLog`, rounded to 0.1, `weightTick += 1`, sends at once if online) — offline-safe. Testadatok edits (`saveProfile`, `applyGoal`, `mark`) **need the net** and never half-apply.
14. `TestState.Weight.series` and `.lastWeighIn` are computed but unused by the current tiles; `TestState.Hero.off` names are shown as chips but are `accessibilityHidden`.
15. Strings are Hungarian business language; no emoji, never "Mezo" in visible text (project rule).

---

## 11. Representative flows (step by step)

### 11.1 Logging a weight (from the Test tab)
1. Súly tile → "Mérés" (`TestActionRow` secondary) → `TestTab` closure `openPick(.quick(.weight))` (`TestPage.swift:50`).
2. `ShellView.handle(.quick(.weight), afterSheet:false)` (`ShellView.swift:64-85`) sets `quick = .weight` (guard `HiddenAreas.isHidden` → false) → `quickSheet(.weight)` → `WeightSheet(onDone:)` presented as a sheet (`ShellView.swift:98-114`).
3. Sheet (`QuickSheets.swift:136-179`): `VKScale` (label "Súly", step 0.1, range 30–250, hue `VK.regen2`, typed entry accepts "," or "."), `VWhenRow("Melyik nap")` (`WhenChoice`: today/yesterday/…; `whenResolved(when, now:, calendar:)`), hint "Reggel, étkezés előtt a legjobb. Egy napra a legutóbb beírt mérés számít."; foot `VKSheetFoot("Rögzítem")`.
4. Save → `ritmus.captureWeight(kg:at:)`: day string, rounds to 0.1, `outbox.enqueue(.weightLog …, rollbackOnFailure: true)`, `weightTick += 1`, `sendSoon()`. Then `UserDefaults quick.weightKg = kg`, `onDone(toast "Súly 81,6 rögzítve" + day word)`; the shell closes the sheet and shows the toast. Errors: "Most nem tudom eltenni." (no `ritmus`) / "Nem tudtam eltenni a telefonra — próbáld újra."
5. `weightTick` change → `TestTab.onChange` → `suly.load(force: true)` → `snapshot` replaced → `weighIns` set gains the day (strip mark), tile numbers refresh. Offline: item waits in the outbox; trend updates after it is sent.

### 11.2 Testadatok setup wizard (`TDWizard`, `B/Testadatok/TDWizard.swift`; 8 steps, `TDWizardPath`)
Entry: body-tile wizard button / nudge "Beállítom" / Testadatok "Végigmegyek a beállításon". Pre-fill (`prepare`, `:94`): store profile (if none, `store.load()`; if still nil → `loadFailed`, **no step can save**), weight from `season.weight.trendKg` then Súly trend/last log, body fat from profile or Health (≤30 d), activity, goal draft (trajectory/target/tempo), sleep anchor.
1 Üdv ("Kezdjük") · 2 Alapadatok (sex Férfi/Nő, birth date picker, height ruler 120–230; "Tovább" saves via `saveProfile`) · 3 Mai súly és testzsír (ruler 30–250; button "Rögzítem és tovább" → `ritmus.captureWeight(kg:at: Date())` if changed, optional body-fat toggle + stepper 4–50 %, "Átveszem" from Health; then `saveProfile`) · 4 Életmód (`TDActivity` Ülő/Vegyes/Fizikai, `saveProfile`) · 5 Cél (`TDGoalPicker`: Fogyás/Tartás/Tömegnövelés + target kg) · 6 Tempó (`TDTempoCards`, three previews via `tempoPreviews`; disabled if "aggressive"; skipped for Tartás) · 7 Alvás (`TDAnchorPicker` wake/bed time + need) · 8 Összegzés (new daily kcal from preview, editable rows jump back, "Mentés" → `applyGoal { tdGoalDraft(...) }`; `.stale` → recomputed with message; success overlay "Megvan!" 2.2 s then close). Steps 2–4 persist as you go; 5–7 only on Mentés. Close "Kilépek" (X) any time. Onboarding enters at step 4 (`first: 4`).

---

## 12. API cheat-sheet for a new view (everything it needs)
```swift
// Build exactly as TestTab does (B/Test/TestPage.swift:109-119):
let inputs = bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: brief, today: day, past: pastDay != nil) // @MainActor
let state  = testState(inputs, load: testLoad(vitals), brief: brief, today: day,
                       sulyProblem: suly?.problem != nil, sulyAge: pastDay == nil ? suly?.ageText : nil)   // TestState
// Day + week:
EdzesFulBuild.dateLine(_ ymd: String) -> String
TestWeek.days(today: String, selected: String, weighIns: Set<String>) -> [NaploWeekDay]
NaploWeek.shift(_ day: String, weeks: Int, today: String) -> String
// Actions available to the view:
onSleep()/onWeight()/onTestadatok()        // shell pushes (Alvás room / Súly room / Testadatok page)
openPick(.quick(.sleep)) / openPick(.quick(.weight))   // @Environment(\.openPick): (CapturePick) -> Void
connecting = true  (→ .connectCover(link, isPresented:))     // Health connect
wizard = true      (→ TDWizard or RutinWizardCover)           // setup
testadatok.profile/energy/sleep/season/history/ageText/loading/hasGoal   // Testadatok scene
tdMissing(profile:hasGoal:sleep:) -> [TDMissing];  TDGoalSummary(season:)  // goal pill / missing count
testBodyScene(baseKcal:targetKcal:learned:hasGoal:missing:needMin:ageText:) -> TestBodyScene // base, sourceLine, footnote, wizard, primaryLabel
TDNudge.shouldShow(...) ; answerNudge() writes UserDefaults TDNudge.key(link.userId)
```
`TestState` field summary (`B/Test/TestState.swift:7-60`): `hero{headline,sentence,dial:(normal,checked)?,off:[String],tone:VKHeroTone,connect,loading}`, `sleep{lastNight?,times?,score?,nights:[Double?],band?,status:TestStatus?}`, `weight{kg?,pace?,paceColor,goal?,series:[Double],lastWeighIn?,paceUp?,latestKg?,latestWhen?,latestDelta?,toGoal?,note?}`, `groups:[Group{id,title,empty,metrics:[Metric{id,icon,title,value?,unit,status?,series:[Double?],band?,hue,accessibility,measured}]}]`, `TestStatus{text,color,icon}`.
Not available from `TestState` and therefore needing direct store access: Testadatok tile values; the nudge; `suly.snapshot.logs` for a richer weight chart (`WeightReading.series` is the only 30-day series exposed); sleep stages for the room (`morning.brief.day.sleep.hypnogram`, only for the brief's day).
