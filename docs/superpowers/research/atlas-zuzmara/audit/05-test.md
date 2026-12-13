> Baseline inventory reused read-only from the sibling experiment branch `spike/atlas-tengerszem` (same baseline commit `ebdd02570`, written 2026-12-13). Paths/lines are valid for this branch too. Zúzmara-specific parity mapping lives in `../03-funkcioterkep.md`.

# Audit 05 — the "Test" (Body) tab page

Read-only inventory, code-anchored. Paths relative to the worktree root; `ios/Boop/...` = app, `ios/BoopKit/Sources/...` = package.
Abbrev: **TP** = `ios/Boop/Test/TestPage.swift`, **TSc** = `Test/TestScenes.swift`, **TSM** = `Test/TestScenesModel.swift`, **TD** = `Test/TestData.swift`, **TS** = `Test/TestState.swift`, **Body.swift** = `ios/BoopKit/Sources/BoopCore/Vitals/Body.swift`, **Shell** = `ios/Boop/Shell/VilagosShell.swift`.

Important naming note: the Súly room (pushed from the weight scene) has its own sub-tab called "Test" (`SulyTest`, body-composition samples). It is NOT this page.

---

## 1. Entry

**Mount** (Shell:93-96, inside `tabPage(_ t: VKTab)`, `case .test`):
```swift
TestTab(onSleep: { open(.room(RoomEntry(.alvas), over: .test)) },
        onWeight: { open(.room(RoomEntry(.suly), over: .test)) },
        onTestadatok: { push(.testadatok(.page)) })
```
Wrapped by the shell per tab: `NavigationStack(path: path(t)) { tabPage(t).overlay(BarFloor()).toolbar(.hidden, for: .navigationBar).navigationDestination(for: ShellPage.self){ shellPage(p).tint(nil).vkZoomPage(p).vkPage() } }.vkZoomScope(zoom)` (Shell:~44-58). Tab is `VKTab.test` (title "Test", symbol `heart.fill`; `BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift:4-13`). Bottom accessory "Kérdezd Boopot" (chat) is on every tab and hidden while a page is pushed (Shell:`askBoopAccessory`).

**Root views**
- `struct TestTab: View` (TP:7) — the stateful container. Init params (all closures):
  `let onSleep: () -> Void`, `let onWeight: () -> Void`, `var onTestadatok: () -> Void = {}`.
- `struct TestPage: View` (TP:124) — the pure view fed one built state:
  ```swift
  let state: TestState
  var onCalendar: () -> Void = {}
  var dateLine: String = ""
  var week: [NaploWeekDay] = []
  var onPickDay: (String) -> Void = { _ in }
  var onWeek: (Int) -> Void = { _ in }
  let onSleep, onSleepLog, onWeight, onWeightLog, onConnect: () -> Void
  var testadatok: TestadatokStore? = nil
  var showNudge = false
  var onTestadatok, onWizard, onNudgeStart, onNudgeLater: () -> Void = {}
  ```
- `TestSceneCarousel` (TSc:57) takes `state, testadatok: TestadatokStore?, onSleep, onSleepLog, onWeight, onWeightLog, onTestadatok, onWizard`.

**Environment objects read by `TestTab`** (TP:13-20, 28) — all optional, injected at the root with `.environment(x)` (`ios/Boop/RootView.swift:103-126`; created in `RootView` after sign-in, lines 242-270 live / 185-222 preview):
| Env type | Kind | Created | Used for |
|---|---|---|---|
| `TestadatokStore?` | `@Observable` BoopCore (`ios/BoopKit/Sources/BoopCore/Testadatok/TestadatokStore.swift:17`) | RootView:253 `TestadatokStore(client:evad:cache:)` | 3rd scene (kcal base/goal), nudge, wizard |
| `VitalsStore?` | `@Observable` (`BoopCore/Vitals/VitalsStore.swift:7`) | RootView:270 `VitalsStore(reader: HealthKitReader())` (preview: `PreviewVitalsReader`) | all Health vitals, nights, VO2 |
| `SulyStore?` | `@Observable` (`BoopCore/Suly/SulyStore.swift:35`) | RootView:252 | weight trend, weigh-ins, fat/lean samples, season |
| `RitmusEnvironment?` | app class | RootView | only `weightTick` (reload Súly after a weigh-in) |
| `MorningStore?` | `@Observable` (`BoopCore/Morning/MorningClient.swift:17`) | RootView:245 | `brief` (today's) + `brief(for:)` (past day) |
| `HealthLink?` | `@Observable` (`ios/Boop/Connect/HealthLink.swift:10`) | RootView:242 | `userId` (nudge key), connect cover |
| `RutinHub?` | `@Observable` (`ios/Boop/Rutin/RutinHub.swift:25`) | RootView | wizard cover when `RutinFeature.enabled` |
| `\.openPick` | `@MainActor @Sendable (CapturePick) -> Void` (`Capture/CaptureSheet.swift:54`) | `ShellView.swift:173` | opens the quick-log sheets |
| `\.scenePhase` | system | | refresh Health on foreground |

`TestPage` additionally reads `\.dynamicTypeSize`.

**Lifecycle / loading** (TP:54-72): `.task(id: vitals != nil){ await vitals?.load() }`; `.task(id: testadatok != nil)` loads nudge flag from `UserDefaults[TDNudge.key(userId)]` then `await testadatok?.load()`; `.task(id: suly != nil){ await suly?.load() }`; `.onChange(of: ritmus?.weightTick){ suly.load(force:true) }`; `.onChange(of: scenePhase){ if .active { vitals.load() } }` (VitalsStore self-throttles to 10 min, `VitalsStore.load(force:)`). Nothing runs at app launch; the tab appearing triggers reads. **No `.refreshable` on this page** (no pull-to-refresh).

**Local `@State`** (TP:21-30): `connecting`, `pastDay: String?`, `pastBrief: Brief?`, `calendarOpen`, `wizard`, `nudgeDone = true`.

---

## 2. Composition, top to bottom

Page = `ScrollViewReader{ ScrollView{ VStack(spacing: VK.gap){ hero; VStack{ scenes; summaryCard; [nudge]; groups… }.padding(.horizontal,16) } }.padding(.bottom,170) }`, background `VK.ground` (TP:145-176). Scroll ids: `"sleep"` (scene carousel), `"summary"`, group ids `"comp"`, `"heart"`, `"other"`.

### 2.0 Page state builder (where everything is computed)
`TestTab.state` (TP:109-122): `#if DEBUG previewTest` override; else
```swift
let day = pastDay ?? today                       // today = vitals.today (else testDay(Date()))
let brief = pastDay == nil ? morning?.brief : pastBrief
let inputs = bodyInputs(vitals:, suly: suly?.snapshot, brief:, today: day, past: pastDay != nil)
let load = testLoad(vitals)
return testState(inputs, load:, brief:, today: day, sulyProblem: suly?.problem != nil,
                 sulyAge: pastDay == nil ? suly?.ageText : nil)
```
`TestLoad`: `.loading` (vitals nil or `!loaded`), `.unavailable` (`vitals.unavailable` = read failed and nothing ever read → no Health permission), `.ready` (TD:90-97).

### 2.1 Header (hero) — `TestPage.hero` (TP:180-201) — see §4.
Background `VKHeroPanel(tone: state.hero.tone)`.

### 2.2 Scene carousel — `TestSceneCarousel` (TSc:57-203)
`VKSceneCarousel(items: TestScene.allCases, height: 450, fullBleed: true)` — three full-width paged tiles, order fixed `[.sleep, .weight, .body]` (TSM:4-7), dots under; at accessibility Dynamic Type sizes it folds into a plain VStack (`VKScene.swift:8-60`). Each tile is `TestSceneTile(a:b:art:)` (TSc:34): gradient of its colour pair + blurred circle + a rotated 140 pt asset image bleeding off the top-right (`Image(art)`; assets `kaja-ikon-sleep`, `kaja-ikon-weight`, `kaja-ikon-target` in `Assets.xcassets/Ikon/`), `.vkSceneFade()` top/bottom fade. Each tile is also a zoom source: `.vkZoomSource(ShellPage.room(RoomEntry(.alvas)))`, `.room(RoomEntry(.suly))`, `.testadatok(.page)` (TSc:70-72) — ids must equal the pushed `ShellPage` (see Traps).

Big-number helper `big(_ t:, _ unit:)` (TSc:79): 60 pt rounded semibold monospacedDigit, minScale 0.6, unit `.title2` ink2.

#### Scene 1 — Alvás (`sleepTile`, TSc:87-112), colours `VK.alvas`/`VK.alvas2`, art `kaja-ikon-sleep`
Data: `state.sleep : TestState.Sleep` built by `testSleep(_ r: SleepReading?, brief:, today:, load:)` (TD:143-160).
| Element | Source / format | Rule |
|---|---|---|
| Eyebrow | `VKEyebrow("Alvás · tegnap éjjel", VK.alvas2)` | fixed text, even when a past day is picked |
| Big value | `s.lastNight ?? "Nincs éjszaka"`; `lastNight = "\(m/60) ó \(m%60) p"` from `SleepReading.lastNight` minutes | |
| Times line | `s.times` = `"\(bedtime) – \(wakeup)"` from `brief.day.sleep` (`Brief.Sleep.bedtime/wakeup: String?`), only if `brief.date == today` and both exist | `.title3` ink2 |
| Status | `VKStatus(text,color,icon)` from `TestStatus` (`s.status`) | `.inRange`→`.normal` "Normál tartomány" (VK.better, checkmark.circle.fill); `.shorter`→`.worse("Rövidebb a szokásosnál")` (VK.worse); `.longer`→"Hosszabb a szokásosnál" (VK.ink2, arrow.up.circle.fill); `.calibrating`→`.learning(have,need)` "Még tanulom · h/7 nap" (VK.ink3, clock); `.missing`→`.none` "Nincs mérés"; `r == nil` → nil while `.loading`, else `.none` |
| Score | `"\(sc) pont"` — `dailyScores(brief).first{$0.kind == .alvas}?.percent` (`BoopCore/Scores/DailyScores.swift:42`, `ScoreRing.percent: Int?`) | shown only if non-nil |
| Night bars | `TestNightBars(nights: s.nights, band: s.band, hue: VK.alvas, light: VK.alvas2).frame(height:120)` (TP:305-348) | only if any night non-nil. Canvas: 14 bars (minutes, oldest→newest, last slot = last night, glowing gradient), the usual-length band as a faint strip, a missing night = dotted stub (never a zero bar); bars inside band `VK.curveBase`@0.55, outside band `light`@0.75. `accessibilityHidden(true)` |
| Actions | `TestActionRow(primary:"Részletek", secondary:"Rögzítés")` (TP:269-302) | see §3 |

Baseline: **your own usual** — `normal` = 20th–80th percentile (`percentile(sorted,0.2/0.8)`) of the up-to-30 nights before last night, needs ≥ `vitalsDaysNeeded = 7` (`Body.swift:140-155`, `Vitals.swift:84`). Last night's minutes: the brief's server value (includes a hand-logged night) replaces Health's for the shown day; Health nights from `VitalsStore.nights: [NightMinutes]` (31 days, asleep minutes keyed by wake day). 14 shown nights.

#### Scene 2 — Súly (`weightTile`, TSc:114-158), colours `VK.terheles2`/`VK.terheles`, art `kaja-ikon-weight`
Data `state.weight : TestState.Weight` from `testWeight(_ w: WeightReading, problem:, age:)` (TD:162-191); `w = weightReading(suly.snapshot, today:)` (`Body.swift:189`).
| Element | Source / format | Rule |
|---|---|---|
| Eyebrow | `VKEyebrow("Súly", VK.terheles2)` | |
| Goal line | `w.goal` `.title3 semibold`: `"Cél: \(testKg(target)) kg · fogyás/izomépítés/súlytartás"`, or `"Rutin: <word>"` if no target | only with a season (`hasSeason`); word from `SulyCourse` (`.cut/.bulk/.maintain`) |
| Hero number | `w.kg` = trend weight `testNum(trendKg)` ("82,4") + unit "kg"; fallback `big("–")` | trend = `SulyTrend.latestTrendKg ?? season.weight.trendKg` |
| Trend pace | `"Trend · \(pace)"`, pace `"−0,4 kg / hét"` (sign `+`/`−`/`±`, 1 dec, U+2212 minus), icon `arrow.up.right` / `arrow.down.right` (hidden when |rate|<0.05), colour `w.paceColor` | rate = `last4wRateKgPerWeek ?? weeklyRateKgPerWeek`. Colour = verdict vs the season's course (`weightVerdict(course:kgPerWeek:)`, `Body.swift:~160`): cut: negative=better(VK.better) positive=worse(VK.worse); bulk reverse; maintain/none/|r|<0.05 → neutral VK.ink2 |
| Latest weigh-in | `"\(latestWhen): \(latestKg) kg"` (`.headline`) + `latestDelta` (`.subheadline` ink2) | `latestWhen`: "Ma mérve"/"Tegnap mérve"/"N napja mérve"; `latestKg` = mean of the newest weigh-in day's logs (`testNum`, 1 dec); delta `"+1,3 kg a trendhez"`/`"−…"`/`"pont a trenden"` (diff of latestKg−trend rounded 0.1) |
| To-goal | flag icon (`flag.checkered`) + `toGoal`: `"Még \(testNum(r)) kg a célig"` or `"Elérted a célt"` (r<0.1) | season with target + trend only; remaining signed by course (cut: trend−target; bulk: target−trend; maintain: abs) |
| Note | `w.note` `.footnote` ink3 | `"A súlyodat most nem érem el."` if `suly.problem != nil && trendKg == nil`; else `"\(ageText) adat, nincs net"` when a cached snapshot is shown (`SulyStore.ageText`, nil on a past day) |
| Actions | `TestActionRow("Részletek" / "Mérés")` | §3 |

Not rendered although in the model: `Weight.series` (30-day trend), `Weight.lastWeighIn`. **There is no weight chart on the page** (only the Súly room has the curve).

#### Scene 3 — Testadatok és célok (`bodyTile`, TSc:160-202), colours `VK.regen`/`VK.alvas`, art `kaja-ikon-target`
Computed inline from `TestadatokStore` (not part of `TestState`):
```swift
goal   = TDGoalSummary(season: store?.season)                      // TestadatokCards.swift:9
series = (store?.history?.weeks ?? []).map { Double($0.appliedBaseKcal) }   // 12-week learned base
missing = store?.profile.map { tdMissing(profile:$0, hasGoal: store?.hasGoal ?? false, sleep: store?.sleep) } ?? []
hasData = store?.profile != nil || store?.energy != nil
m = testBodyScene(baseKcal: energy?.baseKcal, targetKcal: energy?.targetKcal, learned: energy?.baseSource == "learned",
                  hasGoal: goal != nil, missing: missing.count,
                  needMin: sleep?.targetMinutes ?? season?.season.sleepNeedMin, ageText: store?.ageText)
```
`testBodyScene(...) -> TestBodyScene` (TSM:19-34): `base` = `tdKcal(baseKcal)` (narrow-NBSP thousands, hu locale: "2 183") or "–"; `sourceLine` = `"Tanult alap"|"Képlet szerint"` + `" · mai keret \(tdKcal(target)) kcal"`; `footnote` = join " · " of ["Még nincs célod" (no goal), "alvásigény \(tdNeedText(min))" (= "7 ó 30 p"), "\(missing) adat hiányzik", ageText ("N órás adat" when offline)]; `wizard = missing > 0`; `primaryLabel` = wizard ? "Kitöltöm lépésről lépésre" : "Megnyitom".
Rendering: eyebrow "Testadatok és célok" (VK.regen2); **hasData**: "Napi alap" + `big(m.base,"kcal")`, `TDPill(text: goal.pill, color: VK.terheles, icon: goal.trajectory.symbol)` (pill = `"Fogyás · 80,0 kg"` / "Tartás"), `sourceLine`; **loading** (`store.loading`, no data): grey rounded rect 54 pt labelled "Betöltés"; **else** empty copy "Itt adod meg a testadataidat, a célodat és az alvásod időpontját. Ebből számolom a napi keretedet."; spark `TDSpark(values: series, hue: VK.regen).frame(height:90)` if `series.count > 1` (smooth line, area fade, last point lit); `footnote` (only when hasData). Bottom full-width capsule button (see §3). **There is no body figure** (see §5).

### 2.3 Egészségfigyelő summary card — `summaryCard` (TP:204-253), `.id("summary")`
`VKGlassCard(padding: 20)`; data `state.hero : TestState.Hero { headline, sentence, dial:(normal:Int,checked:Int)?, off:[String], tone: VKHeroTone, connect: Bool, loading: Bool }` from `testHero(_ s: BodySummary?, load:, inputs:)` (TD:118-141).
- Eyebrow "EGÉSZSÉGFIGYELŐ" (regeneracio light).
- **loading**: `VKSkeleton(h.sentence){3 VKBone + vkShimmer}` (waits 200 ms); else headline `.title3 semibold` + sentence `.subheadline`.
- `VKDialRing(value: normal, max: max(checked,1), word:"normál", hue:.regeneracio, size:96, endLabels:false, valueText:"normal/checked", accessibilityName:"Egészségfigyelő")` when `dial != nil`. At accessibility sizes the dial goes under the words (`AnyLayout` switch).
- "Off" chips: for each `h.off` name a red-dot capsule (`VK.worse` @0.18) in `ViewThatFits(HStack|VStack)`; `accessibilityHidden(true)` (the combined label carries it).
- `h.connect` → capsule button "Kapcsold össze" (44 pt min, hint "Megnyitja az Egészség app összekapcsolását") → `onConnect`.
- Combined a11y label: `"Egészségfigyelő. headline. sentence. N a M értékből normál."`.
Hero state table (priority order, `testHero`):
1. `summary != nil && load != .unavailable` → headline/sentence from `bodySummaryText(s)`: no `off` → "Minden a megszokott tartományban" / "N mért érték, mind a saját szokásos sávodban."; else "`<Item> magasabb|alacsonyabb|rövidebb`, … (max 3) és még K a szokásosnál" / (`meaningful` → "Ez gyakran fáradtság, kevés alvás vagy készülő betegség jele. Pihenj többet, és figyeld a következő napokat." else "N / M érték a saját szokásos sávodban."); dial=(normal,checked); off = flag item names; tone `.regeneracio` (all fine) or `.terheles`.
2. `.loading` → "Betöltöm…" / "Az Egészség adataidat olvasom.", `loading: true`, tone `.nodata`.
3. `.unavailable` → "Nem látom az Egészség adataidat" / "Kapcsold össze az Egészség appal, és az órád méréseit itt látod a saját szokásodhoz mérve.", `connect: true`, `.nodata`.
4. `.ready` and some vital still calibrating with data → "Még tanulom a szokásodat" / "Egy hét mérés után látom, mi a szokásos neked."; else "Ma még nincs friss mérés" / "Ha az óra szinkronizált, itt látod, a szokásos sávodban vagy-e." (both `.nodata`).
`bodySummary(vitals:sleep:sparse:)` (`Body.swift:258`): counts a fresh verdict for each of `VitalKind.watched` (restingHr, hrv, respRate, spo2, wristTemp), last night's length (`SleepStatus` inRange/longer = normal, shorter = off), and each `SparseKind` that is `fresh` (stale after 7 d, VO₂max 21 d); `off` flags carry direction; `meaningful` = ≥2 strain signals each "clearly off" (≥ half band-width past the edge). nil if nothing could be judged. Same summary feeds Ma's Egészségfigyelő card (`Ma/MaNapCarousel.swift:211`, via `maHealthSummary`/`maHealthSub`, TD:100-108).

### 2.4 Nudge card — `TDNudgeCard` (TestadatokCards.swift:53), `if showNudge` (TP:155-158), transition `.opacity.combined(with: .scale(0.97))`
Copy: "Pontosabb napi keret pár perc alatt" / "Hiányzik a célod vagy az életmódod. Ha végigmegyünk rajta együtt, pontosan tudom, mennyit egyél." with `VKBoopDot`, buttons "Beállítom" (primary, hint "Elindítja a vezetett beállítást") and a "later" button (lines 84-92). Visibility `TestTab.showNudge` (TP:32-36):
`TDNudge.shouldShow(profile:, hasGoal:, seasonKnown:, loaded: !t.loading && t.profile != nil, offline: t.offline, done: nudgeDone)` → `loaded && !offline && !done && profile != nil && ((!hasGoal && seasonKnown) || profile.activityLevel == nil)` (`TDShared.swift:67-75`). `done` persisted per account: `UserDefaults.standard[“testadatok.nudge.done.<userUUID>”]`; answering either button writes it (TP:38-41).

### 2.5 Metric groups — `ForEach(state.groups){ TestGroupCarousel(group:) }` (TP:159; TSc:9-30)
Three groups from `testGroups(_ i: BodyInputs, load:)` (TD:193-208). Each: `VKSectionTitle(group.title)` then, **if any metric `measured`**, `VKSceneCarousel(items: group.metrics, widthFraction: 0.82)` of `VKTrendCard`s with `.vkTint(m.hue, strength: 0.30)`; **else** a `VKCard` with the group's quiet empty sentence (`group.empty`).
| Group id / title | Empty copy | Metrics (id → card title, icon, hue, unit, value format) |
|---|---|---|
| `comp` "Testösszetétel" | "A mérleged testzsír- és izomtömeg-mérései itt jelennek meg." | `bodyFat` "Testzsír · 90 nap", `drop.fill`, VK.regen, `%`, `testNum` 1 dec (SparseKind.bodyFat, higherWorse); `leanMass` "Izomtömeg · 90 nap", `figure.strengthtraining.traditional`, VK.regen, `kg` (higherBetter) |
| `heart` "Szív és légzés" | "Az órád éjszakai mérései itt jelennek meg." | `restingHr` "Nyugalmi pulzus · 30 nap", `heart.fill`, VK.terheles, `/perc`, int (higherWorse); `hrv` "HRV · 30 nap", `waveform.path.ecg`, VK.regen, `ms`, int (higherBetter); `respRate` "Légzésszám · 30 nap", `lungs.fill`, VK.alvas2, `/perc`, 1 dec (higherWorse); `spo2` "Véroxigén · 30 nap", `drop.degreesign.fill`, VK.alvas2, `%`, int (higherBetter) |
| `other` "Erőnlét és hőmérséklet" | "A csuklóhőmérséklet és a VO₂max itt jelenik meg, ha az órád méri." | `wristTemp` "Csuklóhőmérséklet · 30 nap", `thermometer.medium`, VK.terheles2, `°C`; `vo2max` "VO₂max · 90 nap", `figure.run`, VK.regen, `ml/kg/perc`, int |
`VKTrendCard` (`ios/BoopKit/Sources/BoopDesign/Vilagos/VKChart.swift:84`): head icon+title; left big `VKNumber(value, unit)` or "Nincs mai adat" (ink3); `VKStatus` line; right `VKGlowLine` 150×70 (stacked under at large type via `ViewThatFits`) or "Még nincs elég adat" when < 2 values. Whole card is one a11y element with `m.accessibility`.
Per-metric rules:
- Vitals (`vitalMetric`, TD:219-238), from `VitalReading` (`Vitals.swift:40`): `value = r.today` formatted (`testNum` for respRate/wristTemp, `Int` rounded else). **Wrist temp is shown as deviation from your median** `testSigned(today − baseline)` ("+0,1") with the series and band shifted by the baseline; while learning (no baseline) as measured. Status mapping `verdict`: `.inRange`→normal; `.better`→"A szokásosnál jobb" (arrow.up.circle.fill, VK.better); `.worse`→"Magasabb/Alacsonyabb a szokásosnál" (above = today > band upper); `.calibrating`→"Még tanulom · h/7 nap"; `.missing`→"Ma nincs mérés" (ink3, minus.circle); `r == nil`→nil while loading else "Nincs mérés". Wrist temp polarity is `.neutral` → any out-of-band is worse. Overnight vitals fall back to last night's row when today's isn't written yet (`vitalReadings`, `Vitals.swift:~92-120`). Series = last 30 days with nil gaps; band = 20th–80th percentile of earlier days, ≥ 7 values. `measured` = any non-nil in series.
- Sparse (`sparseMetric`, TD:247-262): latest value; if not fresh → `.stale("N napja mérve")` (grey, `clock.arrow.circlepath`) — stale values are not counted in the summary; band needs ≥ 5 earlier measurements (`SparseKind.needed`), 90-day window, same-day values averaged; learning/status as above; no value → `.none`.
- Accessibility label `"<Name>, <value> <unit>, <status>"` or `", nincs mai adat"` / `", nincs mérés"`.

Page end: `.padding(.bottom, 170)` (clearance for the tab bar + accessory).

---

## 3. Interactions

| # | Control (anchor) | Gesture | Action / destination |
|---|---|---|---|
| 1 | `VKCalendarButton` (TP:185) | tap | `onCalendar` → `calendarOpen = true` → `.sheet` `VKCalendarSheet(selected: pastDay.flatMap(testNoon) ?? Date(), hue: .regeneracio, latest: Date()){ picked in calendarOpen=false; pick(picked) }.vkSheetStyle()` (TP:73-79). No `marks` passed (no dots in the calendar); future days dimmed; "Ma" button returns to today |
| 2 | `NaploWeekStrip` day | tap | `onPickDay(id)` → `pick(testNoon(id))` (TP:49) |
| 3 | `NaploWeekStrip` | horizontal swipe ≥50 pt (or VO actions "Előző hét"/"Következő hét") | `onWeek(±1)` → `pick(testNoon(NaploWeek.shift(selected, weeks:, today:)))` (never past today) |
| 4 | Scene carousel | horizontal paging (3 pages, dots) | `VKSceneCarousel` internal `@State current` |
| 5 | Sleep tile body (Button) | tap | `onSleep` → shell `open(.room(RoomEntry(.alvas), over: .test))` → pushes `ShellPage.room(RoomEntry(.alvas))` on the Test stack with zoom transition → `NapView(initialRoom: .alvas)` → `AlvasRoom` |
| 6 | "Részletek" (sleep) | tap | same `onSleep` |
| 7 | "Rögzítés" (sleep) | tap | `openPick(.quick(.sleep))` → shell sets `quick = .sleep` → sheet `SleepLogSheet(onDone: (String?) -> Void)` (`Capture/QuickSheets.swift:184`); toast text returned by `onDone`. Not day-aware (always the sheet's own `WhenChoice`), even when a past day is shown |
| 8 | Weight tile body | tap | `onWeight` → `open(.room(RoomEntry(.suly), over: .test))` → `NapView(initialRoom: .suly)` → `SulyRoom()` |
| 9 | "Részletek" (weight) | tap | same `onWeight` |
| 10 | "Mérés" (weight) | tap | `openPick(.quick(.weight))` → `WeightSheet(onDone:)` (`QuickSheets.swift:136`); after a save `ritmus.weightChanged()` bumps `weightTick` → `suly.load(force:true)` (TP:70) |
| 11 | Testadatok tile body (Button) | tap | `onTestadatok` → shell `push(.testadatok(.page))` → `TestadatokRoot(start: .page, onClose: pop)` (zoom id `ShellPage.testadatok(.page)`) |
| 12 | Testadatok primary capsule (TSc:190-196) | tap | `m.wizard ? onWizard : onTestadatok`; label `m.primaryLabel`. `onWizard` → `wizard = true` → `.fullScreenCover` (TP:62-68): `RutinWizardCover(launch: rutin.startLaunch(), hub: rutin){ Task{ await testadatok?.load() } }` if `RutinFeature.enabled` (default **true**, UserDefaults `rutinEnabled`) and a `RutinHub` exists, else `TDWizard(store: testadatok, suly: suly, first: 1, onClose:{ wizard = false })` |
| 13 | "Kapcsold össze" (summary card) | tap | `onConnect` → `connecting = true` → `.connectCover(link, isPresented:)` (`Connect/ConnectCard.swift:52`) → `fullScreenCover { ConnectFlow(link: link, showsBack: true, onDone:) }` (permissions → 60-day backfill) |
| 14 | Nudge "Beállítom" | tap | `onNudgeStart` = `answerNudge(); wizard = true` |
| 15 | Nudge "later" button | tap | `onNudgeLater` = `answerNudge()` (persist per account, animate away) |
| 16 | Trend cards / group carousels | horizontal paging only | no tap action, not buttons (a11y: one combined element each) |
| 17 | Scroll | tab bar folds on scroll down (`tabBarMinimizeBehavior(.onScrollDown)` in the shell) | |

No long-presses, no chart scrubbing, no range picker, no pull-to-refresh, no context menus on this page.

**Day switching (`pick`, TP:96-107)**: `next = (day >= today's calendar day) ? nil : day`; if unchanged → no-op; sets `pastDay`, clears `pastBrief`, and for a past day starts `Task{ let b = try? await morning.brief(for: next); if pastDay == next { pastBrief = b } }` (network, errors swallowed → nil). Today or later returns to the live page (`pastDay = nil`).

---

## 4. Header

`hero` (TP:180-201) inside `VKHeroPanel(tone: state.hero.tone)` (mesh gradient, bottom corners 40, extends up under the status bar):
- Row: `VKCalendarButton` (44 pt glass circle, label "Naptár", hint "Nap választása", `dynamicTypeSize ≤ xxLarge`), then a column: `Text("Test")` `.title2 bold` (header trait) and the date line `Text(dateLine)` `.subheadline` ink2.
- `dateLine = EdzesFulBuild.dateLine(selected)` (`ios/Boop/EdzesFul/EdzesFulBuilder.swift:60`): "december 10., csütörtök" (hu month + day + weekday) for the **selected** day.
- Week strip `NaploWeekStrip(days: week, onPick:, onWeek:, hue: .regeneracio, markWords: ("Volt mérlegelés.", "Nem volt mérlegelés."))` shown if `!week.isEmpty` (`ios/Boop/Naplo/NaploRows.swift:68`). `week = TestWeek.days(today:, selected:, weighIns:)` (TP:351) = `NaploWeek.days(today:selected:hasEntry:)`: Mon–Sun of the selected day; each `NaploWeekDay{ id yyyy-MM-dd, letter H/K/Sze/Cs/P/Szo/V, number, isToday, isSelected, isFuture, hasEntry }`.
  Marks: filled green gradient circle with check = **a weigh-in was logged that day** (`weighIns = Set(suly.snapshot.logs.map{ date.prefix(10) })`, TP:93; never for future days); empty ring = none (dimmer for future); selected day = tinted rounded rect; today (when not selected) = short green underline capsule; future days are disabled. VO label per day: "Sze 10. Ma. Volt mérlegelés." / "Nem volt mérlegelés." / "Még nem jött el." Strip container label "A hét napjai"; `dynamicTypeSize ≤ xxLarge`.
- **What changes on a past day** (picked via strip or calendar): date line; `bodyInputs(... past: true)`: Súly snapshot cut by `sulyAsOf(_:day:)` (TD:35-54: trend series up to that day, trend value that day, 4-week rate recomputed from the trend itself (nil without a point 28 d earlier, `weeklyRateKgPerWeek` nil), logs and fat/lean samples up to that day; season kept); vitals via `VitalsStore.readings(on: day)` (re-judged against the 30 days before, from rows already read — no new Health read); nights/sleep reading for that day (`sleepReading(... today: day)`); the brief for that day (sleep times, Alvás score, server last-night); sparse readings judged as of that day; `sulyAge` suppressed. **Unchanged on a past day**: eyebrow text "Alvás · tegnap éjjel", the Testadatok tile and nudge (always live), the two log buttons ("Rögzítés"/"Mérés" write to now/their own When picker, not to the picked day), the room destinations (open today's rooms).

---

## 5. Body figure / anatomy

**None on the Test page.** Search of `ios/Boop` and `ios/BoopKit/Sources` finds no silhouette/anatomy asset in Test, Testadatok, Suly or the Alvás room. The only body drawings in the app: `BoopDesign/Napkelte/BodyMap.swift:82` (muscle map for training) and `BoopDesign/Vilagos/VKMuscleMark.swift` (muscle-group mark), used by Edzés/Mezociklus, not by this page. Test tiles use only the decorative PNG assets `kaja-ikon-sleep|weight|target`; rows in Testadatok use SF Symbol `figure.stand` + asset `ikon-body-fat`.

**Profile sex field**: `TDProfile.sex: String?` — values **`"M"` / `"F"`** (`BoopCore/Testadatok/TestadatokWire.swift:13`, edit struct `TDProfileEdit.sex`, line 70). UI words: "Nő" / "Férfi" (`TestadatokPage.swift:396`, `Rutin/RutinSteps.swift:459`). Required by `TestadatokStore.saveProfile` (throws `.rejected(profileIncomplete)` without sex+height+birthDate; line 189-190) and by `tdMissing` (`TestadatokLogic.swift:17`, `case sex`). Onboarding copy: `Onboarding/ProfileStep.swift:8` (`@State sex: String?`), `BoopCore/OnboardingModel.swift:31`. No "gender"/"nem" model field elsewhere. Height: `TDProfile.heightCm: Double?`; `SulySnapshot.heightCm` (BMI input).

---

## 6. Charts

No Swift Charts anywhere on the page. All hand-drawn `Canvas`:
| Component | File | Inputs | Interaction |
|---|---|---|---|
| `VKGlowLine` (inside `VKTrendCard`) | `BoopDesign/Vilagos/VKChart.swift:9` | `values: [Double?]` (30 or 90-day series, gaps nil → line breaks), `band: ClosedRange<Double>?` (usual range as faint strip), `hue: Color`, `highlight: VKHighlight = .outside`, `lineWidth = 2.2`; base line `VK.curveBase`, parts outside the band redrawn in hue with glow, last point lit dot | none (`accessibilityHidden`) |
| `TestNightBars` | TP:305 | `nights: [Double?]` (14, minutes), `band: ClosedRange<Double>?`, `hue`, `light` | none |
| `TDSpark` | `Testadatok/TDShared.swift:263` | `values: [Double]` (12-week applied base kcal), `hue` | none |
| `VKDialRing` | `BoopDesign/Vilagos/VKDialRing.swift:71` | `value: Double?`, `max`, `word`, `hue: VKHue`, `size`, `endLabels`, `valueText`, `accessibilityName` | none (fills with 1 s animation, honours reduce motion) |
`vkSmoothPath([CGPoint])` (VKChart.swift:~76) = midpoint quadratic smoothing. Exact chart per scene: Alvás = bars, Súly = none, Testadatok = spark, vitals/sparse cards = glow line.

---

## 7. Route table (everything reachable from the page)

| Name | View type + init | Entered from | Presentation | Purpose |
|---|---|---|---|---|
| Calendar | `VKCalendarSheet(selected: Date, hue: VKHue, marks: Set<String> = [], latest: Date? = nil, onPick: (Date) -> Void)` | calendar button | `.sheet` + `.vkSheetStyle()` | pick a past day |
| Alvás room | `NapView(initialRoom: .alvas)` (env `\.roomEntry = RoomEntry(.alvas)`, `\.closeRoom = pop`) → `AlvasRoom(brief: Brief, ctx: MaiContext, onLink: (Brief.Link) -> Void)` (`Nap/AlvasRoom.swift:10`) | sleep tile / Részletek | push on Test stack (`ShellPage.room`) | sleep score dial, tabs Ma · Hét · Előzmények, night card ("Az éjszaka részletei" → `DetailSheet(.sleep)` via `onLink(.sleep)` → `SleepSheet`), three stats, hypnogram, icon grid (bedtime reminder, …), "Kérdezd meg Boopot…" → chat; info button → `ScoreInfoSheet(kind: .alvas)` sheet. Deeper screens keep as is |
| Súly room | `NapView(initialRoom: .suly)` → `SulyRoom()` (`Suly/SulyRoom.swift:6`, reads `SulyStore` from env) | weight tile / Részletek | push | pace ring (hero), segments Ma · Test · Napló (`SulyMa`, `SulyTest`, `SulyNaplo`, `SulyTabs.swift`), `.refreshable`, "plus" round button → `openPick(.quick(.weight))`, info sheet `SulyInfo`, goal row → `RoomEntry(.evad, tab:"Terv")` (Évad hidden → no-op), ask → chat |
| Testadatok és célok | `TestadatokRoot(start: TDLayerStart, onClose:)` → `TestadatokPage(store:suly:onClose:onHeti:onWizard:)` (`Testadatok/TestadatokPage.swift:15,85`) | third scene | push `ShellPage.testadatok(.page)` | base kcal + build bar, goal card (→ `TDGoalSheet(store:weight:onSaved:)`), learned-base card (→ `HetiTanulasPage(store:suly:onClose:)`), "Testem" card rows (sex/birth/height/bodyFat/activity → `TDEditSheet(editor: TDEditor, store:, healthFat:, onSaved:, onWizard:)`; weight row → `openPick(.quick(.weight))`; "adopt Health body fat"), sleep card (anchor editor), Kaja settings (`DietSettingsSheet`, `RhythmSheet`), wizard button |
| Heti tanulás | `HetiTanulasPage(store: TestadatokStore, suly: SulyStore?, onClose:)` | Testadatok learned card; also `TDLayerStart.het` (Ma's Monday card, not this page) | `.navigationDestination` | weekly learning (AI-free estimate), day tiles + marks |
| Wizard | `RutinWizardCover(launch: RutinLaunch, hub: RutinHub, finished:)` (`Rutin/RutinHub.swift:72`) or `TDWizard(store:suly:first:onClose:)` (`TDWizard.swift:11`) | tile primary (missing data), nudge, Testadatok | `.fullScreenCover` | guided setup (8 steps, `TDWizardPath`) |
| Health connect | `ConnectFlow(link: HealthLink, showsBack: Bool, onDone:)` (`Connect/ConnectFlow.swift:6`) | "Kapcsold össze" | `.fullScreenCover` via `connectCover` | permissions → 60-day backfill |
| Weight log | `WeightSheet(onDone: (String?) -> Void)` | "Mérés" | shell `quick` sheet | log a weigh-in (`WhenChoice`) |
| Sleep log | `SleepLogSheet(onDone: (String?) -> Void)` | "Rögzítés" | shell `quick` sheet | log a night (bed/wake/quality/when) |
| Chat (Boop) | `BoopTabView(onBack:onScreen:)` | bottom accessory "Kérdezd Boopot" (shell-level) | push `.chat` | not part of the page's own controls |
`ScoreDetailPage` / `RegeneracioCards` are **not** reachable from the Test tab (they belong to Ma). Other pushable shell pages (`.score`, `.aHeted`) are not linked from here. Hidden areas (`HiddenAreas.hidden`: penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok) are not opened from this page; `.alvas`/`.suly` are core rooms.

---

## 8. Deep links / launch flags (DEBUG only; `ios/README.md`, code in the files named)

Combine with `-preview shell` (local preview user; `PreviewTransport`, `PreviewVitalsReader`, `SulyPreview.store`, `EvadPreviewFixtures`).
| Flag | Where | Effect on the Test tab |
|---|---|---|
| `-vtab test` | Shell `applyPreview` | open the Test tab (also `ma|naplo|edzes`) |
| `-previewTest default\|off\|empty\|nohealth` | `TestTab.state` (TP:110) → `TestState.preview(_:)` (TS:84+) | spike state: normal / values off (rhr, hrv, sleep) / learning-empty / no Health |
| `-previewVitals none\|calibrating` | `Ma/PreviewVitalsReader.swift:10,32` | no Health (throws, `unavailable`) / 4 rows only (learning) |
| `-testDay yyyy-MM-dd` | TP:84 | open a past day; `-testCalendar YES` opens the calendar |
| `-testScroll sleep\|comp\|heart\|other` | TestPage (TP:168) | scroll to anchor id (also `summary` exists) |
| `-previewTestadatok page\|wizard\|het` | Shell | push Testadatok layer over Test; `empty` (new user, no profile/goal; combine with `-evadState empty`), `nudge` (shows the nudge card), `macard` (Ma); `tdOpen=page` with `empty/nudge` |
| `-tdSheet goal\|sex\|birth\|height\|bodyFat\|activity\|anchor\|diet`, `-tdScroll body\|sleep\|kaja` | TestadatokPage | Testadatok sheets/scroll |
| `-holdLoading YES` | `ReviewSwitch.holdLoading` | holds Testadatok (page) in skeleton; **the Test tab itself does not read it** |
| `-previewRoom alvas\|suly` (+ `-previewRoomSub`, `-previewRoomTab`) , `-previewHome suly -sulyTab Ma\|Test\|Napló`, `-sulyState full\|noseason\|empty\|offline\|error` | Shell/Kezdolap/SulyPreview | the deeper rooms. `-previewHome …` targets the old home (`KezdolapView`), not the Test tab |
| `-previewSheet sleep\|heart\|day` | `NapView.initialSheet` (NapView:133) | opens a detail sheet inside the Nap room; applies to the Nap room, not to the Test tab page |
| `-rutinEnabled YES/NO` | `RutinFeature.enabled` | which wizard the cover shows |
Chat-card screen name `"test"` (Shell `openScreen`) and `BoopDestination` routes can also land on `.tab(.test)`.

---

## 9. AI on the page

**No AI-generated content is rendered on the Test tab.** Everything is deterministic, computed on-phone: Egészségfigyelő headline/sentence = `bodySummaryText` (fixed Hungarian strings), statuses = percentile bands, weight verdicts = course rule. The only Boop touchpoint is the shell-level "Kérdezd Boopot" accessory (opens chat). The Alvás score / last-night come from the server brief (`Brief`, `dailyScores`), which itself is generated server-side, but the page shows only its numbers/times. One level out: Alvás room's "Kérdezd meg Boopot az alvásodról" and the Súly room's "Kérdezd meg Boopot a súlyodról" → `openDestination(.chat)`; Testadatok "Heti tanulás" shows the server's weekly base-learning estimate (`TDExplanation`/`TDWeeklyCard`, a statistical estimator, not an LLM).

---

## 10. API reference

### View-model types (app)
```swift
struct TestState { let hero: Hero; let sleep: Sleep; let weight: Weight; let groups: [Group] }   // TS:7
  Hero   { headline: String; sentence: String; dial: (normal: Int, checked: Int)?; off: [String]; tone: VKHeroTone; connect: Bool; var loading = false }
  Sleep  { lastNight: String?; times: String?; score: Int?; nights: [Double?]; band: ClosedRange<Double>?; status: TestStatus? }
  Weight { kg: String?; pace: String?; paceColor: Color; goal: String?; series: [Double]; lastWeighIn: String?;
           var paceUp: Bool?; var latestKg: String?; var latestWhen: String?; var latestDelta: String?; var toGoal: String?; note: String? }
  Metric : Identifiable { id, icon, title, value: String?, unit, status: TestStatus?, series: [Double?], band: ClosedRange<Double>?, hue: Color, accessibility: String, measured: Bool }
  Group  : Identifiable { id, title, empty: String, metrics: [Metric] }
struct TestStatus { text: String; color: Color; icon: String }  // statics: .normal .better .worse(_:) .learning(_:_:) .stale(_:) .none
enum TestScene: String, CaseIterable, Identifiable { case sleep, weight, body }          // TSM:4
struct TestBodyScene: Equatable { base, sourceLine?, footnote?, wizard: Bool; primaryLabel }  // TSM:10
struct BodyInputs { vitals: [VitalKind: VitalReading]; sleep: SleepReading?; sparse: [SparseKind: SparseReading]; weight: WeightReading; var summary: BodySummary? }  // TD:7
enum TestLoad { case loading, unavailable, ready }
```
Pure builders (all in TD unless noted): `bodyInputs(vitals:suly:brief:today:past:) -> BodyInputs` (@MainActor), `sulyAsOf(_:day:) -> SulySnapshot`, `testLoad(_ vitals: VitalsStore?) -> TestLoad`, `testState(_:load:brief:today:sulyProblem:sulyAge:) -> TestState`, `testBodyScene(baseKcal:targetKcal:learned:hasGoal:missing:needMin:ageText:) -> TestBodyScene` (TSM:19), `testNoon(_:) -> Date?`, `testDay(_:_:) -> String`, `testNum(_:_:)`, `testKg(_:)`, `testSigned(_:)`, `testAge(_:)`, `TestWeek.days(today:selected:weighIns:)`, `maHealthSummary`/`maHealthSub`. Testadatok helpers: `tdKcal(Int)`, `tdKg(Double,digits:)`, `tdNeedText(Int)`, `tdMissing(profile:hasGoal:sleep:) -> [TDMissing]`, `TDGoalSummary(season:)` (`line`, `pill`, `trajectory`, `targetKg`, `tempo`…), `TDNudge.shouldShow/key`.

### BoopCore types
| Type | Key members |
|---|---|
| `VitalsStore` (@MainActor @Observable) | `readings: [VitalKind: VitalReading]`, `vo2: [BodyMeasurement]`, `nights: [NightMinutes]`, `today: String`, `days: [DayTotals]`, `unavailable: Bool`, `loaded: Bool`; `load(force:) async`, `readings(on day:)` |
| `VitalKind` | `restingHr, hrv, respRate, spo2, wristTemp, steps, activeKcal`; `polarity`; `static watched` (first five) |
| `VitalReading` | `kind`, `today: Double?`, `series: [Double?]` (30 d), `normal: ClosedRange<Double>?`, `calibrating: Calibrating{have,need}?`, `baseline: Double?` (median), `status: VitalStatus` (`inRange, better, worse, calibrating, missing`) |
| `SparseKind` / `SparseReading` | `bodyFat, leanMass, vo2max`; `latest`, `ageDays`, `series`, `normal`, `calibrating`, `fresh`, `status`; `sparseReading(_:_:today:)` |
| `SleepReading` | `lastNight: Int?` (min), `nights: [Double?]` (14), `normal`, `calibrating`, `status: SleepStatus` (`inRange, shorter, longer, calibrating, missing`); `sleepReading(nights:serverLastNight:today:shown:)` |
| `WeightReading` | `trendKg, kgPerWeek, verdict: WeightVerdict, course: SulyCourse, hasSeason, targetKg, series: [Double], lastWeighInDaysAgo: Int?, latestKg`; `weightReading(_:today:)` |
| `BodySummary` | `checked, normal, off: [BodyFlag{item: BodyItem, direction}], meaningful`; `bodySummary(vitals:sleep:sparse:)`, `bodySummaryText(_:)` |
| `SulyStore` | `snapshot: SulySnapshot?` (`season: EvadOverview?`, `trend: SulyTrend?`, `logs: [SulyLog]`, `fatPct/leanKg: [SulyBodySample]`, `heightCm`, `fetchedAt`), `age`, `offline`, `problem: PlanFetchError?`, `loading`, `score`, `head`, `bmi`, `ageText`; `load(force:)` |
| `TestadatokStore` | `profile: TDProfile?`, `energy: TDDayEnergy?` (`baseKcal, plannedMovementKcal, extraMovementKcal, balanceKcal, targetKcal, baseSource "formula"/"learned", baseConfidence`), `sleep: TDSleepGoal?` (`targetMinutes, anchor, anchorTime, isSet`), `history: TDHistory?` (`weeks[].appliedBaseKcal`), `card`, `explanation`, `season`, `offline`, `problem`, `loading`, `seasonKnown`, `hasGoal`, `ageText`; `load()`, `saveProfile(_:)`, `applyGoal(_:)` |
| `TDProfile` | `sex "M"/"F"`, `heightCm`, `birthDate yyyy-MM-dd`, `bodyFatPct`, `activityLevel DESK/MIXED/PHYSICAL`, `stepsPerDay` |
| `MorningStore` | `brief: Brief?`, `brief(for day:) async throws -> Brief`; `Brief.day.sleep: {bedtime, wakeup, totalMin, deepMin, remMin, hypnogram…}?`, `dailyScores(_:) -> [ScoreRing]` |
Design kit used: `VKSceneCarousel<Item, Page>(items:widthFraction:height:fullBleed:page:)`, `VKTrendCard(icon:title:value:unit:status:series:band:hue:accessibility:)`, `VKGlowLine`, `VKDialRing`, `VKHeroPanel(tone:)`, `VKGlassCard(padding:radius:content:)`, `VKCard`, `VKSectionTitle`, `VKStatus(_:color:icon:)`, `VKNumber`, `VKEyebrow`, `VKSkeleton`/`VKBone`/`vkShimmer`, `VKCalendarButton`, `VKCalendarSheet`, `NaploWeekStrip`, `vkZoomSource/vkZoomPage`, `vkSceneFade`, `vkTint`. Colours: `VK.alvas/alvas2`, `VK.terheles/terheles2`, `VK.regen/regen2`, `VK.better/worse/ink/ink2/ink3/curveBase/ground/track`.

---

## 11. Accessibility, motion, tests

**Accessibility present**: "Test" title has `.isHeader`; summary card is one `.ignore` element with a full sentence label (+ dial values), off-chips hidden to avoid duplicates, connect button 44 pt + hint; dial at 96 pt moves under text at accessibility sizes; scene tiles' main buttons `.combine` with hints ("Megnyitja az éjszaka részleteit", "Megnyitja a Súly részleteit", "Megnyitja a testadatokat és a célokat", wizard variant "Elindítja a vezetett beállítást"); carousel pages labelled "i. / n" and the carousel degrades to a vertical stack at `isAccessibilitySize`; `TestActionRow` is `ViewThatFits` HStack→VStack with 50 pt min height; `TestNightBars`, `VKGlowLine`, `TDSpark` hidden (data duplicated in labels); trend cards one element each with a spoken label incl. status; week strip VO labels + "Előző hét/Következő hét" actions, `dynamicTypeSize ≤ xxLarge` on strip, calendar button; `VKSceneCarousel` dots reduce-motion aware; skeleton labelled ("Betöltés"). Motion: `vkShimmer` skeleton, `.smooth` on nudge dismissal (not reduce-motion aware in `TestTab`), dial 1 s fill honours reduce motion, scene carousel dot animation nil under reduce motion.
**Tests**: `ios/BoopTests/TestTabTests.swift` (wristTempShownAsDeviation, staleSparseIsGreyWithAge, missingIsNeverZero, groupWithNothingMeasuredIsEmpty, heroOffersConnectWithoutHealth, connectWinsOverAnOldScalePicture, heroNamesWhatIsOff, weightPaceColouredByCourse, weightCardShowsTheLatestWeighInAgainstTheTrend, weightCardSaysReached…, weightCardHasNoGoalLines_withoutASeason, maCardWaitsForHealthBeforeSayingAllIsNormal, sulyAsOfCutsAtThePickedDay), `BoopTests/TestWeekTests.swift`, `BoopTests/TestScenesModelTests.swift` (sceneOrder, missingDataOffersWizard, completeDataOffersOpen, emptyStateTexts, formulaSourceAndOfflineAge), `BoopTests/TestadatokPathTests.swift` (wizard path, nudge once/per-account, tempo), `ios/BoopKit/Tests/BoopCoreTests/VitalsTests.swift` (12) and `VitalsBodyTests.swift` (21). No snapshot/UI tests of the page view itself.

---

## 12. Traps for a rebuild

1. **Page-level presentations must stay on `TestTab`** (calendar `.sheet`, wizard `.fullScreenCover`, `connectCover`): boop-ios.md §9 says the shell's sheets/covers must stay free; moving them into scene tiles/carousel pages makes them unpresented. Quick-log sheets are the shell's, reached via `openPick` — keep that, don't instantiate `WeightSheet` locally.
2. **Zoom transition ids**: tile `.vkZoomSource(ShellPage.room(RoomEntry(.alvas)))`, `.room(RoomEntry(.suly))`, `.testadatok(.page)` must equal the pushed `ShellPage` values or the push degrades to a plain push (and `RoomEntry` is Hashable incl. `tab/sub`). A new visual must still provide a source for each of the three.
3. **Duplicate scroll ids**: `TestGroupCarousel` is `.id(g.id)` in `TestPage` and its `VKSectionTitle` is `.id(group.id)` too; `-testScroll` only works because anchors resolve to the first. Keep unique anchors if you keep the debug scroll.
4. **`state` is rebuilt on every body pass** (pure functions of the stores + `pastDay/pastBrief`); do not cache — the stores are `@Observable` and optional (nil in signed-out/preview paths; every branch must cope with nil stores).
5. **`vitals.today` is the Health read's day**, falling back to `testDay(Date())`; "today" for the strip/`pick` uses `testDay(Date())` — two sources; midnight can differ until the next `vitals.load()`.
6. **Past day** needs `morning.brief(for:)` (network, `try?`): until it lands `pastBrief == nil` → sleep score/times blank, `serverNight` nil (Health nights alone). Vitals for a past day are re-judged from the 90 rows read, so days before the read window show "Nincs mérés"/learning. Future/today picks always collapse to live (`pastDay = nil`).
7. **Wrist temperature is a deviation (± °C) against your median** and its series/band are shifted — a rebuild that plots raw `series` will misdraw. While learning (no baseline) it is as measured.
8. **Never render a missing value as 0**: nil → "–", "Nincs mai adat", "Nincs éjszaka", dotted stub bar, "Nincs mérés". `measured` decides carousel vs the one-line empty card per group; `series.count < 2` → "Még nincs elég adat".
9. **Hungarian formatting is hand-rolled**: `testNum` uses `hu_HU` decimals (comma), `tdKcal` uses U+202F thousands, minus is U+2212, "ó"/"p" sleep units, "kg / hét". Keep these helpers; do not re-format with `Text(value, format:)`.
10. **Weight model has unused fields** (`series`, `lastWeighIn`) — available for a new weight curve without new data plumbing; `sulyAsOf` keeps `ewmaSeries` filtered so a past day's curve is already consistent.
11. **Egészségfigyelő sentence rule** ("Ez gyakran fáradtság…") only when `meaningful`; the connect offer wins over any older scale picture (`load != .unavailable` check); Ma's card shares the same builder — don't fork it.
12. **Testadatok scene logic**: `wizard` (missing data) switches the primary button between the wizard cover and the page; `hasData` is `profile != nil || energy != nil`; the loading bone shows only while `store.loading` and no data; offline age shows only in the footnote. `RutinFeature.enabled` (default true) decides which wizard presents — both paths must keep reloading `testadatok` on finish (Rutin) / close.
13. **Nudge flag** is per account in `UserDefaults` (`testadatok.nudge.done.<uuid>`) and is read in a `.task(id: testadatok != nil)`; `nudgeDone` starts `true` to avoid a flash. Keep the order (flag read before `load()`).
14. **`Rögzítés`/`Mérés` are not day-aware** and `TestActionRow` is the only entry for logging on this page (the global "+" also logs sleep/weight). Don't drop them when restyling.
15. **Layout facts the old view relies on**: scene carousel fixed `height: 450` only up to Dynamic Type `.large` (min-height above, folds to a VStack at accessibility sizes); `padding(.bottom, 170)` clears the folding tab bar + accessory; `VKHeroPanel` has `padding(.top,-400)` and `allowsHitTesting(false)`; `BarFloor()` overlay is added by the shell.
16. **Name clash**: "Test" appears as (a) the tab, (b) `SulyTest` sub-tab in the Súly room, (c) `Sport/Test/SportTest.swift`, (d) `TestadatokStore` ("Testadatok") — grep carefully; `TestPage.hero` (view) vs `TestState.hero` (data).
17. **iOS floor**: shell uses iOS 26+/27 APIs (`Tab(role:)`, `tabViewBottomAccessory`, `glassEffect`); the calendar button and sheet use `glassEffect`.
