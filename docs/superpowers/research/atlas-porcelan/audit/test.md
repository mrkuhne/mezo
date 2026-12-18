# Functional audit — Test tab (body data, weight, Testadatok)

Scope: `ios/Boop/Test/**` and everything it opens. All paths relative to repo root; `ios/Boop` = app target, `ios/BoopKit/Sources/{BoopCore,BoopDesign}` = packages.
Facts the redesign must know up front:
- There is **no body-map / body-figure on the Test tab or its pages**. `NKBodyMap` (`ios/BoopKit/Sources/BoopDesign/Napkelte/BodyMap.swift:92`) is used only by Edzés pages (Edzes/, Sport/, napi mozgás). Geometry is **male only** (`scripts/gen-body-geometry-swift.mjs:12-13` reads `MaleFrontPaths/MaleBackPaths`; output `BoopDesign/Napkelte/BodyGeometry.gen.swift`, `NKBodyView{front,back}`). **No male/female variants exist.** 
- The user's sex is known as `TDProfile.sex: String?` (`"M"` | `"F"`, `BoopCore/Testadatok/TestadatokWire.swift:11-13`), read from `TestadatokStore.profile` (`store.profile?.sex`). Nothing currently feeds it to a figure. `sex == nil` = not set (UI treats `!= "F"` as male in editors: `TestadatokSheets.swift:62`, `TDWizard.swift:100`).
- **No measurements (circumference) feature, no separate "trends" page, no weigh-in history page outside the Súly room Napló tab.** "Trends" = trend cards on the Test page + the Súly room (Ma/Test/Napló).

---
## 1. Host contract

### Host
`ios/Boop/Shell/VilagosShell.swift:94-97` (tab `.test` in `tabPage(_:)`):
```swift
TestTab(onSleep: { open(.room(RoomEntry(.alvas), over: .test)) },
        onWeight: { open(.room(RoomEntry(.suly), over: .test)) },
        onTestadatok: { push(.testadatok(.page)) })
```
The tab sits in a `NavigationStack(path: path(t))` per tab (`VilagosShell.swift:55-66`); `.toolbar(.hidden, for: .navigationBar)`; destinations rendered by `shellPage(_:)` (`:104-124`) with `.vkZoomPage(p).vkPage()`. `ShellPage` (`:229-235`): `.room(RoomEntry) .score(ScoreKind) .chat .testadatok(TDLayerStart) .aHeted`. `open(.room(e, over:.test))` selects Test tab and pushes `.room(e)` on its stack (`:152-160`). Zoom namespace `@Namespace zoom` via `.vkZoomScope(zoom)`.

### Page signatures
`ios/Boop/Test/TestPage.swift:6-15` — the stateful host (reads stores, builds state):
```swift
struct TestTab: View {
    let onSleep: () -> Void
    let onWeight: () -> Void
    var onTestadatok: () -> Void = {}
```
Environment it reads (all optional, injected app-wide in `ios/Boop/RootView.swift:99-126`):
| Property | Type | Created |
|---|---|---|
| `testadatok` | `TestadatokStore?` | `RootView.swift:253` live `TestadatokStore(client: TestadatokClient(raw: session.raw), evad: EvadClient(raw: session.raw), cache: cache)`; preview `:211` |
| `vitals` | `VitalsStore?` (Health) | `:270` `VitalsStore(reader: HealthKitReader())`; preview `:222` `VitalsStore(reader: PreviewVitalsReader())` |
| `suly` | `SulyStore?` | `:252` `SulyStore(evad: EvadClient(raw:), client: SulyClient(raw:), health: HealthKitReader(), cache: cache)`; preview `:216` `SulyPreview.store(cache:)` (`Suly/SulyPreview.swift:19`) |
| `ritmus` | `RitmusEnvironment?` | only `.weightTick` used (`TestPage.swift:70`) |
| `morning` | `MorningStore?` | `.brief` (today) and `await brief(for: "yyyy-MM-dd")` (past day) |
| `link` | `HealthLink?` | `.userId` for nudge key; `connectCover(link, …)` |
| `rutin` | `RutinHub?` | wizard cover (`rutin.startLaunch()`) |
| `openPick` | `\.openPick` closure `(CapturePick) -> Void` (`Shell/ShellView.swift:173`) | used with `.quick(.sleep)` / `.quick(.weight)` |
| `scenePhase` | `\.scenePhase` | reload vitals on `.active` |
Page-level @State in TestTab: `connecting`, `pastDay: String?`, `pastBrief: Brief?`, `calendarOpen`, `wizard`, `nudgeDone`(default true).

The pure view (what a new layout could replace) `TestPage.swift:105-125`:
```swift
struct TestPage: View {
    let state: TestState
    var onCalendar: () -> Void = {}
    var dateLine: String = ""
    var week: [NaploWeekDay] = []
    var onPickDay: (String) -> Void = { _ in }
    var onWeek: (Int) -> Void = { _ in }
    let onSleep: () -> Void;  let onSleepLog: () -> Void
    let onWeight: () -> Void; let onWeightLog: () -> Void
    let onConnect: () -> Void
    var testadatok: TestadatokStore? = nil
    var showNudge = false
    var onTestadatok: () -> Void = {}
    var onWizard: () -> Void = {}
    var onNudgeStart: () -> Void = {}
    var onNudgeLater: () -> Void = {}
```
So a new page can be a drop-in replacement of `TestPage` taking the same `TestState` + closures, with `TestTab` unchanged. `TestState` is built in `TestTab.state` (`:~112-125`) — see §5.

### Instantiating the data sources standalone
```swift
let state = testState(bodyInputs(vitals: vitals, suly: suly?.snapshot, brief: brief, today: day, past: pastDay != nil),
                      load: testLoad(vitals), brief: brief, today: day,
                      sulyProblem: suly?.problem != nil, sulyAge: pastDay == nil ? suly?.ageText : nil)
```
(`TestData.swift:17,93,110`). Loads TestTab triggers: `vitals.load()` (`.task(id: vitals != nil)` + on scenePhase active), `testadatok.load()` (`.task(id: testadatok != nil)`), `suly.load()` (`.task(id: suly != nil)`) and `suly.load(force:true)` on `ritmus.weightTick` change. No loading at app launch.

### Pushed/presented destinations and their hosts
- `.room(RoomEntry(.suly))` → `NapView(initialRoom: .suly)` → `SulyRoom()` (`Nap/NapView.swift:79-81`); `.room(RoomEntry(.alvas))` → `AlvasRoom(...)` (`NapView.swift:83-85`, Alvás room not audited here).
- `.testadatok(.page)` → `TestadatokRoot(start:, onClose: pop)` (`Testadatok/TestadatokPage.swift:18`).
- Weigh-in entry: `openPick(.quick(.weight))` → shell sheet `quickSheet(.weight)` = `WeightSheet(onDone:)` (`Shell/ShellView.swift:100-112,189`; `Capture/QuickSheets.swift:136`), presented by the shell, not the page.

---
## 2. Section inventory (top to bottom of `TestPage`)

`TestPage.body` (`TestPage.swift:127-157`): `ScrollViewReader{ ScrollView{ VStack(spacing: VK.gap){ hero; VStack{ TestSceneCarousel.id("sleep"); summaryCard.id("summary"); [TDNudgeCard]; ForEach(state.groups){TestGroupCarousel.id(g.id)} }.padding(.horizontal,16) }.padding(.bottom,170) } }`, `.background(VK.ground)`. No pull-to-refresh on the Test page.

### 2.1 Head / hero (`TestPage.hero`, `:160-185`)
- `VKCalendarButton(action: onCalendar)`; title `"Test"` (title2 bold, header trait); `dateLine` (subheadline) = `EdzesFulBuild.dateLine(selected)` e.g. „december 10., csütörtök" (`Edzes­Ful/EdzesFulBuilder.swift:60`).
- Week strip `NaploWeekStrip(days: week, onPick: onPickDay, onWeek: onWeek, hue: .regeneracio, markWords: ("Volt mérlegelés.","Nem volt mérlegelés."))` — only if `!week.isEmpty`. Mark dot = day has a weigh-in (`weighIns = Set(suly.snapshot.logs.map{ prefix(10) of date })`, `TestPage.swift:~104`; `TestWeek.days`, `:345-349` → `NaploWeek.days(today:selected:hasEntry:)`, `Naplo/NaploRows.swift:32`).
- Background `VKHeroPanel(tone: state.hero.tone)`; tone = `.regeneracio` (all normal) / `.terheles` (some off) / `.nodata` (loading, no data, no Health) (`TestData.swift:118-141`).

### 2.2 Scene carousel (`TestSceneCarousel`, `TestScenes.swift:57-203`)
`VKSceneCarousel(items: TestScene.allCases /*sleep, weight, body*/, height: 450, fullBleed: true)`, `.padding(.top,6)`; each page wrapped with `.vkZoomSource(ShellPage...)` (zoom-transition source ids: `.room(RoomEntry(.alvas))`, `.room(RoomEntry(.suly))`, `.testadatok(.page)`). Each tile = `TestSceneTile(a:b:art:)` (`:34`): gradient of two hues + blurred circle + drawn asset image (`"kaja-ikon-sleep"`, `"kaja-ikon-weight"`, `"kaja-ikon-target"`, 140pt, rot −10°) + `.vkSceneFade()`. Dots under the carousel (VKSceneCarousel). At accessibility type sizes it folds to a vertical stack.

**Alvás scene** (`sleepTile :87`, colours `VK.alvas/VK.alvas2`). Whole upper area is a button (`onSleep`, hint „Megnyitja az éjszaka részleteit", a11y `.combine`):
- Eyebrow `VKEyebrow("Alvás · tegnap éjjel", VK.alvas2)`.
- Big number `s.lastNight ?? "Nincs éjszaka"` — format `"\(m/60) ó \(m%60) p"` from `SleepReading.lastNight` (minutes) (`TestData.swift:158`); `sleepReading(nights:serverLastNight:today:)` (BoopCore `Vitals/Body.swift:140`) with nights from `vitals.nights` (HealthKit) and `brief.day.sleep.totalMin` (server, only when `brief.date == today`).
- `times` „23:10 – 06:22" = `"\(night.bedtime) – \(night.wakeup)"` from `brief.day.sleep` (only if `brief.date == today`, `:144-148`).
- Status `VKStatus(text,color,icon)` from `SleepReading.status` (`.inRange`→`.normal` „Normál tartomány"; `.shorter`→`.worse("Rövidebb a szokásosnál")`; `.longer`→„Hosszabb a szokásosnál" (ink2); `.calibrating`→`.learning(have,need)` „Még tanulom · h/n nap"; `.missing`/nil-after-load→`.none` „Nincs mérés"; nil while loading → no status) (`TestData.swift:150-157`). Score `"\(sc) pont"` = `dailyScores(brief).first{ $0.kind == .alvas }?.percent` (`:149`).
- `TestNightBars(nights:[Double?] 14, band:ClosedRange?, hue: VK.alvas, light: VK.alvas2).frame(height:120)` shown only if any night non-nil (`TestPage.swift:~230-290`: Canvas; usual-length band strip; last night glowing; missing night = dotted stub).
- Action row `TestActionRow(primary:"Részletek"→onSleep, secondary:"Rögzítés"→onSleepLog)` (`TestPage.swift:~190`; `ViewThatFits` horiz/vert; lead = white capsule, other quiet).

**Súly scene** (`weightTile :114`, colours `VK.terheles2/VK.terheles`). Upper area is a button (`onWeight`, hint „Megnyitja a Súly részleteit"):
- Eyebrow „Súly"; `w.goal` (title3 semibold) = `"Cél: 78 kg · fogyás|izomépítés|súlytartás"` or `"Rutin: <word>"` when no target; only when `WeightReading.hasSeason`.
- Big `w.kg` (trend kg, hu decimals via `testNum`, 60pt) + unit „kg", or „–".
- Pace line `"Trend · +/−x,x kg / hét"` with arrow `arrow.up.right`/`arrow.down.right` (`paceUp`, nil when |rate|<0.05) in `paceColor` (better/worse/ink2 from `weightVerdict(course:kgPerWeek:)`, `Body.swift:159`).
- Latest weigh-in: `"\(latestWhen): \(latestKg) kg"` („Ma mérve"/„Tegnap mérve"/„N napja mérve"; `WeightReading.latestKg` = mean of latest weigh-in day) and `latestDelta` („+1,3 kg a trendhez" / „pont a trenden", rounds to 0.1).
- `toGoal` with `flag.checkered`: „Még 2,1 kg a célig" / „Elérted a célt"; only with season+target+trend; sign by course (cut: trend−target; bulk: target−trend; maintain: |diff|; <0.1 = reached).
- `note` footnote: „A súlyodat most nem érem el." (suly problem and no trend) or `"<age> adat, nincs net"` (offline cache age, today only).
- Actions: `TestActionRow("Részletek"→onWeight, "Mérés"→onWeightLog)`.
- Computed by `testWeight(_:problem:age:)` (`TestData.swift:162-191`) → `TestState.Weight` (`TestState.swift:25-39`; also has `series:[Double]` (30-day trend) and `lastWeighIn` ("ma"/"tegnap"/"N napja") — **not drawn** in the current UI, available).

**Testadatok scene** (`bodyTile :160`, colours `VK.regen/VK.alvas`). Upper area button → `onTestadatok` (hint „Megnyitja a testadatokat és a célokat"):
- Eyebrow „Testadatok és célok".
- If `hasData` (= `store.profile != nil || store.energy != nil`): „Napi alap" + big `m.base` kcal (= `tdKcal(energy.baseKcal)` thin-space grouped, or „–"); `TDPill(text: goal.pill, color: VK.terheles, icon: goal.trajectory.symbol)` if `TDGoalSummary(season:)` non-nil (pill „Fogyás · 80 kg" or „Tartás"); `m.sourceLine` „Tanult alap|Képlet szerint · mai keret N kcal" (`energy.targetKcal`, learned if `energy.baseSource == "learned"`).
- else if `store.loading`: grey rounded skeleton bar (a11y „Betöltés"); else empty text „Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet."
- `TDSpark(values: weeks.map{ Double($0.appliedBaseKcal) }, hue: VK.regen)` (90pt) if >1 weekly point (`store.history.weeks`).
- Footnote `m.footnote` (only if hasData) joined with „ · ": „Még nincs célod" (no season), „alvásigény 7 ó 30 p" (`store.sleep.targetMinutes ?? season.season.sleepNeedMin`), „N adat hiányzik" (`tdMissing(profile:hasGoal:sleep:).count`), `store.ageText` (offline age).
- Model: `testBodyScene(...)` → `TestBodyScene` (`Test/TestScenesModel.swift:11-34`).
- Primary capsule button `Label(m.primaryLabel, "arrow.right")`: when `m.wizard` (missing > 0) = „Kitöltöm lépésről lépésre" → `onWizard`; else „Megnyitom" → `onTestadatok`.

### 2.3 Egészségfigyelő summary card (`summaryCard`, `:187-235`) — `.id("summary")`
`VKGlassCard(padding:20)`; at accessibility sizes the dial stacks under the words.
- Eyebrow „EGÉSZSÉGFIGYELŐ" (regeneracio.light).
- Loading (`hero.loading`): `VKSkeleton(sentence){ VKBone ×3 }.vkShimmer()`. Else `headline` (title3 semibold) + `sentence` (subheadline).
- `VKDialRing(value: normal, max: max(checked,1), word:"normál", hue:.regeneracio, size:96, endLabels:false, valueText:"\(normal)/\(checked)", accessibilityName:"Egészségfigyelő")` only if `hero.dial != nil`.
- Chips (red dot capsules) for `hero.off` names (`ViewThatFits` H/V), a11y-hidden (read in combined label).
- Button „Kérdezd… " → `Button "Kapcsold össze"` (white capsule) → `onConnect`, only if `hero.connect` (no Health permission). Hint „Megnyitja az Egészség app összekapcsolását".
- Text via `testHero` (`TestData.swift:118-141`): summary present & Health available → `bodySummaryText(s)` headline/sentence, dial `(s.normal, s.checked)`, `off = s.off.map(\.item.name)`; loading → „Betöltöm… / Az Egészség adataidat olvasom."; unavailable → „Nem látom az Egészség adataidat" + connect; ready but learning (`calibrating` readings) → „Még tanulom a szokásodat"; else „Ma még nincs friss mérés". `BodySummary` = `bodySummary(vitals:sleep:sparse:)` (`Body.swift:258`): counts `checked`, `normal`, `off:[BodyFlag]`, `meaningful`.

### 2.4 Nudge card (`TDNudgeCard`, `Testadatok/TestadatokCards.swift:53`)
Shown iff `TestTab.showNudge` = `TDNudge.shouldShow(profile:hasGoal:seasonKnown:loaded:offline:done:)` (`TDShared.swift:67`): store loaded with a profile, not offline, not answered on this phone for this account (`UserDefaults "testadatok.nudge.done.<userId>"`), and (no goal && season read answered) or `activityLevel == nil`. Text „Pontosabb napi keret pár perc alatt" + buttons „Beállítom" (`onNudgeStart` = answer + open wizard) and „Most nem" (`onNudgeLater` = answer, hides with `.smooth` animation). Transition `.opacity + .scale(0.97)`.

### 2.5 Metric groups (`ForEach(state.groups)` → `TestGroupCarousel`, `TestScenes.swift:9-29`)
Each group: `VKSectionTitle(group.title).id(group.id)`; if any metric `measured` → `VKSceneCarousel(items: metrics, widthFraction: 0.82)` of `VKTrendCard(icon,title,value,unit,status,series,band,hue,accessibility).vkTint(hue, strength:0.30)`; else `VKCard{ Text(group.empty) }`. Cards are not tappable (no destination).
Groups (`testGroups`, `TestData.swift:193-208`), ids `comp`, `heart`, `other`:
| Group (title / empty text) | Metric (id, icon, title, unit, hue) | Source |
|---|---|---|
| **Testösszetétel** / „A mérleged testzsír- és izomtömeg-mérései itt jelennek meg." | `bodyFat` `drop.fill` „Testzsír · 90 nap" `%` VK.regen; `leanMass` `figure.strengthtraining.traditional` „Izomtömeg · 90 nap" `kg` VK.regen | `sparseMetric` from `SulySnapshot.fatPct/leanKg` (Feelfit scale via Apple Health, 90 d) via `sparseReading(kind, [BodyMeasurement], today:)` |
| **Szív és légzés** / „Az órád éjszakai mérései itt jelennek meg." | `restingHr` `heart.fill` „Nyugalmi pulzus · 30 nap" `/perc` VK.terheles; `hrv` `waveform.path.ecg` „HRV · 30 nap" `ms` VK.regen; `respRate` `lungs.fill` „Légzésszám · 30 nap" `/perc` VK.alvas2; `spo2` `drop.degreesign.fill` „Véroxigén · 30 nap" `%` VK.alvas2 | `vitalMetric` from `VitalsStore.readings(on: day)` |
| **Erőnlét és hőmérséklet** / „A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri." | `wristTemp` `thermometer.medium` „Csuklóhőmérséklet · 30 nap" `°C` VK.terheles2 (value is deviation from baseline, `testSigned`, series/band shifted by `baseline`); `vo2max` `figure.run` „VO₂max · 90 nap" `ml/kg/perc` VK.regen | `vitalMetric(.wristTemp)`, `sparseMetric(.vo2max)` from `vitals.vo2` |
Metric value formats: ints for resting HR/HRV/SpO2/VO₂max; 1 decimal for resp rate, wrist temp, body fat, lean mass. Status text: `.normal` „Normál tartomány" / `.better` „A szokásosnál jobb" / `.worse("Magasabb|Alacsonyabb a szokásosnál")` / `.learning(h,n)` / `.stale("N napja mérve")` (sparse older than `staleAfterDays` 7, VO₂ 21) / „Ma nincs mérés" / „Nincs mérés" (`TestState.swift:62-70`, `TestData.swift:210-258`). a11y label built per metric.

### States of the page
- **Loading** (`testLoad(vitals)` = `.loading` until `vitals.loaded`): hero „Betöltöm…" skeleton; sleep status nil; metric statuses nil.
- **Unavailable (no Health)**: `.unavailable` (`vitals.unavailable` = first read failed with no readings): hero „Nem látom…" + „Kapcsold össze" button, `tone .nodata`; sleep/metrics show „Nincs mérés".
- **Empty / learning**: see hero texts; `groups` fall back to `empty` lines when no series.
- **Offline**: Súly note „<age> adat, nincs net"; Testadatok scene footnote has `ageText`; no explicit error state on the page.
- **Past day** (`pastDay != nil`): `bodyInputs(... past: true)` → `sulyAsOf(snapshot, day:)` (`TestData.swift:35`): trend/logs/body samples cut to that day, rate from trend vs 28 days earlier (`last4wRate`), no `weeklyRate`; `vitals.readings(on: day)` re-judges from rows already read (no new Health read); brief fetched via `morning.brief(for: day)` (`pastBrief`, nil until it arrives — sleep times/score absent until then); `sulyAge` suppressed (no offline note). Scenes' buttons still act (open rooms, record) — they are **not** disabled for past days.

---
## 3. Controls and routes

| # | Control | Action | Anchor |
|---|---|---|---|
| 1 | `VKCalendarButton` (hero) | `onCalendar` → `calendarOpen = true` → `.sheet` `VKCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue:.regeneracio, latest: Date()){ picked in calendarOpen=false; pick(picked) }.vkSheetStyle()` (no `marks:` passed) | `TestPage.swift:~74-80,163` |
| 2 | Week-strip day buttons | `onPickDay(id)` → `pick(testNoon(id))`; future days `.disabled` | `:~57-58`; `NaploRows.swift:68-110` |
| 3 | Week-strip horizontal swipe (≥24 pt drag, >50 pt, horizontal) and VoiceOver actions „Előző hét"/„Következő hét" | `onWeek(±1)` → `pick(testNoon(NaploWeek.shift(selected, weeks:, today:)))` (never past today; a later week lands on today) | `NaploRows.swift:~110-125,35` |
| 4 | Carousel paging (3 scenes, full-bleed `scrollTargetBehavior(.viewAligned)`), group carousels (0.82 width, dots) | horizontal scroll only | `VKScene.swift:8-` |
| 5 | Alvás scene body button | `onSleep` → `open(.room(RoomEntry(.alvas), over:.test))` (push on Test stack, zoom source `ShellPage.room(RoomEntry(.alvas))`) | `VilagosShell.swift:95` |
| 6 | Alvás „Részletek" | `onSleep` (same) | `TestScenes.swift:109` |
| 7 | Alvás „Rögzítés" | `onSleepLog` → `openPick(.quick(.sleep))` → shell sheet `SleepLogSheet` (`Capture/QuickSheets.swift:184`) | `TestPage.swift:~34` |
| 8 | Súly scene body button | `onWeight` → push `RoomEntry(.suly)` → `SulyRoom` | `VilagosShell.swift:96` |
| 9 | Súly „Részletek" | `onWeight` | `TestScenes.swift:155` |
| 10 | Súly „Mérés" | `onWeightLog` → `openPick(.quick(.weight))` → `WeightSheet` (VKScale 30–250 kg step 0.1, `VWhenRow` „Melyik nap", „Rögzítem" → `ritmus.captureWeight(kg:at:)`; toast) | `QuickSheets.swift:136-180` |
| 11 | Testadatok body button | `onTestadatok` → `push(.testadatok(.page))` (`TestadatokRoot`, zoom source `ShellPage.testadatok(.page)`) | `VilagosShell.swift:97` |
| 12 | Testadatok primary capsule | `m.wizard ? onWizard : onTestadatok` (`onWizard` → `wizard = true` → page-level `.fullScreenCover`: `RutinFeature.enabled && rutin` → `RutinWizardCover(launch: rutin.startLaunch(), hub: rutin){ Task{ await testadatok?.load() } }` else `TDWizard(store:suly:first:1,onClose:)`) | `TestScenes.swift:193`; `TestPage.swift:59-66` |
| 13 | Summary „Kapcsold össze" | `onConnect` → `connecting = true` → `.connectCover(link, isPresented:)` = fullScreenCover `ConnectFlow(link:showsBack:true)` | `TestPage.swift:226`, `Connect/ConnectCard.swift:52` |
| 14 | Nudge „Beállítom" / „Most nem" | see 2.4 | `TestPage.swift:30-33,53` |
| 15 | Trend cards | no action | — |
No long-press, no context menus, no pull-to-refresh on the Test page; no toolbar. Tab-level: the shell's tab bar minimises on scroll, the „+" capture sheet and „Kérdezd Boopot" accessory belong to the shell (accessory hidden while a page is pushed on the stack, `VilagosShell.swift:79`). Bottom padding 170 leaves room for the floating bar/`BarFloor`.

### Pushed pages (summary for completeness)

**Súly room** (`ios/Boop/Suly/SulyRoom.swift`, tabs in `SulyTabs.swift`): `ScrollView` with lit gold hero (`VKPageHead("Súly")`, `VKDialRing(value: store.score ("Ütem" pace score), size:170, hue VKHue(strong: VK.terheles, light: sulyGold))`, headline/sentence from `store.head`) + `VKSegments(["Ma","Test","Napló"], selected: $selected /* @SceneStorage("suly.tab") */)`. Pull-to-refresh `.refreshable{ store.load(force:true) }`; `.task{ load(force:true) }`; back = `closeRoom()`/`dismiss()` via `vkPageBar(onBack:){ VKRoundButton("plus", label:"Súly rögzítése"){ openPick(.quick(.weight)) } }`; `RoomSwipeBack`; `.vkToast`; page-level `.sheet(item: $info)` for `SulyInfo` (`sulyRuleInfo`, `sulyBodyInfo`) in `VKSheetFrame(tone:.terheles…)`.
- **Ma tab (`SulyMa`)**: highlight `VKTintCard` („Ami ma számít": today's weigh-in vs trend text; offline red note; `VKButton("Súly rögzítése")`); `VKStatRow` (trend kg now, target/band kg, weekly rate vs plan); curve card `VKPlanCurve(values,labels,hue,target,now,planAfterNow)` from `sulyCurve(season,trend:)` + 3-stat row (done / left / weeks) ; „A hét mérései" `VKList` of `sulyLogRow` or empty card; „A cél" `VKList` row (opens `RoomEntry(.evad, tab:"Terv")` unless Évad hidden); info row → `SulyInfo` sheet; `VKAskRow("Kérdezd meg Boopot a súlyodról")` → `openDestination(.chat)`. Error/loading: `VKBlockState(title:"Ma", failed:…, retry:)`.
- **Test tab (`SulyTest`)**: `VKStatRow` testzsír %, izomtömeg kg, BMI (`store.bmi`); age/offline line; two 90-day `VKPlanCurve` cards (≥2 samples) with sample counts; `VKNote` when no scale data; info row; ask row („…a testedről").
- **Napló tab (`SulyNaplo`)**: weeks (`sulyWeeks(logs, today:, calendar:, weeks: 12)`) as `VKList(title, trailing: "átlag x kg", rows: sulyLogRow)`; empty note + `VKButton("Súly rögzítése")`; „A régebbi méréseid a trendben élnek tovább."

**Testadatok és célok** (`Testadatok/TestadatokPage.swift`; `TestadatokRoot` = ZStack host with `HetiTanulasPage` pushed via `navigationDestination(isPresented:$heti)`, wizard `fullScreenCover`, `.task{ store.load(); suly.load(); evad.load() if Rutin }`, `.onAppear{ if start == .wizard { wizard = true } }`; no store → error line). `TestadatokPage(store:suly:onClose:onHeti:onWizard:)` top to bottom: `hero` (`TDPageHead(title:"Testadatok és célok", eyebrow:"Test", onBack:)`, „Napi alapod" big kcal `energy.baseKcal`, confidence pill (`tdConfidenceWord(baseConfidence)` + „± N kcal" + „N hét adatából") or „Képlet szerint"; `TDBuildBar(base:movement:balance:target:)` „Mai keret" stacked bar Alap/Mozgás/Cél with hatched cut; or „Még nem tudom kiszámolni" + `VKButton("Beállítom lépésről lépésre")`; skeleton on `firstLoad`; `VKHeroPanel(tone:.regeneracio)`) → offline line → `goalCard` (`TDRutinOwned`; `TDGoalSummary`: trajectory pill, target kg, facts Tempó/Hetente/Várható, `TDCourse(start:now:target:)` progress; Rutin on ⇒ read-only + „A Rutinban módosítod" link → `onWizard`, off ⇒ whole card opens `TDGoalSheet`) → `learnedCard` (button → `onHeti`; formula vs learned kcal, delta pill, status pill, weekLine, `TDSpark` 120×54; or `TDCollecting(have: usable28)`) → `bodyCard.id("body")` „Testem" rows: **Nem** (`profile.sex` „Nő"/„Férfi" → `TDEditSheet(.sex)`), **Születési dátum** (+age), **Magasság** cm, **Súly** (trend → last log → season trend; + „Mérés rögzítése" button → `openPick(.quick(.weight))`), **Testzsír** % (nem kötelező) + Apple-Health fat suggestion (last 30 d, `fatPct.max(by:date)`; „Átveszem" → `store.saveProfile(TDProfileEdit(bodyFatPct:))`, disabled offline), **Életmód** (`TDActivity` DESK/MIXED/PHYSICAL level bars → sheet `.activity`) → `sleepCard.id("sleep")` (need `store.sleep.targetMinutes ?? season.sleepNeedMin`, anchor time wake/bed, `TDNightBar(bed:wake:)`; Rutin owned; sheet `.anchor`) → `kajaCard.id("kaja")` rows „Kaja beállítások" (`DietSettingsSheet`), „Koffein-stop"/„Napi ritmus" (`RhythmSheet`), Rutin: „Napi étkezések" read-only → bottom `VKButton("Megnyitom a Rutint"|"Végigmegyek a beállításon", primary:false)` → `onWizard` + footnote. Sheets (`sheet(item: $sheet)`, `TDSheet`: `.edit(TDEditor sex|birth|height|bodyFat|activity|anchor)`, `.goal`, `.diet`, `.rhythm`; `TestadatokSheets.swift`: `TDEditSheet`, `TDGoalSheet`, `TDGoalPicker`, `TDTempoCards`, `TDAnchorPicker`, `TDSexChoice`), `.vkToast`, `.vkPageBar(onBack:)`. Store calls: `saveProfile`, `applyGoal`, `tempoPreviews`, `usableLast28`, `load`. Heti tanulás page (`HetiTanulasPage.swift`): hero + „A hét napjai" (mark day complete via `store.mark(date, complete:)`), „Miért", „Mennyi kell a tanuláshoz", „Korábbi hetek". Wizard `TDWizard` (8 steps, `TDWizardPath`).

---
## 4. Date handling
- Selected day = `TestTab.pastDay: String?` (`"yyyy-MM-dd"`, nil = today). `selected = pastDay ?? today` (`TestPage.swift:~38`). `today` = `vitals.today` if non-empty else `testDay(Date())`.
- `pick(_ date: Date?)` (`:~108-118`): day string via `testDay(_:)`; `>= today` → nil (live page); else `pastDay = day`, `pastBrief = nil`, async `morning.brief(for: day)` stored if still selected.
- Week strip: Mon–Sun week of `selected` (`NaploWeek.days`, `NaploDays.week(containing:)`), `isFuture = day > today`, future days disabled; swipe/VoiceOver shift weeks via `NaploWeek.shift` (clamped to today). Calendar sheet `latest: Date()` dims & disables future days; „Ma" in the sheet jumps to today.
- Helpers: `testNoon(_ day:) -> Date?` (noon local), `testDay(_ date:) -> String`, `vitalsDayNumber(_:)`, `testAge(days)` („ma/tegnap/N napja").
- Past-day behaviour: see §2 States. Nothing is disabled on the scenes/buttons for a past day; `Rögzítés`/`Mérés` still record *now*-based entries (the WeightSheet has its own „Melyik nap" chooser).
- Not persisted: `pastDay` is plain `@State` (resets on rebuild), unlike `@SceneStorage("vtab")` for the tab.
- DEBUG: `-testDay yyyy-MM-dd`, `-testCalendar YES` (`TestPage.swift:~75-80`).

---
## 5. Reusable building blocks (call these instead of re-implementing)

### Pure builders / state (app target `ios/Boop/Test`)
- `struct TestState { hero: Hero; sleep: Sleep; weight: Weight; groups: [Group] }` — `Test/TestState.swift:7-58` (nested `Hero{headline,sentence,dial:(normal,checked)?,off:[String],tone:VKHeroTone,connect:Bool,loading}`, `Sleep{lastNight,times,score,nights:[Double?],band,status:TestStatus?}`, `Weight{kg,pace,paceColor,goal,series,lastWeighIn,paceUp,latestKg,latestWhen,latestDelta,toGoal,note}`, `Metric{id,icon,title,value,unit,status,series:[Double?],band,hue,accessibility,measured}`, `Group{id,title,empty,metrics}`).
- `struct TestStatus {text,color,icon}` with statics `.normal .better .worse(_:) .learning(_:_:) .stale(_:) .none` (`TestState.swift:62-70`).
- `func testState(_ inputs: BodyInputs, load: TestLoad, brief: Brief?, today: String, sulyProblem: Bool, sulyAge: String?) -> TestState` — `TestData.swift:110` (private helpers `testHero/testSleep/testWeight/testGroups/vitalMetric/sparseMetric`).
- `@MainActor func bodyInputs(vitals: VitalsStore?, suly: SulySnapshot?, brief: Brief?, today: String, past: Bool = false) -> BodyInputs` — `TestData.swift:17`; `struct BodyInputs{vitals:[VitalKind:VitalReading], sleep:SleepReading?, sparse:[SparseKind:SparseReading], weight:WeightReading, summary:BodySummary?}` (`:7`). Also used by Ma's Egészségfigyelő: `maHealthSummary(_:load:)`, `maHealthSub(_:)` (`:100-107`).
- `enum TestLoad{loading,unavailable,ready}`, `@MainActor func testLoad(_ vitals: VitalsStore?) -> TestLoad` (`:90-96`).
- `func sulyAsOf(_ s: SulySnapshot, day: String) -> SulySnapshot` (`:35`), `testNoon`, `testDay`, `testNum(_:_:)` (hu decimals), `testKg`, `testSigned`, `testAge` (`:56-86`).
- `enum TestWeek { static func days(today:selected:weighIns:) -> [NaploWeekDay] }` (`TestPage.swift:345`); `NaploWeek.days/shift` (`Naplo/NaploRows.swift:32-50`); `struct NaploWeekDay{id,letter,number,isToday,isSelected,isFuture,hasEntry}`; `EdzesFulBuild.dateLine(_ ymd:) -> String` (`EdzesFul/EdzesFulBuilder.swift:60`).
- `enum TestScene {sleep, weight, body}` and `func testBodyScene(baseKcal:targetKcal:learned:hasGoal:missing:needMin:ageText:) -> TestBodyScene{base,sourceLine,footnote,wizard,primaryLabel}` (`TestScenesModel.swift`). Helpers it needs: `tdKcal(_ Int)`, `tdNeedText(_ minutes)` (`Testadatok/TDShared.swift:79,119`), `tdMissing(profile:hasGoal:sleep:)` (BoopCore `Testadatok/TestadatokLogic.swift:15`), `TDGoalSummary(season:)` (`TestadatokCards.swift:9`, `.pill/.line/.trajectory/.targetKg/.tempo/.kgPerWeek/.targetDate/.startKg`).
- Tests that pin these: `ios/BoopTests/TestTabTests.swift`, `TestScenesModelTests.swift`, `TestWeekTests.swift`, `VitalsBodyTests` (BoopKit).

### Core models (BoopCore, `ios/BoopKit/Sources/BoopCore`)
- `VitalsStore` (`Vitals/VitalsStore.swift:7`): `@MainActor @Observable`; `init(reader: HealthReader?, calendar:, clock:)`; `load(force: Bool = false) async` (10-min throttle); props `readings:[VitalKind:VitalReading]`, `vo2:[BodyMeasurement]`, `nights:[NightMinutes]`, `today:String`, `days:[DayTotals]`, `unavailable`, `loaded`; `readings(on day:) -> [VitalKind:VitalReading]`.
- `VitalKind {restingHr,hrv,respRate,spo2,wristTemp,steps,activeKcal}`; `VitalReading{kind,today,series:[Double?],normal:ClosedRange?,calibrating:Calibrating?,baseline,status:VitalStatus{inRange,better,worse,calibrating,missing},deviation}` (`Vitals/Vitals.swift`); `vitalReadings(_ days:[DayTotals], today:, window: 30)`.
- `sparseReading(_ kind: SparseKind{bodyFat,leanMass,vo2max}, _ [BodyMeasurement], today:) -> SparseReading{latest,ageDays,series:[Double],normal,calibrating,fresh,status}` (`Vitals/Body.swift:82`); `BodyMeasurement(date:value:)`.
- `sleepReading(nights:serverLastNight:today:shown:14) -> SleepReading{lastNight,nights,normal,calibrating,status:SleepStatus}` (`Body.swift:140`).
- `weightReading(_ snapshot: SulySnapshot?, today:) -> WeightReading{trendKg,kgPerWeek,verdict,course,hasSeason,targetKg,series,lastWeighInDaysAgo,latestKg}` (`Body.swift:189`); `weightVerdict(course:kgPerWeek:)`.
- `bodySummary(vitals:sleep:sparse:) -> BodySummary?{checked,normal,off:[BodyFlag{item:BodyItem,direction}],meaningful}`, `bodySummaryText(_:) -> (headline,sentence)`, `BodyItem.name` (`Body.swift:207-311`).
- `SulyStore` (`Suly/SulyStore.swift:35`): `snapshot: SulySnapshot?{season:EvadOverview?,trend:SulyTrend?,logs:[SulyLog],fatPct,leanKg:[SulyBodySample],heightCm,fetchedAt}`, `offline`, `problem: PlanFetchError?`, `loading`, `age`, `course`, `score: Int?`, `head: SulyHead{headline,sentence}`, `bmi`, `ageText`, `load(force:)`. Helpers: `sulyKg`, `sulyDateText`, `sulyCurve(season,trend:)->SulyCurve?{values,labels,target,now}`, `sulyWeeks`, `sulyThisWeek`, `sulyToday`, `sulyLatest`, `sulyBmi`, `sulyPaceScore`, `SulyCourse{cut,bulk,maintain}` (`Suly/SulyLogic.swift`, `SulyRows.swift`).
- `TestadatokStore` (`Testadatok/TestadatokStore.swift:17`): `profile: TDProfile?` (`sex "M"|"F"`, `heightCm`, `birthDate`, `bodyFatPct`, `activityLevel DESK|MIXED|PHYSICAL`, `stepsPerDay`), `energy: TDDayEnergy?` (`baseKcal`, `targetKcal`, `baseSource`, `baseConfidence`, `baseSdKcal`, `formulaBaseKcal`, `plannedMovementKcal`, `extraMovementKcal`, `balanceKcal`), `season: EvadOverview?`, `sleep: TDSleepGoal?`, `history.weeks[…appliedBaseKcal…]`, `hasGoal`, `seasonKnown`, `loading`, `offline`, `problem`, `ageText`, `load()`, `saveProfile(_:)`, `applyGoal(_:)`, `usableLast28()`, `mark(_:complete:)`.

### Reusable views (BoopDesign `Vilagos/`, app `Test/`, `Testadatok/`)
- `VKSceneCarousel(items:[Identifiable], widthFraction: 0.88, height: nil, fullBleed: false){ item in … }` — `BoopDesign/Vilagos/VKScene.swift:8-22` (dots, folds to VStack at accessibility Dynamic Type, `.padding(.horizontal,-16)`).
- `VKTrendCard(icon:title:value:unit:status:(text,color,icon)?,series:[Double?],band:ClosedRange<Double>?,hue:Color,accessibility:)` — `VKChart.swift:84-98`.
- `TestNightBars(nights:[Double?],band:ClosedRange<Double>?,hue:Color,light:Color)` — `TestPage.swift:~265` (Canvas, 14 bars).
- `TestActionRow(primary:onPrimary:secondary:onSecondary:)` (`TestPage.swift:~235`), `TestSceneTile(a:b:art:content:)` (private, `TestScenes.swift:34`), `TestGroupCarousel(group:)`, `TestSceneCarousel(state:testadatok:onSleep:onSleepLog:onWeight:onWeightLog:onTestadatok:onWizard:)`.
- `VKHeroPanel(tone: VKHeroTone{ma,terheles,regeneracio,alvas,nodata,naplo,kaja})` (`VKHero.swift:67`), `VKGlassCard(padding:radius:){}` (`VKGlass.swift:68`), `VKGlass(radius:)`, `.vkTint(_ color, at:, strength:, radius:)`, `VKDialRing(value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:)` (`VKDialRing.swift:71`), `VKStatus(_ text,color:,icon:)`, `VKEyebrow(_ text,_ color)`, `VKSectionTitle(_:)`, `VKCard{}`, `VKSkeleton(_ label){…}`, `VKBone(_ width?, height:)`, `.vkShimmer()`, `VKCalendarButton(action:)`, `VKCalendarSheet(selected: Date, hue: VKHue, marks: Set<String> = [], latest: Date? = nil, onPick:)` (`VKCalendar.swift:41`), `NaploWeekStrip(days:onPick:onWeek:hue:markWords:)` (`NaploRows.swift:68`, app target), `.vkSheetStyle(_ detents)`, `.vkZoomSource(_ id, radius:)`, `.vkSceneFade()`, `VKSheetFrame`, `VKPlanCurve(values:labels:hue:target:now:planAfterNow:)`, `VKStatRow([VKStat])`, `VKList`, `VKTintCard`, `VKBlockState`, `VKAskRow`, `VKNote`, `VKGlossCardHead(symbol:art:hue:title:trailing:arrow:)`.
- Testadatok pieces: `TDPill(text:color:icon:)`, `TDSpark(values:hue:)`, `TDBuildBar(base:movement:balance:target:)`, `TDRow(label:value:note:chevron:action)`, `TDCourse(start:now:target:hue:)`, `TDNightBar(bed:wake:)`, `TDLevelBars(level:hue:)`, `TDNudgeCard(onStart:onLater:)`, `TDRutinOwned`, `TDEditSheet(editor:store:healthFat:onSaved:onWizard:)`, `TDGoalSheet(store:weight:onSaved)`.

### Body figure / sex variant
- Figure: `NKBodyMap(_ heat:[NKBodyHeat(muscle:level:)], hue: Hue, views: .auto|.front|.back|.both)` and `NKBodyMark(muscle:hue:height:)` (`BodyMap.swift:92,158`); shapes from `NKBodyGeometry`/`NKBodyPaths` (`BodyGeometry.gen.swift`, generated, MuscleMap MIT, **male front/back only**; a duplicate exists in `ios/RpgKit/Sources/RpgDesign/Napkelte/` for the paused RPG target). It colours *muscle* slugs by heat; it has no fat/circumference/weight data model, and no sex parameter.
- Sex source: `TestadatokStore.profile?.sex` (`"M"|"F"|nil`) — `TDProfile.sex` (`TestadatokWire.swift:13`). A female variant must be added; wire it from `testadatok?.profile?.sex` (available to TestTab as `testadatok`). Edited via `TDEditSheet(.sex)` → `edit.sex = male ? "M" : "F"` (`TestadatokSheets.swift:131`) or the wizard.

---
## 6. Preview / fixture data (DEBUG only)
- `-preview shell` (any non-nil `preview` default) swaps the whole stack to fixtures (`RootView.swift:182-227`): `PreviewTransport()` for HealthLink/Morning/Ritmus/Testadatok clients, `PreviewVitalsReader()` for vitals, `SulyPreview.store(cache:)` (`Suly/SulyPreview.swift`, invented figures, trend 86.9→~84 kg-ish, planned −0,4 kg/week), `EvadPreviewFixtures.client` for seasons, `RutinHub` with scratch drafts.
- `-vtab test` opens the Test tab (`VilagosShell.applyPreview`, `:196-`).
- `-previewTest default|off|empty|nohealth` → `TestState.preview(mode)` replaces the *whole* built `TestState` (`TestState.swift:78-146`, hero/sleep/weight/groups fixtures: default = all normal (9/9 dial); `off` = RHR high/HRV low/short night, dial 7/9; `empty` = learning, no data; `nohealth` = connect offer). Note: the Testadatok scene still reads `testadatok` store (fixture client), not `TestState`; the Súly scene shows the fixture weight („82,4", „−0,4 kg / hét", goal 78 kg).
- `-testDay yyyy-MM-dd` (past day), `-testCalendar YES` (calendar sheet open), `-testScroll sleep|summary|comp|heart|other` (scroll anchor ids).
- `-previewTestadatok page|wizard|het` (opens that layer over Test), `macard` (Ma), `empty` / `nudge` (Test with empty store / nudge visible: sets `nudgeDone=false`), with `-tdOpen page`, `-evadState empty` for a new user; `-tdScroll body|sleep|kaja`; `-tdSheet goal|sex|birth|height|bodyFat|activity|anchor|diet` (sheet opens on the Testadatok page); `-rutinEnabled YES|NO` (Rutin vs legacy wizard/cards, default ON via `RutinFeature.defaultOn`).
- Súly room: `-previewRoom suly` (push), `-sulyTab Test|Napló`, `-sulyState full|noseason|empty|offline|error`. Alvás room: `-previewRoom alvas`.
- Typical full-page review command: `-preview shell -vtab test -previewTest default` (+ `off|empty|nohealth`).

---
## 7. Traps
1. **Presentations live at page level.** The calendar `.sheet`, wizard `.fullScreenCover`, connect cover are attached to `TestTab` (not to cards); the weigh-in/sleep quick sheets, capture „+" and toast belong to `ShellView` (`openPick`). The shell docs forbid presenting rooms/pages as sheets (they are pushed on the tab's `NavigationStack`: `VilagosShell.swift` header comment, boop-ios.md §9). Do not move these into scene tiles or inside `ScrollView` content.
2. **Zoom transitions** rely on `.vkZoomSource(id)` ids equal to the pushed `ShellPage` value (`ShellPage.room(RoomEntry(.alvas))`, `.room(RoomEntry(.suly))`, `.testadatok(.page)`); changing the ids or removing the modifier breaks the zoom (page then just slides).
3. **TestState is computed in `TestTab.state` every body pass**; keep layout code on `TestState` only and keep `testadatok` passed separately (the Testadatok scene is *not* part of `TestState`). `-previewTest` bypasses real state.
4. `TestSceneCarousel` is a fixed `height: 450` full-bleed carousel inside the 16-pt padded VStack (VKSceneCarousel applies `padding(.horizontal,-16)`); at larger Dynamic Type heights become `minHeight`, at accessibility sizes it becomes a VStack — any replacement must handle both (owner rule: largest Dynamic Type, VoiceOver, smallest iPhone).
5. Tile content layout: tile has a clickable top area (a `Button` with `.accessibilityElement(.combine)`) **separate** from the action row (two buttons) — nesting buttons would swallow taps.
6. **Section ids** `sleep`, `summary`, `comp`, `heart`, `other` are used by `proxy.scrollTo` (DEBUG) and tests; keep or update `-testScroll`.
7. Loading is lazy: vitals/Testadatok/Súly load only when the tab appears (and Health again on `.active`); the Súly store reloads on `ritmus.weightTick` (a queued weigh-in). A new page that doesn't mount `TestTab` must replicate these `.task`s or data stays empty/“Betöltöm…”.
8. Past-day vs today differences: sleep `times`/`score` need `brief.date == today` of the *shown* day; `lastNight` can come from HealthKit nights even when the brief is absent. `sulyAge` only for today.
9. Wrist temperature shows deviation from `baseline` (series/band shifted) — do not plot raw °C against the labelled value; sparse metrics' `value` is `latest` even if stale (status says „N napja mérve").
10. `TestStatus`/hue colours use `VK.better/worse/ink3` tokens; `VKHue.regeneracio` for the strip/dial. Scene hues are hard-coded per tile (`VK.alvas/alvas2`, `terheles2/terheles`, `regen/alvas`).
11. Rutin flag: with `RutinFeature.enabled` (default on) the goal and sleep cards on Testadatok are read-only with a „A Rutinban módosítod" link and the wizard is `RutinWizardCover`; both wizard entry points (Test scene button, nudge, Testadatok buttons) must keep branching on it.
12. `Hungarian decimals`: use `testNum`/`sulyKg`/`tdKg` (comma), never `String(format:)` without the hu locale; no emoji and never „Mezo" in visible strings.
13. Body figure: the only figure code is the male-only muscle map; any new body-figure on Test must add its own female/neutral geometry (generator reads only `scripts/vendor/musclemap/Male*Paths.swift`) and switch on `testadatok?.profile?.sex` (nil → choose a default / neutral).
