# Audit 02 — Étel (food / nutrition), functional inventory for the Atlas redesign

Read-only audit of the **Kaja page** (`ios/Boop/Kaja/`) and the module behind it (`ios/Boop/Etel/`, 46 files), as it stands
on branch `spike/atlas-gleccser` (main at `ebdd02570`). Paths are relative to `ios/Boop/` unless they start with `ios/`.
Line numbers are from this tree. Hungarian strings are quoted as they appear.

**Headline finding the redesigner must know first:** since the Kaja page (mezo-r36n9.288.8) the live app reaches only a *subset*
of the Étel module. `EtelRoom` (the old 4-tab room: Ma · Receptek · Kamra · Hét) is **not reachable from the live shell any
more** (`RoomEntry(.fuel)` → `KajaRoot`, `Shell/VilagosShell.swift:128`; `EtelRoom()` is only instantiated in the legacy `NapView`
drill, `Nap/NapView.swift:65`, which the Világos shell never opens for `.fuel`). Many Étel features therefore exist in code but have
**no door at all today** (see §4, column "Reachable today?"). "Keep every function" has to be decided against that list.

---

## 1. Entry point

### 1.1 `KajaRoot` (ios/Boop/Kaja/KajaPage.swift:10)

```swift
struct KajaRoot: View {
    let onClose: () -> Void
    var start: Week?                       // memberwise init: KajaRoot(onClose:start:)
    enum Sub: String, Identifiable { case score, search, goals }      // :52
    enum Week: String, Identifiable, Hashable { case menu, list }     // :54  (the weekly menu / shopping list)
}
```

* Constructed in exactly one place: `Shell/VilagosShell.swift:127-131`
  `roomPage(_ entry: RoomEntry)`: `if entry.hue == .fuel { KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:))) }`.
  `pop` pops the visible tab's `paths[tab]` stack. `RoomEntry` = `Shell/BoopDestination.swift:5` (`hue`, `tab`, `sub`).
* Presented as `ShellPage.room(RoomEntry(.fuel))` **pushed onto the current tab's own NavigationStack** (never a sheet), wrapped by
  `shellPage(_:)` (`VilagosShell.swift:101`): `.environment(\.nkFloatingPlus, true)` + `.overlay(alignment:.bottom){ VKFloatingPlus(raised:true){ openCapture() } }`,
  then `.tint(nil).vkZoomPage(p).vkPage()` in `navigationDestination(for: ShellPage.self)` (`:57`).
* **Every caller of `RoomEntry(.fuel)`** (these all have to be re-pointed at a tab):
  - `Ma/MaPage.swift:264` `onKaja: { onRoom(RoomEntry(.fuel)) }` → `VilagosShell.tabPage(.ma)` `onRoom: { open(.room($0, over: nil)) }`
  - `Ma/MaNapCarousel.swift:29` `.vkZoomSource(ShellPage.room(RoomEntry(.fuel)))` (card-zoom transition source; zoom id must equal the page's `vkZoomPage` id)
  - `Shell/VilagosShell.swift:146-148` chat-card `openScreen("etel"|"lista"|"menu")` → `push(.room(RoomEntry(.fuel[, sub:"list"|"menu"])))`
  - `Nap/BedtimeReminder.swift:202` notification tap (`MealJobWatcher.notificationRoute == "kaja"`) → `RitmusRouter.shared.go(.room(RoomEntry(.fuel)))` → `shellPlace(for:)` (`Shell/HiddenAreas.swift:70`, default branch `.room(e, over: nil)`)
  - `Szokasok/SzokasokKit.swift:23` (`.breakfast: RoomEntry(.fuel)`), `Evad/EvadTerv.swift:9` (`"food"`), `Kezdolap/KezdolapView.swift:346` (legacy home, unreferenced), `Nap/MaWall.swift:264` (legacy, `tab:"Hét", sub:"menu"`)
  - DEBUG: `-previewRoom etel [-previewRoomSub menu|list]` (`VilagosShell.swift:218`)

### 1.2 Close / back

`onClose` is used in: `KVHero`'s caller → `KajaPage.onClose` → `.vkPageBar(onBack: onClose) { VKCalendarButton(action: onCalendar) }` (KajaPage.swift:~497) and
`KajaEmptyState(... onClose:)` → `.vkPageBar(onBack: onClose)` (:~419). `KajaPage` is also swipe-back-able via `vkPage()`'s `VKSwipeBack`.
`VKPageHead("Kaja", line:)` has `.padding(.horizontal, 56)` to clear the back/calendar circles. **As a tab root:** pass `onBack: nil`
(`vkPageBar(onBack:)` accepts nil → no chevron drawn), drop `onClose`, keep the calendar button (it is the page's trailing control), and
remove `vkPage()`'s tab-bar hiding for the root (it is applied by the shell only to pushed pages — the root is `tabPage(t)`; sub-pages keep it).

### 1.3 View model / stores

There is **no `KajaViewModel` class.** `Kaja/KajaViewModel.swift` holds *value types only*:

* `KVModel` (:182) — `init(_ d: KajaDay, today: String, now: Date, calendar: Calendar)`; built on every render by `KajaRoot.model` (`store?.day.map{…}`).
  Fields: `date, isToday, locked, score, kcalToUnlock, eaten, kcalGoal, burned?, net?, fat/carbs/protein (+Goal), qualityWord?, qualityFraction, glucoseWord?, spikes, meals:[KVMeal] (sorted by hour), factors:[KVFactor], goalsEnergy/Target/Limit:[KVGoal], week:[KajaDay.WeekDay], nowHour? (today only)`.
  Computed: `goalsMet:(Int,Int)`, `dayWord` (≥80 „kiváló nap", ≥65 „jó nap", ≥45 „közepes nap", else „gyenge nap"; nil when locked/no score), `summary` (one sentence: top lifting + top dragging factor), `static time(_ h: Double) -> "HH:mm"`.
* `KVFactor` (:12) (key, icon, name, points signed, max, note, mealIds, isLimit, hasData; `static all(_:)` = server factors by |points| then every missing key in `order` (23 keys, "always listed" owner rule 2026-12-08); `static table` key→(HU name, SF glyph, isLimit); `hue` per key).
* `KVGoal` (:114) (key, name, value?, goal, auto, unit, kind .target/.limit, weekAvg?, own; ml→l scaling in init; `met: Bool?` = target ≥90 % / limit ≤ goal; names table). `art` (drawn icon) is in `Kaja/KajaMacro.swift:13`.
* `KVMeal` (:154) (id, hour (Double), name, kcal/p/c/f, icon by slot (`breakfast`→cup.and.saucer, `snack`→takeoutbag…, `drink`→mug, else fork.knife), glucose: `GlucoseLevel?`, score: Int?).
* `KajaHue.water`, `kajaSentence(_:)` (:262).

Stores / clients used by `KajaRoot` (all `@State` inside the view, created in its `.task`, KajaPage.swift:196-210):

| State | Type | Role |
|---|---|---|
| `store` | `KajaStore` (ios/BoopKit/Sources/BoopCore/Etel/KajaStore.swift) | The day: `day: KajaDay?`, `date: String` (selected day, `yyyy-MM-dd`), `stale`, `loading`, `problem: FoodFetchError?`. API: `init(cache: ServerCache?, fetch: (String) async throws -> KajaDay)`, `load(date:)`, `select(date:)`, `refresh()`, `applied(_ goal:)`. Reads cache first (`endpoint "kaja"`, `maxAge` 7 days) → `stale=true`, then fetch; failed fetch keeps cache + `stale`, no cache → `problem`. |
| `etel` | `EtelStore` (Etel/EtelRoom.swift:35) | Used **only** for the *meal pages*: `loadDay(food:now:)` (FoodDay, full meals with items/breakdown), `loadWords(food:)` (coach verdicts `coach:[UUID:MealCoach]`, photos, recipe pictures), `pending:[PendingDraft]`, `pendingPhotos`, `refreshPending(_ box:)`, `saveCard(_:box:)`, `recipes`/`loadRecipes`, `shelf*`, `profile`, `removeLocally/undoDelete/commitDelete`. |
| `undo` | `MealUndo` (Etel/MealMomentDetail.swift:58) | Deferred delete with 6 s „Visszavonás" toast. |
| `moment` | `MealMomentModel` (Etel/MealMoment.swift:83) | The shared "meal result" presenter. |
| `watcher` | `MealJobWatcher` (Etel/MealJobWatcher.swift:11) | Background-analysis offers + notifications. |

Server reads: `FoodClient.kajaDay(_ date: String, week: Bool = true)` / `kajaDay(on: Date, week:)` and `setKajaGoal(_ key, _ value: Double?, date:)` (BoopCore/Etel/KajaClient.swift:7,18,24). `KajaDay` model: BoopCore/Etel/KajaModels.swift (`date, locked, kcalToUnlock, score?, quality{word,fraction}?, glucose{word,spikes}?, energy{eatenKcal,activeKcal?,netKcal?}, macros{p,c,f,targetP,targetC,targetF}, goals:[KajaGoal], contributors:[KajaContributor], meals:[KajaMeal], week:[WeekDay{date,score?,locked}]`).
`food.kajaDay(_, week:false)` (score-only) is what Ma and Napló use.

### 1.4 Environment / injection

`KajaRoot` reads: `@Environment(\.foodClient) FoodClient?` (defined Etel/EtelRoom.swift:13; injected `RootView.swift:106`),
`\.serverCache` (`RootView.swift:109`), `RitmusEnvironment` (`.online`, `.food: FoodOutbox`, `.mealDraftsTick`, `.shellMealTick`; `RootView.swift:~104`),
`EvadStore?` (`RootView.swift:~120`; weekly menu via `evad.menu: EvadMenuStore`, `evad.overview`, `evad.load()`), `\.accessibilityReduceMotion`, `\.scenePhase`,
`\.openCapture` (shell's "+", `Capture/CaptureSheet.swift`; set by `ShellView.swift:~155`). Also `HiddenAreas.isHidden(.menu)` (currently *not* hidden) and `ReviewSwitch.holdLoading` (DEBUG flag, `ReviewSwitch.swift:6`).
It sets `\.nkRoomLook` = `EtelLook.kaja` on every child it presents (meal/recipe/pantry pages, composer, pantry sheets, menu/list).
The shell-level `\.openMeal` (`ShellView.swift:154`) and the shell's own `moment` are a *different* presenter than Kaja's `moment`.

### 1.5 What must change to promote it to a tab root

1. Add a tab (`VKTab` is `ios/BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift:4`: `ma, naplo, edzes, test` — new case + `title/symbol`; `VilagosShell.tabPage(_:)` switch; `@SceneStorage("vtab")`; `-vtab` preview; `paths[VKTab]`; `shellPlace(for:)` `.fuel` → `.tab(.etel)`; `askBoopAccessory(shown:)` uses `paths[tab].isEmpty`, fine). Remove/retarget all callers in §1.1; `ShellPage.room(RoomEntry(.fuel))` as zoom id in `MaNapCarousel` becomes meaningless (no push → no zoom; pick a tab switch).
2. `onClose`/`onBack`: delete; `vkPageBar(onBack: nil) { VKCalendarButton }`. `KajaEmptyState(onClose:)` same.
3. **Floating "+"**: pushed rooms get `VKFloatingPlus` from `shellPage`; a tab root does **not** (the tab bar has the separate "+" tab `Tab("Rögzítés", … role: plusRole)`, `VilagosShell.swift:60`). `KajaSubPageChrome` (KajaPage.swift:382) puts `VKFloatingPlus(raised:true, action: onPlus)` on every *sub*-page (search, score, goals, factor, meal/recipe/pantry pages) — those stay pushed (tab bar hidden by `vkPage()`), so they keep it. The tab root itself must not draw one.
4. **Deep link `start: Week?`** (`menu`/`list`): today consumed once in `.task(id: evad == nil)` after a 450 ms sleep (`KajaPage.swift:119-128`). As a tab, chat `openScreen("lista"|"menu")` needs another carrier than `RoomEntry.sub` (e.g. router value or a `@State` binding set by the shell) and must work when the tab is already mounted (TabView keeps it alive; `started` flag would block a second deep link).
5. The page-owned tasks (`.task { await watchJobs() }`, the `.task` that creates `KajaStore`) run once per view life. In a TabView the root stays alive after first selection → `watchJobs` keeps polling every 2/15 s while the tab is **off-screen**; day data is never re-read on re-selection. Add `onAppear`/selection-driven refresh (see §10).
6. **Missing refresh hooks** (bug today, worse as a tab): `KajaRoot` does *not* observe `ritmus.shellMealTick` (bumped when a meal is saved from the global "+", `Ritmus/RitmusEnvironment.swift:222`; only dead `EtelRoom` listens, EtelRoom.swift:1347) nor `mealDraftsTick` (Ma/Napló do, `MaPage.swift:111`). A meal logged from the global "+" while Kaja is the visible page does not appear until pull-to-refresh/`scenePhase`.
7. The back-dated "+" on timeline hours, KVHero's `Ma · …` line, etc. are page-internal and unaffected.

---

## 2. Kaja page — section inventory, top to bottom

Scroll container: `KajaPage` (KajaPage.swift:462) = `ScrollView { VStack(spacing: VK.gap) { KVHero …; VStack{ cards… }.padding(.horizontal,16) }.padding(.bottom,120) }`,
`.refreshable { await reload() }` (applied in `KajaRoot.page`), `.vkPageBar(onBack:){ VKCalendarButton }`, ground `VK.ground`.
`KajaPage` init: `model, stale, onClose, onPick(String), onCalendar, onOpen(KajaRoot.Sub), onMeal(UUID), onFactor(KVFactor), onAdd(Int hour), pending:[PendingDraft]=[], online=true, onCard:(PendingCardAction,PendingDraft), menu: EvadMenuStore?, onWeek:(KajaRoot.Week)`; `@State grams = true` (macro g/% toggle).
Page-level states: `KajaRoot.page` (:216) shows `KajaPage` when `model != nil && !ReviewSwitch.holdLoading`, else `KajaEmptyState`.

| # | Block (view · file:line) | Data shown | Actions | Visible when / states |
|---|---|---|---|---|
| 0 | **Top bar** `.vkPageBar` | back chevron; `VKCalendarButton` (calendar glyph, a11y „Naptár / Nap választása") | back → `onClose`; calendar → `calendarOpen = true` → `.sheet VKCalendarSheet(selected:, hue:.kaja, latest: Date())` → `select(ymd(picked))` | always |
| 1 | **Hero** `KVHero` · :517 (panel `VKHeroPanel(tone:.kaja)`) | `VKPageHead("Kaja", line: dateLine)` — „Ma · " prefix + `MMMM d., EEEE` (hu_HU); **week strip** `VKWeekStrip(days:, hue:.kaja, onPick)` — Mon–Sun of the selected date from `model.week`, mark `.ring(score/100)`, letter H/K/Sze/Cs/P/Szo/V, number, today underlined, selected pill; a11y „\(letter) \(n), pontszám X / zárva / nincs pontszám"; stale line „Nincs net — a legutóbb mentett állapot" (wifi.slash) when `stale`; **dial** `VKDialRing(value: score, word: dayWord, hue:.kaja, state: locked ? .locked : (score==nil ? .nodata : .normal), size:168, accessibilityName:"Kaja-pontszám")` between drawn `KVFork`/`KVKnife` (Kaja/KajaCutlery.swift, Canvas, a11y-hidden); caption under dial | tap dial group → `onOpen(.score)` (a11y button, hint „Megnyitja, miből áll a pontszám"); week day tap → `onPick(date)` → `select(d)` | week strip only if `!days.isEmpty`. Caption: locked & today → „Rögzíts még **N kcal**-t a mai pontszámhoz."; locked & past → „Kevés rögzítés ezen a napon."; score → `model.summary`; no score → today „Még nem rögzítettél ma." / past „Erre a napra nincs rögzítés." |
| 2 | **Job cards** `KajaJobCards` · Kaja/KajaJobCards.swift:8 | one `KajaJobCard` per `PendingDraft` (state label + time `HH:mm`, title `kajaJobTitle`, line `kajaJobLine`, progress bar `KajaJobProgress` while waiting & online) | `.ready`: „Megnézem" (`.edit`) / „Elvetem"; `.failed`: „Újra" (`.retry`) / „Elvetem"; `.photoWaiting`: „Fotó feltöltése" (`.retryPhoto`); discard asks `confirmationDialog` „Biztosan elveted? A kártya és a fotó véglegesen törlődik." → all through `KajaRoot.cardAction` (see §5) | only `if !pending.isEmpty`. **Not filtered by selected day** — shows every outstanding capture, also on past days. Offline: waiting card reads „A telefonon van" / „Nincs net — a telefonon van, elküldöm, amint lesz." (wifi.slash icon, no progress bar) |
| 3 | **Small cards** `KVSmallCards` · :593 | two `VKGlassCard`s: **Minőség** (`qualityWord` via `kajaSentence`, `VKTickBar(fraction: qualityFraction, count:22)`, sub „N pozitív tényező") and **Vércukorhatás** (`glucoseWord`, tick bar `max(0.05, 1 - spikes/3)`, sub „nem volt nagy kiugrás" / „N várható kiugrás") | none (not buttons; `accessibilityElement(.combine)`) | locked → value „–" + „zárva"; no data → „–" + „nincs adat" |
| 4 | **Search door** `KVSearchButton` · :625 | magnifier, „Receptek, ételek, kamra", „Keress, és egy érintéssel rögzítsd" | tap → `onOpen(.search)` → pushes `KajaSearchPage` (hint „Megnyitja a kereső oldalt") | always |
| 5 | **Week doors** `KVWeekCard` · :649 | row „Heti menü" (drawn `kaja-edzes-calendar`; line: „Töltöm" / „Most nem tudom betölteni" / „Válaszd ki a recepteket hozzá" (status `seeding`) / „E hét · még nincs menü" (`none`) / „… · jóváhagyásra vár" (`proposed`) / „… · jóváhagyva"; „Jövő hét" prefix when `menu.showsNextWeek`); row „Bevásárlólista" (`kaja-veg-fruit`; „Még üres" / „x / y a kosárban") only if `menu.list != nil` | menu → `onWeek(.menu)`, list → `onWeek(.list)` → `KajaRoot.week` pushes `EtelMenuPage(crumb:"Kaja", …)` / `EtelListPage(crumb:"Kaja", …)` | only when `menu != nil` = `!HiddenAreas.isHidden(.menu) && evad?.overview != nil` (i.e. a running Rutin/season); `menu` store = `evad.menu`, loaded by two tasks (:131-137: `evad.load()` after waiting out `evad.loading`; then `menu.loadMenu()`+`loadList()` once `overview != nil`) |
| 6 | **Goals card** `KVGoalsCard` · :697 | `VKCardHead(icon:"target", title:"Kaja-célok", trailing:"N / M teljesült")` (from `goalsMet`); groups „ENERGIA ÉS MAKRÓK" (all), „ÉRD EL" (first 3, „+N további cél"), „NE LÉPD TÚL" (all) each as `KVGoalBar(goal, compact:true)` (:726): drawn icon (`KVGoal.art`), name, „saját cél" tag, „v / goal unit" (comma decimals <10) or „nincs adat", capsule bar (limit: tick at 100 %, red `VK.worse` when over) | whole card is a button → `onOpen(.goals)` → `KajaGoalsPage` | always (empty groups render nothing useful if server sends none) |
| 7 | **Macros** `KVMacroCard` · :769 | title „Makrók"; **g / %** segmented toggle (`grams` @State); three columns fat · carbs · protein: `VKDots(fraction: v/goal, hue, cols:8, rows:6)`, value „N g" or „% of kcal" (`v*kcalPer/total*100`, kcalPer 9/4/4), `VKMacroIcon` + word, „cél N g" | toggle only | always (division by `goal` — a 0 goal would give inf/NaN in `VKDots`, unguarded) |
| 8 | **Net energy** `KVNetEnergyCard` · :817 | `VKNumber("\(net)", unit:"kcal")` where `net = model.net ?? eaten − (burned ?? 0)`; caption „Nettó energia" or „Evett energia (nincs mozgásadat)" when `burned == nil`; right side two labels: drawn bolt `burnedEnergyArt` + burned (or „–") „égetett", kcal flame + eaten „evett"; `KVNetScale` (−1500…+1500 gradient scale with a knob; a11y-hidden) | none | scale shown if `burned != nil || eaten > 0` |
| 9 | **Glucose day curve** `KVGlucoseCard` · :884 / `KVGlucoseCurve` · :910 | head „Vércukorhatás ma" + „becsült" pill; 120 pt canvas 6:00–23:00 (curve from `glucoseDayCurve(meals:from:to:step:0.05)` (BoopCore/Etel/GlucoseDayCurve.swift:20), runs broken at unknown bands), meal markers coloured by `GlucoseLevel` (`.low` kaja-lime „szépen simít", `.mid` „szelídebb domb", `.high` „megdobja"), "now" line, hour labels 6/10/14/18/22; legend | tap marker → `onMeal(id)` | `if !model.meals.isEmpty`. Title says "ma" even on past days (hard-coded); `now = model.nowHour ?? 23` so a past day draws the full curve |
| 10 | **Section „Minőségi tényezők"** `VKSectionTitle` + `KVFactorList` · :986 / `KVFactorRow` · :998 | every factor from `KVFactor.all(model.factors)` (23 listed; server ones by weight first): gloss icon (drawn art by key), name, `KVFactorBar` (fill / limit-tick-then-red), whole points „+N"/„−N"/„0"/„–" | tap → `onFactor(f)` → `factor = f; loadFactorWeek()` → pushes `KajaFactorPage` | always; missing factors dimmed (`hasData == false`) |
| 11 | **Section „Idővonal"** + empty line + `KVDayGrid` · :1062 | empty copy when no meals: today „Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." / past „Erre a napra nincs rögzített étkezés."; hour grid 06:00–22:00 (58 pt rows), a „+" per hour, "now" line (`KajaHue.water`) today only, meals as small cards positioned by time (icon, name, 4 `VKMacroChip`s kcal/p/c/f, `VKMiniScore`) | row „+" → `onAdd(h)` → `composer = MealStart(entrance:.pick, at: at(h))`; meal card → `onMeal(id)` (a11y „HH:mm, name, N kilokalória, pontszám S") | grid always; `at(hour)`: past hour of today or **any hour of a past day** → back-dated; a future hour → nil → logs "now" |

Everything below the hero is `VKGlassCard`/`VKGlass` + `.vkTint(colour, at:, strength:)` (kit `BoopDesign/Vilagos/VKGlass.swift`).

### Page-level presentations owned by `KajaRoot` (all in `body`, :80-212)
* `navigationDestination(item: $sub)` → `KajaSearchPage` / `KajaGoalsPage` / `KajaScorePage` (only `if let model`), + `itemPages(meal:$subMeal,recipe:$subRecipe,pantry:$subPantry)` + `subPage` chrome.
* `navigationDestination(isPresented: factor != nil)` → `KajaFactorPage`.
* `navigationDestination(item: $week)` → `EtelMenuPage`/`EtelListPage` with `.environment(evad)`, `\.nkRoomLook = EtelLook.kaja`, `.vkPage()`.
* `.modifier(itemPages(meal:$detailMeal, recipe:$recipePage, pantry:$pantryPage))` → `MealDetailPage` / `RecipeDetailPage` / `PantryItemDetailSheet` as pushed pages (`KajaItemPages`, :343).
* `.sheet(item:$kamraSheet)` → `PantryAddSheet(route:profile:replacing:)` (`.refine`) / `.add` (never set from Kaja) / `.item` (EmptyView).
* `.sheet(item:$composer)` → `MealComposerSheet(start:, look: EtelLook.kaja)`; `onDismiss: moment.surfaceClosed(); reload()`.
* `.mealMoment(moment)` — result sheet + "Részletek" cover.
* `.sheet(isPresented:$calendarOpen)` → `VKCalendarSheet` (`.vkSheetStyle()`).
* `.sheet(item:$watcher.offer)` → `KajaReadyDrawer` (`.vkSheetStyle([.height(330)])`).
* `.vkToast($toast, action: undo.action(for: toast)) { undo.undo() }`.

### Loading / empty / error / offline (page level) — `KajaEmptyState` (:396)
`waiting = (loading && problem == nil) || holdLoading` → skeleton (`VKPageHead("Kaja", line:"Töltöm a napot")`, 7 bones week, 168 ring bone, two small-card bones, search bone, goals bone; `VKSkeleton`, `VKBone`, `VKShimmer`, `VKHeroPanel(tone:.kaja)`).
Else: icon `wifi.slash` (problem == `.offline`) „Nincs net, és ez a nap még nincs elmentve." or `exclamationmark.triangle` „Most nem tudom betölteni a napot." + `VKButton("Újra", primary:false)` → `reload()`; back button via `vkPageBar(onBack:)`.
With a cached day + failed fetch: the page shows the cached day and `stale` line in the hero (no toast).
`.refreshable` only on the loaded page, not on the empty state.

### Past-day behaviour
`KVModel.isToday` (compares to `today` string). Differences: caption copy (§2 row 1), no "now" line/`nowHour`, empty-timeline copy, `at(hour)` allows any hour, job cards unchanged, `KVMeal`s same, glucose title "ma" unchanged, `KajaScorePage` and factor page unaffected. `locked` days show „zárva".

---

## 3. Date handling

* Selected day lives in **`KajaStore.date`** (`yyyy-MM-dd`, phone calendar via `food?.calendar ?? .current`; `KajaRoot.ymd(_:)`/`date(_:)` at :60-67). Initial = `today` (`await s.load(date: today)`, :207). There is no other state for it.
* Picking: week-strip tap (`onPick` → `select(d)`), calendar sheet (`VKCalendarSheet(latest: Date())` → future days dimmed & not pickable; month chevrons; „Ma" jumps to today), `select(_:)` = `store.select(date:)` then `etel.loadDay(food:now: date(d))` + `loadWords` so the meal pages match the shown day (:244-247). `date(_ ymd)` builds **noon** of the day (DST-safe).
* The **week strip** is the server's `week` array: Monday-first calendar week containing the selected day (7 entries, `date`, `score?`, `locked`); future days of the current week have `score: null` and **are tappable** (strip has no `latest`) → a future day loads (likely locked/empty). Moving to another week is only possible via the calendar sheet (no strip paging).
* Lower bound: none enforced (calendar goes back indefinitely; `KajaStore` cache `maxAge` 7 days; older days need the net). Factor page history is capped at 63 days (`loadFactorWeek`, `min(count, 63)`, 14 first, +14 per "more").
* `load(date:)` guards stale answers (`self.date == date`) and clears `day` when the date changes (skeleton shows while a different day loads; with a cache hit the cached day shows at once and `stale = true` until fresh arrives — note `stale` also flashes during a normal fresh load because it is set `true` for the cached value).
* A swipe between days is not implemented.
* Pull-to-refresh and the composer/undo/meal-save callbacks call `reload()` = `store.refresh()` + `etel.loadDay(now: date(store.date))` + `loadWords`.

---

## 4. Sub-pages and flows catalogue

Legend: **R** = reachable in the live app today; **dead** = code exists, no entry point reaches it (only the unreferenced `EtelRoom`).
"Offline" = what happens with no net.

| Area | Exists? | Root view · file | Entry call | Writes | Offline | R |
|---|---|---|---|---|---|---|
| **Daily picture** (dial, small cards, week) | yes | `KajaPage`/`KVHero` · Kaja/KajaPage.swift:462/:517 | `KajaRoot` | — | cached day + stale line; none → `KajaEmptyState` | R |
| **Score detail** (why this number) | yes | `KajaScorePage` · Kaja/KajaSubpages.swift:15 | `onOpen(.score)` (dial tap) → `sub = .score` | — | uses loaded model | R |
| **Energy + macros / goals list** | yes | `KajaGoalsPage` · KajaSubpages.swift:539 + `KVGoalEditor` :598 (sheet `.vkSheetStyle([.medium])`) | goals card → `sub = .goals`; „Átírom" → `editing = g` | `FoodClient.setKajaGoal(key, value(ml for water), date:)` via `KajaRoot.setGoal` (:329) → `store.applied(goal)`; „Vissza az automatikusra" sends `nil`. **Hidden when `RutinFeature.enabled`**: the button becomes „A Rutinban módosítod" (goals are set in the Rutin) | save needs net → toast „Most nem sikerült elmenteni — próbáld újra." | R (editor off when Rutin on) |
| **Food quality / scores** (23 contributors) | yes | `KajaFactorPage` · KajaSubpages.swift:141 with `KVFactorPills` :656, `KVFactorWeekChart` :693, `KVFactorCopy.of(key,isLimit:)` :280 (what/why/tips per key) | factor row → `factor = f` + `loadFactorWeek()` | — (reads up to 63 days `kajaDay(_, week:false)` in a task group) | missing days show „–" | R |
| **Logged meals + timeline** | yes | `KVDayGrid` :1062, rows → `MealDetailPage` · Etel/MealDetailPage.swift:9 | `onMeal(id)` → `openMeal` (:322): finds meal in `etel.day.meals` (else toast „Ezt az étkezést még töltöm — próbáld újra egy pillanat múlva."); `sub != nil || factor != nil` ? `subMeal` : `detailMeal` | `MealDetailPage`: Javítás → `MealComposerSheet(start: MealStart(entrance:.edit, editing: meal))` → `FoodClient.updateMeal`; Törlés → `MealUndo.delete` → `FoodClient.deleteMeal` after 6 s | edit/delete disabled offline with „Javítani és törölni net kell — most nincs." (`etelEditOfflineLine`) | R |
| **Meal detail drawers** | yes | `ScoreDimensionDetail` (Etel/ScoreDimensionDetail.swift:68), `GlucoseDetail` (GlucoseViews.swift:167), `ScoreTilesCard`, `ScoreHeroCard`, `GlucoseCard` | tiles → `drawer = .dimension(e)`; glucose card → `drawer = .glucose` (`MealDrawer`, MealScoreLogic.swift:45) | — | n/a | R |
| **AI food recognition (photo / text → draft)** | yes | `MealComposerSheet` · Etel/Composer.swift:563 (+ `MealComposerModel` :49, `MealScanView` :1329 working animation) | `composer = MealStart(entrance:.pick[, at:])` (timeline „+", job-card „Megnézem", ready drawer) or via global „+" `.meal(.photo/.text/…)` | background draft job → outbox → `FoodClient.save` on the owner's tap | queued on phone (§5) | R |
| **Photo logging** | yes | composer pick stage (`CameraPicker`, `PhotoCapture` Etel/PhotoCapture.swift) | global „+" „Fotó" (`MealStart(entrance:.photo)`) or the composer's own photo entrance | outbox photo file `meal-<id>.jpg`, `FoodClient.attachPhoto` after save | kept locally, card „A fotó még a telefonon van" | R |
| **Text logging** | yes | composer free-text field (+ `Dictation` BoopCore/Etel/Dictation.swift) | global „+" „Szöveg" / composer | same | same | R |
| **Barcode logging** | yes | `BarcodeScanView` · Etel/BarcodeScanner.swift:154 + `ServingConfirm` (ServingConfirm.swift:114) | global „+" „Vonalkód" (`.meal(.barcode)` → `openingStage .barcode`) / composer entrance | `FoodClient.lookup(barcode:)` → serving → draft line | lookup needs net | R |
| **Usual meals** | yes | composer `.usuals` stage; also `KajaSearchPage` mode „Szokásos" | search row → `MealStart(entrance:.usual, usual:)` | `FoodClient.usuals()`; save as meal | needs net to load | R |
| **Recipes (browse/log)** | yes | `KajaSearchPage` rows → `RecipeDetailPage` · Etel/RecipeDetail.swift:22 (+ `RecipeScoreCard`, `RecipeScoreLogic`) | search row open → `onOpenRecipe(id)` (loads `etel.loadRecipes` if absent) → `subRecipe`; row „+" → `MealStart(entrance:.recipe, recipe:)` | log a recipe (`etel.logRecipe`), recipe image, breakdown vote (`setBreakdownVote`) | needs net | R |
| **Recipe list page (Receptek tab)**, stats, slot filter, „Menübe jöhet" filter | yes | `EtelReceptek` · Etel/EtelReceptek.swift:195 | only `EtelRoom` | — | — | **dead** |
| **Recipe import (link/text/photo), review** | yes | `RecipeImportSheet` · RecipeImport.swift:638 (+`RecipeImportHost` EtelRoom.swift:1021, `ReviewBody` RecipeReviewBody.swift:119, `ReviewOtherPicker`) | only `EtelRoom` (`recipeSheet = .importer`) | `FoodClient.importRecipe` → `createRecipe` | needs net | **dead** (the Rutin has its own copy: Rutin/RutinSteps.swift:1136 uses `RecipeWorkshopSheet`, :1212 import review) |
| **Recipe workshop (AI chat)** | yes | `RecipeWorkshopSheet` · RecipeWorkshop.swift:61 | Rutin step (RutinSteps.swift:1136); `EtelRoom` | `FoodClient.workshop`, `createRecipe` | needs net | R (via Rutin only) |
| **„Ezt főztem" (cooked photo+text → recipe)** | yes | `CookedCaptureSheet` · CookedCapture.swift:22 | only `EtelRoom` (`.cooked(.input)`) | `FoodClient.cooked(text:photos:)` → create/log | needs net | **dead** |
| **Foods / pantry (Kamra) search + detail** | yes | `KajaSearchPage` mode „Kamra" → `PantryItemDetailSheet` · Etel/PantryItemDetail.swift:9 (pushed as a page from Kaja) | search row open → `onOpenPantry(row)` → `subPantry`; „+" → `MealStart(entrance:.serving, serving: p.servingFacts)` | „Megeszem" → composer serving; „Pontosítom" → `PantryAddSheet(route, replacing:)` (`KamraSheet.refine`) | `food.pantry(query:)` needs net | R |
| **Pantry (Kamra) tab, shelf, add routes (barcode/link/label/manual)** | yes | `EtelKamra` · EtelKamra.swift:242, `PantryAddSheet` · PantryAdd.swift:153 (`PantryAddRoute` .barcode/.link/.label/.manual), `PantryAddModel` :12, `PantryConfirm` :297 | only `EtelRoom` (`kamraSheet = .add(route)`); from Kaja only `.refine` | `addFood`, `addFromCatalog`, `quickAddPantry`, `setFacts`, `replaceFood`, `scrapeFood`, `readLabel` | needs net | add routes **dead**; refine R |
| **Drinks** | partly | composer drink mode (`MealStart(entrance:.drink)`, `MealKind.drink`), global „+" chip „Ital"; list of the day's drinks (`etelDrinks`, `EtelMa.drinks`) | global „+" → `.meal(.drink)`; the Ma-tab drinks list in `EtelMa` is **dead** | saved as meal slot `drink` (no result sheet: `MealSaved.of` makes drinks a toast) | queues like meals | logging R; list **dead**. Kaja timeline shows drinks as meals (mug icon) |
| **Water** | yes | `WaterSheet` · Capture/QuickSheets.swift:77 (global „+" door „Víz", 100/200/300/500/750 ml) | `CaptureSheet.allDoors` `.quick(.water)` | `FoodClient.water(ml:date:clientRef:capturedAt:)` | „Nincs net — a vizet csak nettel tudom elküldeni." (no outbox here); `EtelStore.addWater` in dead `EtelMa` | R (via „+" only); Kaja has **no water counter**, only the goal bar `water` (litres) |
| **Supplements** | yes | tick: `SupplementsSheet` · QuickSheets.swift:330 (global „+" „Kiegészítők"); list editing: `SupplementEditSheet` · Etel/SupplementGroups.swift:9; `SupplementTickHub` (EtelRoom.swift:919) | tick R; **editing list: only `EtelRoom` (dead)**; sheet copy still says „Az Étel szoba beállításaiban állítod össze" | `tickGroupIntakes`, `deleteIntake`, `createSupplement`, `addProtocolItem`, `setProtocolDose`, `removeProtocolItem` | tick via `EtelStore.toggle` | tick R, edit **dead** |
| **Nutrition goals / diet settings** | yes | `DietSettingsSheet` · Etel/DietSettings.swift:89 (`DietSettingsModel` :16, presets/tier/water/fibre with live `previewDietSettings`) and `RhythmSheet` · RhythmSettings.swift:58 (meals/day, last caffeine) | **Testadatok page** (`Testadatok/TestadatokPage.swift:198-205`: `.diet`, `.rhythm` sheets, `.etelSheetStyle()`); `EtelRoom` | `setDietSettings`, `setFuelSettings` | needs net | R (Test tab → Testadatok), not from Kaja |
| **Sensitivities („Amit kerülök")** | yes | `SensitivitySheet` · Etel/SensitivitySettings.swift:112 (`SensitivityEditor` :40; EU-14 allergens + own words, NOVA) | only `EtelRoom` (`EtelSheet.sensitivity`); chat cards edit it too (BoopChat) | `setSensitivity(_ profile)` | needs net | **dead** from UI (profile still read: `etel.profile` feeds badges) |
| **Kímélő mód / meal skip** | yes | `SkipSheet` · Etel/SkipSheet.swift:57 (window skip reasons + kímélő toggle); Sport has `SportSkipSheet` separately | only `EtelRoom` (and `SkipSheet` used in `Sport/SportRoom.swift`) | `skip(window:in:reason:)`, `startKimelo/endKimelo` | needs net | **dead** for food |
| **Observations / verdict lines** | yes | `etelVerdict`, `etelTabVerdict`, `hetObservation` (EtelLogic.swift, EtelHet.swift:209) | used by `EtelRoom` head only | — | — | **dead** |
| **Trends (Hét tab)** | yes | `EtelHet` · EtelHet.swift:261 + `EtelWeekBars` :580 + `HetDaySheet` :660; builder `hetWeek(_:scores:today:…)` :131 | only `EtelRoom` (also hidden by `HiddenAreas.isHidden(.menu)` earlier; now menu unhidden but the room is unreachable). Closest live substitute: Kaja factor 7-day chart, score page „A hét napjai", **`TestadatokRoot(start:.het)`** (`HetiTanulasPage`) | `FoodClient.week(from:)` | — | **dead** (replaced in spirit by score page week bars) |
| **Weekly menu** | yes | `EtelMenuPage` · Etel/EtelMenu.swift:248 (`EtelMenuBody` :13, `EvadSwapSheet` :181, `EtelMenuCard` :279) | `KVWeekCard` → `week = .menu`; chat `openScreen("menu")`; also Weekly review (`Evad/Review/WeeklyReviewFlow.swift:85`) | `evad.menu` actions (approve, swap, regenerate, select recipes) | menu problem line | R (needs a Rutin season) |
| **Shopping list** | yes | `EtelListPage` · Etel/EtelList.swift:273 (`EtelListBody` :8, `EvadPastListsPage` :144, `EvadStaplesPage` :203, `EvadTick`) | `KVWeekCard` → `week = .list`; chat `openScreen("lista")` | tick items / staples / share via `evad.menu` | needs net | R |
| **Glucose** | yes | day curve `KVGlucoseCurve` (Kaja), per-meal `GlucoseCard`/`GlucoseDetail` (GlucoseViews.swift:87/:167) | curve marker → `onMeal`; meal page card → drawer | — (`glucoseResponse(of:)` BoopCore/Etel/GlucoseResponse.swift:77 computes the band; coach tips `MealCoach.glucoseTips`) | n/a | R |
| **Meal result sheet („meal moment")** | yes | `MealMomentSheet` · Etel/MealMomentSheet.swift:9; page `MealMomentDetail` · MealMomentDetail.swift:8 | `.mealMoment(moment)` after a save with a score (not drinks) | — | — | R |
| **Search (one door)** | yes | `KajaSearchPage` · KajaSubpages.swift:317 | `onOpen(.search)` | read-only (recipes/usuals/pantry) | `failed` line „Most nem érem el a listákat…" | R |
| **Global „+" meal doors** | yes | `CaptureSheet` · Capture/CaptureSheet.swift:61 | Fotó `.meal(.photo)`, Szöveg `.meal(.text)`, Vonalkód `.meal(.barcode)`, Recept `.meal(.recipe)`, Kamra `.meal(.pantry)`, Ital `.meal(.drink)` (`allFoodChips`, :119-122; `HiddenAreas.isHidden(.meal) == false`) → `ShellView.handle` (:64) → `meal = pick.mealStart` → shell-owned `MealComposerSheet(look: EtelLook.kaja)` (ShellView.swift:175) + shell `moment` | see §5 | queues | R |
| **Etel „Ma"-tab features** (hero ring, plan windows per slot with suggestions, „+" per window, skipped rows, kímélő highlight, water counter, supplement ticks, drinks list, 3 capture tiles, settings list) | yes | `EtelMa` · Etel/EtelMa.swift:10 (+`EtelSettingsList` EtelSettingsKit.swift:86, `PendingMealCards` PendingMeals.swift:9) | only `EtelRoom` | water, ticks, skip, delete | — | **dead** |

Notes: `EtelSheet` enum (sensitivity, diet, rhythm, kimelo, supplements, skip) and `RecipeSheet` (importer, workshop, cooked) are defined in Etel/EtelRoom.swift:973/:989; `KamraSheet` :1007.

---

## 5. Data-entry flows in detail

### 5.1 Meal by TEXT (background-job path, the default in the app sheet)

1. **Open**: global „+" → `CapturePanel` → `CaptureSheet` chip „Szöveg" (`.meal(.text, text: "")`) → `ShellView.handle(_,afterSheet:false)` (:64) → `meal = pick.mealStart` (`CapturePick.mealStart`, Capture/CaptureSheet.swift:21) → `.sheet(item:$meal)` `MealComposerSheet(start:, look: EtelLook.kaja)` (ShellView.swift:175). From Kaja: timeline „+" → `composer = MealStart(entrance:.pick, at:)` → Kaja's own `.sheet(item:$composer)` (KajaPage.swift:163). `MealComposerHost.init` (Composer.swift:607) builds `MealComposerModel(food:outbox: ritmus?.food, online:{ritmus?.online ?? true}, kind:)`, sets `m.text = start.text`, `m.minWorking = 2.6 s`, **`m.backgroundJobs = true`**, `m.changed = ritmus.mealDraftsChanged`.
2. **Type** in the free-text field (stage `.pick`; also dictation, photo, usual/recipe/pantry/barcode entrances, a time row `MealTimeRow` Composer.swift:1270 to set time / „tegnap", clamped to 6 days back — `earliestTime`).
3. **Submit** → `MealComposerModel.submit()` → `performSubmit()` (:277): `capturedAt = stamp()`;
   * **offline** (`online()` false) → `keep(words:, why:.offline)`;
   * `backgroundJobs && editingId == nil && barcode == nil && (text or photo)` → `keep(words:, why:.sent)` — **not an immediate AI call**;
   * else (barcode-only, editing, background off) → stage `.working`, `drafter.draft(date:text:photo:barcode:)` = `FoodClient.draft(...)` (`draftMealFromAi`), then `.draft`; errors `.offline/.slow/.unavailable` → `keep`, `.unauthorized` → problem line.
4. **`keep`** (:318): `ref = outbox.storePhoto(photo, rescale:false)` (if any) → `FoodOutbox.enqueueMeal(draft: MealCapture(text:barcode:kind:slot:), photoRef:, capturedAt:)` (BoopCore/Etel/FoodOutbox.swift:123; outbox item kind `.mealDraft`, sender `MealDraftSender` runs the server job `DraftJobs.submitDraftJob`/`DraftJobRunner`) → `changed()` (bumps `mealDraftsTick`) → stage `.queued`. For `.sent`: `sent = "Köszi, elküldtem — szólok, ha kész."` and `Task { await outbox.flush() }`; the sheet's `onChange(of: model.sent)` calls `onDone(.toast(message))` → sheet closes with that toast. Offline chips: „Nincs net — a telefonon van, elküldöm, amint lesz." / „A szerver most lassú — elküldtem, szólok, ha kész." / „Most nem tudok számolni · a telefonon van, később újra próbálom".
5. **Back on the Kaja page** the job appears as a `PendingDraft` card (§2 row 2). Kaja (and only Kaja) polls: `KajaRoot.watchJobs()` (:275) loops `refreshJobs()` every **2 s while any card is `.waiting`**, else 15 s; `refreshJobs` = `etel.refreshPending(ritmus?.food)` (`FoodOutbox.pendingDrafts()` merges queue items → `.waiting`/`.failed(String)`, `ready-<id>.json` → `.ready(MealDraft)`, `photo-<id>.json` → `.photoWaiting`) then `watcher.observe(etel.pending)`. The first `.ready` never offered before (UserDefaults `boop.mealJobs.offered`) becomes `watcher.offer` → `KajaReadyDrawer` („Kész a naplózás — megnézed?", „Megnézem" → after 450 ms `composer = MealStart(entrance:.pick, card: card)`, „Később"). Scene phase: `.background` → `watcher.finishInBackground(box:)` (25 s background task, polls and posts a local notification per newly-ready capture; route `"kaja"`); `.active` → `box.flush()` + `refreshJobs()`.
6. **Review / save**: composer opens on the ready draft (`MealComposerModel.adopt(card, photo:)` :363; failed → `adoptFailed`). The draft stage lets the owner change amounts (`setAmount`), swap (`DraftSwapSheet` „Melyik volt?"), rename, remove, add more (`addMore(.recipes/.pantry/.barcode)`, `addFromBoop(photo:)`), change time, then **`save()`** (:499): `ensureParked()` (writes the draft as a ready card first so a failed save is recoverable), `saver(d, clientRef, capturedAt)` = `FoodClient.save(_:clientRef:capturedAt:)` → `FoodOutbox.finishSave(cardId, meal:)` (attaches photo; if photo upload fails a `photo-…json` marker remains → `.photoWaiting` card) → `changed()` → `.saved(.of(meal, toast: "\(title) rögzítve · N kcal[ · a fotó még a telefonon vár]", quiet:))`. Failures: „Nincs net — a vázlat itt marad, próbáld újra, amint van." / „Újra be kell jelentkezned…" / `rejectedSaveLine` / „Nem sikerült elmenteni — próbáld újra.".
   A confirmation card can also be saved straight from the page: `cardAction(.save)` → `etel.saveCard(card, box:)` (EtelRoom.swift:753) — but `KajaJobCards` shows no „Mentem" button for `.ready` (only „Megnézem"/„Elvetem"); `.save` exists in `PendingCardAction` (EtelMa.swift:676) and is handled but unreachable from Kaja's cards.
7. **Result**: `onDone(MealSaved?)` → `moment.composerDone(saved, current:)` (MealMoment.swift): `current` = the sheet is still the open one. `MealMomentGate`: a meal with a **score** that is **not a drink** → `.moment` → after the composer sheet is gone (`onDismiss: moment.surfaceClosed()`) `MealMomentSheet` opens (score on the Kaja dial between fork and knife, five drawn stars, verdict, four values, `quiet` lines; ~1 s ceremony, skip on tap, Reduce Motion = end state, one light haptic; „Részletek" → `MealMomentDetail` full-screen cover). Otherwise a toast (`vkToast`) with the text. Then `Task { await reload() }`.

### 5.2 Meal by PHOTO
Same machinery, entry differs: global „+" chip „Fotó" → `MealStart(entrance:.photo)` → composer immediately calls `choosePhoto()` (Composer.swift:720: `PhotoCapture.cameraAvailable` → `CameraPicker` full-screen cover else photo library); `took(data)` → `model.setPhoto` (JPEG, long edge ≤1600 px, `PhotoCapture` enum Etel/PhotoCapture.swift:7). Optional words next to it. Submit → background job (photo stored beside the outbox as `meal-<id>.jpg`, uploaded with the job). While the photo is analysed `MealScanView` shows „Nézem a tányért" (stage `.working` title) only on the non-background path. Photo-less save after job: composer's draft saved; if the photo upload fails the card „A fotó még a telefonon van" + „Fotó feltöltése" → `cardAction(.retryPhoto)` → `box.retryPhoto(card.id, attacher: food)` toast „A fotó felment" / „A fotót most nem tudom feltölteni".
In the Kaja timeline a meal's own photo is **not** shown (KVMeal has no image); photos appear on `MealDetailPage` (large photo head via `etel.largeKey(of:)`/`loadLarge`).

### 5.3 Other entries into the same composer
Barcode (scanner → `ServingConfirm` grams → draft line), Recept/Kamra pick lists (`loadLists()`, search + filter chips), Szokásos (`UsualMeal`), Ital (`kind: .drink`, slot forced by time, `usualDrinks`), correction (`MealStart(entrance:.edit, editing:)`, `FoodClient.updateMeal`, never parks a card), serving (`MealStart(entrance:.serving, serving: LookupItem)`).

---

## 6. AI content

| What | Source | Rendering | Offline |
|---|---|---|---|
| Day score, quality word/fraction, glucose word/spikes, contributor points & `valueText` notes, goal targets, week scores | **Server `KajaDay`** (`getKajaDay`); the app invents nothing (`nil` → „–"/„nincs adat") | dial, small cards, factor rows, score page | cached day (7 d) + stale line |
| Hero sentence „Legtöbbet ad: … Legtöbbet von le: …" | `KVModel.summary` (client text from the server's factor points) | caption under dial | follows cache |
| Factor explanations („Mit mér és miért", tips) | static copy `KVFactorCopy.of(key,isLimit:)` (KajaSubpages.swift:280) | factor page | always available |
| Per-meal score (0…1 → points), 8 dimensions, breakdown, `improve` tips, `confidence` | server `Meal.score`/`Meal.breakdown` (in `FoodDay`), `dimensionRow(meal)` (EtelLogic.swift:176) | `ScoreHeroCard` + `ScoreTilesCard` on `MealDetailPage`; `KVMiniScore` on timeline (from `KajaMeal.score`) | needs `etel.day`; the page falls back to the meal passed in |
| Boop's written verdict / summary / dimension notes / glucose tips | **`FoodClient.coach(_ date:)` → `[UUID: MealCoach]`** (`tagline, summary, improve, dimensionNotes, glucoseTips?`), `etel.loadWords` | `mealVerdict`, `mealSummary`, `mealDimensionNote` (Etel/MealScoreLogic.swift) in the meal page; `nil` glucoseTips = not generated, empty = plate already smooths | missing words → computed fallbacks (`mealVerdict` etc.) |
| Meal result sheet verdict | `MealResult(score:)` (BoopCore/Etel/MealResult.swift) — stars + verdict word from score | `MealMomentSheet` | local |
| Estimated glucose curve | `glucoseDayCurve` + per-meal `glucoseBand` from the server | `KVGlucoseCurve`, labelled „becsült" | follows cache |
| AI draft (items, kcal, macros, `needsReview` doubts, alternatives „Melyik volt?") | `FoodClient.draft(...)` / background `DraftJobs` → `MealDraft` | composer draft stage; ready cards `kajaReadySummary` („N tétel · X kcal · egynél nem vagyok biztos") | job stays queued on phone |
| Recipe score / prose | `FoodClient.recipeBreakdown(id)`, `RecipeProsePoll` (RecipeScoreLogic.swift:98), `-receptState` preview | `RecipeScoreCard` | needs net |
| Boop chat cards that point to food screens | `openScreen("etel"/"lista"/"menu")` (VilagosShell.swift:143) | — | — |

---

## 7. Reusable building blocks

**View-layer-independent (reuse as is):**
* `KajaStore` (BoopCore/Etel/KajaStore.swift) — `init(cache:fetch:)`, `load(date:)`, `select(date:)`, `refresh()`, `applied(_:)`; observable `day/date/stale/loading/problem`.
* `KVModel(_ d: KajaDay, today: String, now: Date, calendar: Calendar)`, `KVFactor.all(_:)`, `KVFactor.order/table/hue/icon`, `KVGoal(_:)`, `KVMeal(_:calendar:)`, `KVModel.time(_:)`, `kajaSentence(_:)` — Kaja/KajaViewModel.swift.
* `glucoseDayCurve(meals:[(at:Double, band:GlucoseLevel?)], from:to:step:) -> [Double?]` (BoopCore/Etel/GlucoseDayCurve.swift:20); `glucoseResponse(of: Meal)` (GlucoseResponse.swift:77).
* Pending/jobs: `FoodOutbox` (`pendingDrafts()`, `retry(_)`, `discard(_)`, `flush()`, `retryPhoto(_:attacher:)`, `photoData(_)`), `PendingDraft` (+`.State .waiting/.failed/.ready/.photoWaiting`), `PendingCardAction` (`save, edit, retry, discard, retryPhoto`; Etel/EtelMa.swift:676), `MealJobWatcher` (`observe(_)`, `offer`, `anyWaiting(_)`, `isReady(_)`, `finishInBackground(box:)`), `kajaJobTitle/kajaJobLine/kajaReadySummary` (KajaJobCards.swift:93/:100/:110), `KajaJobCards(cards:online:onAction:)`, `KajaJobProgress`, `KajaReadyDrawer(card:onOpen:onLater:)`.
* Meal saving UX: `MealStart` (Composer.swift:24; `entrance`, `text`, `card`, `serving`, `editing`, `at`, `recipe`, `usual`), `MealComposerSheet(start:look:onDone:)` (:563), `MealMomentModel` + `.mealMoment(_)` (MealMoment.swift:83 / :183), `MealUndo` (`delete(_:title:in:)`, `undo()`, `action(for:)`, `commitAllNow()`), `MealSaved/MealSaveOutcome`.
* Pages to push: `MealDetailPage(store:initial:label:onSaved:onDelete:onClose:)`, `RecipeDetailPage(recipeId:store:onLogged:onClose:)`, `PantryItemDetailSheet(row:store:onEat:onToast:onRefine:)`, `PantryAddSheet(route:profile:replacing:onSaved)`, `EtelMenuPage(crumb:close:openRecipes:picture:look:)`, `EtelListPage(crumb:close:openMenu:)`, `DietSettingsSheet(food:onSaved:)`, `RhythmSheet(food:onSaved:)`, `SensitivitySheet(food:onSaved:(profile,text))`, `SkipSheet(window:store:food:onDone:)`, `SupplementEditSheet(store:)`, `RecipeImportHost(mode:food:profile:onSaved:)`, `RecipeWorkshopSheet(food:profile:onSaved:)`, `CookedCaptureSheet(food:profile:start:onSaved:onSavedLog:)`, `HetDaySheet(day:store:)`, `EtelHet(store:onOpen:onRetry:onStep:)`.
* Builders/formatters: `etelSlotLabel(_)` (EtelLogic.swift:110), `huInt(_)` (:10), `huQuantity(_:_)` (:396), `draftTitle(_)` (:359), `mealTitle(_:slotLabel:)` (:404), `dimensionRow(_)` (:176), `recipePartGroups(_)`, `etelVerdict(day:plan:problem:)` (:53), `etelWindowItems(plan:day:)` (:123), `etelDrinks/etelDrinkKcal`, `hetWeek(_:scores:today:…)` (EtelHet.swift:131), `mealPagePoints/mealVerdict/mealSummary/mealExtremes/mealDimensionNote/mealRosetteLabel` (MealScoreLogic.swift), `recipeStats/recipeTopPicks/recipeSlotMix`, `shelfCategories/filterShelf`, `etelAllergenFacts`.
* Stores: `EtelStore` (state list in §1.3; `load(food:now:extras:)` full read incl. plan + supplements + coach + photos; `loadDay`; `loadWords`; `loadWeek/stepWeek`; `loadRecipes`; `loadShelf`; `addWater(_ ml)`; `toggle(_ group)`; `startKimelo/endKimelo`).
* `FoodClient` API (BoopCore/Etel/FoodClient.swift): `day, plan, week, usuals, coach, draft, save, updateMeal, deleteMeal, lookup(barcode:), recipes, recipe, importRecipe, cooked, createRecipe, recipeBreakdown, workshop, pantry, addFood…, water, skip/undoSkip, sensitivity/setSensitivity, dietSettings/setDietSettings/previewDietSettings, fuelSettings/setFuelSettings, recovery/startKimelo/endKimelo, protocol/stash/tickGroupIntakes/deleteIntake, photo/attachPhoto`; plus `kajaDay`, `setKajaGoal`.

**Kit components used on this page** (all in `ios/BoopKit/Sources/BoopDesign/Vilagos/`): `VKPageHead(_:line:)`, `.vkPageBar(onBack:trailing:)`, `VKCalendarButton(action:)`, `VKCalendarSheet(selected:hue:marks:latest:onPick:)`, `VKWeekStrip(days:hue:onPick:)` + `VKWeekDay(date:letter:number:isToday:isSelected:mark:dot:accessibility:)` (marks `.ring(Double)` etc.), `VKDialRing(value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:)` (`VKDialState .normal/.locked/.nodata`), `VKHeroPanel(tone:)`, `VKGlass(radius:)`, `VKGlassCard(padding:)`, `.vkTint(_:at:strength:)`, `VKTintCard`, `VKCardHead(icon:title:trailing:arrow:)`, `VKSectionTitle`, `VKNumber(_:unit:)`, `VKTickBar(fraction:hue:count:)`, `VKDots(fraction:hue:cols:rows:)`, `VKMacroIcon/VKMacroChip(macro:amount:iconSize:font:capsule:)` (`typealias DayMacro = VKMacro`, Etel/EtelPalette.swift:9), `VKMiniScore(score:size:)`, `VKGlossIcon(symbol:hue:size:art:)`, `VKGlyphDisc`, `VKButton(_:primary:icon:)`, `VKSkeleton/VKSkeletonCard/VKBone/.vkShimmer`, `VKFloatingPlus(raised:action:)`, `.vkToast(_:action:onAction:)`, `.vkSheetStyle(_ detents:)`, `.vkPage()`, `.vkZoomSource/.vkZoomPage/.vkZoomScope`, `VKSceneCarousel`, `VK.*` colours (`VK.ground/ink/ink2/ink3/fg/track/hairline/better/worse/fat/protein/carbs/terheles…`), `VKHue.kaja` (`.strong/.light/.text`).

**Kaja-local views you can call or restyle:** `KVHero`(private), `KVGoalBar(goal:compact:)`, `KVFactorRow/KVFactorBar/KVFactorList`, `KVGlucoseCurve(meals:from:to:now:hourLabels:onMeal:)`, `KVDayGrid(model:onMeal:onAdd:)`, `KVSubHead`, `KajaScorePage(model:onClose:onMeal:)`, `KajaFactorPage(...)`, `KajaSearchPage(onClose:onLog:onOpenRecipe:onOpenPantry:)`, `KajaGoalsPage(model:onClose:onSet:)`, `KVGoalEditor`, `KVFactorPills`, `KVFactorWeekChart`, `KajaEmptyState(problem:loading:onClose:onRetry:)`, `KVFork/KVKnife`, `burnedEnergyArt/Symbol`. Private ones (`KVHero`, `KVSmallCards`, `KVSearchButton`, `KVWeekCard`, `KVGoalsCard`, `KVMacroCard`, `KVNetEnergyCard`, `KVNetScale`, `KVGlucoseCard`, `KajaItemPages`, `KajaSubPageChrome`) must be made internal or duplicated by a new view layer.

---

## 8. Preview / fixtures (simulator)

Bundle id `io.mrkuhne.boop`; args after it: `xcrun simctl launch <sim> io.mrkuhne.boop <args>` (ios/README.md §Simulator review flags).

| Goal | Args |
|---|---|
| Kaja page, full invented day (score 74, 3 meals, all cards, 23 factors, 7-day varied points) | `-preview shell -previewRoom etel` (`VilagosShell.applyPreview`, :218; `previewRoom` accepts `alvas\|suly\|etel\|sport`). Add `-vtab ma` (default) |
| Menu / list pages straight away | `-preview shell -previewRoom etel -previewRoomSub menu` / `list` (needs a preview season: `-evadState full`) |
| Day with nothing eaten (locked, 960 kcal to unlock, empty goals/meals) | add `-etelDay empty` (PreviewTransport `getKajaDay`, Connect/PreviewTransport.swift:427) |
| Loading skeleton | add `-holdLoading YES` (`ReviewSwitch.swift:6`) |
| Offline (job cards read „A telefonon van", composer queues) | add `-previewOffline YES` (sets `ritmus.online = false`, RitmusPreview.swift:52, and throws on ritmus ops); `defaults write … previewFoodOffline YES` at runtime cuts drafting/saving/barcode lookup only |
| Drinks on the preview day (for `etel.day`) | add `-previewDrinks YES`; composer in drink mode `-previewOpen drink` |
| Kímélő day (food plan) | `-previewRecovery YES` (affects `getFuelDay/Plan`, not `getKajaDay`) |
| Meal page of a photographed meal / cases | `-etelDay photo` + `-mealCase low\|mid\|sweet\|nofibre\|zerocarb\|noitems\|noscore\|noenvelope\|nocoach\|missing\|english\|parts\|longtitle\|drink`, `-mealDim <dimension id>\|glucose` — *these were written for the `EtelRoom` (`-previewHome etel -etelSheet meal`); `-previewHome` no longer reaches Kaja, so the meal pages must be opened by tapping a timeline meal* |
| Meal result sheet | `-preview shell -previewMealMoment ot\|ketto\|foto` (shell-level presenter; Kaja has its own presenter, so test by saving a real preview meal: any preview save scores 0.68) |
| „+" sheet / composer | `-previewOpen capture` / `-previewOpen drink` |
| Job cards | no dedicated flag: log by text with `-previewOffline YES` (waiting card), or online and wait for the job (preview transport ~3 s) |
| Go to a past day | tap a week-strip day (preview serves each day varied points); calendar sheet: `-maCalendar YES` is Ma's only |
| Legacy Étel-room flags (`-previewHome etel -etelTab Receptek\|Kamra\|Hét`, `-etelSheet cooked\|import\|workshop\|supplements\|kamra-estimated\|compose-recipe`, `-etelMenuOnly`, `-etelDay over\|error\|deletefail`, `-previewTab`) | **no longer reach a live screen** (they drive `EtelRoom`, unreferenced). `-etelDay error` only fails `getFuelDay/Plan` (so `MealDetailPage` data), never `getKajaDay` — there is **no flag for the Kaja error / stale states** |
| Test tab sheets that host the diet/rhythm settings | `-previewTestadatok page` + `-tdSheet diet` (Testadatok/TestadatokPage.swift:171) |

---

## 9. Accessibility worth keeping

* Dial group: `accessibilityElement(.combine)` + `.isButton` + hint „Megnyitja, miből áll a pontszám"; `VKDialRing(accessibilityName:"Kaja-pontszám")`.
* Week strip day labels: „\(letter) \(n), pontszám X / zárva / nincs pontszám" + `.isSelected`; chart on score page labelled per day („H: 72 pont").
* Every goal/factor/meal row combines children; factor points read „nincs adat" when missing; decorative art `accessibilityHidden(true)` (cutlery, drawn icons, net-scale, factor bar).
* Meal cards: „HH:mm, name, N kilokalória, pontszám S"; glucose markers: „name, HH:mm, vércukorhatás: word"; curve container labelled „Becsült vércukorhatás a nap során, étkezésenként".
* Timeline „+" per hour: „Étkezés rögzítése N órára" (34 pt hit area around a 24 pt glyph); search page row has a separate „+" button (44 pt) „name rögzítése".
* Search page: mode/filter chips `.isSelected`, search field label „Keresés", clear button „Törlés".
* Goal editor: header trait, „Új cél, unit", „X célját átírom".
* Job cards: `accessibilityElement(.contain)`; progress „Boop elemzi az étkezést"; still line under Reduce Motion (`KajaJobProgress`); `VKMiniScore`.
* Reduce Motion: page transition `anim`, dial/skeleton shimmer, `VKMotion.reveal`; Meal moment shows end state immediately.
* `VKCalendarButton`/`VKRoundButton` `.dynamicTypeSize(...xxLarge)`; meal moment `…accessibility1`; `MealDetailPage` stacks ingredient rows at accessibility sizes; check largest Dynamic Type on `KVFactorRow` (uses `.lineLimit(1).minimumScaleFactor(0.75)`, `fixedSize` on the points) and `KVDayGrid` (fixed 58 pt hour rows with overlaid meal cards positioned by `y(hour)` — **does not scale with Dynamic Type, cards can overlap at big sizes; a redesign should keep or fix this consciously**).
* Kit rule (docs/features/boop-ios.md 2026-12-12, mezo-r36n9.405): new pages use `VKPageHead` + `vkPageBar` + `VKSkeleton` + `VKButton` + `vkSheetStyle`; never emoji, never „Mezo" in a visible string; Hungarian only.

---

## 10. Traps

1. **Orphaned Étel features** (§4 "dead"): water counter, supplement list editing, sensitivities, kímélő/skip, recipe list + import + „Ezt főztem", Kamra shelf + add routes, Hét trends, plan windows with „+" per slot, drinks list, diet/rhythm only via Testadatok. A tab promotion is the moment to decide where each lives; do not assume "Kaja already has them".
2. **Two data sources for one day.** Cards come from `KajaStore` (`KajaDay`); meal/recipe/pantry pages come from `EtelStore.day` (`FoodDay`) loaded *separately* (`loadDay` + `loadWords`) — `openMeal` toasts „Ezt az étkezést még töltöm…" if the FoodDay has not arrived. A new view layer must keep `select`/`reload` loading both and keep passing `etel` into the detail pages.
3. **`@State` stores live in the page view.** `KajaRoot` creates `KajaStore`, `EtelStore`, `MealUndo`, `MealMomentModel`, `MealJobWatcher` itself. In a tab they persist; if hoisted to the shell, keep `moment.hostStore = etel`, `moment.onToast/onClear/onRefresh`, `undo.onToast/onClear/onCommitted` wiring (:197-206) — without `moment.hostStore` „Részletek" deletes cannot update the day.
4. **Two meal-moment presenters.** The shell owns one (`ShellView.swift:154`, for the global „+") and `KajaRoot` has its own; both use `MealMomentGate`. Keep exactly one composer per surface (`moment.opened()` in `.onAppear`, `surfaceClosed()` in `onDismiss`).
5. **Refresh triggers to keep/add**: pull-to-refresh, composer `onDismiss`, `moment.onRefresh`, `undo.onCommitted`, goal save (`store.applied` → refresh), `scenePhase .active` (flush + refreshJobs — **not** the day), `select(_)`. **Missing today** and needed for a tab: `ritmus.shellMealTick` (meal saved from global „+"), `ritmus.mealDraftsTick`, re-select of the tab, midnight rollover (`today` is computed live, `store.date` is not advanced).
6. **Job watcher**: `watchJobs()` is a `while !Task.isCancelled` loop in a `.task` — push-and-pop of the page cancels it (and the `KajaReadyDrawer` offer logic with `offeredKey`), tab-mounted it never stops (battery, 2 s polling off-screen). The same loop is re-attached on every sub-page (`KajaSubPageChrome.task { watch() }`), so a `.waiting` capture keeps being observed while the user is deep in sub-pages. The notification route `"kaja"` (BedtimeReminder.swift:202) must land on the new tab.
7. **Look environment**: everything presented from Kaja is wrapped in `\.nkRoomLook = EtelLook.kaja` (grey Világos ground, lime accent, tinted per-meal cards allowed — „Étel is the one exception", decision #187) and sheets use `.presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.kaja) }` + `presentationCornerRadius(34)` + `.presentationDetents([.large])` + drag indicator. `MealComposerSheet(look:)` defaults to `EtelLook.room` (teal) — forgetting `look:` changes the composer's colours (`tint` switches on `look.card?.shine`). `MealDetailPage` crumb text and composer look also key off `look.card?.shine == true`.
8. **Presentation rules** (docs/features/boop-ios.md §9): page-level sheets read their item binding in the page body (`Binding(get:{[c = composer]in c} …)` patterns in EtelRoom); pushed pages never as presentations; the page that is a cover (`MealMomentDetail` fullScreenCover) keeps its own toast and sheets; shell sheets/covers must stay free to present — Kaja pushes everything.
9. **Sub-page back stack** is item-based `navigationDestination` inside `KajaRoot` mixed with the shell's value-based `path`; `.onChange(of: sub == nil && factor == nil)` clears `subMeal/subRecipe/subPantry`; `lastFactor` keeps content during the pop animation; meal opened from a sub-page uses `subMeal`, from the main page `detailMeal`. A search→recipe→„Megeszem" chain pops then re-presents with 450 ms sleeps (`Task.sleep(.milliseconds(450))` in :35, :100-ish, :367) because two pushes in a row race; keep those delays or re-engineer.
10. **`start` deep link** consumed after 450 ms and only when `!HiddenAreas.isHidden(.menu)` and `evad != nil`; `week` destination environment needs `.environment(evad)` explicitly.
11. **Job cards are not day-scoped** and are above the small cards; a redesigned hero must still make a `.ready`/`.failed`/offline capture visible regardless of the selected day.
12. **Goals editing is off with the Rutin** (`RutinFeature.enabled` → text only); `KVGoalEditor` multiplies by 1000 for water (`unit == "l"`), so unit handling lives in `KVGoal.init` (ml→l) and the editor — keep both.
13. **Numeric edge cases**: `KVMacroCard.col` divides by `goal` (0 → inf), `max(total,1)` guards %; `KVNetEnergyCard` falls back to `eaten − burned` when `net == nil`; `KVModel.kcalGoal` is `Int(goal("kcal")?.target ?? 0)`; `KVGoal.met` null when no value; water stored ml, shown l (comma decimals via custom `fmt`).
14. **Glucose card title is hard-coded „ma"** and the day-grid/glucose canvas use fixed 6–23 h ranges; meals outside (night) are clamped to the ends (`KVDayGrid.y`).
15. **Hidden-areas guard**: `HiddenAreas.hidden` still contains penz/level/evad/energia/forma/kapacitas/emlekeztetok; `.menu` is live. `shellPlace(for:)` returns nil for hidden destinations; the new tab must register there.
16. **Ma coupling**: Ma's Kaja slide (`MaKajaSlide`) reads `Brief.day` (`kcalSoFar/kcalTarget/proteinG/carbsG/fatG` from the morning brief, not from `KajaDay`) and the score from its own `food.kajaDay(on: Date(), week:false)` (`MaPage.loadFood`, :132; refreshed on `mealDraftsTick`); it is hidden for past days (`kajaPoints: pastDay == nil ? kaja?.score : nil`) and shows slides `[kaja, sport]` only when `today == false`. Tapping it is the only door from Ma to food (`onKaja`); the Ma Idővonal meal rows (`MaCards.swift:23-115`, from `brief.day.meals`) are not buttons. Napló also reads `kajaDay(on:when, week:false)` (`Naplo/NaploPage.swift:158`).
17. **Tab-bar hiding**: pushed Kaja sub-pages call `vkPage()` (hides tab bar + system nav bar and adds `VKSwipeBack`); the tab root must show the bar (do not apply `vkPage()` to the root), and the „Kérdezd Boopot" accessory is shown only while `paths[tab]` is empty.
18. **Preview transport coverage**: Kaja states beyond "full" and "empty" (error, stale, offline-with-no-cache) have no fixtures; add a flag if the redesign needs them reviewed.

---

## Appendix A — Etel/ file → role (46 files, ~14.7 k lines)

Composer.swift 1424 (composer sheet, `MealComposerModel`, `MealStart`, `MealTimeRow`, `MealScanView`) · EtelRoom.swift 1442 (`EtelStore`, `foodClient` env key, `SupplementTickHub`, sheet enums, `EtelRoom` = legacy 4-tab room) · EtelHet.swift 763 (Hét tab + builders + `HetDaySheet`) · RecipeImport.swift 755 (import model + sheet, review row builders) · EtelMa.swift 753 (legacy Ma tab, `PendingCardAction`) · EtelLogic.swift 642 (pure builders: verdicts, windows, titles, `huInt`, `etelSlotLabel`) · EtelReceptek.swift 544 (Receptek tab + recipe list builders) · RecipeReviewBody.swift 499 (`ReviewBody`, steppers, buttons) · EtelKamra.swift 452 (Kamra tab, `PantryAddRoute`, shelf builders) · RecipeDetail.swift 433 · PantryAdd.swift 416 · EtelMenu.swift 384 · EtelList.swift 351 · EtelFaces.swift 348 (`EtelScoreRing/Pill/MacroTiles/NovaScale/AllergenRows/Medallion/SearchField/FilterChips`) · BarcodeScanner.swift 344 · SensitivitySettings.swift 298 · ScoreDimensionDetail.swift 284 · DietSettings.swift 280 · RecipeScoreCard.swift 273 · PantryItemDetail.swift 265 · GlucoseViews.swift 248 · CookedCapture.swift 248 · MealMomentSheet.swift 223 · SupplementGroups.swift 219 · MealDetailPage.swift 217 · MealMoment.swift 216 · ScoreBlocks.swift 211 · SkipSheet.swift 183 · ServingConfirm.swift 174 · EtelLook.swift 172 (`EtelLook.room/.kaja`, `EtelTone`, `EtelGround`) · MealMomentDetail.swift 135 (`MealUndo`) · RecipeScoreLogic.swift 130 · RhythmSettings.swift 125 · EtelSettingsKit.swift 122 · PendingMeals.swift 113 · ReviewOtherPicker.swift 102 · MealJobWatcher.swift 98 · EtelArt.swift 92 · PhotoCapture.swift 88 · DimensionSheet.swift 71 · DraftSwapSheet.swift 65 · MealScoreLogic.swift 54 · MealCard.swift 50 (`DimensionGrid`, unreferenced) · EtelPalette.swift 42 · EtelMarks.swift 158 · SupplementGroups.swift.

## Appendix B — Ma tab nutrition summary (how it links)

`Ma/MaNapCarousel.swift:5` „A mai napod": `VKSceneCarousel` of `MaKajaSlide` (private, :62: drawn food image `kaja-meal-main`, label „KAJA", pill „\(points) pont" when the score exists, big „kcalSoFar / kcalTarget kcal", three `VKMacroChip` + `MaMacroBar` for protein/carbs/fat), sport and health slides. Data: `brief.day` (`Brief`, morning store) + `kajaPoints` from `MaPage.kaja?.score`. Tap → `onKaja` → `onRoom(RoomEntry(.fuel))` → push of `KajaRoot`. A11y: label „Kaja: X a Y kilokalóriából. Fehérje …. N pont", hint „Megnyitja a Kaja oldalt". Past day: no points, no sport/health third slide. Ma also shows the day's Idővonal with meal rows (`MaCards.swift`), non-interactive, and a `ScoreDetail` etc. unrelated to food. Two more places bring food into Ma: legacy `Nap/MaPhases.swift:77 etelStations` and `MaWall` (`etel-supplements`, `etelMenu`) — part of the old Nap wall, not the Világos Ma.
