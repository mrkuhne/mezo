# Functional audit — Kaja (the food main page, becomes "Étel")

Read-only audit, 2026-12-13. Paths are relative to `ios/` unless they start with `docs/`. Anchors `file:line` are from the worktree at HEAD `ebdd02570`.
Scope: `Boop/Kaja/**` plus everything it opens. The old tabbed Étel room (`Boop/Etel/EtelRoom.swift:1037 struct EtelRoom`, `EtelMa`, `EtelKamra`, `EtelReceptek`, `EtelHet`, settings kits) is NOT reachable from `VilagosShell` any more (`.fuel` goes to `KajaRoot`, `Shell/VilagosShell.swift:128`); only its stores, models and detail pages are reused.

## 1. Host contract

### 1.1 How the shell hosts it
- Pushed (never presented) onto a tab's `NavigationStack` as `ShellPage.room(RoomEntry(.fuel[, sub:]))` (`Shell/VilagosShell.swift:104-107, 127-131, 227`). Wrapper added by the shell around it: `.environment(\.nkFloatingPlus, true)` + `.overlay(alignment:.bottom){ VKFloatingPlus(raised:true){ openCapture() } }` (VilagosShell.swift:106-107) and, from the destination closure, `.tint(nil).vkZoomPage(p).vkPage()` (VilagosShell.swift:~56). `vkPage()` hides nav bar and tab bar and installs swipe-back (`BoopKit/.../Vilagos/VKTransition.swift:39`). So the page must draw its own back button (`vkPageBar(onBack:)`).
- Entry points: Ma's Kaja slide `MaKajaSlide(... onOpen: onKaja)` -> `onRoom(RoomEntry(.fuel))` (`Ma/MaPage.swift:264`, `Ma/MaNapCarousel.swift:29`, which also sets `.vkZoomSource(ShellPage.room(RoomEntry(.fuel)))` so the page zooms out of the card); Boop chat cards `openScreen("etel"|"lista"|"menu")` -> `RoomEntry(.fuel)`, `RoomEntry(.fuel, sub:"list")`, `RoomEntry(.fuel, sub:"menu")` (VilagosShell.swift:~150-153); preview `-previewRoom etel` (VilagosShell.swift:218); `RoomEntry` is `Boop/Shell/BoopDestination.swift:5`; `MealJobWatcher.notificationRoute = "kaja"` (Etel/MealJobWatcher.swift:16) is the notification route name (no other reference found).
- Hidden-area guard: `HiddenAreas.isHidden(.menu)` is false (menu re-enabled, `Shell/HiddenAreas.swift:15`); a hidden `.menu` would skip all Évad menu loading in KajaRoot.

### 1.2 Page signature
```swift
struct KajaRoot: View {                                   // Kaja/KajaPage.swift:10
    let onClose: () -> Void                               // = shell `pop`
    var start: Week? = nil                                // .menu | .list : push that page 450 ms after appear
    enum Sub: String, Identifiable { case score, search, goals }      // :49
    enum Week: String, Identifiable, Hashable { case menu, list }     // :51
}
// created in VilagosShell.swift:129:
KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))
```
The dumb layout view (no stores) is:
```swift
struct KajaPage: View {                                   // Kaja/KajaPage.swift:~395
    let model: KVModel
    let stale: Bool
    let onClose: () -> Void
    let onPick: (String) -> Void                          // yyyy-MM-dd
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void                              // hour 6...22
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    var menu: EvadMenuStore?                              // nil = hide the weekly-menu card
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    @State private var grams = true                       // Makrók g/% toggle (local)
}
struct KajaEmptyState: View { let problem: FoodFetchError?; let loading: Bool; let onClose: () -> Void; let onRetry: () -> Void }  // :~195
```
A new layout can keep `KajaRoot` as the host and replace only `KajaPage` (+ `KajaEmptyState`), or copy the whole of `KajaRoot`'s plumbing.

### 1.3 Environment the root reads (all injected at app root, `RootView.swift:104-135`)
| Key | Type | Used for | Created |
|---|---|---|---|
| `\.foodClient` | `FoodClient?` | every read/write; `food.calendar` is the day calendar (`BoopCore/Etel/FoodClient.swift:23`) | `RootView.swift` (live: from session; preview: `FoodClient(client: preview, photos:)` :190) |
| `\.serverCache` | `ServerCache?` | `KajaStore` read cache | RootView :193/:243 |
| `RitmusEnvironment.self` | `RitmusEnvironment?` | `.online` flag, `.food` (`FoodOutbox`) for job cards: `flush/retry/discard/retryPhoto/pendingDrafts` | RootView `ritmus` |
| `EvadStore.self` | `EvadStore?` | weekly menu: `evad.load()`, `evad.overview`, `evad.loading`, `evad.menu: EvadMenuStore` | RootView `evad` (:199 preview) |
| `\.openCapture` | `@MainActor @Sendable () -> Void` | opens the shell's "+" panel (`Capture/CaptureSheet.swift:~56`; provided at `Shell/ShellView.swift:157`) | ShellView |
| `\.accessibilityReduceMotion`, `\.scenePhase` | system | animation, job flush | |
| `\.nkRoomLook` | `NKRoomLook` | set to `EtelLook.kaja` on the pushed Étel pages/sheets by KajaRoot itself | |
Sub-views also read `\.foodClient` (KajaSearchPage :323), `RutinFeature.enabled` (goals page), `\.openMeal`/`\.openPick` are NOT used by Kaja.

### 1.4 Local state KajaRoot creates (KajaPage.swift:12-60)
- `@State store: KajaStore?` — built in `.task`: `KajaStore(cache: cache) { try await food.kajaDay($0) }` (:208). It is the page's single data source.
- `@State etel = EtelStore()` — day meals (`FoodDay`), words/coach, pending captures, recipes, shelf, profile. Needed by the meal/recipe/pantry pages.
- `@State undo = MealUndo()`, `@State moment = MealMomentModel()`, `@State watcher = MealJobWatcher()`, `@State toast: String?`.
- Presentation state: `sub: Sub?`, `factor: KVFactor?` (+`lastFactor`), `week: Week?`, `detailMeal: BoopCore.Meal?`, `composer: MealStart?`, `recipePage: KajaRecipeRef?`, `pantryPage: KajaPantryRef?`, `subMeal/subRecipe/subPantry` (same three pages opened from a sub-page), `kamraSheet: KamraSheet?`, `calendarOpen: Bool`, factor-page caches `factorDays:[String]`, `factorWeek:[String:[KVFactor]]`, `factorMeals:[String:[KVMeal]]`, `started` (one-shot for `start`).
- Wiring done in `.task` (:200-214): `undo.onToast/onClear/onCommitted(reload)`, `moment.hostStore = etel`, `moment.onToast/onClear/onRefresh`, then `store.load(date: today)`, `etel.loadDay(food:now:)`, `etel.loadWords(food:)`.

### 1.5 Instantiating the same data sources from a new view
```swift
@Environment(\.foodClient) var food; @Environment(\.serverCache) var cache
let store = KajaStore(cache: cache) { try await food.kajaDay($0) }   // BoopCore/Etel/KajaStore.swift:7
await store.load(date: "2026-12-13")                                  // day: KajaDay?, stale, loading, problem
let model = store.day.map { KVModel($0, today: ymd, now: Date(), calendar: food.calendar) }   // Kaja/KajaViewModel.swift
```

## 2. Section inventory, top to bottom

Page = `ScrollView > VStack(spacing: VK.gap)`; hero is full-bleed, everything below sits in a `VStack` with `.padding(.horizontal,16)`; `.padding(.bottom,120)`; `.scrollIndicators(.hidden)`; `.background(VK.ground)`; `.vkPageBar(onBack: onClose){ VKCalendarButton(action: onCalendar) }` (KajaPage.swift:~420). Pull-to-refresh `.refreshable { await reload() }` is attached by KajaRoot (:~245).

Which top-level state is drawn (`KajaRoot.page`, :~232): if `model != nil && !ReviewSwitch.holdLoading` -> `KajaPage`; else `KajaEmptyState`.

### 2.0 Loading / error / empty state — `KajaEmptyState` (KajaPage.swift:~195-245)
- `waiting = (loading && problem == nil) || ReviewSwitch.holdLoading` -> skeleton: `VKPageHead("Kaja", line:"Töltöm a napot")`, 7 bones (week), 168 pt round bone (dial), hero panel `VKHeroPanel(tone:.kaja)`, then two small `VKSkeletonCard`s, one search-row card, one goals card with 4 bars. Fades into the day via `.animation(VKMotion.reveal, value: store?.day == nil)` (:~83).
- else (no day and a problem): `VKPageHead("Kaja")`, icon `wifi.slash` if `problem == .offline` else `exclamationmark.triangle`; text "Nincs net, és ez a nap még nincs elmentve." / "Most nem tudom betölteni a napot."; `VKButton("Újra", primary:false)` -> `reload()`. Back via `vkPageBar(onBack:)`.
- Stale-cache behaviour: `KajaStore.load` shows the cached day at once (`stale = true`), then replaces with fresh; failure keeps the cache (`stale = day != nil`) (`BoopCore/Etel/KajaStore.swift:25-47`). Cache max age 7 days.

### 2.1 Hero (`KVHero`, KajaPage.swift:~430-510) on `VKHeroPanel(tone:.kaja)`
| Element | Data / source expression | Visibility |
|---|---|---|
| Title block `VKPageHead("Kaja", line: dateLine)` | `dateLine` = `(model.isToday ? "Ma · " : "") + "MMMM d., EEEE"` in hu_HU from `model.date` (`yyyy-MM-dd`) | always |
| Week strip `VKWeekStrip(days:, hue:.kaja, onPick:)` | `model.week` (`[KajaDay.WeekDay]` Mon..Sun, server-provided): letter `["H","K","Sze","Cs","P","Szo","V"][i%7]`, number = day-of-month, `isToday = d.date == todayKey` (todayKey = model.date only if `model.isToday`, else "" - so a past selected day shows NO today marker), `isSelected = d.date == model.date`, `mark = d.score.map{.ring(score/100)} ?? .none`, accessibility "`<letter> <n>, pontszám <s>`" / "zárva" (d.locked) / "nincs pontszám" | only if `model.week` non-empty (week is empty for score-only reads) |
| Offline line | `Label("Nincs net — a legutóbb mentett állapot", wifi.slash)` | `stale == true` (`store.stale`) |
| Dial row: `KVFork` · `VKDialRing` · `KVKnife` | `VKDialRing(value: model.score.map(Double.init), word: model.dayWord, hue:.kaja, state: locked ? .locked : (score==nil ? .nodata : .normal), size:168, accessibilityName:"Kaja-pontszám")`; fork 26x112, knife 22x112 are drawn `Canvas` cutlery (`Kaja/KajaCutlery.swift`), a11y hidden | always. `dayWord` (KajaViewModel.swift:~245): nil if locked or score nil; else >=80 "kiváló nap", >=65 "jó nap", >=45 "közepes nap", else "gyenge nap" |
| Sentence under dial | locked & today: "Rögzíts még **`kcalToUnlock` kcal**-t a mai pontszámhoz."; locked & past: "Kevés rögzítés ezen a napon."; score present: `model.summary` ("Legtöbbet ad: <best positive factor name lowercased>. Legtöbbet von le: <worst negative factor>." / "... Semmi nem húzza le." / "... Ehhez a naphoz még kevés az adat."); else today "Még nem rögzítettél ma." / past "Erre a napra nincs rögzítés." | always (one of) |
Hero dial row is tappable -> `onScore` -> `sub = .score` (see §3).
Unlock rule (copy on score page): score opens only after 40 % of the daily kcal goal is logged (`locked`, `kcalToUnlock` come from the server).

### 2.2 Job cards `KajaJobCards` (Kaja/KajaJobCards.swift:9; KajaPage.swift:~407)
Shown first below the hero only when `!pending.isEmpty` (`etel.pending: [PendingDraft]`, refreshed by `watchJobs`: every 2 s while any `.waiting`, else 15 s, and on scene-active). One `KajaJobCard` per capture (VStack spacing `VK.gap`, glass 22, `vkTint(kaja.strong, .topLeading, 0.18)`):
- Header: icon by state (`sparkles` / `wifi.slash` when waiting offline / `checkmark.circle.fill` / `exclamationmark.triangle` / `photo`), label ("Boop elemzi" | "A telefonon van" (offline) | "Kész · jóváhagyásra vár" | "Nem sikerült" | "A fotó még a telefonon van"), capture time `card.capturedAt` (hour:minute).
- Title `kajaJobTitle(card)` (:~108): ready -> `draftTitle(draft)`, else typed text, else "Fotó az étkezésről"/"Étkezés". Line `kajaJobLine(card, online:)` (:~114): waiting "Szólok, ha kész — addig mehetsz tovább." / offline "Nincs net — a telefonon van, elküldöm, amint lesz."; ready `kajaReadySummary` ("N tétel · X kcal · egynél nem vagyok biztos" / "N tételnél nem vagyok biztos"); failed -> the reason; photoWaiting -> "Az étkezés elmentve, a fotó feltöltése még hátravan."
- State bodies: `.waiting`: `KajaJobProgress` (4 pt moving line, still under reduced motion) only if `online`; `.ready`: buttons **Megnézem** (`.edit`) + **Elvetem** (`.discard`, secondary); `.failed`: **Újra** (`.retry`) + **Elvetem**; `.photoWaiting`: **Fotó feltöltése** (`.retryPhoto`).
- Discard asks `confirmationDialog("Biztosan elveted? A kártya és a fotó véglegesen törlődik.")` with "Elvetem" (destructive) / "Mégsem" (KajaJobCards.swift:~22).
- Drawer `KajaReadyDrawer(card:onOpen:onLater:)` (:~150) is a `.sheet(item: $watcher.offer)` with `.vkSheetStyle([.height(330)])` at KajaRoot level: "Boop · kész", "Kész a naplózás — megnézed?", summary line `"<slot label> · <title> · <summary>."`, buttons **Megnézem** (closes drawer, after 450 ms opens `composer = MealStart(entrance:.pick, card: card)`) and **Később**. Offered once per capture (UserDefaults `boop.mealJobs.offered`), one drawer at a time (`MealJobWatcher.observe`, MealJobWatcher.swift:27).
- Local notification when the app backgrounds with captures still running: `watcher.finishInBackground(box:)` on `scenePhase == .background`; on `.active` -> `box.flush()` + `refreshJobs()`.

### 2.3 Two small cards `KVSmallCards` (KajaPage.swift:~512)
Row of two glass cards (`VKGlassCard(padding:14)`), not tappable:
1. **Minőség** (icon `rosette`): value `model.locked ? nil : model.qualityWord.map(kajaSentence)` (server `quality.word`, first letter upper-cased); `VKTickBar(fraction: model.qualityFraction, hue: kaja.strong, count: 22)`; sub "`<n>` pozitív tényező" with n = `model.factors.filter{points>0}.count`.
2. **Vércukorhatás** (icon `waveform.path.ecg`): value `model.locked ? nil : glucoseWord.map(kajaSentence)` (server `glucose.word`); fraction `max(0.05, 1 - spikes/3)`; sub `spikes == 0 ? "nem volt nagy kiugrás" : "<n> várható kiugrás"`.
Empty state of each: "–" + "zárva" (locked) or "nincs adat".

### 2.4 Search door `KVSearchButton` (:~548)
Full-width glass button (radius 22, kaja tint from `.leading`): magnifier, "Receptek, ételek, kamra", "Keress, és egy érintéssel rögzítsd", chevron. Always visible. a11y hint "Megnyitja a kereső oldalt".

### 2.5 Weekly menu card `KVWeekCard` (:~570)
Shown only if `menu != nil` = `!HiddenAreas.isHidden(.menu) && evad?.overview != nil` -> `evad?.menu` (KajaPage.swift:~240). Glass 22, rows are "doors":
- **Heti menü** (art `kaja-edzes-calendar`), line `menuLine`: no `menu.week` -> "Töltöm" (or "Most nem tudom betölteni" if `menu.menuProblem != nil`); else prefix `menu.showsNextWeek ? "Jövő hét" : "E hét"` + by `week.status`: `seeding` -> "Válaszd ki a recepteket hozzá" (no prefix); `none` -> "· még nincs menü"; `proposed` -> "· jóváhagyásra vár"; else "· jóváhagyva".
- **Bevásárlólista** (art `kaja-veg-fruit`) only when `menu.list != nil`: live = `list.items.filter{!$0.removed}`; line `live.isEmpty ? "Még üres" : "<checked> / <live> a kosárban"`.
Data loading: `.task(id: evad == nil)` loads `evad.load()` after waiting out any in-flight load; `.task(id: evad?.overview == nil)` then `evad.menu.loadMenu()` + `loadList()` (KajaPage.swift:~118-132).

### 2.6 Goals card `KVGoalsCard` (:~598) — tap opens `.goals`
`VKGlassCard`, `vkTint(kaja.strong,.topTrailing,0.16)`. Head `VKCardHead(icon:"target", title:"Kaja-célok", trailing:"<met> / <of> teljesült")` with `(met, of) = model.goalsMet` (counts goals whose `met != nil`; `KVGoal.met`: value nil -> unknown; target kind: `value >= goal*0.9`; limit kind: `value <= goal`). Three groups (uppercase caption title):
- "Energia és makrók": `model.goalsEnergy` (all) — kcal, protein, carbs, fat.
- "Érd el": first 3 of `goalsTarget` + "+N további cél" when more (N = count-3).
- "Ne lépd túl": `goalsLimit`.
Rows are `KVGoalBar(goal:, compact:true)` (public, KajaPage.swift:~700): art icon (`goal.art`), name (`KVGoal.names[key]` HU), "saját cél" tag when `goal.own`, "`<value> / <goal> <unit>`" or "nincs adat" (value nil); bar fraction `min(value/goal,1)` (target: kaja strong, limit: `VK.ink2`, red `VK.worse` when over, plus a 1.5 pt end marker for limits). Water shown in litres (ml/1000, unit "l"). Number format: <10 and fractional -> one decimal with comma, else rounded int.
Goal keys the server sends (preview): kcal, protein, carbs, fat (ENERGY); fiber, water, creatine (TARGET); sugar, salt, satfat (LIMIT); names table also has potassium, magnesium, calcium, iron, zinc, vitc, vitd, b12, folate.

### 2.7 Makrók `KVMacroCard` (:~786) — not tappable except the toggle
`VKGlassCard`, tints `VK.fat` top-leading 0.16 + `VK.protein` bottom-trailing 0.14. Title "Makrók"; segmented g / % toggle (local `@State grams` in `KajaPage`, default true). Three columns in order **Zsír (fat, 9 kcal/g), Szénhidrát (carbs, 4), Fehérje (protein, 4)**: `VKDots(fraction: v/goal, hue, cols:8, rows:6)`; number `"<Int(v)> g"` or, in %, `Int(round(v*kcalPer / max(total,1) * 100)) %` with `total = fat*9 + carbs*4 + protein*4`; `VKMacroIcon(macro:, size:18)` + capitalised `macro.word`; "cél `<Int(goal)>` g". Sources: `model.fat/carbs/protein` (`KajaDay.macros.f/c/p`) and `...Goal` (`macros.targetF/C/P`). Note `v/goal` is not guarded against goal == 0.

### 2.8 Nettó energia `KVNetEnergyCard` (:~829)
`VKGlassCard`, tints `VK.terheles` bottom-leading + `VK.alvas` top-trailing. `net = model.net ?? (model.eaten - (model.burned ?? 0))` (`energy.netKcal`, `eatenKcal`, `activeKcal`); big `VKNumber("<net>", unit:"kcal")`; caption "Nettó energia" or, when `burned == nil`, "Evett energia (nincs mozgásadat)"; right: label pairs bolt-art (`burnedEnergyArt = "kaja-edzes-bolt"`, `Kaja/KajaMacro.swift:9`) `<burned or "–">` "égetett" and `DayMacro.kcal.art` `<eaten>` "evett". `KVNetScale(net:)` (gradient capsule −1500…+1500 with a thumb at `(clamp(net,±1500)+1500)/3000`, labels −1500/−750/0/+750/+1500, a11y hidden) shows when `burned != nil || eaten > 0`.

### 2.9 Vércukorhatás ma `KVGlucoseCard` (:~880)
Only when `!model.meals.isEmpty`. `VKCardHead(icon:"waveform.path.ecg", title:"Vércukorhatás ma", arrow:false)` + "becsült" pill; `KVGlucoseCurve(meals: model.meals, from:6, to:23, now: model.nowHour ?? 23, onMeal:)` (public, height 120): curve = `glucoseDayCurve(meals:[(at: hour, band: glucose)], from:, to: end, step: 0.05)` (`BoopCore/Etel/GlucoseDayCurve.swift:20`); gaps (unknown band) break the line; dashed baseline; dot markers per meal (11 pt, colour by `GlucoseLevel`: low = kaja.strong, mid = `VK.terheles2`, high = `VK.terheles`, unknown = ink3; 30 pt hit area, a11y "`<name>, <HH:mm>, vércukorhatás: <word|nincs adat>`"); "now" vertical line while `now < to` (only today: `nowHour` is nil for past days so the curve runs to 23); hour labels 6/10/14/18/22. Legend: "szépen simít" / "szelídebb domb" / "megdobja". Marker tap -> `onMeal(id)`.

### 2.10 "Minőségi tényezők" — `VKSectionTitle` + `KVFactorList` (:~930)
`KVFactorList(factors: KVFactor.all(model.factors), onTap:)` — ALWAYS the full list (owner 2026-12-08: every factor stays listed): the server's contributors sorted by `abs(points)` desc, then every key of `KVFactor.order` the server did not send as a "missing" row (`hasData=false`: icon at 50 %, no bar at 35 %, "–", note "Ehhez a naphoz még nincs adat."). 23 keys in `KVFactor.order` (KajaViewModel.swift:~60): fiber, plants, legumes, unprocessed, protein, protein-spread, post-workout, macro-balance, water, regularity, veg-fruit, wholegrain, omega3, micros (lifters), sugar, salt, satfat, upf, glucose-spike, late-eating, alcohol, processed-meat, fried (limits); `sensitivity` appears only when the server sends it.
Row `KVFactorRow` (public): `VKGlossIcon(symbol: factor.icon, hue: factor.hue, size:19, art: factor.key)` 34x34, name (HU, `KVFactor.table`), `KVFactorBar(points:max:limit:hue:)` 70x12 (lifter: gradient fill + knob; limit: tick at 35 % then red fill beyond), points text `rounded` ("+8", "−3", "0", "–" when no data; green `VK.better` >0, red `VK.worse` <0, else ink3), chevron. Per-factor colour: `KVFactor.hue` (KajaViewModel.swift:~104). Signed points = `Double(sign) * points`; `isLimit = table flag || sign < 0`. Tap -> `onFactor`.

### 2.11 "Idővonal" — day grid `KVDayGrid` (:~1035)
- Empty line (if `model.meals.isEmpty`): today "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." / past "Erre a napra nincs rögzített étkezés."
- `VKGlassCard(padding:12)` grid of hours 6..<23 (17 rows × 58 pt): label "HH:00", a **+** button per hour (34x34 hit area, a11y "Étkezés rögzítése `<h>` órára") -> `onAdd(h)`, hairline. "Now" line (`KajaHue.water`, 1.5 pt) when `model.nowHour` in [6,23). Meal cards absolutely positioned at `y(hour)` (clamped 6..22.5) and left inset 74: `VKGlossIcon(symbol: m.icon, hue: kaja.light, size:17)` (icon by slot: breakfast cup.and.saucer.fill, snack takeoutbag..., drink mug.fill, else fork.knife), name (1 line), four `VKMacroChip`s (kcal, protein, carbs, fat; no capsule), `VKMiniScore(score: m.score)`; tap -> `onMeal(id)`. a11y "`HH:mm, <name>, <kcal> kilokalória, pontszám <s>`". Meals sorted by hour; overlapping meals in the same hour are NOT de-overlapped (they stack at the same y).
- Bottom: floating "+" (shell overlay) for the capture panel.

## 3. Controls and routes

| # | Control | Action | Destination / call | Anchor |
|---|---|---|---|---|
| 1 | Back chevron (top-left) | `onClose` = shell `pop` | pops the pushed page; also swipe-back via `vkPage()` | KajaPage.swift:~420 / VKPage.swift:73 |
| 2 | Calendar button (top-right, `VKCalendarButton`) | `onCalendar` -> `calendarOpen = true` | `.sheet` `VKCalendarSheet(selected: date(store.date), hue:.kaja, latest: Date())` + `.vkSheetStyle()`; pick -> `select(ymd(picked))`; future days not pickable | KajaPage.swift:~176 |
| 3 | Week strip day | `onPick(date)` -> `select(d)` | `store.select(date:)` then `etel.loadDay(food:now:date(d))` + `loadWords` | KajaPage.swift:~270 |
| 4 | Dial row tap (fork+dial+knife) | `onOpen(.score)` | `sub = .score` -> pushed `KajaScorePage(model:onClose:onMeal:)` | KajaPage.swift:~480, :70 |
| 5 | Job card Megnézem | `.edit` | `composer = MealStart(entrance:.pick, card:)` (composer sheet) | `cardAction` :~285 |
| 6 | Job card Újra | `.retry` | `box.retry(id)`; refresh; `box.flush()`; refresh | :~287 |
| 7 | Job card Elvetem | `.discard` after confirm | `box.discard(id)`; `refreshJobs()` | :~288 |
| 8 | Job card "Fotó feltöltése" | `.retryPhoto` | `box.retryPhoto(id, attacher: food)` -> toast "A fotó felment" / "A fotót most nem tudom feltölteni" | :~294 |
| 8b | (`.save`, no button here) | `etel.saveCard(card, box:)`; on `.saved` -> `moment.composerDone(saved,current:true)`; refresh + reload | :~290 (route exists for the Étel room's cards) |
| 9 | Ready drawer Megnézem / Később | open composer on that card (450 ms delay) / dismiss | `watcher.offer` sheet | :~136 |
| 10 | Small cards | none (static) | | |
| 11 | Search door | `onOpen(.search)` | `sub = .search` -> pushed `KajaSearchPage` (see 3.3) | |
| 12 | Heti menü door | `onWeek(.menu)` | `week = .menu` -> pushed `EtelMenuPage(crumb:"Kaja", close:, openRecipes:{week=nil; sub=.search}, picture:{etel.picture(of:)}, look: EtelLook.kaja)` with `.environment(evad)`, `\.nkRoomLook`, `.vkPage()` | :~109 |
| 13 | Bevásárlólista door | `onWeek(.list)` | `week = .list` -> `EtelListPage(crumb:"Kaja", close:, openMenu:{week = .menu})` | :~112 |
| 14 | Kaja-célok card | `onOpen(.goals)` | `sub = .goals` -> `KajaGoalsPage(model:onClose:onSet: setGoal)` | |
| 15 | Makrók g / % | local `grams` toggle | no navigation | KajaPage.swift:~796 |
| 16 | Glucose curve meal dot | `onMeal(id)` | `openMeal(id)` | |
| 17 | Factor row | `onFactor(f)` | `factor = f; Task { await loadFactorWeek() }` -> pushed `KajaFactorPage` (`navigationDestination(isPresented:)`; `lastFactor` keeps the closing page's content) | :~83, :~225 |
| 18 | Timeline hour "+" | `onAdd(hour)` | `composer = MealStart(entrance:.pick, at: at(hour))`; `at(h)` returns the date at h:00 of the SHOWN day only if it is in the past, else nil (= now) | :~232 |
| 19 | Timeline meal card | `onMeal(id)` | `openMeal` | |
| 20 | Floating "+" (shell overlay on every pushed room, and again by `KajaSubPageChrome` on every Kaja sub-page) | `openCapture()` | shell `CapturePanel` (see 3.2) | VilagosShell.swift:107; KajaPage.swift:~158 |
| 21 | Pull to refresh | `reload()` | `store.refresh()` + `etel.loadDay` + `etel.loadWords` | :~245 |
| 22 | Toast with "Visszavonás" | `vkToast($toast, action: undo.action(for: toast)) { undo.undo() }` | shows after meal delete (6 s) | :~176 |

No long-press, context-menu, swipe-action, pager or carousel exists on the Kaja page or its Kaja-owned sub-pages (grep clean); the only horizontally scrolling pieces are the search pills and the factor pill row/week chart (see 3.3, 3.4). Haptics: none found in `Kaja/`.

`openMeal(id)` (KajaPage.swift:~314): looks the id up in `etel.day.meals` (the Étel day, a different source from `KajaDay.meals`); not found -> toast "Ezt az étkezést még töltöm — próbáld újra egy pillanat múlva."; else if a sub-page or factor page is open -> `subMeal = m` (page pushed on top of that sub-page) else `detailMeal = m`. Both -> `MealDetailPage(store: etel, initial: m, label: etelSlotLabel(m.slot), onSaved: reload, onDelete: { undo.delete(meal, title:, in: etel) }, onClose:)` via `KajaItemPages` (:~340), `\.nkRoomLook = EtelLook.kaja`, `.vkPage()`.

### 3.1 Presentations hosted at KajaRoot level (the page must keep them on the root view)
`.navigationDestination(item: $sub)`, `.navigationDestination(isPresented: factor)`, `.navigationDestination(item: $week)`, item pages (meal/recipe/pantry; `.modifier(itemPages(...))` at root and again inside each sub-page destination so back returns to the sub-page), `.sheet(item: $kamraSheet)` (PantryAddSheet add/refine, `.large`, `EtelGround` background), `.sheet(item: $composer, onDismiss: moment.surfaceClosed + reload)` -> `MealComposerSheet(start:, look: EtelLook.kaja) { saved in moment.composerDone(saved,current:); clear; reload }`, `.mealMoment(moment)` (post-save reward sheet + „Részletek" full-screen cover `MealMomentDetail`), `.sheet($calendarOpen)`, `.sheet(item: $watcher.offer)`, `.vkToast`.

### 3.2 The "+" capture panel (shell level, not owned by Kaja) — `Capture/CaptureSheet.swift`
`CapturePanel` (:211) layer over the shell, "Étkezés" group `allFoodChips` (:~109): **Fotó** (`.meal(.photo)`), **Szöveg** (`.text`), **Vonalkód** (`.barcode`, opens the scanner stage), **Recept** (`.recipe`), **Kamra** (`.pantry`), **Ital** (`.drink`), then "Gyors rögzítés" doors (Víz, Kiegészítők, Edzés indítása, Sport, Súly, Check-in, Napló, Alvás; Kiadás/Emlékeztető hidden). A food pick sets the SHELL's `meal: MealStart?` and presents `MealComposerSheet` from `ShellView` (ShellView.swift:~160) — a different composer instance than KajaRoot's own `composer`; after it saves, `ritmus.shellMealDone()` refreshes the app but KajaRoot only sees it on its next `reload()` (no observer, see traps).
`MealStart` (Etel/Composer.swift:24): `entrance: .pick|.photo|.text|.recipe|.pantry|.barcode|.usual|.serving|.drink|.edit`, `text`, `card: PendingDraft?`, `serving: LookupItem?`, `editing: Meal?`, `at: Date?`, `recipe: Recipe?`, `usual: UsualMeal?`; `MealComposerModel.Stage`: `pick, working, draft, queued, recipes, pantry, barcode, serving, usuals` (Composer.swift:50). Composer (`MealComposerSheet`, Composer.swift:563; host `MealComposerHost`) controls: camera (`CameraPicker` full-screen cover) / library (`PhotosPicker`) photo (resized to JPEG long edge 1600), text field + "Boop" analyse, barcode scanner (`Etel/BarcodeScanner.swift`), recipe list, pantry list, usual meals (`getUsualMeals`), serving confirm (grams, `ServingConfirm.swift`), draft review (per-item +/− steppers, remove, "Nem vagyok biztos" swap -> `DraftSwapSheet`), save, "Eltettem a telefonra" (offline queue -> `queued`), discard confirm. Sheet detent `.large`, `EtelGround` background, corner 34, `interactiveDismissDisabled` while working/saving.

### 3.3 Sub-pages
**Score page `KajaScorePage(model:, onClose:, onMeal:)`** (Kaja/KajaSubpages.swift:15): `VKDialRing` size 130 + `dayWord` sentence + `averageLine` (week average of `model.week` scores: "A heti átlagod X — ez N ponttal jobb/gyengébb." / "Pont a heti átlagod (X)." / "Ezen a héten még nincs több pontszám."); when `!locked && score != nil`: card "Így jön ki" (sum of positive points "+N", sum of negative "−N", score, stacked coloured bar of factors, footnote); if meals: "Étkezésenként" list (time, name, `VKMiniScore`; tap -> `onMeal`); if week: "A hét napjai" bar chart (7 bars, height = score, letters, selected day ink); "Hogyan számolunk?" explanation (40 % kcal rule). Read-only; no day change here.

**Factor page `KajaFactorPage(factor:, model:, days:, week:, dayMeals:, onSwitch:, onMore:, onClose:, onMeal:)`** (:141): header `KVSubHead(title: factor.name)`; `KVFactorPills` (horizontal scroll of all factors, icon pill, selected shows name; tap -> `onSwitch`, animated); `KVFactorWeekChart` (:693) — horizontally scrolling 7-day-visible strip of `days` (14 loaded first, +14 each time the leading edge appears, max 63), per day signed points + `VKTickColumn` + weekday letter + day number, range title "Az elmúlt 7 nap" or "MMM d. – MMM d.", average "átlag +N,N"; tap a day -> local `picked` (nil = shown day); skeleton while loading; fades at edges; `scrollPosition(id:)` + `defaultScrollAnchor(.trailing)`; when a past day is picked a row "`<date>`  Vissza a naphoz" appears; `heroCard` (ring `fraction`, points "+N pont"/"Nincs adat", note = server `valueText`, "Legfeljebb N pontot adhat/vonhat le" or the no-data line); meals list "Ami ma adta / lehúzta / aznap adta / aznap lehúzta" (meals whose id is in `cur.mealIds`; tap -> `onMeal`); "Hogyan javíts rajta / Hogyan kerüld" tips; "Mit mér és miért" (what / why / source) — copy in `KVFactorCopy.of(key,isLimit:)` (:280, all 24 keys). Data: `loadFactorWeek` reads `food.kajaDay(d, week:false)` for each missing day in parallel (TaskGroup), `factorWeek[date] = factors`, `factorMeals[date] = meals`; the shown day comes from the live model.

**Search page `KajaSearchPage(onClose:, onLog:, onOpenRecipe:, onOpenPantry:)`** (:317): glass text field (placeholder "Recept, étel, termék", clear x), mode pills `Mind | Receptek | Szokásos | Kamra`, filter pills (multi) `Kedvencek | Magas fehérje | Van itthon | 15 perc alatt`; lazily-loaded rows from `food.recipes()`, `food.usuals()`, `food.pantry()` (parallel `async let`; failure of all three -> "Most nem érem el a listákat. Húzd le, vagy próbáld újra később." although pull-down is not wired); typing re-queries `food.pantry(query:)` after a 300 ms debounce. Row rules: recipe (per-serving kcal/protein, "recept · N perc · adagonként"; filters starred / protein >= 25 g / 1..15 min), usual (`u.title`, "szokásos · N×", kcal), pantry (name, "kamra · brand · basis-onként", kcal+protein; filters home = `onShelf`, protein >= 15 g; picture `food-<EtelGroup.of(category).art>`). Empty: "Nincs találat ezekkel a szűrőkkel." / "Nincs találat erre: „q”."; skeleton while loading. Row tap: `open` (recipe -> `onOpenRecipe(id)` loads recipes into `etel` if needed then `subRecipe = KajaRecipeRef(id)`; pantry -> `subPantry = KajaPantryRef(row)`), else `onLog(start)`; trailing **+** (44 pt target, a11y "`<title>` rögzítése") -> `onLog(start)` -> `composer = start` (composer opens directly on the recipe draft / usual draft / serving confirm).

**Goals page `KajaGoalsPage(model:, onClose:, onSet:)`** (:539): intro text, three sections (Energia és makrók / Érd el / Ne lépd túl) of `KVGoalBar` (non-compact) with a second line "Automatikus: N unit" (own) or "Automatikusan számolva"; right side: if `RutinFeature.enabled` (default ON, `Rutin/RutinHub.swift:7`) the text "A Rutinban módosítod", else **Átírom** -> `KVGoalEditor` sheet (`.vkSheetStyle([.medium])`): number field (decimal pad, comma ok, litres for water, scale 1000), **Mentem**, and **Vissza az automatikusra** when `goal.own`; `onSet(key, value*scale | nil)` = `KajaRoot.setGoal` (:~322): `food.setKajaGoal(key, value, date: store.date)` -> `store.applied(goal)` (patches then re-reads day); failure toast "Most nem sikerült elmenteni — próbáld újra.".

**Recipe page `RecipeDetailPage(recipeId:, store:, onLogged:, onClose:)`** (Etel/RecipeDetail.swift:22): pushed from search; photo (camera/library/remove `confirmationDialog "Letöröljem a recept fotóját?"`), score card + breakdown (`RecipeScoreCard`), ingredients, steps, logs (`recipeLogs`), bottom bar **Megeszem 1 adagot** (`log(r)` -> `etel.logRecipe` -> `MealMomentModel`), own `MealMomentModel` and toast (cover hides the host's).
**Pantry item page `PantryItemDetailSheet(row:, store:, onEat:, onToast:, onRefine:)`** (Etel/PantryItemDetail.swift:9): nutrition + breakdown, dimension drawers (`DimensionSheet`), bottom **Megeszem belőle** (-> `onEat(facts)`: pops, after 450 ms `composer = MealStart(entrance:.serving, serving:)`), **A kamrámba** (not on shelf), **Pontosítom** (estimated foods, -> `onRefine(route)` -> `kamraSheet = .refine(row, route)` -> `PantryAddSheet(route:, profile:, replacing:)` with routes `barcode|link|label|manual` `Etel/EtelKamra.swift:234`).
**Meal page `MealDetailPage`** (Etel/MealDetailPage.swift:9): photo, score + eight dimensions, Boop's written verdict (`etel.loadWords`), glucose blocks (`GlucoseViews.swift`), bottom **Javítás** (opens composer `MealStart(entrance:.edit, editing: meal)`, disabled offline) and **Törlés** (`onClose(); onDelete(meal,title)` -> `MealUndo.delete`: removed locally at once, server delete after 6 s unless "Visszavonás").
**Menu / list pages** `EtelMenuPage`, `EtelListPage` (Etel/EtelMenu.swift:248, Etel/EtelList.swift:273): read `EvadStore` from the environment.
Not reachable from Kaja anymore (old Étel room): supplements groups, kímélő mód/skip (`SkipSheet`), sensitivity/diet/rhythm settings, water quick add on the page, weekly "Hét" tab, drinks list group. Water: only through the shell "+" > Víz. Drinks: only through "+" > Ital (composer `.drink`) and they show on the timeline (slot "drink" -> mug icon).

## 4. Date handling
- The shown day lives in `KajaStore.date: String` (`yyyy-MM-dd`, private(set)); `KajaRoot` never holds a separate selected-date state. `today = ymd(Date())` computed with `food?.calendar ?? .current` (KajaPage.swift:~62). `date(_ ymd:)` builds noon of that day (hour:12) for the calendar sheet and `etel.loadDay(now:)`.
- Change: week-strip tap -> `select(d)`; calendar sheet pick -> `select(ymd(picked))`. `KajaStore.load` clears `day` when the date changes (skeleton shows), shows cache first then fresh, ignores late answers for another date.
- `KVModel.isToday = d.date == today`; `nowHour` only when today. Past days: same page; "now" line and the glucose curve end are absent; copy strings switch (see 2.1, 2.11); "+" on an hour is allowed for any past-day hour (`at(h)` -> that day at h:00, since it is < now); on today only past hours get that time, a future hour opens the composer at "now"; there is NO disabling of controls for past days. Future days: not selectable in the calendar (`latest: Date()`); the strip contains the rest of the current week as days with null score (preview) — tapping a future strip day is NOT blocked in code (server answers for it; unverified behaviour).
- The strip is the server's `KajaDay.week` (Monday..Sunday of the shown day's week; empty when read with `week:false`). There is no previous/next-week paging on the strip; other weeks via the calendar.
- Reload keeps the selected day (`store.refresh()` = `load(date: date)`).
- On a new capture/save the page reloads the shown day (`reload()`), but does not jump to the saved meal's day.

## 5. Reusable building blocks

### 5.1 Data layer (BoopCore, public)
- `KajaStore` (`BoopKit/Sources/BoopCore/Etel/KajaStore.swift:7`) `@Observable @MainActor`: `day: KajaDay?`, `date: String`, `stale: Bool`, `loading: Bool`, `problem: FoodFetchError?`; `init(cache: ServerCache?, fetch: @escaping @MainActor (String) async throws -> KajaDay)`; `load(date:)`, `select(date:)`, `refresh()`, `applied(_ goal: KajaGoal)`.
- `KajaDay` (`BoopCore/Etel/KajaModels.swift:6`): `date, locked, kcalToUnlock, score:Int?, quality:{word,fraction}?, glucose:{word,spikes}?, energy:{eatenKcal, activeKcal?, netKcal?}, macros:{p,c,f,targetP,targetC,targetF}, goals:[KajaGoal], contributors:[KajaContributor], meals:[KajaMeal], week:[WeekDay{date,score?,locked}]`; `goal(_:)`, `meal(_:)`. `KajaGoal{key, group(.energy/.target/.limit), unit, value?, target, autoTarget, own, weekAvg?}`; `KajaContributor{key, sign, points, max, valueText, mealIds}`; `KajaMeal{id, at:Date?, name, slot, kcal,p,c,f, score?, glucoseBand:GlucoseLevel?, hasPhoto}`.
- `FoodClient.kajaDay(_:week:)` / `kajaDay(on:week:)` / `setKajaGoal(_:_:date:)` (`BoopCore/Etel/KajaClient.swift:7-24`).
- `EtelStore` (Etel/EtelRoom.swift:35, `@MainActor @Observable`, `init()` no args): `day: FoodDay?` (meals with items, photos, scores), `pending: [PendingDraft]`, `recipes`, `shelf`, `profile`, `loadDay(food:now:)`, `loadWords(food:)`, `refreshPending(_ box:)`, `saveCard(_:box:)`, `picture(of: Meal)`, `loadRecipes(food:)`, `logRecipe`, `removeLocally/undoDelete/commitDelete`, `shelfAdded/shelfReplaced`. Needed for meal/recipe/pantry pages.
- `MealJobWatcher` (Etel/MealJobWatcher.swift:11): `offer: PendingDraft?`, `observe(_:)`, `static anyWaiting(_:)`, `isReady(_:)`, `finishInBackground(box:)`. `PendingDraft` (`BoopCore/Etel/MealDraft.swift:43`): `id, capturedAt, date, text, barcode, photoRef, state(.waiting/.failed(String)/.ready(MealDraft)/.photoWaiting(mealId:)), kind, hasPhoto`. `PendingCardAction { save, edit, retry, discard, retryPhoto }` (Etel/EtelMa.swift:676).
- `MealUndo` (Etel/MealMomentDetail.swift:58): `delete(_:title:in:)`, `undo()`, `action(for: toast) -> String?`, callbacks `onToast/onClear/onCommitted`, `commitAllNow()`. `MealMomentModel` (Etel/MealMoment.swift:83) + `.mealMoment(_:)` modifier (:176).
- `EvadStore` (`BoopCore/Evad/EvadStore.swift:11`): `load(force:)`, `overview`, `loading`, `menu: EvadMenuStore`; `EvadMenuStore` (`BoopCore/Evad/EvadMenuStore.swift:14`): `week: EvadMenuWeek?` (`status`, `weekStart`), `list: EvadShoppingList?` (`items[].removed/.checked`), `menuProblem`, `showsNextWeek`, `loadMenu(force:)`, `loadList()`.

### 5.2 The view model (Kaja/KajaViewModel.swift) — call these, do not recompute
- `KVModel(_ d: KajaDay, today: String, now: Date, calendar: Calendar)` (:~170) stored: `date, isToday, locked, score?, kcalToUnlock, eaten, kcalGoal, burned?, net?, fat/carbs/protein (Double), fatGoal/carbsGoal/proteinGoal, qualityWord?, qualityFraction, glucoseWord?, spikes, meals:[KVMeal] (sorted by hour), factors:[KVFactor], goalsEnergy/goalsTarget/goalsLimit:[KVGoal], week:[KajaDay.WeekDay], nowHour: Double?`; computed `goalsMet: (Int, Int)`, `dayWord: String?`, `summary: String`; `static time(_ h: Double) -> "HH:mm"`; global `kajaSentence(_:)`.
- `KVFactor` (:~11): `key, icon (SF symbol), name (HU), points (signed), max, note, mealIds, isLimit, hasData, hue: Color`; `init(_ c: KajaContributor)`, `init(missing:)`, `static all(_ sent:) -> [KVFactor]` (sorted + missing rows), `static order`, `static table`.
- `KVGoal` (:~120): `key, name, value?, goal, auto, unit, kind(.target/.limit), weekAvg?, own, met: Bool?` (water already in litres); `var art: String` in `Kaja/KajaMacro.swift:13`.
- `KVMeal` (:~150): `id, hour (7.5 = 07:30), name, kcal, p, c, f, icon, glucose: GlucoseLevel?, score: Int?`.
- `KajaHue.water` colour; `burnedEnergyArt`/`burnedEnergySymbol` (KajaMacro.swift:9-10).

### 5.3 Reusable views (all `internal` to the app target unless noted)
- Kaja: `KVHero` (private), `KVSmallCards`/`KVSearchButton`/`KVWeekCard`/`KVGoalsCard`/`KVMacroCard`/`KVNetEnergyCard`/`KVNetScale`/`KVGlucoseCard` (private structs inside KajaPage.swift — copy or relax access); non-private and reusable: `KVGoalBar(goal: KVGoal, compact: Bool = false)`, `KVGlucoseCurve(meals:[KVMeal], from:Double, to:Double, now:Double, hourLabels:Bool = true, onMeal:)`, `KVFactorList(factors:onTap:)`, `KVFactorRow(factor:)` (+ `.rounded`, `.signed`), `KVFactorBar(points:max:limit:hue:)`, `KVDayGrid(model:onMeal:onAdd:)`, `KajaJobCards(cards:online:onAction:)`, `KajaJobProgress()`, `KajaReadyDrawer(card:onOpen:onLater:)`, `KVFork()`, `KVKnife()`, `KVSubHead(title:onClose:)`, `KajaScorePage`, `KajaFactorPage`, `KVFactorPills(factors:selected:onPick:)`, `KVFactorWeekChart(factor:days:week:shown:selected:onMore:onPick:)`, `KajaSearchPage`, `KajaGoalsPage`, `KVGoalEditor(goal:onSet:onDone:)`, `KajaEmptyState`, refs `KajaRecipeRef{id}`, `KajaPantryRef{row}`; helpers `kajaJobTitle`, `kajaJobLine`, `kajaReadySummary`.
- Kit (`BoopKit/Sources/BoopDesign/Vilagos/`, public): `VKHeroPanel(tone: VKHeroTone)` (VKHero.swift:67), `VKPageHead(_ title:, line:)` + `.vkPageBar(onBack:){trailing}` (VKPage.swift:55/73), `VKWeekStrip(days:[VKWeekDay], hue: VKHue, onPick:)` + `VKWeekDay(date:letter:number:isToday:isSelected:mark:dot:accessibility:)` with `Mark = .done/.planned/.missed/.none/.ring(Double)` (VKWeekStrip.swift:4-43), `VKCalendarButton(action:)`, `VKCalendarSheet(selected:hue:marks:latest:onPick:)` (VKCalendar.swift:5/24), `VKDialRing(value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:)` + `VKDialState (.normal/.locked/.nodata)` (VKDialRing.swift:71), `VKGlassCard(padding:radius:content:)` and `.vkTint(color, at:, strength:, radius:)` (VKGlass.swift:68/83), `VKGlass(radius:)`, `VKCardHead(icon:title:trailing:arrow:)`, `VKSectionTitle(_:)`, `VKNumber(_:unit:font:muted:)` (VKCard.swift), `VKTickBar(fraction:hue:count:)`, `VKDots(fraction:hue:cols:rows:)` (VKGauges.swift:14/65), `VKMacro` (= `DayMacro` typealias `Etel/EtelPalette.swift:9`; `.art/.word/.unit/.hue/.spokenUnit`), `VKMacroIcon(macro:size:)`, `VKMacroTile(macro:value:numberSize:)`, `VKMacroChip(macro:amount:iconSize:font:capsule:)` (VKMacro.swift), `VKGlossIcon(symbol:hue:size:art:)`, `VKTickColumn(fraction:color:picked:)`, `VKMiniScore(score:size:hue:)` (VKGlass.swift:94/137/172), `VKButton(_ title, primary:, action:)`, `VKFloatingPlus(raised:action:)`, `.vkToast(_:action:onAction:)`, `.vkSheetStyle(_ detents)` (VKSheet.swift:73/300/294/326), `VKSkeleton/VKBone/VKSkeletonCard/.vkShimmer()` (VKSkeleton.swift), `.vkPage()`, `.vkZoomPage/.vkZoomSource` (VKTransition.swift). Colours: `VK.ground/ink/ink2/ink3/track/hairline/fg/better/worse/protein/carbs/fat/terheles/terheles2/alvas/alvas2`, `VKHue.kaja.strong/.light/.text`, `VK.gap`.
- Pure logic: `glucoseDayCurve(meals:from:to:step:)` (`BoopCore/Etel/GlucoseDayCurve.swift:20`), `etelSlotLabel(slot)`, `draftTitle(draft)`, `huInt`, scoring helpers in `Etel/MealScoreLogic.swift`, `Etel/EtelLogic.swift`.
- Looks: `EtelLook.kaja: NKRoomLook` (Etel/EtelLook.swift:~29) must be set via `.environment(\.nkRoomLook, EtelLook.kaja)` on every reused Étel page/sheet; `EtelGround()` for sheet backgrounds.

## 6. Preview / fixture data
- Enable the preview app: `-preview shell` (RootView.swift:182: makes `FoodClient(client: preview)` with `PreviewTransport` at `Boop/Connect/PreviewTransport.swift`, a primed `ServerCache`, preview `EvadStore` with `EvadPreviewFixtures.client`). Food ops answered locally by `PreviewTransport.foodReply` (:420): `getKajaDay` (:427) returns an invented day: score 74, quality "jó" 0.76, glucose "egy kiugrás", 3 meals (07:40 Zabkása áfonyával 520 kcal score 82 low; 12:50 Csirkés bulgursaláta 740 mid; a dinner), 10 goals, ~23 contributors with per-day varied points (factor page timeline), week with scores `[68,81,59,77,63,70,72]` (selected day 74, future days null); water/goals changes persist for the run (`kajaOwn`); `setKajaGoal` stores own targets.
- Launch args (all after `-preview shell`):
  - `-previewRoom etel` (+ optional `-previewRoomSub menu|list`) pushes the Kaja page on the Ma tab (VilagosShell.swift:218-221; `vtab ma|naplo|edzes|test` selects the tab). README lists `-previewHome etel` (Kezdolap path, legacy) — for the current shell use `-previewRoom`.
  - `-etelDay empty` -> locked day (score nil, no meals, kcalToUnlock 960); `-etelDay error` makes `getFuelDay`/`getFuelPlan` fail (the Étel day for meal pages; Kaja read itself unaffected); `-etelDay deletefail` -> meal delete refused; `-etelDay over|photo|pair` shape the Étel (FoodDay) meals used by the meal pages; `-mealCase …` variants of the photo meal (README rows 87-89).
  - `-holdLoading YES` keeps Kaja in the skeleton (`ReviewSwitch.holdLoading`, ReviewSwitch.swift).
  - `-previewOffline YES` / `previewFoodOffline` (defaults write at runtime): captures stay pending on the phone (job card "A telefonon van"); `slowAnswer`-style 8 s delay for slow cases; `-receptState slow|error|writing|failed` for the recipe page.
  - `-previewOpen capture` opens the "+" panel; `-previewOpen drink` opens the drink composer; `-previewMealMoment <kind>` (ShellView.swift:~175) shows the reward sheet; `-previewRecovery YES` makes the Étel day a kímélő one.
  - Weekly menu card appears only if the preview `EvadStore.overview` is primed (`EvadPreviewFixtures.primeCache`); `-evadState empty` etc. change it.
  - Pending job cards in preview come from the preview outbox (`ritmus.food`), e.g. `-previewOffline YES` plus a capture.
- Docs: `ios/README.md` launch-argument table (rows 56, 59, 82, 87-94), `docs/features/boop-ios.md` §"Világos S6 Kaja (mezo-r36n9.288.8)" (grep "Kaja") and the 2026-12-08 Kaja polish entries.

## 7. Traps
1. **Presentations live on `KajaRoot`, not on a card.** Navigation destinations, sheets (composer, calendar, kamra, ready drawer), `.mealMoment`, toast and item pages are all hung on the root view's body. A redesigned page must keep that host (or reproduce all of it); moving a `.sheet` onto a lazily-rendered card or a scroll child makes SwiftUI drop it. The shell comment (boop-ios.md §9): pages are pushed, never presented, so shell sheets/covers stay free.
2. **Two composers.** The shell's "+" panel presents its own `MealComposerSheet` (`Shell/ShellView.swift:~160`); KajaRoot presents another for hour "+", job cards, search "+", pantry "Megeszem". KajaRoot does not observe the shell's saves: after a "+" panel save the Kaja page refreshes only on `reload()` (pull-to-refresh, scene active flush, next action). `ritmus.shellMealDone()` is not observed by Kaja. `.mealMoment` is also attached at the shell: both can exist.
3. **Sub-page item pages stack twice.** `itemPages(...)` is applied at the root (`detailMeal/recipePage/pantryPage`) AND inside the `.search/.goals/.score` and factor destinations (`subMeal/subRecipe/subPantry`) so Back returns to the sub-page; `openMeal` picks `subMeal` when `sub != nil || factor != nil`. Reset happens in `.onChange(of: sub == nil && factor == nil)`.
4. **`navigationDestination(item:)` inside a pushed page** — the root is itself a pushed `ShellPage`; the nested destinations depend on the shell's `NavigationStack(path:)`. A new page must be inside the same stack. `start` (menu/list deep link) pushes after a 450 ms sleep so it does not collide with the page's own push animation (mezo-r36n9.358).
5. **Two data sources for meals.** The timeline/glucose/score lists come from `KajaDay.meals` (`KVMeal`), while meal/recipe/pantry pages need `etel.day.meals` (`FoodDay`). `openMeal` shows a toast if the Étel day has not loaded the id yet. Always call `etel.loadDay(food:now: date(shownDay))` on day change and reload (`select`, `reload`).
6. **Factor week fetch.** `loadFactorWeek` keeps `factorDays/factorWeek/factorMeals`; reset when the shown day changes (`factorDays.last != d`), max 63 days, uses `week:false` reads; the factor page is shown by `isPresented` + `lastFactor` so the closing animation keeps content.
7. **Delete is deferred.** `MealUndo` removes locally and deletes after 6 s; leaving app/page must `commitAllNow()` (the shell does on background). The undo toast text is `Töröltem: <title>` and the action label comes from `undo.action(for:)`; toast host must pass it (`vkToast(_:action:onAction:)`), also re-done by `KajaSubPageChrome` on every sub-page because pushed pages cover the root's toast.
8. **Floating "+" appears twice by design.** Shell overlays `VKFloatingPlus(raised:true)` on every pushed room; `KajaSubPageChrome` adds one to each Kaja sub-page (they are pushed `navigationDestination`s inside the room, so the shell overlay is below them). The page content needs `.padding(.bottom, 120)` to clear it. `\.nkFloatingPlus = true` is set by the shell for legacy NK pages.
9. **Back/tab bar.** `vkPage()` hides nav and tab bar and the Ask-Boop accessory is disabled while a page is pushed (VilagosShell.swift:~63); the page draws its own back (`VKRoundButton` in `vkPageBar`) and the calendar button; the hero panel (`VKHeroPanel`) extends 400 pt above the top (`padding(.top,-400)`) to sit under the status bar.
10. **No `@SceneStorage` in Kaja**; the only scene storage is the shell's `vtab` (VilagosShell.swift:14). The selected day is not persisted — returning to the page always opens on today.
11. **Job polling task.** `.task { await watchJobs() }` loops forever (2 s/15 s) and is re-attached to each sub-page by `KajaSubPageChrome`; leaving the page cancels it. `ReviewSwitch.holdLoading` hides the whole page while true. `MealJobWatcher` persists "offered/notified" ids in UserDefaults.
12. **Hidden-area/feature switches that gate sections:** `HiddenAreas.isHidden(.menu)` (menu card + loaders), `RutinFeature.enabled` (goal editing: "A Rutinban módosítod" vs "Átírom"), `ReviewSwitch.holdLoading`.
13. **Language/units:** all copy is Hungarian; water goal shown in litres but stored in ml (editor scales by 1000); `kajaSentence` upper-cases only the first letter; no emoji; "Mezo" must not appear. VoiceOver labels and `accessibilityElement(.combine)` are set on cards/rows — keep them when restyling. Dynamic Type: calendar button is capped at `.xxLarge`.
14. **Dial row accessibility:** the tappable dial row is `accessibilityElement(.combine)` + `.isButton` with hint "Megnyitja, miből áll a pontszám"; if the dial is redesigned keep one tap target to the score page.
15. **Division guards:** `KVMacroCard` divides by goal (`v / goal`) and `KVGoalBar` guards `goal > 0`; macro goals of 0 would produce NaN/inf in `VKDots` input — keep clamping when re-implementing.
16. **Old room still compiled.** `EtelRoom`, `EtelMa`, `EtelKamra`, `EtelReceptek`, `EtelHet`, supplements/skip/diet/rhythm/sensitivity settings sheets still exist but are unreachable from the shell; if the new Étel page is supposed to keep supplements, kímélő mód, diet settings or the Hét/trends view, those need a new entry point (they are NOT reachable today). Meal-score week trends exist only as the score page's "A hét napjai" chart and the factor 7/63-day chart.
