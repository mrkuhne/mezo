# Audit: Ma (Today) tab — functional inventory and API surface

Scope: `MaPage` and everything it renders, plus `ScoreDetailPage`. Paths are relative to `ios/` (`Boop/` = app, `BoopKit/Sources/...` = kits). All claims verified in code unless marked UNVERIFIED. Today = 2026-12-13 in repo time; no code was changed.

## 1. Entry and wiring

Constructed in `Boop/Shell/VilagosShell.swift:83-85` inside `tabPage(.ma)`, within a per-tab `NavigationStack(path:)` (`VilagosShell.swift:48-56`, `.vkZoomScope(zoom)`, navigation bar hidden):

```swift
struct MaPage: View {                                   // Boop/Ma/MaPage.swift:9
    let onScore: (ScoreKind) -> Void                    // ring tap -> open(.score(k)) = push ShellPage.score(k) on the visible tab (VilagosShell.swift:175)
    let onTab: (VKTab) -> Void                          // Sport slide -> .edzes, Health slide -> .test; = select(t) (VilagosShell.swift:157), sets @SceneStorage("vtab")
    let onRoom: (RoomEntry) -> Void                     // Kaja slide -> RoomEntry(.fuel); Szokások „Rögzítem" -> $0.room; = open(.room($0, over: nil))
    let onChat: () -> Void                              // Boop scene, NapErtekelesSheet „Kérdezem Boopot" -> open(.chat) (push ShellPage.chat)
    var onHeti: () -> Void = {}                         // Heti tanulás card -> push(.testadatok(.het))
    var onHeted: () -> Void = {}                        // „A heted" Monday scene -> push(.aHeted)
}
```

`push` ignores a page equal to the stack top (`VilagosShell.swift:181-188`). `open(.tab)` clears every stack.

Environment dependencies (all `@Environment`, optional unless noted; injected by `Boop/RootView.swift:103-126` unless said otherwise; preview variants built in `RootView.swift:182-215`):

| Property (MaPage.swift) | Type | Defined | Injected |
|---|---|---|---|
| `morning` (:20) | `MorningStore?` | `BoopKit/.../Morning/MorningClient.swift:17` | RootView:104 |
| `vitals` (:21) | `VitalsStore?` | `.../Vitals/VitalsStore.swift:7` | RootView:126 |
| `food` (`\.foodClient`, :22) | `FoodClient?` | BoopCore | RootView:106 |
| `openAccount` (:23) | `@MainActor @Sendable () -> Void` | `Boop/Shell/AccountSheet.swift:8` | `ShellView.swift:154` (opens the account sheet, a shell-level sheet) |
| `scenePhase` (:24) | `ScenePhase` | system | system |
| `ritmus` (:25) | `RitmusEnvironment?` | `Boop/Ritmus/RitmusEnvironment.swift:13` | RootView:105 |
| `link` (:26) | `HealthLink?` | `Boop/Connect/HealthLink.swift:10` | RootView:103 |
| `testadatok` (:27) | `TestadatokStore?` | `.../Testadatok/TestadatokStore.swift:17` | RootView:115 |
| `dayReviews` (:28) | `DayReviewStore?` | `.../Napertekeles/DayReview.swift:110` | RootView:117 |
| `rutin` (:29) | `RutinHub?` | `Boop/Rutin/RutinHub.swift:25` | RootView:116 |
| `evadStore` (:30) | `EvadStore?` | `.../Evad/EvadStore.swift:11` | RootView:113 |
| `szakertok` (:32) | `SzakertokStore?` | `.../Szakertok/SzakertokStore.swift:8` | RootView:120 |
| `szokasok` (:33) | `HabitStore?` | `.../Szokasok/HabitStore.swift:18` | RootView:121 |
| `aHeted` (:19) | `AHetedStore?` | `.../AHeted/AHetedStore.swift:41` | RootView:119 |
| `reduceMotion` (:41) | `Bool` | system | system |

Children additionally read: `SulyStore?` (Health slide, `MaNapCarousel.swift:206`), `MorningStore?` (again), `RitmusRouter?` (`SzakertokRow.swift:12`), `HabitStore?` (Szakértők sheet), `TestadatokStore?` (`AHetedMaScene`), `\.vkZoom` namespace (kit).

Local `@State` (MaPage.swift:34-52): `szokasokRoom`, `szokasWizard: SzWizardLaunch?`, `rutinLaunch: RutinLaunch?`, `rutinPage`, `rutinZoom = "rutin-card"`, `connecting`, `etel = EtelStore()`, `kaja: KajaDay?`, `pastDay: Date?`, `pastBrief: Brief?`, `pastFailed`, `calendarOpen`, `yesterdayOpen: DayReview?`.

A new look must keep these page-level, not inside child cards: all `.task`/`.onChange`/`.sheet`/`.fullScreenCover`/`.navigationDestination` modifiers (MaPage.swift:86-128), they hang on the ScrollViewReader, not on cards.

## 2. Data sources

### 2.1 MorningStore (`MorningClient.swift:17`) — the brief
- Reads: `brief: Brief?` (today's), `problem: MorningProblem?` (`.offline|.server|.limit|.noSession`), `loading: Bool` (any load in flight), `moving`, `conflictKept`.
- Methods used by Ma: `brief(for: "yyyy-MM-dd") async throws -> Brief` (past day; does not replace store state, :112-ish), `load(date: Date) async` (retry button). Others exist but Ma does not call: `regenerate()`, `moveSession(to:)`, `undoMove()`, `decide(observation:true:)`, `keepConflict()`.
- Loading is NOT done by MaPage. `MorningTriggers` (`Boop/Nap/NapView.swift:259`, mounted in `VilagosShell.swift:~96` via `.background { MorningTriggers(store:) }`) calls `load(date: Date())` on appear, on `scenePhase == .active`, on `ritmus.sleepTick` and `ritmus.checkInTick` changes and on `NSCalendarDayChanged`. Store shows a 24 h cached brief first (`showSaved`, `ServerCache`, endpoint `brief`).
- `Brief` (`BoopKit/.../Morning/Brief.swift:10`) fields Ma reads: `date`, `generatedAt: Date`, `brief: [Line]` (Boop text lines), `metrics` via `metric(.forma|.alvas)` (`score`, `caption`, `headline`, `sentence`), `terheles: Terheles?` (`score`, `targetMin/Max`, `state .nodata|.learning|.under|.in|.over`, `personal`, `week`), `regeneracio: Regeneracio?` (`state .ok|.estimate|.nodata`), `day: Day` (`sleep`, `bedtimeTarget`, `steps`, `stepsGoal`, `activeKcal`, `session`, `sport[]`, `meals[]`, `checkins[]`, `kcalSoFar`, `kcalTarget`, `proteinG`, `proteinTarget`, `carbsG`, `fatG`, `deepSleepWeek`, `restingHrWeek`).

### 2.2 Pure functions over Brief (BoopCore/Scores, reuse as is)
- `func dailyScores(_ brief: Brief?) -> [ScoreRing]` (`Scores/DailyScores.swift:42`), always `[terheles, regeneracio, alvas]`. `ScoreRing`: `kind: ScoreKind`, `percent: Int?` (nil = no data, never 0; Terhelés may exceed 100), `band: ClosedRange<Int>?`, `caption: String` („Mai cél 20–40 %" / „Ma még nincs cél" / „Nincs mai adat" / „Becslés" / Forma caption-or-headline / sleep „7 ó 46 p"), `accessibility: String`, `fraction`, `over`. Ma-side extension `MaPage.swift:341-362`: `dialState: VKDialState` (.nodata/.normal), `dialHue: VKHue`, `dialBand: ClosedRange<Double>?` (clamped 0...100), `dialText: String?`.
- `func dayTimeline(_ brief: Brief) -> [TimelineEntry]` (`Scores/DayTimeline.swift:18`): sleep first, then check-ins, meals, workout, sports, bedtime sorted by `"HH:mm"`; entries without a time are dropped. `TimelineEntry{id, kind(.sleep|.checkin|.meal|.workout|.sport|.bedtime), time, title, detail, planned}`. Ma ext `Kind.symbol/art/color` (`MaCards.swift:~90-115`).
- `func maiCopy(_ brief: Brief, _ key: MetricKey) -> MaiCopy` (`Boop/Nap/MaiView.swift:58`): Boop scene title = `maiCopy(brief, .forma).headline`.
- `func sleepDuration(_ minutes: Int) -> String` („7 ó 46 p").

### 2.3 Other stores and what Ma calls
| Store | Reads | Load trigger |
|---|---|---|
| `VitalsStore` (`VitalsStore.swift:7`, `@MainActor @Observable`) | `readings: [VitalKind: VitalReading]`, `today: String`, `loaded`, `unavailable`, `nights`, `days`, `vo2`; `readings(on:)` | `.task(id: vitals != nil) { await vitals?.load() }` (MaPage:86) and on scenePhase active; `load(force:)` self-throttles 10 min. Never at launch by itself. |
| `FoodClient.kajaDay(on: Date, week: Bool) async throws -> KajaDay` (`KajaClient.swift:18`) | only `KajaDay.score: Int?` is used (Kaja „pont" pill) | `loadFood()` (MaPage:132): `.task`, scenePhase active, `ritmus.mealDraftsTick` change. Failure is silent (`try?`), `kaja` stays old/nil. |
| `EtelStore` (local `@State etel`, `Boop/Etel/EtelRoom.swift:35`) | nothing is rendered from it; `loadDay(food:now:)` is called in `loadFood()` only | same as above. Purpose UNVERIFIED (likely warms the shared day cache); a rebuild may keep or drop it, nothing on Ma reads `etel`. |
| `TestadatokStore` (`:17`) | `card: TDWeeklyCard?` (Monday card) | `.task(id: testadatok != nil) { loadCard() }`, scenePhase active. Action: `dismissCard() async` („Rendben"). |
| `AHetedStore` (`:41`) | `cardOpen: Bool` (= not done this week and week has content), `current`, `range`, `streak`, `steps(hasHeti:)`, `done(hasHeti:)` | `.task(id: aHeted != nil) { load() }` (10 min re-ask), scenePhase active. |
| `SzakertokStore` (`:8`) | `today: SzakertokToday?` (`cards: [SzCardData]`, `available`), `rowAvailable`, `errorLine`, `decisions` | `.task(id:)` + scenePhase active + `SzakertokRow .task { load() }`. Actions: `tick(did:)`, `answer(claimID:kind:)`, `measure(_:)`, `decide(experimentID:_:)`, `loadPage()`. |
| `HabitStore` (`:18`) | `snapshot`, `chains: [SzChainView]`, `phase (.idle,.cached,.fresh,.failed,.offline)`, `errorLine`, `lastTicked`, `eveningLead`, `lancaidPending`, `lancaidRunning`, `lancaidRemaining` | `.task(id: szokasok != nil) { if SzokasokFeature.enabled { refresh() } }` + scenePhase. Actions: `tick(_ key)`, `applyLancaid(_:) async -> Bool`. |
| `EvadStore` (`:11`) | `overview: EvadOverview?` (`head{title,week,weeks}`, `season{title,startDate,endDate,weeks}`, `weight{series,projection,trendKg,targetKg}`, `pillars{food.trainDayKcal/restDayKcal, sleep.needMin/bedtime, block.gymDays/title}`) | `.task(id: rutin != nil) { if RutinFeature.enabled { rutin?.reload(); await evadStore?.load() } }` |
| `RutinHub` (`RutinHub.swift:25`) | `saved: RutinDraft?`; `startLaunch() -> RutinLaunch`; `reload()` | same task as Evad |
| `DayReviewStore` (`DayReview.swift:110`) | `review(for:)`, `yesterday: String` | `.task(id: dayReviews?.yesterday)` -> `load(yesterday)`; scenePhase active -> `load(yesterday, force: true)` (MaPage:108-109). Today/future days have no review. |
| `HealthLink` (`HealthLink.swift:10`) | `connected`, `sync.phase`, `sync.totals`; `syncNow() async` | via `napEmptyState(link)` (NapView.swift:203); `.connectCover(link, isPresented: $connecting)` |
| `SulyStore` | `snapshot` | Health slide: `.task(id: suly != nil)` sleeps 2 s then `suly?.load()` (MaNapCarousel:251-255). Deliberately delayed. |
| `RitmusRouter.shared` | `szokasokChain: String?` | `.onChange(initial: true)`: a non-nil chain is cleared and `szokasokRoom = true` (deep link to the Szokások room, MaPage:95-99) |

Pull-to-refresh: NONE (no `.refreshable` on Ma). Refresh happens only through appear, scenePhase `.active`, the problem card „Újra" and the empty card retry.

## 3. Content inventory, in on-screen order

Page skeleton (`MaPage.body`, :57-76): `ScrollViewReader > ScrollView > VStack(spacing: VK.gap)`: `hero.id("top")`, then a 16 pt padded VStack of `[skeleton] + sections + [empty card]`, `.padding(.bottom, 170)` (room for the Ask-Boop accessory and tab bar), indicators hidden, background `VK.ground`. The tab bar folds on scroll (`.tabBarMinimizeBehavior(.onScrollDown)`, VilagosShell:62), so the page must stay a vertical `ScrollView` that the TabView can observe.

### 3.1 Hero panel (:141-159)
`VKHeroPanel(tone: brief == nil ? .nodata : .ma)` as background, bottom padding 26, extends under the status bar.

Header row (:161-190), whole row `dynamicTypeSize(...accessibility2)`:
1. `VKCalendarButton` (top-left, 44 pt glass circle, label „Naptár", hint „Nap választása") -> `calendarOpen = true`.
2. Date title: `maHeadDate(pastDay ?? Date())` e.g. „Dec. 13., Vasárnap" (`.title3.semibold`, header trait; VO label „Ma, dec. 13., vasárnap" for today, the plain date for a past day).
3. Only on a past day: capsule glass button „Vissza a mai napra" -> `pick(nil)`.
4. Trailing 44 pt glass circle `person.crop.circle`, label „Fiók" -> `openAccount()` (shell sheet). `dynamicTypeSize(...xxLarge)`.

Three score dials (:143-155): `ForEach(dailyScores(brief))` -> `Button { onScore(ring.kind) } label: MaDialScore(ring:, waiting:)`. Each has `.buttonStyle(.plain)`, `.vkZoomSource(ShellPage.score(ring.kind))`, hint „Megnyitja a \(title) részleteit", and `.disabled(pastDay != nil)` (dials are inert on a past day).
`MaDialScore` (:365-395, size 100): `VKDialRing(value: percent as Double?, word: nil, hue: ring.dialHue, band: ring.dialBand, state: ring.dialState, size: 100, endLabels: false, valueText: ring.dialText, accessibilityName: kind.title, over: ring.over)`; under it `kind.title` (Terhelés / Regeneráció / Alvás, `.subheadline.semibold`, 1 line, scale 0.7) and `ring.caption` (`.caption`, 2 lines) or, while `waiting`, a shimmering `VKBone(62, height: 10)`. `dynamicTypeSize(...xxLarge)`; `accessibilityElement(.ignore)` label = `ring.accessibility` or „\(title), töltöm" while waiting. Dial number has no „%" sign (captions/VO keep it).
Terhelés dial extras: `band` lights the rim as the target zone; `over` (>100 %) draws a bright bar past the arc end.

### 3.2 Loading skeleton (:62) — `MaPlaceholderCards` (`MaCards.swift:64`)
Shown while `waiting` (see section 4). `VKSkeleton("A nap betöltése folyamatban")` (Boop face bone, headline bones) + two `VKSkeletonCard`s (hidden from VO). Transition `.opacity`; page animates `VKMotion.reveal` on `waiting` (:107), skipped under Reduce Motion.

### 3.3 Sections, in the order produced by `maSections(...)` (`Ma/MaSections.swift:10-22`; `MaSection` enum)
Order (today): `problem`, `boop`, `tanulas`, `napCarousel`, `szokasok`, `rutinScene|rutinCard`, `szakertok`, `timeline`. A past day: only `problem`, `boop`, `napCarousel`, `timeline` (and only when a brief exists). Conditions:
- `problem` if `problemNote != nil`; `boop`/`napCarousel`/`timeline` if `brief != nil`; `tanulas` if today and (`testadatok.card != nil || aHeted.cardOpen`); `szokasok` if today and `SzokasokFeature.enabled && szokasok.snapshot != nil`; Rutin if today and `rutinState != nil` (scene when `.active`, else card); `szakertok` if today and `szakertok.rowAvailable`.
- Tanulás, Szokások, Rutin, Szakértők do not wait for the brief (they can render above an absent brief).
- Pure and unit-tested (`MaSectionsTests`); keep it as the ordering authority.

**(a) Problem card** `problemCard` (:325-338), `VKCard`: `wifi.exclamationmark` icon (hidden), text, button „Újra" (past day -> `pick(day)`; today -> `morning.load(date: Date())`). Texts from `problemNote` (:293-300): past day failed „Ezt a napot most nem érem el."; with a brief but a problem „Nem frissült — nincs net." (offline) / „Nem frissült."; no brief: „Nincs net — amint visszajön, betöltöm a napot." / „Most nem érem el Boopot."

**(b) Boop scene** `boopScene` (:273-286) -> `MaBoopScene` (`MaScenes.swift:9`), edge to edge (`.padding(.horizontal, -16)`, `.id("scene")`), `vkSceneFade()` warm gradient band:
- `VKBoopFace(size: 64)`, eyebrow „BOOP", time line „ma HH:mm" (today) or „HH:mm" (`maClock(brief.generatedAt)`).
- Title: `maiCopy(brief,.forma).headline`, fallback „Boop üzenete" (serif largeTitle).
- Body: `brief.brief.map(\.text).joined(" ")`, fallback „Még gyűjtöm a mai képet." (title3, lineLimit 5).
- Pill „Beszéljük meg ->" (visual only, hidden from VO). The whole block is one Button -> `onChat()`; VO label „Boop üzenete: \(title). \(text)", hint „Megnyitja a beszélgetést Booppal".
- Optional second row (today only, only when `dayReviews.review(for: yesterday)` exists): `VKBoopCardRow(title: "Boop a tegnapodról", subtitle: review.preview (first sentence), hint: "Megnyitja Boop rövid értékelését a tegnapi napról")` with chevron.right -> `yesterdayOpen = review` (sheet 6.3). `yesterdayReview` is nil on a past day.

**(c) Tanulás slot** (:249-259), mutually exclusive, A heted wins:
- `AHetedMaScene` (`Boop/AHeted/AHetedEntry.swift:32`) when `aHeted.cardOpen` (Monday until „Kész a hetem"): `VKEyebrow("A heted")` + `store.range` chip; title `week.memoir?.title ?? "Átnézzük a hetedet"`; `VKDialRing(done/steps, size 72)` if `steps > 0`; „\(asks.count) gyors kérdés vár" or „Elolvasod két perc alatt"; `ahWaitingLine(week)` („3 minta · 5 dolog rólad · kb. 2 perc"); `AHetedStreakChip(weeks:)` if `streak > 0`; CTA „Folytatom" (done>0) / „Kezdjük". Tap -> `onHeted()`. `.vkZoomSource(ShellPage.aHeted)`, `.id("heted")`. Slow repeating glow animation unless Reduce Motion. Child `.task` calls `testadatok.loadExplanation()` when no weekly card for the reviewed week.
- else `MaTanulasScene` (`MaScenes.swift:216`) when `testadatok.card != nil`: chips „HETI TANULÁS" + `tdWeekRange(card.weekStart)`; big `tdSigned(card.stepKcal)` „kcal"; `tdCardHeadline(card)`; `strike(appliedBase - step) -> appliedBase kcal`; 7 day dots (H K Sz Cs P Sz V, first `usableDays` lit; VO „\(n) jó nap a hétből"); optional `tdSuspiciousLine(card)` row with question icon; two buttons „Megnézem" -> `onOpen` = `onHeti()` and „Rendben" -> `testadatok.dismissCard()` (hint „Elrejti a kártyát"). `ViewThatFits` horizontal/vertical buttons. `.vkZoomSource(ShellPage.testadatok(.het))`. Transition opacity+scale 0.96 (opacity only on Reduce Motion); page animates `testadatok?.card` with `.smooth`.

**(d) „A mai napod" carousel** `MaNapCarousel` (`MaNapCarousel.swift:6`), `.id("mid")`: `VKSectionTitle("A mai napod")` + `VKSceneCarousel(items: slides, height: 300)`. `slides` = `[kaja, sport, health]` today, `[kaja, sport]` on a past day. Constructed with `kajaPoints: pastDay == nil ? kaja?.score : nil`, `vitals: pastDay == nil ? vitals : nil`. At accessibility Dynamic Type sizes the carousel becomes a vertical stack (kit). Dots under it (hidden from VO), per-page VO label „i. / n.".
- **Kaja slide** (`MaKajaSlide`, :62): label chip „KAJA", pill „\(points) pont" if `KajaDay.score` known; big `maThousands(day.kcalSoFar)` + „/ \(kcalTarget) kcal"; three macro columns `VKMacroChip` + `MaMacroBar`: protein `proteinG/proteinTarget`, carbs `carbsG` vs `kcalTarget*0.5/4`, fat `fatG` vs `kcalTarget*0.3/9`. Button -> `onKaja` = `onRoom(RoomEntry(.fuel))` (pushes Kaja page). `.vkZoomSource(ShellPage.room(RoomEntry(.fuel)))` (matches the page's zoom id). Art `kaja-meal-main`. VO label „Kaja: X a Y kilokalóriából. Fehérje …, szénhidrát …, zsír …[. N pont]", hint „Megnyitja a Kaja oldalt". Note: the slide reads kcal/macros from the BRIEF (`brief.day`), the points from `KajaDay`.
- **Sport slide** (`MaSportSlide`, :118): item = gym `day.session` (title, detail „N gyakorlat · kb. M perc" using `doneMinutes` when done, time = `time ?? plannedTime`, `done`) else first `day.sport[0]` (`SportKind(wire:).name`, „M perc", time, done) else „Ma pihenőnap". Chip „SPORT" + time pill; art dumbbell (gym) or steps icon; if done: `Label("Kész", checkmark)`; else if today and item exists: white capsule „Indítás" (visual only, the whole slide is the button); steps `„N lépés"` + `VKTickBar(fraction: steps/stepsGoal, count 22)` when `day.steps != nil`. Button -> `onSport` = `onTab(.edzes)` (switches tab, does not start the workout). VO composed (:187-195), hint „Megnyitja az Edzés fület". No zoom source.
- **Health slide** (`MaHealthSlide`, :203, today only): `vitals?.today` else `testDay(Date())`; `summary = maHealthSummary(bodyInputs(vitals:suly:brief:today:), load: testLoad(vitals))` (`Boop/Test/TestData.swift:17,93,100`). If summary: `VKDialRing(value: normal, max: checked, word: "normál", hue .regeneracio, size 130, valueText "n/m")`, headline `bodySummaryText(summary).headline`, sub `maHealthSub` („N mért érték, mind a szokásos sávodban" / „n / m érték a szokásos sávodban"). Else gap states (:236-262): „Betöltöm…" (skeleton bones), „Nem látom az Egészség adataidat", „Az éjszakáról még nincs mérés", „Még tanulom a szokásodat" + „have/7 nap — egy hét után látom, mi a szokásos." Chip „EGÉSZSÉG". Button -> `onHealth` = `onTab(.test)`. Hint „Megnyitja a Test fület".

**(e) Szokások card** `SzokasokMaCard` (`Boop/Szokasok/SzokasokMaCard.swift:7`), `.id("szokasok")`. Init: `(store: HabitStore, onOpenRoom:, onOpenWizard:, onOpenLog: (SzLogTarget) -> Void)`. Content:
- Optional on top: „Fejezd be a láncaid" row (when `store.lancaidPending != nil && !lancaidRunning`) with text depending on `lancaidRemaining` and button „Befejezem" (`store.applyLancaid`, shows „…" while running).
- Empty (all active chains have no habits): button card „Építsd fel a reggeli láncod / 3 pici lépés… Kb. 3 perc." -> `onOpenWizard` (`SzWizardLaunch.new(store)` -> full-screen wizard).
- Filled: header button (chip „Szokások", small „nincs net" pill when `phase == .offline`, chevron) -> `onOpenRoom` (`szokasokRoom = true`, pushed `SzokasokRoom`); two chain halves (`SzRing(total,done)`, title, `SzStreakView(streak, compact)`), `ViewThatFits` stacks them at large type; below: lead chain (`HabitChains.active(chains, now:, eveningFrom:)`) -> „Most jön" row for `HabitChains.next(in:after:store.lastTicked)` with button „Megvan" (`store.tick(key)`, non-derived habit) or „Rögzítem" (derived habit -> `onOpenLog(SzLogTarget.of(metric:))` -> `onRoom($0.room)`); chain complete -> „perfect" celebration row (spring pop, Reduce Motion safe); else „Minden megvan, amit most tehetsz". `store.errorLine` line. `.sensoryFeedback(.success, trigger: lead.isComplete)`. Painted with `.maPainted(hue.color, art: "kaja-\(hue.art)")` (`MaPaintedCard.swift:46`). Time-of-day lead is computed from `Date()` at render time (injectable `now`).

**(f) Rutin** (today, `RutinFeature.enabled` and `rutin != nil`; `rutinState` :212-217 = `RutinCardState.of(season: evad.overview?.season, week: head.week, saved: rutin.saved, today: RutinHub.today())`; cases `.none .halfDone(step) .planned(start) .active(week,weeks) .ended`):
- `.active` -> `MaRutinScene(overview:, tap:)` (`MaScenes.swift:100`) painted green card: chips „Rutin", „W. hét / N", chevron; title `head.title`; week road (done weeks `VKregen`, current glowing, rest track; VO „W. hét a N-ből"); weight block (trend kg big, „cél X kg", `MaWeightSpark(series:projection:target:)` 70 pt, shown only if >1 point); three figures: kcal on training days (`pillars.food.trainDayKcal`), sleep need „H ó M p" + `· bedtime`, `gymDays.count×` „edzés a héten". Tap -> `rutinZoom = "rutin-scene"; rutinPage = true`; `.vkZoomSource("rutin-scene")`, `.id("rutin")`. Shown only if `evad.overview != nil`.
- other states -> `RutinMaCard(state:, overview:, tap:)` (`RutinHub.swift:98`): progress ring (animated 1.1 s on appear), eyebrow („Rutin" / „Rutin · félbehagyva" / „Rutin · indul: <date>" / „Rutin · W. hét / N" / „Rutin · véget ért"), title, line, chevron. Tap: `.planned/.active` -> `rutinZoom = "rutin-card"; rutinPage = true`; otherwise `rutinLaunch = rutin.startLaunch()` (full-screen wizard). `.vkZoomSource("rutin-card")`.

**(g) Szakértők card** `SzakertokRow(store:)` (`Boop/Szakertok/SzakertokRow.swift:7`), `.id("szakertok")`; `SzakertokMaCard` (`SzakertokMaCard.swift:39`): `SzMaDigest(cards)` picks the lead card (actionable order tick, experimentResult, confirm, experimentOffer; else news predictionResult, predictionNew, waiting, record), running experiment, record dots, `more` count, `allAnswered`. Layout: `MaPaintedCard` in the lead expert's mesh sky; chips „Szakértők" + expert name (tap -> `pageOpen` = `SzakertokPage`, zoom id `"szakertok-card"`); lead label + 30 pt serif sentence (`SzakertokMaCard.copy`, :166) -> tap opens the today sheet; mini graphic (experiment `SzDayDots` „title · n. nap a N", else prediction `SzHitDots` „Jóslatok: x/y bejött", else the council orbs, VO „Hét szakértő figyel rád"); action buttons per kind: „Igen"/„Nem" (-> `store.tick(did:)`), „Rögzítem a mérést", „Döntök", „Válaszolok", „Megnézem a próbát" (all -> today sheet), „Reggeli kérdés kitöltése" (-> `router.open(.checkin)`); „+N további ma" -> today sheet; `store.errorLine`. Whole card is forced `colorScheme .dark`. If `today == nil` but `errorLine != nil`, only the error text shows. Sheet `SzakertokTodaySheet` and page `SzakertokPage` hang on the row (see 6).

**(h) Idővonal** `MaTimeline(entries: dayTimeline(brief), brief: brief)` (`MaCards.swift:25`), `.id("bottom")`: `VKSectionTitle("Idővonal")` + `VKGlassCard` of `VKTimelineItem(time,title,detail,hue: kind.color,symbol,art,planned,macros,score)`. Empty -> „Ma még nem történt semmi." Meals get chips `[(.kcal, kcal), (.protein, proteinG)]` from `brief.day.meals[i]` (id `"meal-<i>"`), the sleep item carries the Alvás score (min(percent,100)). Timeline items are NOT tappable. Past day shows the same component with that day's brief.

**(i) Empty card** (:62-71, :302-322): when no brief, not waiting, today and no problem: `emptyCard(napEmptyState(link))` (`VKCard`: `napCopy(state)` title/sentence; optional capsule button: `.notConnected` „Összekötöm" -> `connecting = true` (cover `ConnectFlow`), `.offline/.syncFailed` „Újra próbálom" -> `link.syncNow()`; others no button). Copy table `napCopy` (`NapView.swift:309`): states `.notConnected .syncing(p) .syncFailed .learning(n) .noCalendar .offline .ready`.

## 4. States

- `waiting` (:54) = `brief == nil && (ReviewSwitch.holdLoading || morning.loading || (pastDay != nil && !pastFailed))`. `brief` (:55) = nil under `holdLoading`, else `morning.brief` (today) or `pastBrief` (past).
- Loading: `MaPlaceholderCards` + dial captions as bones + dial VO „… töltöm". Hero tone `.nodata` until a brief arrives.
- Brief present but stale/failed refresh: previous brief stays; problem card on top with „Nem frissült…" and „Újra".
- No brief, today, no problem: empty card (not connected / syncing / learning / noCalendar / ready / offline / syncFailed).
- No data inside a brief: dials show `.nodata` dial (no number) with caption „Nincs mai adat" (Terhelés no-data/learning also „Ma még nincs cél" when no band); Health slide gap headline; Sport slide „Ma pihenőnap"; timeline „Ma még nem történt semmi."
- Offline: no explicit page-level banner beyond the problem card; Szokások shows a „nincs net" pill when `phase == .offline`; stores serve cache-first (brief 24 h, Szakértők 2 d, Testadatok 14 d, Reviews 30 d).
- Past day: sections limited as in 3.3; dials disabled; Health slide absent; Kaja pill and vitals omitted; no Boop-yesterday row; „Vissza a mai napra" visible; Kaja/macros come from that day's brief.
- Permission-dependent: Health slide (no Health permission -> `vitals.unavailable` -> „Nem látom az Egészség adataidat"); HealthLink connect flow.
- Feature flags (UserDefaults, default on, `-flag YES|NO` override): `SzokasokFeature.enabled` key `szokasokEnabled` (`Boop/Szokasok/SzokasokFeature.swift:5`); `RutinFeature.enabled` key `rutinEnabled` (`Boop/Rutin/RutinHub.swift:7`). Server-side gates: `szakertok.today.available` + non-empty cards (`rowAvailable`), `AHetedStore.cardOpen`, `Brief.terheles/regeneracio == nil` (older server).

## 5. Date handling

- Selected day = `pastDay: Date?` (nil = live today), local to MaPage; no week strip. Picker = `VKCalendarSheet(selected: pastDay ?? Date(), hue: .terheles, latest: Date())` (`BoopDesign/Vilagos/VKCalendar.swift:24`; month grid, Monday first, no `marks` passed on Ma, future days dimmed, „Ma" button calls `onPick(Date())`). Sheet presented via `.sheet(isPresented: $calendarOpen)` with `.vkSheetStyle()`.
- `pick(_ day: Date?)` (:192-210): picking today (or nil) -> `pastDay = nil` (back to the store's live brief); otherwise `pastDay = day`, resets `pastBrief/pastFailed`, `Task { morning.brief(for: maDayString(day)) }` with a stale-response guard (applies only if `pastDay` is still the same ymd); error -> `pastFailed = true`.
- Day string `maDayString(_:)` Gregorian, device zone (`MaPage.swift:406`). Page header, VO, calendar highlight follow `pastDay`.
- Rollover: the live brief is reloaded by `MorningTriggers` on `NSCalendarDayChanged`; `pastDay` is not cleared automatically. Kaja uses `Date()` at load. Yesterday review key = `dayReviews.yesterday`.
- Day markers: none on Ma. Weekday header letters inside the sheet are fixed in the kit.
- Today's identity for the card clocks: `evadToday(BoopClock.now())` for the sheet eyebrow (`NaploDate.label`); `RutinHub.today()` for Rutin; `HabitStore` clock.

## 6. Reachable routes

### 6.1 Pushed pages (shell stack, `VilagosShell.shellPage` :102-120, wrapped `shellPage(p).tint(nil).vkZoomPage(p).vkPage()`)
| Trigger | Page | Input | Zoom |
|---|---|---|---|
| ring | `ScoreDetailPage(kind:onBack:onChat:)` (`ShellPage.score`) | `ScoreKind`; reads `MorningStore.brief` (always TODAY's) + `VitalsStore` | source id `ShellPage.score(kind)` on the ring button; page `vkZoomPage(p)` same value |
| Kaja slide | `KajaRoot(onClose:start:)` via `.room(RoomEntry(.fuel))` | `RoomEntry` | source on slide, id `ShellPage.room(RoomEntry(.fuel))`; floating plus overlay on that page |
| Boop scene / sheet button / ScoreDetail reading | `BoopTabView(onBack:onScreen:)` (`.chat`) | none | none |
| Heti tanulás card | `TestadatokRoot(start: .het, onClose:)` | `TDLayerStart` | `ShellPage.testadatok(.het)` |
| A heted scene | `AHetedPage(store:onClose:onHeti:)` | `AHetedStore` | `ShellPage.aHeted` |
| Sport slide / Health slide | tab switch (`select`), no push | `VKTab` | none |
| Szokások card | `SzokasokRoom(store:onOpenLog:)` via `.navigationDestination(isPresented: $szokasokRoom)` (MaPage:100), `.vkPage()` | `HabitStore` | none |
| Rutin card/scene | `RutinPage(hub:)` via `.navigationDestination(isPresented: $rutinPage)` (:105) `.vkZoomPage(rutinZoom).vkPage()` | `RutinHub`; ids `"rutin-card"` / `"rutin-scene"` | sources on the card/scene |
| Szakértők head | `SzakertokPage(store:onClose:)` `.vkZoomPage("szakertok-card").vkPage()` | `SzakertokStore` | `"szakertok-card"` |
| Szokások „Rögzítem" | `onRoom(entry)` -> room page of the metric's log target | `SzLogTarget.room` | none |

### 6.2 Full-screen covers
`SzokasVarazslo(store:draft:onClose)` (`szokasWizard: SzWizardLaunch?`, MaPage:92); `RutinWizardCover(launch:hub:)` (`rutinLaunch`, :104); `ConnectFlow` via `.connectCover(link, isPresented: $connecting)` (`Boop/Connect/ConnectCard.swift:52`).

### 6.3 Sheets
- Calendar sheet (above).
- `NapErtekelesSheet(review:eyebrow:onAsk:)` `.vkSheetStyle([.large])` (MaPage:112-117): eyebrow `NaploDate.label(review.date, today:, calendar:)`; `onAsk` closes and calls `onChat()`.
- `SzakertokTodaySheet(store:onAll:onCheckin:)` `.vkSheetStyle([.large])` (from `SzakertokRow`): `VKSceneCarousel(fullBleed)` of `SzCardView` with answer/tick/measure/decide actions; `Megtartom` can open `SzokasVarazslo` from there.
- Score info sheet (ScoreDetail ⓘ): `ScoreInfoSheet(kind:)`.
- Account sheet is shell-level (`ShellView`), reached through `openAccount`.
- Tab-bar level extras present on every page: `AskBoopAccessory` (`VilagosShell.swift:~250`, button „Kérdezd Boopot" -> `open(.chat)`), the separate „+" tab -> `openCapture()`. Both belong to the shell and are not part of MaPage; the page only reserves 170 pt bottom padding. The accessory is disabled while a page is pushed on the tab.

## 7. Subviews encapsulating heavy logic or drawing (embed or restyle by parameters)

- `VKDialRing` (`BoopDesign/Vilagos/VKDialRing.swift:71`): `init(value: Double?, max: Double = 100, word: String?, hue: VKHue, band: ClosedRange<Double>? = nil, state: VKDialState = .normal, size: CGFloat, endLabels: Bool = true, valueText: String? = nil, accessibilityName: String = "Pontszám", over: Bool = false, followsTouch: Bool = false)`. 64 ticks, 270 degree sweep, fills over 1 s, Reduce Motion aware. `VKDialState`: `.normal .locked ... .nodata/.learning` (file :9).
- `MaDialScore(ring: ScoreRing, size: CGFloat = 100, waiting: Bool = false)` — dial + title + caption + VO.
- `VKHeroPanel(tone: VKHeroTone)` (`VKHero.swift:67`; tones `.ma .terheles .regeneracio .alvas .nodata .naplo`).
- `VKSceneCarousel<Item: Identifiable, Page: View>(items:, widthFraction = 0.88, height: CGFloat? = nil, fullBleed = false, page:)` (`VKScene.swift:8`).
- `VKTimelineItem(time:title:detail:hue:symbol:art:planned:macros:score:)` (`VKTimeline.swift:57`) and `MaTimeline(entries:brief:)`.
- `MaBoopScene(title:text:time:today:row:onRow:onOpen:)`, `MaTanulasScene(card:onOpen:onDismiss:)`, `MaRutinScene(overview:tap:)`, `MaWeightSpark(series:projection:target:)`, `MaPaintedCard(art:artSize:glow:ground:content:)` + `MaChip(text:tint:)` + `.maPainted(_:art:artSize:)` (`MaPaintedCard.swift`), `slideLabel(_:)`/`slidePill(_:)` (`MaNapCarousel.swift:~283`).
- Slide views `MaKajaSlide`, `MaSportSlide`, `MaHealthSlide` are `private` to `MaNapCarousel.swift` (cannot be embedded without making them internal); `MaSlideShell` too.
- `VKSkeleton`, `VKBone`, `VKSkeletonCard`, `.vkShimmer()` for loading.
- Self-contained cards with their own logic and actions: `SzokasokMaCard`, `RutinMaCard`, `SzakertokRow`/`SzakertokMaCard`, `AHetedMaScene`. They pull data from stores via init (`SzokasokMaCard`, `SzakertokRow`, `AHetedMaScene`) and take callbacks; they are paint-coupled (`maPainted`, hard-coded colours), so a restyle means re-implementing the view body but reusing the store calls listed in 2.3 and `SzMaDigest.init(_ cards:)` (`SzakertokMaCard.swift:5`), `HabitChains.active/next`, `ahWaitingLine`, `ahHasHeti`, `RutinCardState.of`.
- Bodies/maps/charts: none on Ma itself (the heaviest drawing is `VKDialRing` and `MaWeightSpark`). Score detail trends use `VKTrendCard` (glow line over a band).

## 8. DEBUG preview flags

Launch: `xcrun simctl launch <sim> io.mrkuhne.boop -preview shell …` (`Boop/BoopApp.swift:58` -> `session.debugPreview`; `RootView.swift:182-215` builds a local preview user with `MorningStore`, `HealthLink`, `EvadStore`, `RutinHub`, `TestadatokStore`, `DayReviewStore`, `SzakertokStore`, `HabitStore` etc. on `PreviewTransport` — `Boop/Connect/PreviewTransport.swift` — which answers the brief and endpoints with invented JSON). Vitals come from `PreviewVitalsReader` (`Boop/Ma/PreviewVitalsReader.swift`, 30-90 invented days, `#if DEBUG`).

| Flag | Effect on Ma | Where |
|---|---|---|
| `-preview shell` | signed-in preview user, brief + everything served locally | BoopApp:58, RootView:182 |
| `-vtab ma\|naplo\|edzes\|test` | start tab | VilagosShell `applyPreview` |
| `-previewScore terheles\|regeneracio\|alvas` | pushes that ScoreDetailPage on launch | VilagosShell `applyPreview` |
| `-maScroll mid\|bottom` | scrolls to id `"mid"` / `"bottom"` after 0.9 s (MaPage:76-84) | MaPage |
| `-maCalendar YES` | opens the calendar sheet (:126-128) | MaPage |
| `-holdLoading YES` | forces the first-load look (skeletons, nil brief) on Ma, Kaja, Testadatok | `Boop/ReviewSwitch.swift:4` |
| `-previewVitals none\|calibrating\|off` | Health slide: no data / 4 days learning / today out of range | PreviewVitalsReader |
| `-previewTerheles over\|nodata\|learning\|absent` | Terhelés block (over: 112 %, band 45-75) | PreviewTransport:1637 |
| `-previewRegen full\|nopulse\|estimate\|warning\|nodata\|kimelo\|absent` | Regeneráció breakdown (score detail) | PreviewTransport:1587 |
| `-previewLearning YES` | Forma unknown (learning brief) | PreviewTransport:1484 |
| `-previewEvening YES`, `-previewRecovery YES`, `-previewDaySport both\|done\|sportonly`, `-previewCapacity …`, `-previewPhase reggel\|napkozben\|este` | change the brief's contents (session/meals/check-ins/sport/kímélő) | PreviewTransport:1479-1500 |
| `-previewOffline YES` | offline transport on several endpoints | PreviewTransport:35/66/72/77 |
| `-previewTestadatok macard` (or `page/wizard/het/empty/nudge`) | Monday „Heti tanulás" card on Ma; `empty` = new user | VilagosShell applyPreview, PreviewTransport:1649+ |
| `-previewAHeted card\|page\|reward\|empty\|offline` | Monday „A heted" scene on Ma / the page | VilagosShell applyPreview |
| `-szakertok confirm\|confirmlong\|answered\|record\|empty\|offline\|error\|tick\|…\|rich\|pageempty`, `-szakertokPage YES`, `-szakertokToday YES`, `-szakertokScroll …` | Szakértők card fixtures, page and sheet | `Boop/Szakertok/SzakertokPreview.swift:23`, SzakertokRow:34-38 |
| `-szokasokPreview running\|empty\|complete`, `-szokasokEnabled YES\|NO`, `-szokasScroll` | Szokások card states | `Boop/Szokasok/SzokasokPreview.swift:9` |
| `-rutinEnabled YES\|NO`, `-rutinDraft half`, `-evadState full\|empty\|…`, `-previewRutin`, `-evadEndSoon` | Rutin card states / wizard | RootView:199-205, EvadPreview:26 |
| `-napErtekeles none\|error` | yesterday's review row on/off | documented in `docs/features/boop-ios.md:90` |
| `-previewHealth…` / `-previewOpen account\|capture` | account sheet / capture panel over Ma | ShellView |

Not found / UNVERIFIED: a launch flag to force the Kaja slide's `kajaDay` score (it comes from the food preview endpoints in `PreviewTransport`); a flag to force `NapEmptyState` values (the old `-previewEmpty YES` in `ios/README.md:58` was for the retired Nap page and `MaPage` ignores it).

## 9. Accessibility already present (must stay)

- Header: date `.isHeader`, VO label „Ma, dec. 13., vasárnap"; calendar button label/hint; „Fiók" label; whole header `dynamicTypeSize(...accessibility2)`, buttons capped `...xxLarge`.
- Dials: `accessibilityElement(children: .ignore)` + `ring.accessibility` sentences (e.g. „Terhelés: 34 százalék, a célsávban, mai cél 20–40 százalék"); hint „Megnyitja a … részleteit"; `MaDialScore` capped `...xxLarge`; waiting -> „… töltöm".
- Boop scene: single combined element + button trait + hint; yesterday row combined with its own hint.
- Slides: each is `.accessibilityElement(.ignore)` with a custom label/hint and `.isButton`; art hidden; carousel pages labelled „i. / n."; dots hidden; carousel stacks at accessibility Dynamic Type.
- Cards: `MaTanulasScene` combined + hint, day dots VO „n jó nap a hétből"; Szakértők card head label/hint, header trait on the lead sentence, graphic VO labels; Szokások `.combine` rows with state-bearing labels (`n.accessibilityState`); Rutin week road VO; `MaTimeline` items via kit.
- Skeleton: `VKSkeleton("A nap betöltése folyamatban")` labelled, second skeleton hidden.
- Reduce motion branches: `.animation(reduceMotion ? nil : …)` for `testadatok.card` and `waiting` (MaPage:106-107); card transitions opacity-only; `AHetedMaScene` glow off; Szokások celebration static; `VKDialRing` and carousel dots honour it.
- Large type: `ViewThatFits` button layouts (Tanulás, Szokások halves), `RegeneracioSumCard` stacks at accessibility sizes, score value cards stack.
- Minimum 44 pt hit targets on capsules/buttons (explicit `minHeight: 44/46/48`).
- Haptics: only `sensoryFeedback(.success)` on Szokások chain completion.
- No emoji; user-visible text never says „Mezo" (project rule).

## 10. Traps and non-obvious behaviour

1. **The brief is loaded by the shell, not Ma.** `MorningTriggers` (VilagosShell background) owns `load(date:)`; a rebuilt page must not add its own competing load except the problem-card retry. A past day uses `morning.brief(for:)` and must never write into the store.
2. **Section order and gating live in `maSections`** (pure, tested); the page's `ForEach(sections, id: \.self)` must keep identity by enum case. Tanulás/Szokások/Rutin/Szakértők render without a brief; the skeleton can show above them.
3. **Tanulás is one slot with two sources** (A heted wins over Heti tanulás); both carry zoom ids that match their destinations (`ShellPage.aHeted`, `ShellPage.testadatok(.het)`). Zoom ids must equal the pushed `ShellPage` value or the transition falls back to a plain push. Ids in use: `ShellPage.score(kind)`, `ShellPage.room(RoomEntry(.fuel))`, `ShellPage.aHeted`, `ShellPage.testadatok(.het)`, `"rutin-card"`, `"rutin-scene"`, `"szakertok-card"`.
4. **Page-level presentations** (`fullScreenCover`, `navigationDestination`, `sheet`) must stay on the page body, not inside lazily rebuilt cards; Szakértők keeps its own page/sheet on the row; moving the row would orphan `.task { load() }` and the DEBUG flags.
5. **Rutin zoom id is dynamic** (`rutinZoom` set before `rutinPage = true`), so the page zooms out of the card or the scene that was tapped; `RutinPage` is pushed by an in-page `navigationDestination`, not through `ShellPage`.
6. **Szokások deep link:** `RitmusRouter.shared.szokasokChain` (set by notifications/`openSzokasok`) is consumed inside Ma with `initial: true`; the room opens only if the store exists.
7. **Reminders/timers:** no timers. Health slide waits 2 s before `suly.load()`; Rutin ring animates after a 0.3 s delay; `VitalsStore.load` is throttled to 10 min; `AHetedStore` and `DayReviewStore` re-ask only after 10 min unless `force`.
8. **scenePhase refresh list** (MaPage:108-109) fans out to vitals, food, testadatok card, A heted, Szakértők, Szokások, and a forced yesterday review; a new page should keep all of them (the brief is refreshed separately by MorningTriggers).
9. **Past day rules:** dials `.disabled`, no Health slide, Kaja points/vitals nil, no Szokások/Rutin/Szakértők/Tanulás, no yesterday row. The ScoreDetailPage is never reachable for a past day and always shows TODAY (`maShortDate(Date())`).
10. **Kaja numbers have two sources:** kcal/macros and bars from `Brief.day`, the „pont" pill from `KajaDay.score` (fetched separately; absent on failure or past day).
11. **Boop scene text:** body is all brief lines joined by a space (not just the first); title from the `forma` metric headline; time uses `generatedAt`. The scene is edge-to-edge (negative 16 pt padding) and fades into the page.
12. **Terhelés/dial semantics:** dial value is the percent without a „%" sign; `over` and `band` are separate inputs; `ring.caption` for Regeneráció is deliberately short („Becslés") because the full text clips; keep using `dailyScores` rather than recomputing.
13. **`MaHealthSlide` calls `bodyInputs`/`SulyStore` inside `body`** (computed every render) and reads `morning.brief` directly (today's), independent of `pastDay` (it is absent on past days).
14. **Szakértők card forces dark colour scheme** (`environment(\.colorScheme, .dark)`) to keep its sky readable in the light look; other cards use fixed dark-glass colours via `VK` tokens.
15. **Sport slide „Indítás" is cosmetic**: tapping anywhere only switches to the Edzés tab; nothing starts the workout.
16. **`EtelStore` on Ma is write-only** (loaded, never rendered); `MaPage` also passes `ReviewSwitch.holdLoading` into `brief`, so `-holdLoading` hides the real brief entirely.
17. **Old visuals are dead code:** `MaKajaCard/MaSportCard/MaHealthCard` were removed; `KezdolapView` remains unreferenced; `Rpg/`/`RpgKit` directories duplicate older copies (not used by this page).
18. The page extends under the status bar (hero panel `padding(.top, -400)`), the tab bar is the system `TabView` with `tabViewBottomAccessory`; a new hero must keep the extended top and the 170 pt bottom inset.

---

# Appendix: ScoreDetailPage (representative detail page)

**File:** `Boop/Ma/ScoreDetailPage.swift`; content builder `Boop/Ma/ScoreDetailContent.swift`.

**Opening:** `MaPage` ring tap -> `onScore(kind)` -> `VilagosShell.open(.score(k))` (:175) -> `push(.score(k))` onto the visible tab's `[ShellPage]` path -> `navigationDestination(for: ShellPage.self)` -> `ScoreDetailPage(kind: kind, onBack: pop, onChat: { open(.chat) })` (`VilagosShell.swift:114-115`), wrapped `.vkZoomPage(p).vkPage()`. Zoom: source id `ShellPage.score(kind)` set on the ring Button (MaPage:150); destination id is the same `ShellPage` value. DEBUG: `-previewScore terheles|regeneracio|alvas` pushes it at launch; a destination from outside can also arrive via `shellPlace(for:)`/`route`.

```swift
struct ScoreDetailPage: View {
    let kind: ScoreKind                    // .terheles | .regeneracio | .alvas
    let onBack: () -> Void                 // pop
    let onChat: () -> Void                 // open chat
    @Environment(MorningStore.self) var morning: MorningStore?   // reads morning.brief only (always today)
    @Environment(VitalsStore.self) var vitals: VitalsStore?      // readings, unavailable; .task { await vitals?.load() }
}
struct ScoreDetailContent {  // pure: init(kind:, brief: Brief?, vitals: [VitalKind: VitalReading], vitalsUnavailable: Bool)
    let kind: ScoreKind; let ring: ScoreRing; let hue: VKHue; let tone: VKHeroTone
    let heroWord: String; let baseline: String
    let values: [Value]; let week: Value?; let breakdown: Brief.Regeneracio?
    let reading: Reading?; let whyNoData: String?; let timeline: [TimelineEntry]; let trends: [Trend]
}
```

**Layout (in order):** page bar with back and `info.circle` button (label „Mit jelent ez a pontszám?" -> `ScoreInfoSheet(kind:)`, `.vkSheetStyle()`); hero panel `VKHeroPanel(tone: ring.percent == nil ? .nodata : tone)`: `VKPageHead(kind.title, line: "Ma · \(maShortDate(Date()))")`, `VKDialRing` size 230 with `word: heroWord` (verdict: Terhelés „A cél alatt/A célsávban/A cél felett/Ma még nincs cél"; others the metric headline), band and `over`, „Nincs mai adat" if nil, `baseline` line; then 16 pt padded stack:
1. Two `ScoreValueCard`s side by side (stacked at accessibility type; equal height for Regeneráció): Terhelés = „Lépés" (value, cap-free, note „cél 10 000"/usual band) + „Aktív energia"; Regeneráció = „Alvás · 7 nap" (`breakdown.sleepWeekAvgMin`, note target) or „Nyugalmi HRV" + „Nyugalmi pulzus"; Alvás = „Alvásidő" (note „Ma este cél: HH:mm") + „Mélyalvás". Each card: gloss icon (`value.art`), title, big value + unit, optional delta („a szokásos sávban" / „+n a szokásodhoz", colour better/worse; none for steps/active energy), note („szokásos a–b" / „még tanulom (h/7 nap)" / goal).
2. `week` full-width card: Terhelés „Az elmúlt 7 nap" (percent vs usual, only when `terheles.personal != nil`), Regeneráció „Nyugalmi HRV" when a device sends HRV.
3. Regeneráció only: `RegeneracioWarningCard(text:)` (if `breakdown.warning`), then `whyCard` if no score, then `RegeneracioSumCard(breakdown:score:hue:)` („Miből jött össze": contributor rows with „+n/−n" points, „70-ről indul … = score"; `RegeneracioCards.swift`).
4. `VKBoopMessageCard(title:text:time:lineLimit: 8, onOpen: onChat)` — Boop's reading: from metric sentence (Terhelés from a local rule text with band).
5. „Miért nincs adat?" (`whyCard`) when `ring.percent == nil` (for Regeneráció shown before the sum card; others after the reading).
6. `MaTimeline(entries: c.timeline, brief:)` filtered: Terhelés workout+sport, Regeneráció sleep+checkin+workout+sport, Alvás sleep+bedtime.
7. `VKSectionTitle("Trendek")` + `VKTrendCard(icon,title,value,unit,status,series,band,hue,accessibility)` per trend (30-day vital series with the personal normal band; Alvás: „Mélyalvás · 7 nap" from `deepSleepWeek` + resting HR).

Bottom padding 60, navigation bar hidden, system swipe-back via `vkPage()`.

**States:** no brief or `percent == nil` -> hero `.nodata`, „Nincs mai adat", why-card, no reading; vitals unavailable/calibrating -> notes „nincs még adat"/„még tanulom"; Regeneráció `state == .estimate` keeps „Becslés" caption on Ma and the full caption (`m.caption`) as baseline here. Nothing is loaded by the page except `vitals.load()`; the brief comes from the shell trigger (so it always reflects today, even if Ma was on a past day — unreachable anyway because dials are disabled).

**A11y/Dynamic Type:** ring wrapped `.accessibilityElement(.ignore)` + `ring.accessibility`; value cards `.combine`; value-card pair uses `typeSize.isAccessibilitySize` to stack; `RegeneracioSumCard` rows stack at accessibility sizes and are `.ignore` with `c.spoken`; info button labelled.

**Reuse for a new look:** `ScoreDetailContent` is the only logic worth calling (pure, no environment): `ScoreDetailContent(kind:brief:vitals:vitalsUnavailable:)`; `ScoreRing` helpers; `RegeneracioSumCard`, `RegeneracioWarningCard`, `ScoreValueCard`, `ScoreInfoSheet(kind:)`, `VKTrendCard`, `MaTimeline` are embeddable as-is.
