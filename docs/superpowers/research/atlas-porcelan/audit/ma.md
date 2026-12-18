# Ma page — functional audit (read-only, for the Atlas redesign)

Scope: `ios/Boop/Ma/**` + everything it opens directly. All paths relative to repo root; `ios/Boop` = app target, `ios/BoopKit/Sources/{BoopCore,BoopDesign}` = kit. (`ios/Rpg*`, `ios/RpgKit` are an old duplicate tree, ignore.)
Tags: `MP` = `ios/Boop/Ma/MaPage.swift`, `MNC` = `Ma/MaNapCarousel.swift`, `MS` = `Ma/MaScenes.swift`, `MC` = `Ma/MaCards.swift`, `VS` = `Shell/VilagosShell.swift`, `VKD` = `ios/BoopKit/Sources/BoopDesign/Vilagos`, `CORE` = `ios/BoopKit/Sources/BoopCore`.

## 1. Host contract

### Init (MP:11-15)
```swift
struct MaPage: View {
    let onScore: (ScoreKind) -> Void      // ring tap
    let onTab: (VKTab) -> Void            // Sport slide -> .edzes, Health slide -> .test
    let onRoom: (RoomEntry) -> Void       // Kaja slide, Szokások „Rögzítem”
    let onChat: () -> Void                // Boop scene; „Kérdezem Boopot róla”
    var onHeti: () -> Void = {}           // Heti tanulás card
    var onHeted: () -> Void = {}          // „A heted” Monday scene
}
```
Hosted at `VS:83-85` (`tabPage(.ma)`), inside `NavigationStack(path:)` per tab, `.toolbar(.hidden, for: .navigationBar)`, `.overlay(alignment:.bottom){ BarFloor() }` (VS:~46-52):
```swift
MaPage(onScore: { k in open(.score(k)) }, onTab: select, onRoom: { open(.room($0, over: nil)) },
       onChat: { open(.chat) }, onHeti: { push(.testadatok(.het)) }, onHeted: { push(.aHeted) })
```
Shell closures: `open(.score(k))` / `open(.room(e, over:))` / `open(.chat)` push a `ShellPage` onto the visible tab's stack (VS:~150-190, `push` de-dups same page twice); `select(t)` sets `@SceneStorage("vtab")`. `ShellPage` (VS ~line 228): `.room(RoomEntry) .score(ScoreKind) .chat .testadatok(TDLayerStart) .aHeted` (also the zoom-transition id of the originating card).

### Environment the page reads (all `@Environment`, all optional stores; created in `ios/Boop/RootView.swift` `shell` group lines ~100-127, instantiated per signed-in user at ~170-260)
| Property (MP) | Type | Source |
|---|---|---|
| `aHeted` | `AHetedStore?` | RootView: `AHetedStore(client: AHetedClient(raw:), tudas:, cache:, flagsURL:)`; preview: `AHetedPreview.store(flagsURL: nil)` only when `-previewAHeted` set, else nil |
| `morning` | `MorningStore?` (CORE/Morning/MorningClient.swift:17) | `MorningStore(client:, cache: ServerCache, onUnauthorized:)` |
| `vitals` | `VitalsStore?` (CORE/Vitals/VitalsStore.swift:7) | `VitalsStore(reader: HealthKitReader())`; preview `PreviewVitalsReader()` |
| `food` | `\.foodClient: FoodClient?` | `FoodClient(client:, photos:)` |
| `openAccount` | `\.openAccount: @MainActor @Sendable () -> Void` | set in ShellView.swift:154 (`account = true`); sheet hangs on ShellView |
| `scenePhase` | `\.scenePhase` | system |
| `ritmus` | `RitmusEnvironment?` | only `ritmus?.mealDraftsTick` read (MP:111) |
| `link` | `HealthLink?` | `napEmptyState(link)`, `.connectCover`, `link.syncNow()` |
| `testadatok` | `TestadatokStore?` (CORE/Testadatok) | `.card` (TDWeeklyCard?), `loadCard()`, `dismissCard()` |
| `dayReviews` | `DayReviewStore?` (CORE/Napertekeles/DayReview.swift:110) | yesterday's „Boop a napról” |
| `rutin` | `RutinHub?` (`ios/Boop/Rutin/RutinHub.swift:25`) | `RutinHub(drafts:, evad:, make:)` |
| `evadStore` | `EvadStore?` (CORE/Evad/EvadStore.swift:11) | `.overview: EvadOverview?`, `load()` |
| `szakertok` | `SzakertokStore?` (CORE/Szakertok/SzakertokStore.swift:8) | |
| `szokasok` | `HabitStore?` (CORE/Szokasok/HabitStore.swift:18) | |
Also read deeper: `MaHealthSlide` reads `SulyStore?` + `MorningStore?` (MNC:~200); `SzakertokRow` reads `RitmusRouter?`; `SzakertokTodaySheet` reads `HabitStore?`; `AHetedMaScene` reads `TestadatokStore?`. Global: `RitmusRouter.shared.szokasokChain` (MP:95) and `ReviewSwitch.holdLoading`, `RutinFeature.enabled`, `SzokasokFeature.enabled` (feature flags, both default ON, UserDefaults `rutinEnabled` / `szokasokEnabled`).

A new view that replaces MaPage needs the same `@Environment` set (they come from the app root, not the shell) plus the shell-level zoom scope: `.vkZoomSource(id)` only animates inside `.vkZoomScope(zoom)` (the `NavigationStack` in VS). Local `@State`: `etel = EtelStore()` (MP:39, only `loadDay` side effect via `loadFood`; nothing in Ma renders from it), `kaja: KajaDay?`, `pastDay: Date?`, `pastBrief: Brief?`, `pastFailed`, `calendarOpen`, `yesterdayOpen: DayReview?`, `connecting`, `szokasokRoom`, `szokasWizard: SzWizardLaunch?`, `rutinLaunch: RutinLaunch?`, `rutinPage`, `rutinZoom` ("rutin-card"/"rutin-scene").

### Loading triggers owned by the page (MP:86-118)
- `.task(id: vitals != nil)` -> `vitals.load()` (10-min throttle inside store)
- `.task` -> `loadFood()` (MP:132): `food.kajaDay(on: Date(), week: false)` -> `kaja`; `etel.loadDay(food:, now:)`
- `.task(id: testadatok != nil)` -> `testadatok.loadCard()`; `.task(id: aHeted != nil)` -> `aHeted.load()`; `.task(id: szakertok != nil)` -> `szakertok.load()`; `.task(id: szokasok != nil)` -> `szokasok.refresh()` if `SzokasokFeature.enabled`
- `.task(id: rutin != nil)` -> if `RutinFeature.enabled`: `rutin.reload()`, `evadStore.load()`
- `.task(id: dayReviews?.yesterday)` -> `dayReviews.load(yesterday)`
- `.onChange(scenePhase == .active)` -> reloads vitals, food, testadatok card, aHeted, szakertok, szokasok, and `dayReviews.load(yesterday, force: true)` (MP:108)
- `.onChange(ritmus?.mealDraftsTick)` -> `loadFood()` (MP:111)
- The **brief itself is NOT loaded by MaPage**: `MorningTriggers(store: morning)` is a `.background` of the shell (VS:~74; `Nap/NapView.swift:259`): loads on appear, on `ritmus.sleepTick`, `ritmus.checkInTick`, scene active, `NSCalendarDayChanged`.
- Account switching / sign-out nil the stores (RootView ~170).

## 2. Section inventory, top to bottom

Page = `ScrollViewReader{ ScrollView{ VStack(spacing: VK.gap){ hero.id("top"); VStack{ placeholder? + sections + emptyCard? }.padding(.horizontal,16) } .padding(.bottom,170) } }`, background `VK.ground`, indicators hidden (MP:57-85). Bottom 170 pt = room for tab bar + Boop accessory. Debug: ScrollView anchors ids `top, scene, mid, bottom, szakertok, szokasok, heted, rutin`.

State flags (MP:54-55):
- `brief: Brief?` = `ReviewSwitch.holdLoading ? nil : (pastDay == nil ? morning?.brief : pastBrief)`
- `waiting` = `brief == nil && (holdLoading || morning.loading || (pastDay != nil && !pastFailed))` -> skeleton + ring bones.

### 2.0 Hero panel (MP:141-159) — always shown
Background `VKHeroPanel(tone: brief == nil ? .nodata : .ma)` (mesh gradient, bottom corners 40, reaches up 400 pt under status bar).
**Header row** (MP:161-190), `dynamicTypeSize(...accessibility2)`:
- `VKCalendarButton{ calendarOpen = true }` (44pt glass circle, a11y "Naptár"/"Nap választása")
- Date title: `maHeadDate(pastDay ?? Date())` = "Dec. 7., Hétfő" (MP:401; locale hu_HU `MMM d., EEEE`, each word capitalised). a11y label: today `"Ma, \(maDateLabel(Date()))"`, past `maDateLabel(pastDay)`; header trait.
- Only past day: capsule glass button „Vissza a mai napra" -> `pick(nil)`.
- Right: `person.crop.circle` glass circle button, a11y "Fiók" -> `openAccount()` (account sheet on ShellView: `AccountSheet(me:)`).
**Three rings** `HStack{ ForEach(dailyScores(brief)) }` (MP:145-153), each `Button{ onScore(ring.kind) } label: MaDialScore(ring:, waiting:)`, `.vkZoomSource(ShellPage.score(kind))`, hint „Megnyitja a {Terhelés|Regeneráció|Alvás} részleteit", **`.disabled(pastDay != nil)`**.
`MaDialScore` (MP:365): `VKDialRing(value: percent, word: nil, hue: ring.dialHue, band: ring.dialBand, state: ring.dialState, size: 100, endLabels: false, valueText: ring.dialText, accessibilityName: kind.title, over: ring.over)`; under it `kind.title` (subheadline semibold, 1 line, minScale .7) and `ring.caption` (caption, ≤2 lines) — or `VKBone(62,h10).vkShimmer()` while `waiting`. DT capped `...xxLarge`; a11y: `ring.accessibility` (or "{title}, töltöm" while waiting).
Ring data (CORE/Scores/DailyScores.swift:42 `dailyScores(_ brief: Brief?) -> [ScoreRing]`, order Terhelés, Regeneráció, Alvás):
| Ring | percent | band | caption |
|---|---|---|---|
| Terhelés | `brief.terheles.score` (may be >100; nil if `state == .nodata`) | `targetMin...targetMax` when both present and lo<=hi | „Mai cél {lo}–{hi} %"; no target -> „Ma még nincs cél"; no data -> „Nincs mai adat" |
| Regeneráció | `brief.metric(.forma).score` | none | `brief.regeneracio.state == .estimate` ? „Becslés" : metric.caption ?? metric.headline |
| Alvás | `brief.metric(.alvas).score` | none | `sleepDuration(brief.day.sleep.totalMin)` = „7 ó 46 p" / „45 p" |
`ScoreRing` (DailyScores.swift:18): `kind, percent: Int?, band: ClosedRange<Int>?, caption, accessibility; fraction, over (percent>100)`. App-side ext (MP:341): `dialState` (.nodata if percent nil else .normal), `dialHue` (.terheles/.regeneracio/.alvas), `dialBand` (clamped 0...100 Double), `dialText` ("\(percent)").
No brief -> three no-data rings (never 0). `Brief.state == .learning` blanks Forma server-side.

### 2.1 Placeholder (MP:65; MC:~78 `MaPlaceholderCards`) — only while `waiting`
Skeleton: big Boop-message bones (round 52 + lines + 190x26 + 4 lines + 220 + 124x40 pill) in `VKSkeleton("A nap betöltése folyamatban")` + two `VKSkeletonCard` rows. 200 ms delay before showing (no flash). Fades out via `.animation(VKMotion.reveal, value: waiting)`; disabled under Reduce Motion.

### 2.2 Section order (pure: `maSections`, `Ma/MaSections.swift:11`)
```swift
func maSections(isToday: Bool, hasBrief: Bool, hasTanulasCard: Bool, rutin: RutinCardState?, hasProblem: Bool,
                hasSzakertok: Bool = false, hasSzokasok: Bool = false) -> [MaSection]
enum MaSection { case rutinCard, problem, boop, szakertok, szokasok, tanulas, rutinScene, napCarousel, timeline }
```
Order and conditions: `problem` (hasProblem) · `boop` (hasBrief) · `tanulas` (isToday && hasTanulasCard) · `napCarousel` (hasBrief) · `szokasok` (isToday && hasSzokasok) · `rutinScene` if Rutin `.active` else `rutinCard` (isToday && rutin != nil) · `szakertok` (isToday && hasSzakertok) · `timeline` (hasBrief). Inputs wired at MP:218: `hasTanulasCard = testadatok?.card != nil || aHeted?.cardOpen == true`; `hasSzakertok = szakertok?.rowAvailable` (`today.available && !cards.isEmpty`); `hasSzokasok = SzokasokFeature.enabled && szokasok?.snapshot != nil`; `rutin = rutinState`; `hasProblem = problemNote != nil`. Sections render by `section(_:)` (MP:225).

### 2.3 `.problem` — problem card (MP:325, `problemNote` MP:293)
`VKCard(padding:16)`: `wifi.exclamationmark` icon + text + „Újra" button. Text: past day failed -> „Ezt a napot most nem érem el."; today with `morning.problem`: brief exists -> offline „Nem frissült — nincs net." / else „Nem frissült."; no brief -> offline „Nincs net — amint visszajön, betöltöm a napot." / else „Most nem érem el Boopot.". „Újra": past -> `pick(day)` (refetch); today -> `morning.load(date: Date())`.

### 2.4 `.boop` — Boop's message scene (MP:273 `boopScene`, `MS:8 MaBoopScene`)
Full-bleed (`.padding(.horizontal,-16)`) warm band, `vkSceneFade`. Data: `head = maiCopy(brief, .forma).headline` (Nap/MaiView.swift:58; empty -> „Boop üzenete"); `text = brief.brief.map(\.text).joined(" ")` (empty -> „Még gyűjtöm a mai képet."); `time = maClock(brief.generatedAt)` ("HH:mm") shown „ma HH:mm" today, bare past. Layout: `VKBoopFace(size:64)`, "BOOP" eyebrow, serif largeTitle headline, title3 text (≤5 lines), pill „Beszéljük meg ->" (hidden from a11y). Whole block = Button -> `onChat()` (hint „Megnyitja a beszélgetést Booppal").
Under it, **„Boop a tegnapodról" row** (`VKBoopCardRow(title:"Boop a tegnapodról", subtitle: review.preview, hint:)`) only when `pastDay == nil` and `dayReviews.review(for: dayReviews.yesterday)` exists (`DayReview.preview` = first sentence of `good`). Button -> `yesterdayOpen = review` -> sheet (2.9).

### 2.5 `.tanulas` — Heti tanulás / „A heted" (MP:240-248), today only
Two mutually exclusive variants, A heted wins:
- `aHeted.cardOpen` (= `!isDone && current?.hasContent`) -> `AHetedMaScene(store:, onOpen: onHeted)` (`ios/Boop/AHeted/AHetedEntry.swift:32`), `.vkZoomSource(ShellPage.aHeted)`, id "heted". Fields: eyebrow `VKEyebrow("A heted")` + `store.range` chip; title `week.memoir?.title ?? "Átnézzük a hetedet"`; `VKDialRing(value: done, max: steps, hue: .alvas, size:72, valueText:"done/steps")` only if `steps > 0` (`store.steps(hasHeti:)`, `store.done(hasHeti:)`, `ahHasHeti`); line `week.asks.isEmpty ? "Elolvasod két perc alatt" : "N gyors kérdés vár"` + `ahWaitingLine(week)` ("3 minta · 5 dolog rólad · kb. 2 perc") + `AHetedStreakChip(weeks:)` if `store.streak > 0`; CTA „Folytatom"(done>0)/„Kezdjük". Whole card one button. Breathing glow animation unless Reduce Motion. `.task` loads `testadatok.loadExplanation()` when no heti card.
- else `testadatok.card` -> `MaTanulasScene(card: TDWeeklyCard, onOpen: onHeti, onDismiss:{ testadatok.dismissCard() })` (MS:~188): chips „HETI TANULÁS" + `tdWeekRange(card.weekStart)`; big signed `tdSigned(card.stepKcal)` kcal; headline `tdCardHeadline(card)`; `tdKcal(appliedBaseKcal - stepKcal)` struck -> `tdKcal(appliedBaseKcal) kcal`; 7 day dots H K Sz Cs P Sz V (green for `i < usableDays`); optional question box `tdSuspiciousLine(card)`; buttons „Megnézem ->" (onOpen) and „Rendben" (dismiss, hint „Elrejti a kártyát"). Body area is also a Button -> onOpen. `.vkZoomSource(ShellPage.testadatok(.het))`.
Both: transition opacity+scale .96 (opacity under Reduce Motion).

### 2.6 `.napCarousel` — „A mai napod" (MNC:5, MP:259-264)
`VKSectionTitle("A mai napod")` + `VKSceneCarousel(items: slides, height: 300)` with page dots (kit, folds to a stack at accessibility type sizes). Slides: today -> `[.kaja, .sport, .health]`; past day -> `[.kaja, .sport]`. Init: `MaNapCarousel(brief:, kajaPoints: pastDay == nil ? kaja?.score : nil, today: pastDay == nil, vitals: pastDay == nil ? vitals : nil, onKaja:{ onRoom(RoomEntry(.fuel)) }, onSport:{ onTab(.edzes) }, onHealth:{ onTab(.test) })`. Each slide = one Button on `MaSlideShell` (gradient tile radius 28, art bleeding off corner, content bottom-left), a11y element ignore-children with composed label + hint + button trait.
**Kaja slide** (`MaKajaSlide`, MNC:~63) — hint „Megnyitja a Kaja oldalt"; `.vkZoomSource(ShellPage.room(RoomEntry(.fuel)))`. Art `kaja-meal-main`. Labels: chip „KAJA" + pill „{points} pont" when `KajaDay.score` (today only). Big `maThousands(day.kcalSoFar)` + „/ {maThousands(kcalTarget)} kcal". Three macro bars (`VKMacroChip` + `MaMacroBar`): protein `proteinG / proteinTarget`, carbs `carbsG / (kcalTarget*0.5/4)`, fat `fatG / (kcalTarget*0.3/9)` (fractions clamped 0..1, min visible width 5). Source: `brief.day.{kcalSoFar,kcalTarget,proteinG,proteinTarget,carbsG,fatG}`.
**Sport slide** (`MaSportSlide`, MNC:~118) — hint „Megnyitja az Edzés fület". Item selection: `brief.day.session` (title, detail "N gyakorlat · kb. M perc", time = `s.time ?? s.plannedTime`, done, minutes = `done ? doneMinutes ?? minutes : minutes`) else first `brief.day.sport` (`SportKind(wire:).name`, "M perc", time) else „Ma pihenőnap". Art dumbbell (gym) or `kaja-ikon-steps`. Chip „SPORT" + time pill. Action: done -> „Kész ✓" label (green); not done, item exists, `today` -> „Indítás" white capsule (decorative; the whole tile is the button). Steps: when `brief.day.steps != nil`: „{maThousands(steps)} lépés" + `VKTickBar(fraction: steps/max(stepsGoal,1), hue: VK.terheles, count: 22)`.
**Egészség slide** (`MaHealthSlide`, MNC:~196, today only) — hint „Megnyitja a Test fület". Data: `today = vitals.today (if non-empty) else testDay(Date())`; `summary = maHealthSummary(bodyInputs(vitals:, suly: suly?.snapshot, brief: morning?.brief, today:), load: testLoad(vitals))` (Test/TestData.swift:17,93,100). With summary: `VKDialRing(value: summary.normal, max: max(checked,1), word:"normál", hue:.regeneracio, size:130, valueText:"normal/checked", accessibilityName:"Egészségfigyelő")`, headline `bodySummaryText(summary).headline`, sub `maHealthSub(summary)` ("N mért érték, mind a szokásos sávodban" / "n / N érték a szokásos sávodban"). Without: gap states from `VitalsStore`: loading -> skeleton bones („Betöltöm…"); `unavailable` -> „Nem látom az Egészség adataidat" / „Ha az óra és az Egészség app adatot ad, itt látod."; `noMeasurement` -> „Az éjszakáról még nincs mérés"; `learning(have)` -> „Még tanulom a szokásodat" / „{have}/{vitalsDaysNeeded} nap — egy hét után látom, mi a szokásos." Side effect: `.task(id: suly != nil)` waits 2 s then `suly.load()` (deliberately not at launch).

### 2.7 `.szokasok` — Szokások card (`ios/Boop/Szokasok/SzokasokMaCard.swift:7`), today, `SzokasokFeature.enabled && snapshot != nil`
Init `SzokasokMaCard(store: HabitStore, onOpenRoom:{ szokasokRoom = true }, onOpenWizard:{ szokasWizard = SzWizardLaunch.new(szokasok) }, onOpenLog:{ onRoom($0.room) }, now:)`; `.id("szokasok")`. Content: optional „Fejezd be a láncaid" row (`store.lancaidPending && !lancaidRunning`; text by `lancaidRemaining`; button „Befejezem" -> `store.applyLancaid(plan)`); empty (all active chains have no habits) -> single button card „Szokások / Építsd fel a reggeli láncod / 3 pici lépés…" (-> wizard); filled: `maPainted` card in lead chain hue: chip „Szokások", offline tag „nincs net" (`store.phase == .offline`), chevron, up to 2 chain halves (`SzRing(total:done:hue:)` + `c.title` + `SzStreakView(streak:)`), the whole head = Button -> room. Lead = `HabitChains.active(chains, now:, eveningFrom: store.eveningLead)`; next habit = `HabitChains.next(in:after: store.lastTicked)` -> „Most jön" row with pill „Megvan" (manual: `store.tick(key)`) or „Rögzítem" (derived habit with `SzLogTarget.of(metric:)`: `onOpenLog`); chain complete -> `perfect` row (`hue.perfect`, „Ünneplésül: …", spring-in, success haptic); else `waiting` row „Minden megvan, amit most tehetsz". `store.errorLine` footnote.

### 2.8 `.rutinCard` / `.rutinScene` — Rutin (today)
`rutinState` (MP:212) = `RutinCardState.of(season: evadStore.overview?.season, week: overview?.head.week, saved: rutin.saved, today: RutinHub.today())` only if `pastDay == nil && RutinFeature.enabled && rutin != nil` (CORE/Rutin/RutinCardState.swift: `.none | .halfDone(step) | .planned(start) | .active(week, weeks) | .ended`; half-done draft wins).
- `.rutinCard` -> `RutinMaCard(state:, overview:, tap:)` (`Rutin/RutinHub.swift:98`), `.vkZoomSource("rutin-card")`. Progress ring (trim animates in 1.1 s; value `week/weeks`, `step/RutinStep.count`, or full for ended), eyebrow by state („Rutin", „Rutin · félbehagyva", „Rutin · indul: {RutinHub.day}", „Rutin · {w}. hét / {n}", „Rutin · véget ért"), title („Építsük fel a Rutinod", „Folytasd (s / N)", „Hamarosan indul a Rutinod", `overview.head.title`, „Jöhet a következő Rutin"), line (kcal training/rest day, season title · block title, hint copy). Tap: `.planned/.active` -> `rutinZoom="rutin-card"; rutinPage = true` (push `RutinPage(hub:)`); else `rutinLaunch = rutin.startLaunch()` (full-screen `RutinWizardCover`).
- `.rutinScene` (state `.active`; needs `evadStore.overview`) -> `MaRutinScene(overview:, tap:{ rutinZoom="rutin-scene"; rutinPage = true })` (MS:~118), `.vkZoomSource("rutin-scene")`, id "rutin". `MaPaintedCard` green: chips „Rutin" + „{week}. hét / {weeks}" + chevron; title `h.title` serif 34; week road (done weeks `VK.regen`, this week taller+glow `regen2`, rest track; a11y „{w}. hét a {n}-ből"); weight block only when `(series+projection).count > 1`: `wt.trendKg` big (hu decimal comma) + „kg" + „cél {targetKg} kg" + `MaWeightSpark(series:, projection:, target:)` (h70); three figures: `pillars.food.trainDayKcal` „kcal edzésnapon", `pillars.sleep.needMin` "H ó M p" + „alvás · {bedtime}", `pillars.block.gymDays.count×` „edzés a héten".

### 2.9 `.szakertok` — Szakértők (`ios/Boop/Szakertok/SzakertokRow.swift:7`), today, `szakertok.rowAvailable`
`SzakertokRow(store:)` `.id("szakertok")`: forces `.colorScheme(.dark)`, `.vkZoomSource("szakertok-card")`, `.task{ store.load() }`. Renders `SzakertokMaCard(cards: today.cards, errorLine:, onOpenPage:{ pageOpen = true }, onOpenToday:{ todayOpen = true }, onTick:{ store.tick(did:) }, onCheckin: router.map{ r in { r.open(.checkin) } })` (`Szakertok/SzakertokMaCard.swift:39`), else a footnote `store.errorLine`. Pure digest `SzMaDigest(cards)` (SzakertokMaCard.swift:6): `lead, experiment, record, more, allAnswered`; priority `actionable = [.tick,.experimentResult,.confirm,.experimentOffer]`, then `news = [.predictionResult,.predictionNew,.waiting,.record]`. Card: `MaPaintedCard(art: expert.art, glow:, sky mesh)`; chip „SZAKÉRTŐK" (+ expert name chip unless Boop) + chevron = Button -> page; lead text `Self.copy(lead, allAnswered:)` (label + 30pt serif sentence; Button -> today sheet); mini graphic: `SzDayDots(days:, expert:, size:13)` + „{title} · {n}. nap a {szBol(total)}" or `SzHitDots(recent:)` + „Jóslatok: … bejött" or overlapped `SzExpertOrb` council (a11y „Hét szakértő figyel rád"); action capsules by kind (tick unanswered: „Igen"/„Nem" -> `onTick(true/false)`; tick answered: „Rögzítem a mérést"; result: „Döntök"; confirm: „Válaszolok"; offer: „Megnézem a próbát"; waiting & not ready: „Reggeli kérdés kitöltése" -> `onCheckin`) all except tick answer/check-in -> today sheet; „+N további ma" -> today sheet.
Destinations: page `.navigationDestination(isPresented: $pageOpen){ SzakertokPage(store:, onClose:).vkZoomPage("szakertok-card").vkPage() }`; sheet `SzakertokTodaySheet(store:, onAll:{ todayOpen=false; pageOpen=true }, onCheckin:)` `.vkSheetStyle([.large])` (full-bleed `VKSceneCarousel` of `SzCardView`s with answer / tick / measure / decide actions + keep -> `SzokasVarazslo` habit wizard cover; heights 360/420/440/470). Presentations live **inside SzakertokRow** (so the row must stay mounted in the page's hierarchy).

### 2.10 `.timeline` — Idővonal (`Ma/MaCards.swift:27 MaTimeline`)
`MaTimeline(entries: dayTimeline(brief), brief: brief)`, id "bottom". `VKSectionTitle("Idővonal")` + `VKGlassCard(padding:12)`; empty -> „Ma még nem történt semmi."; else `VKTimelineItem(time:, title:, detail:, hue: kind.color, symbol: kind.symbol, art: kind.art, planned:, macros:, score:)`. `dayTimeline` (CORE/Scores/DayTimeline.swift:18): sleep first (title „Alvás", detail "7 ó 46 p · ébredés HH:mm", time = bedtime ?? wakeup), check-ins (Reggeli/Déli/Délutáni check-in, Esti zárás; detail summary ?? „Kész" / „Még hátravan"), meals (title, „kcal · g fehérje", planned = !logged), gym session (needs `time ?? plannedTime`; detail „M perc · N gyakorlat · megvolt"), each sport, bedtime target „Lefekvés / Ma este ekkorra ágyban" (planned) — all sorted by "HH:mm" (entries without time dropped). Extras: meal rows show kcal+protein `VKMacroChip`s (looked up via id "meal-i" in `brief.day.meals`); sleep row shows the Alvás ring percent (capped 100). Items are NOT tappable. Kind visuals: sleep `moon.fill`/`ikon-sleep`/VK.alvas2, checkin `checkmark`/`ikon-checkin`/VK.regen, meal `fork.knife`/`meal-main`/VK.carbs, workout `dumbbell.fill`/`edzes-dumbbell`/VK.terheles, sport `sportscourt.fill`/`edzes-run`/VK.terheles, bedtime `bed.double.fill`/`ikon-bed`/VK.alvas2 (MC:~87-110).

### 2.11 Empty state (MP:68-72, 302)
Shown only when `brief == nil && !waiting && pastDay == nil && problemNote == nil`: `emptyCard(napEmptyState(link))` -> `VKCard` with `napCopy(state)` title/sentence (`Nap/NapView.swift:275/309`, states notConnected, syncing(p), syncFailed, learning(n/14), noCalendar, offline, ready) and optional capsule button: `.notConnected` -> `connecting = true` (`.connectCover(link, isPresented:)` full-screen `ConnectFlow`); `.offline/.syncFailed` -> `link.syncNow()`. (`napEmptyState(link)` Nap/NapView.swift:203 reads `HealthLink.sync.phase/totals`.) Note: the rings still show as no-data above it, and Rutin / Heti-tanulás / Szakértők / Szokások still appear without a brief.

### 2.12 Sheets/covers owned by the page
- `NapErtekelesSheet(review:, eyebrow: NaploDate.label(review.date, today: evadToday(BoopClock.now()), calendar:), onAsk:{ yesterdayOpen = nil; onChat() })` `.vkSheetStyle([.large])` (`Napertekeles/NapErtekelesViews.swift:9`): chips, „Ami jól ment"/„A napod", „Ma erre figyelj", button „Kérdezem Boopot róla".
- Calendar sheet (4).
- `.fullScreenCover(item: $szokasWizard){ SzokasVarazslo(store:, draft:) { szokasWizard = nil } }` (MP:92).
- `.fullScreenCover(item: $rutinLaunch){ RutinWizardCover(launch:, hub:) }` (MP:104) (wizard `RTWizard`, `\.planClient`, `EvadStore`; done -> `evad.load(force:)`).
- `.connectCover(link, isPresented: $connecting)` (MP:110).
- `.navigationDestination(isPresented: $szokasokRoom){ SzokasokRoom(store:, onOpenLog:{ onRoom($0.room) }).vkPage() }` (MP:100); `.navigationDestination(isPresented: $rutinPage){ RutinPage(hub:).vkZoomPage(rutinZoom).vkPage() }` (MP:105).

## 3. Controls and routes (complete)
No pull-to-refresh, no swipe actions, no context menus, no long-press on Ma (grepped: none). Only gestures: the two horizontal carousels (`VKSceneCarousel`, page dots) and normal vertical scroll.

| # | Control | Action | Destination / call |
|---|---|---|---|
| 1 | Calendar button (hero top-left) | `calendarOpen = true` | `VKCalendarSheet` sheet (MP:119) |
| 2 | „Vissza a mai napra" (past only) | `pick(nil)` MP:192 | back to live day |
| 3 | Account avatar (top-right) | `openAccount()` | ShellView `AccountSheet(me:)` sheet |
| 4-6 | Ring Terhelés / Regeneráció / Alvás (disabled on past day) | `onScore(kind)` | shell pushes `ShellPage.score(kind)` -> `ScoreDetailPage(kind:, onBack: pop, onChat:{ open(.chat) })` with zoom from ring |
| 7 | Problem „Újra" | `pick(day)` / `morning.load(date:)` | refetch |
| 8 | Boop scene | `onChat()` | shell pushes `.chat` -> `BoopTabView(onBack:, onScreen:)` |
| 9 | „Boop a tegnapodról" row | `yesterdayOpen = review` | `NapErtekelesSheet` ((9a) its „Kérdezem Boopot róla" -> dismiss + `onChat()`) |
| 10 | Heti tanulás: body / „Megnézem" | `onHeti()` | shell `push(.testadatok(.het))` -> `TestadatokRoot(start:onClose:)` |
| 11 | Heti tanulás „Rendben" | `testadatok.dismissCard()` | hides card (server) |
| 12 | A heted card | `onHeted()` | shell `push(.aHeted)` -> `AHetedPage(store:onClose:onHeti:)` |
| 13 | Kaja slide | `onKaja` -> `onRoom(RoomEntry(.fuel))` | shell pushes `.room` -> `KajaRoot(onClose:start:)` (VS: `roomPage`) |
| 14 | Sport slide | `onTab(.edzes)` | `select(.edzes)` (tab switch, not a push) |
| 15 | Egészség slide | `onTab(.test)` | `select(.test)` |
| 16 | Szokások card head | `szokasokRoom = true` | push `SzokasokRoom` |
| 17 | Szokások empty card | `szokasWizard = SzWizardLaunch.new(store)` | `SzokasVarazslo` cover |
| 18 | Szokások „Megvan" | `store.tick(key)` | writes (outbox) |
| 19 | Szokások „Rögzítem" | `onOpenLog(target)` -> `onRoom(target.room)` | room push |
| 20 | Szokások „Befejezem" | `store.applyLancaid(plan)` | |
| 21 | Rutin card / scene | see 2.8 | push `RutinPage` or cover `RutinWizardCover` |
| 22 | Szakértők head chevron | `pageOpen` | push `SzakertokPage` |
| 23 | Szakértők lead text / „+N további ma" / Döntök / Válaszolok / Megnézem a próbát / „Rögzítem a mérést" | `todayOpen` | `SzakertokTodaySheet` |
| 24 | Szakértők „Igen"/„Nem" | `store.tick(did:)` | |
| 25 | Szakértők „Reggeli kérdés kitöltése" | `RitmusRouter.open(.checkin)` | check-in full-screen cover (ShellView `router.cover`) |
| 26 | Empty card button | `connecting = true` or `link.syncNow()` | `ConnectFlow` cover |
| 27 | Timeline items | none | — |
| 28 | Carousels (A mai napod; Szakértők sheet) | horizontal page + dots | — |
Shell-level (not Ma's but always on top): bottom tab bar Ma/Napló/Edzés/Test + separate „+" (`openCapture`), „Kérdezd Boopot" bottom accessory (hidden when a page is pushed: `askBoopAccessory(shown: path.isEmpty)`), `BarFloor` gradient overlay. A redesign of Ma must not paint under/over these differently without checking VS:43-80.

## 4. Date handling
- Selected day = `@State pastDay: Date?` (nil = live today). No week strip exists on Ma; the only picker is the calendar sheet.
- `VKCalendarSheet(selected: pastDay ?? Date(), hue: .terheles, latest: Date()) { picked in calendarOpen = false; pick(picked) }` (MP:119; kit `VKD/VKCalendar.swift:24`): Monday-first Hungarian month grid, chevrons `Előző hónap`/next, `marks: Set<String>` unused here, days after `latest` (today) dimmed + not pickable (future disabled), its own „Ma" button calls `onPick(Date())`.
- `pick(_ day: Date?)` (MP:192): a picked day that `isDateInToday` is normalised to nil (live day, store's brief). Else sets `pastDay`, clears `pastBrief`/`pastFailed`, calls `morning.brief(for: maDayString(day))` (a fetch that never replaces the store's today; `MorningStore.brief(for:)` CORE/Morning/MorningClient.swift:~95) and applies the result only if `pastDay` still equals that day; failure -> `pastFailed = true` -> problem card „Ezt a napot most nem érem el.".
- Past-day behaviour: `brief = pastBrief`; rings render from it but are `.disabled` (not tappable); Boop scene shows time bare (no „ma"), no „Boop a tegnapodról" row; sections limited to problem, boop, napCarousel (Kaja + Sport only; Kaja score pill off), timeline; Heti tanulás, Szokások, Rutin, Szakértők hidden; Health slide and vitals not passed; empty card suppressed; „Vissza a mai napra" button visible; date title shows the picked day.
- Formatting helpers (MP:393-420): `maDateLabel` "dec. 7., hétfő", `maHeadDate` capitalised, `maDayString` "yyyy-MM-dd" Gregorian device zone, `maClock` "HH:mm". `BoopClock.now()` / `evadToday(_:)` used for yesterday labelling.
- Midnight: `MorningTriggers` reloads on `NSCalendarDayChanged`; a `pastDay` stays set until the user returns.

## 5. Reusable building blocks (call these, do not re-implement)

### Pure builders / view-models (BoopCore, no UI)
- `dailyScores(_ brief: Brief?) -> [ScoreRing]` — CORE/Scores/DailyScores.swift:42. `ScoreKind {terheles, regeneracio, alvas}` (`.title`), `ScoreRing {kind, percent: Int?, band: ClosedRange<Int>?, caption, accessibility, fraction, over}`. `sleepDuration(_ min: Int) -> String` :32.
- `dayTimeline(_ brief: Brief) -> [TimelineEntry]` — CORE/Scores/DayTimeline.swift:18; `TimelineEntry {id, kind(.sleep/.checkin/.meal/.workout/.sport/.bedtime), time, title, detail, planned}`.
- `maSections(isToday:hasBrief:hasTanulasCard:rutin:hasProblem:hasSzakertok:hasSzokasok:) -> [MaSection]` — Ma/MaSections.swift:11 (the ordering/visibility rule; unit-testable).
- `Brief` (CORE/Morning/Brief.swift:10): `date, generatedAt, state(.good/.okay/.tired/.learning), metrics, brief:[Line], day: Day{sleep, bedtimeTarget, steps, stepsGoal, activeKcal, session, sport[], meals[], kcalSoFar, kcalTarget, proteinG, proteinTarget, carbsG, fatG, checkins, calendar…}, terheles, regeneracio, capacity`; `brief.metric(.forma/.alvas/…)`. `maiCopy(_ brief:, _ key: MetricKey) -> MaiCopy` (Nap/MaiView.swift:58) gives `.headline/.sentence/.score/.orbDisplay`.
- `MorningStore` (CORE/Morning/MorningClient.swift:17): `brief`, `problem: MorningProblem?` (`.offline` …), `loading`, `load(date:)`, `brief(for: "yyyy-MM-dd") async throws -> Brief`, `regenerate()`.
- `RutinCardState.of(season:week:saved:today:)` — CORE/Rutin/RutinCardState.swift.
- `SzMaDigest(_ cards: [SzCardData])` + `SzakertokMaCard.copy(_:allAnswered:)` — Szakertok/SzakertokMaCard.swift:6,~118 (pure).
- `HabitChains.active(chains, now:, eveningLead)`, `HabitChains.next(in:after:)` (CORE/Szokasok); `HabitStore.chains/snapshot/tick/refresh/lancaidPending`.
- Health card: `bodyInputs(vitals:suly:brief:today:past:)`, `testLoad(_:)`, `maHealthSummary(_:load:) -> BodySummary?`, `maHealthSub(_:) -> String` (Test/TestData.swift:17,93,100,105); `bodySummaryText(_:) -> (headline, sentence)` (CORE/Vitals/Body.swift:311); `BodySummary {checked, normal, off, meaningful}`; `VitalsStore {readings, today, loaded, unavailable, load(force:), readings(on:)}`; `VitalKind` extension (name/unit/format) MC:~118.
- Empty/problem copy: `napEmptyState(_ link: HealthLink?) -> NapEmptyState`, `napCopy(_:) -> NapCopy{orb, orbCaption, caps, title, sentence, action}` (Nap/NapView.swift:203,309).
- Formatters: `maThousands(_ n: Int)` (MC:~150), `maClock`, `maDayString`, `maDateLabel`, `maHeadDate`, `maShortDate` (ScoreDetailPage.swift), `tdSigned/tdKcal/tdWeekRange/tdCardHeadline/tdSuspiciousLine` (Testadatok), `NaploDate.label`.
- `ScoreDetailContent(kind:brief:vitals:vitalsUnavailable:)` (Ma/ScoreDetailContent.swift:6) — pure model of the score detail pages (values, week, breakdown, reading, whyNoData, timeline, trends, tone, hue).

### Small reusable views
- `MaDialScore(ring: ScoreRing, size: CGFloat = 100, waiting: Bool = false)` — MP:365.
- `VKDialRing(value: Double?, max: Double = 100, word: String?, hue: VKHue, band: ClosedRange<Double>? = nil, state: VKDialState = .normal, size: CGFloat, endLabels: Bool = true, valueText: String? = nil, accessibilityName: String = "Pontszám", over: Bool = false, followsTouch: Bool = false)` — VKD/VKDialRing.swift:71 (`VKDialState {normal, locked, learning(done:of:), nodata}`).
- `VKHeroPanel(tone: VKHeroTone)` (.ma/.terheles/.regeneracio/.alvas/.nodata/.naplo/.kaja) — VKD/VKHero.swift:67; `VKCalendarButton(action:)`, `VKCalendarSheet(selected:hue:marks:latest:onPick:)` — VKD/VKCalendar.swift:5,24.
- `VKSceneCarousel(items:[Identifiable], widthFraction: 0.88, height:, fullBleed: false){ page }` — VKD/VKScene.swift:8; `View.vkSceneFade()`.
- `VKSectionTitle(_:)`, `VKCard(padding:)`, `VKGlassCard(padding:)`, `VKTintCard(hue:strength:padding:)`, `VKCardHead`, `VKStatus` — VKD/VKCard.swift (+VKGlass.swift).
- `VKTimelineItem(time:title:detail:hue:symbol:art:planned:macros:score:scoreHue:)` — VKD/VKTimeline.swift:57; `MaTimeline(entries:brief:)` MC:27.
- `VKMacroChip(macro:amount:iconSize:font:capsule:)` VKD/VKMacro.swift:78; `MaMacroBar(fraction:hue:)` MC:6; `VKTickBar(fraction:hue:count:)` VKD/VKGauges.swift:14; `VKTickDial`.
- `VKBoopFace(size:thinking:)`, `VKBoopDot(size:)`, `VKBoopMessageCard(title:text:time:lineLimit:row:onRow:onOpen:)`, `VKBoopCardRow(title:subtitle:hint:)` — VKD/VKBoopFace.swift, VKBoop.swift.
- Skeletons: `VKBone(width?,height:,radius?)`, `VKSkeleton(label){}`, `VKSkeletonCard`, `.vkShimmer()`; `MaPlaceholderCards()` MC:~78.
- Ma-local: `MaBoopScene(title:text:time:today:row:onRow:onOpen:)` MS:8; `MaRutinScene(overview:tap:)`, `MaWeightSpark(series:projection:target:)`, `MaTanulasScene(card:onOpen:onDismiss:)` MS; `MaPaintedCard(art:artSize:glow:ground:content:)` + `MaChip(text:tint:)` + `.maPainted(hue,art:artSize:)` (Ma/MaPaintedCard.swift); `MaNapCarousel(...)` + `slideLabel(_:)`, `slidePill(_:)` (MNC); private `MaSlideShell/MaKajaSlide/MaSportSlide/MaHealthSlide` (private — extract if reused).
- Cards owned elsewhere: `RutinMaCard(state:overview:tap:)`, `SzokasokMaCard(store:onOpenRoom:onOpenWizard:onOpenLog:now:)`, `SzakertokRow(store:)`/`SzakertokMaCard(cards:errorLine:onOpenPage:onOpenToday:onTick:onCheckin:)`, `AHetedMaScene(store:onOpen:)`.
- Modifiers: `.vkZoomSource(id)`, `.vkZoomPage(id)`, `.vkPage()`, `.vkSheetStyle([detents])`, `.vkScheme()`, `.connectCover(link, isPresented:)`.
- Palette/tokens: `VK.ground/ink/ink2/ink3/fg/track/hairline/gap/cardRadius/terheles(2)/regen(2)/alvas(2)/better/carbs/protein/fat/onHue`, `VKHue` (`.terheles/.regeneracio/.alvas/.kaja/.fuel…`, `.strong/.light/.text`), `VKMotion.reveal`. Type scale is system fonts with semantic styles (Dynamic Type capped per block: header `...accessibility2`, rings and avatar `...xxLarge`).

## 6. Preview / fixture data (simulator, DEBUG only)
- `-preview shell` (`BoopApp.swift:58` -> `Session.debugPreview("shell")`, CORE/Session.swift:92) signs in a fake user ("Dani") and RootView (~178-245) builds every store on `PreviewTransport` (`ios/Boop/Connect/PreviewTransport.swift`: `getBoopBrief`/`regenerateBoopBrief` -> `morningBrief(date:)` ~l.1470; a past date returns a brief too) and per-feature fixtures: `EvadPreviewFixtures`, `SzokasokPreview`, `SzakertokPreview`, `SulyPreview`, `PenzPreview`, `PreviewVitalsReader` (Ma/PreviewVitalsReader.swift: 30 invented days of HRV/RHR/steps/energy + nights), `TestadatokStore` via `RawJSONClient(transport: PreviewTransport())`, `DayReviewStore`, `AHetedPreview.store` (only with `-previewAHeted`; else nil -> A heted never appears).
- Launch args relevant to Ma (pass after bundle id `io.mrkuhne.boop`):
  - `-preview shell` — required base. `-vtab ma|naplo|edzes|test` (VS applyPreview) picks tab (Ma default).
  - `-holdLoading YES` — Ma stays in the skeleton (`ReviewSwitch.holdLoading`, brief forced nil).
  - `-maScroll top|scene|mid|bottom|szakertok|szokasok|heted|rutin` — scrolls to that id after 0.9 s (MP:78). `-maCalendar YES` — opens the calendar sheet (MP:128).
  - Brief variants: `-previewEvening YES` (day done, Forma 78, 21:10), `-previewPhase reggel|napkozben|este`, `-previewRecovery YES` (kímélő, Forma 42), `-previewLearning YES` (Forma blank), `-previewCapacityLabelled`, `-previewOffline YES` (cuts ritmus/testadatok/szakértők ops; morning ops stay).
  - Health: `-previewVitals none|calibrating|off` (default: all in range) -> Egészség slide states.
  - Szokások: `-szokasokPreview empty|complete` (default running); `-szokasokEnabled YES|NO`.
  - Rutin: `-rutinEnabled YES|NO` (default on), `-evadState full|maintain|empty|offline|error` (season behind card/scene), `-rutinDraft half` (keeps a half-done draft -> `.halfDone`).
  - Szakértők: `-szakertok confirm|…|offline` (SzakertokPreview.state, default `confirm`), `-szakertokPage YES` (opens page), `-szakertokToday YES` (opens today sheet).
  - Heti tanulás / A heted: `-previewTestadatok macard` (opens Ma showing the Heti tanulás card; `page|wizard|het|empty|nudge` go to Test), `-previewAHeted page|reward|empty|offline` (opens A heted over Ma) or `card`/`naplo` (entry points).
  - Score pages: `-previewScore terheles|regeneracio|alvas`; chat: `-previewLayer chat`.
- Component gallery: `-previewKit YES` (`KitGallery`), `RTMaPreview` (all Rutin card states, `Rutin/RutinHub.swift` DEBUG).
- Release builds compile none of the above (`#if DEBUG`).

## 7. Traps
1. **Presentation placement.** MaPage owns sheets (`yesterdayOpen`, `calendarOpen`), covers (`szokasWizard`, `rutinLaunch`, `connectCover`) and `navigationDestination(isPresented:)` for `szokasokRoom`/`rutinPage` at the page root. Keep them on the page root (not inside lazily-created/conditional card views or scroll content) — a destination inside a scrolled/removed child silently stops presenting. `SzakertokRow` carries its own destination+sheet and `.task{ store.load() }`, so it must remain mounted (and `.id("szakertok")`). Shell-level covers (check-in via `RitmusRouter.cover`, account) hang on `ShellView` and must stay free: `szokasokChain` hand-off is consumed in MaPage `.onChange(..., initial: true)` (MP:95).
2. **Navigation is the shell's.** Rooms/score/chat/A heted/Testadatok are pushed via shell closures onto `paths[tab]`; only Szokások room, Rutin page and Szakértők page push by `navigationDestination` from Ma. `onTab` switches tabs (Sport/Egészség slides) — it is not a push. `open(.tab)` clears every stack.
3. **Zoom transitions** need `vkZoomSource` ids that equal the destination's `vkZoomPage` id: `ShellPage.score(kind)` (rings), `ShellPage.room(RoomEntry(.fuel))` (Kaja slide), `ShellPage.aHeted`, `ShellPage.testadatok(.het)`, `"rutin-card"`/`"rutin-scene"` (via `rutinZoom`), `"szakertok-card"`. Dropping them leaves a plain push.
4. **`@SceneStorage("vtab")`** lives in the shell, not Ma; a new Ma layout must not store its own tab state. Ma itself keeps no scene/app storage (only `@State`).
5. **Brief ownership.** Today's brief belongs to `MorningStore` (loaded by `MorningTriggers`); past-day briefs are fetched into page `@State` and must never be written to the store. Rings/sections must read `brief` (computed), not `morning.brief`, except where a today-only feature explicitly reads the store (`MaHealthSlide` passes `morning?.brief` into `bodyInputs` — it is only shown today).
6. **Past-day rules are split**: rings disabled (hero), `maSections(isToday:)`, `MaNapCarousel(today:)`, `kajaPoints`/`vitals` nil-ed, `yesterdayReview` guard, `rutinState` guard. All must survive a redesign.
7. **Never fake data**: `percent == nil` renders „–"/no-data dial (never 0); `steps == nil` hides steps; Terhelés may exceed 100 (`over`). Health summary only with Health permission loaded (`testLoad == .ready`).
8. **Skeleton rule**: `VKSkeleton` waits 200 ms; skeleton only for first load with nothing cached (`MorningStore` restores today's cached brief at once, so `waiting` is usually false on relaunch).
9. **Heavy work discipline**: vitals load is page-triggered (not at launch); Súly load delayed 2 s in the Health slide; do not move these to app start.
10. **Accessibility already encoded**: DT caps (header `...accessibility2`, rings/avatar `...xxLarge`), carousel folds to a vertical stack at accessibility sizes, all slides/cards are single a11y elements with hints, Reduce Motion removes transitions/glow. 44 pt minimum on buttons. No emoji, never „Mezo" in visible strings.
11. **Bottom inset** 170 pt for the tab bar + „Kérdezd Boopot" accessory + `BarFloor` gradient (VS); changing the shell chrome or the inset changes how the last section (Idővonal) clears the bar.
12. `etel = EtelStore()` in MaPage is loaded but never rendered — safe to keep or drop, but `food.kajaDay(on:week:false)` (-> `KajaDay.score` for the „N pont" pill) is the live use of `loadFood()`.
13. Hero `VKHeroPanel` uses `.padding(.top, -400)` to paint under the status bar; the page background must be `VK.ground.ignoresSafeArea()` and the navigation bar hidden.
14. Feature flags: `RutinFeature.enabled`, `SzokasokFeature.enabled` (UserDefaults overrides); `szokasok.snapshot == nil` hides the Szokások card entirely; `rutin == nil` hides Rutin.
