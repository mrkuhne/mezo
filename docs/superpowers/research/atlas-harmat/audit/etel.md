# Audit — the food page ("Kaja", becoming "Étel" main tab)

Read-only audit of `ios/Boop` (target Boop; `ios/Rpg*` is a parallel older target with same-named files, NOT audited).
Paths are relative to `ios/`. Anchors `file:line` are in the worktree at the time of the audit. "UNVERIFIED" = not confirmed in code/at runtime.

Big picture: the page is **`KajaRoot`** (state/wiring, `Boop/Kaja/KajaPage.swift:10`) hosting the pure view **`KajaPage`** (`:462`), which only
takes a `KVModel` (view model of one `KajaDay`) + closures. Everything reachable from it is either a Kaja sub-page (`KajaSubpages.swift`) or an
existing Étel page/sheet (`Boop/Etel/*`). The old Étel *room* (`EtelRoom`, tabs Ma/Receptek/Kamra/Hét) is **no longer reachable from the shell**
(see §10) — several of its features (plan windows, skip, water/supplement list, rhythm/sensitivity settings, recipe import/workshop) have no door from Kaja.

---------------------------------------------------------------------------------------------------------------------------------------------

## 1. Entry & wiring

### 1.1 Construction
- `Boop/Shell/VilagosShell.swift:127-131` `roomPage(entry)`: `if entry.hue == .fuel { KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:))) }`.
  Pushed as `ShellPage.room(RoomEntry)` (`VilagosShell.swift:227`) on the **visible tab's own NavigationStack** (`paths[tab]`, `:19`), wrapped in
  `shellPage(p).tint(nil).vkZoomPage(p).vkPage()` (`:52`) + `.environment(\.nkFloatingPlus, true)` + `VKFloatingPlus(raised: true){ openCapture() }` overlay (`:104-107`).
  `vkPage()` (`BoopDesign/Vilagos/VKTransition.swift:39`) hides the tab bar for pushed pages and gives the swipe-back / zoom transition. **As a main tab this wrapper disappears**: `onClose`, the page's own back button (`.vkPageBar(onBack:)`, `KajaPage:511`) and `vkPage()` become irrelevant.
- `RoomEntry` (`Boop/Shell/BoopDestination.swift:5`): `struct RoomEntry: Hashable { let hue: Hue; var tab: String?; var sub: String? ; init(_ hue: Hue, tab: String? = nil, sub: String? = nil) }`. Food = `Hue.fuel`.
- Callers that push the food page (all become "select the Étel tab"):
  - Ma carousel Kaja slide: `Boop/Ma/MaPage.swift:263-264` `onKaja: { onRoom(RoomEntry(.fuel)) }` → shell `onRoom: { open(.room($0, over: nil)) }` (`VilagosShell.swift:79`). Zoom source id `ShellPage.room(RoomEntry(.fuel))` (`MaNapCarousel.swift:29`) — the card "zooms" into the page.
  - Chat card screens `openScreen` (`VilagosShell.swift:140-155`): `"etel"` → `RoomEntry(.fuel)`, `"lista"` → `RoomEntry(.fuel, sub: "list")`, `"menu"` → `RoomEntry(.fuel, sub: "menu")`.
  - Notification tap for a ready meal job: `Nap/BedtimeReminder.swift:202` `RitmusRouter.shared.go(.room(RoomEntry(.fuel)))` (route string `MealJobWatcher.notificationRoute = "kaja"`, `Etel/MealJobWatcher.swift:16`).
  - Habit log link `Szokasok/SzokasokKit.swift:23` (`.breakfast` → `RoomEntry(.fuel)`); reminder presentation hue only (`Emlekeztetok/ReminderPresentation.swift:165`, `ReminderEditSheet.swift:144`) — UNVERIFIED whether they route.
  - Global "+" `.area(hue)` pick → `router.go(.room(RoomEntry(hue)))` (`Shell/ShellView.swift:81`).
  - DEBUG: `-previewRoom etel [-previewRoomSub menu|list]` (`VilagosShell.swift:215-218`).
  - `ShellPlace`/`shellPlace(for:)` (`Shell/HiddenAreas.swift:~60`) filters hidden areas; `.fuel` is not hidden.

### 1.2 `KajaRoot` parameters
```swift
struct KajaRoot: View {                       // KajaPage.swift:10
    let onClose: () -> Void                   // pop the pushed page (back button of KajaPage / KajaEmptyState)
    var start: Week?                          // sub-route: .menu | .list → pushed automatically 450 ms after appear (only when `evad != nil` and menu not hidden) :119-125
    enum Sub: String, Identifiable { case score, search, goals }   // :48 pushed sub-pages
    enum Week: String, Identifiable, Hashable { case menu, list }  // :50 weekly menu / shopping list (mezo-r36n9.417); raw values = RoomEntry.sub strings "menu"/"list"
}
```
`KajaPage` (pure view) init — everything a new look must supply (`:462-477`):
```swift
KajaPage(model: KVModel, stale: Bool, onClose: () -> Void, onPick: (String /*yyyy-MM-dd*/) -> Void, onCalendar: () -> Void,
         onOpen: (KajaRoot.Sub) -> Void, onMeal: (UUID) -> Void, onFactor: (KVFactor) -> Void, onAdd: (Int /*hour*/) -> Void,
         pending: [PendingDraft] = [], online: Bool = true, onCard: (PendingCardAction, PendingDraft) -> Void,
         menu: EvadMenuStore? = nil, onWeek: (KajaRoot.Week) -> Void)
```
Wired in `KajaRoot.page` (`:216-235`): `.refreshable { await reload() }` is attached there (pull-to-refresh exists on Kaja, `:230`).

### 1.3 Environment / state it needs (type · defined · injected)
| What | Type | Defined | Injected |
|---|---|---|---|
| `\.foodClient` | `FoodClient?` (nil before sign-in) | `Etel/EtelRoom.swift:13` | `Boop/RootView.swift:106`; preview: `RootView.swift:196` `FoodClient(client: preview, photos:)` |
| `\.serverCache` | `ServerCache?` | `Edzes/EdzesStore.swift:19` | `RootView.swift:109` |
| `RitmusEnvironment` (`ritmus`) | `@Observable` class; used: `.food` (`FoodOutbox`), `.online`, `.mealDraftsTick`, `.shellMealTick` | `Ritmus/RitmusEnvironment.swift:13,17,45,218-223` | `RootView.swift:105` |
| `EvadStore` (`evad`) | season/menu store; used: `.loading`, `.overview`, `.load()`, `.menu: EvadMenuStore` | `BoopCore/Evad`, injected `RootView.swift:251` | env; must also be re-injected into the menu/list pages: `.environment(evad)` (`KajaPage.swift:115`) |
| `\.openCapture` | `@MainActor @Sendable () -> Void` — opens the shell's "+" panel | `Boop/Capture/CaptureSheet.swift:44` | `Shell/ShellView.swift:157` |
| `\.scenePhase`, `\.accessibilityReduceMotion` | system | | |
| `\.nkRoomLook` | `NKRoomLook` | `BoopDesign/Napkelte/RoomLook.swift:15` | set by KajaRoot to `EtelLook.kaja` on every Étel page/sheet it opens (`:116,158,172`, `KajaItemPages`) |

`@State` owned by `KajaRoot` (`:18-52`): `store: KajaStore?`, `etel = EtelStore()`, `undo = MealUndo()`, `moment = MealMomentModel()`, `watcher = MealJobWatcher()`,
`sub`, `factor`/`lastFactor`, `factorDays/factorWeek/factorMeals` (7–63 day factor timeline cache), `detailMeal`, `composer: MealStart?`, `recipePage: KajaRecipeRef?`,
`pantryPage: KajaPantryRef?`, `subMeal/subRecipe/subPantry` (same pages opened *from a sub-page*, so back returns to it), `kamraSheet: KamraSheet?`, `calendarOpen`, `toast`, `week`, `started`.
A new Étel tab must own (or share) exactly these; `etel` (EtelStore) is also used by Ma (`MaPage:43`) and Napló as separate instances.

---------------------------------------------------------------------------------------------------------------------------------------------

## 2. Data sources

### 2.1 `KajaStore` — the page's single read (`BoopKit/Sources/BoopCore/Etel/KajaStore.swift:7`)
```swift
@Observable @MainActor public final class KajaStore {
  public private(set) var day: KajaDay?; date: String; stale: Bool; loading: Bool; problem: FoodFetchError?
  public init(cache: ServerCache?, fetch: @escaping @MainActor (String) async throws -> KajaDay)
  public func load(date: String) async      // cache first (maxAge 7 d → stale = true), then server; failure keeps cached day and sets stale; no cache → problem
  public func select(date: String) async    // = load(date:)
  public func refresh() async               // = load(date: date)
  public func applied(_ goal: KajaGoal) async   // patch goal in place, then refresh
}
```
Created once in `KajaRoot .task` (`:199-213`): `KajaStore(cache: cache) { try await food.kajaDay($0) }`; then `s.load(date: today)`, `etel.loadDay(food:now:)`, `etel.loadWords(food:)`.
`today` = `ymd(Date())` in `food.calendar` (`:55-60`). Endpoint key `"kaja"`.
**Trap:** `load(date:)` sets `day = nil` when the date changes (`KajaStore:34`) → the page shows the full-page skeleton (no header/week strip) until the cache or server answers (§4).

### 2.2 `KajaDay` (server aggregate, `BoopCore/Etel/KajaModels.swift:6-80`), fetched by `FoodClient.kajaDay(_ date:String, week: Bool = true)` / `kajaDay(on: Date, week:)` (`KajaClient.swift`)
```swift
struct KajaDay { date: String; locked: Bool; kcalToUnlock: Int; score: Int?; quality: Quality?{word:String, fraction:Double}; glucose: Glucose?{word:String, spikes:Int}
  energy: Energy{eatenKcal:Int, activeKcal:Int?, netKcal:Int?}; macros: Macros{p,c,f,targetP,targetC,targetF: Int}
  goals:[KajaGoal]; contributors:[KajaContributor]; meals:[KajaMeal]; week:[WeekDay{date:String, score:Int?, locked:Bool}]
  func goal(_ key:String)->KajaGoal?; func meal(_ id:UUID)->KajaMeal? }
KajaGoal { key; group: .energy|.target|.limit; unit; value: Double?; target; autoTarget; own: Bool; weekAvg: Double? }
KajaContributor { key; sign: Int(+1/-1); points: Double; max: Double; valueText: String; mealIds:[UUID] }
KajaMeal { id: UUID; at: Date?; name; slot: String; kcal,p,c,f: Int; score: Int?; glucoseBand: GlucoseLevel?(.low/.mid/.high); hasPhoto: Bool }
```
`week:false` leaves the week empty (used by Ma `MaPage:134` and Napló `NaploPage:158` for score-only reads).
Score is "locked" until 40 % of the daily kcal goal is logged (copy at `KajaSubpages:116`; `kcalToUnlock` = kcal still needed).

### 2.3 `KVModel` — view model (`Boop/Kaja/KajaViewModel.swift:182`), built in `KajaRoot.model` (`:66`): `KVModel(day, today: String, now: Date, calendar: Calendar)`
Fields (units): `date`(yyyy-MM-dd) `isToday` `locked` `score: Int?`(0–100) `kcalToUnlock` `eaten`(kcal) `kcalGoal`(kcal = goal("kcal").target) `burned: Int?`(active kcal) `net: Int?`(kcal)
`fat/carbs/protein: Double`(g) + `*Goal`(g) · `qualityWord: String?` `qualityFraction: Double`(0–1) · `glucoseWord: String?` `spikes: Int` · `meals:[KVMeal]` (sorted by hour) ·
`factors:[KVFactor]` · `goalsEnergy/goalsTarget/goalsLimit:[KVGoal]` · `week:[KajaDay.WeekDay]` · `nowHour: Double?` (today only, 7.5 = 07:30).
Computed: `goalsMet:(Int,Int)` (met of known; target met = value ≥ 0.9·goal, limit met = value ≤ goal, `KVGoal.met` `:148`), `dayWord:String?` (≥80 "kiváló nap", ≥65 "jó nap", ≥45 "közepes nap", else "gyenge nap"; nil when locked/no score), `summary:String` (best + worst factor sentence, `:249`). `static func time(_ h:Double)->String` "HH:mm". Global `kajaSentence(_:)` (capitalise first letter).
- `KVMeal` (`:154`): `id, hour, name, kcal, p, c, f, icon (SF symbol by slot: breakfast cup.and.saucer.fill / snack takeoutbag… / drink mug.fill / else fork.knife), glucose: GlucoseLevel?, score: Int?`. No photo field (photos come from `EtelStore`).
- `KVFactor` (`:12`): `key, icon(SF), name(HU), points(signed: sign*points), max, note(=valueText), mealIds, isLimit, hasData`; `hue: Color` per key; `static let order` (23 keys), `static func all(_ sent:[KVFactor])->[KVFactor]` (sent ones sorted by |points|, then every unsent key as `KVFactor(missing:)` — "legyenek ott mindig"), `static let table` key→(name, glyph, isLimit). `VKGlossIcon(..., art: factor.key)` loads drawn art by key.
- `KVGoal` (`:114`): water is converted ml→**litres** (`unit "l"`), `value/goal/auto/weekAvg` scaled; `name` from `KVGoal.names`; `kind .target|.limit`; `own` (user-set target). `art` (drawn icon name) in `KajaMacro.swift:13`.

### 2.4 `EtelStore` (`Boop/Etel/EtelRoom.swift:35`, `@MainActor @Observable`, one instance owned by KajaRoot) — what Kaja uses
- Reads: `loadDay(food:now:)` (`:~125`, day only) and `loadWords(food:)` (coach words + meal photos + recipe pictures) — called on first load, on `select`, on `reload()`. (`load(food:now:extras:)` — the full plan/supplement read — is **not** called by Kaja.)
- Properties used: `day: FoodDay?` (`FoodDay{date,targets,consumed,meals:[Meal],fuelMode,recoveryCategory,recoveryDay,skippedKcal}`, `FoodModels.swift:255`) — **the meal tap resolves a `KajaMeal.id` through `etel.day.meals`** (`openMeal`, `KajaPage:322`); `pending:[PendingDraft]`, `pendingPhotos`, `profile: SensitivityProfile?`, `recipes`, `shelf`, `coach`, `photos`.
- Methods used by Kaja: `refreshPending(_ box: FoodOutbox?) async` (`:742`), `saveCard(_ card: PendingDraft, box: FoodOutbox) async -> MealSaveOutcome` (`:753`), `loadRecipes(food:)` (`:648`), `picture(of: Meal)->UIImage?` (`:351`; menu variant `picture(of: EvadMenuMeal)` `:360`), `shelfAdded/shelfReplaced(_ row: PantryRow)` (`:565-570`), `removeLocally/undoDelete/commitDelete` (via `MealUndo`).
- Meal photo = `store.picture(of:)` (row size) / `store.large(store.largeKey(of:))` (page size, `loadLarge(_:food:)`), recipe photo borrowed when a meal is exactly one recipe.

### 2.5 Other models/stores
- `MealUndo` (`Etel/MealMomentDetail.swift:58`): `delete(_ m: Meal, title: String, in store: EtelStore)`, `undo()`, `action(for toast:String?)->String?` ("Visszavonás" while pending), callbacks `onToast/onClear/onCommitted`; 6 s deferred server delete (`MealUndo.seconds`). Wired in `.task` (`KajaPage:199-213`): `undo.onCommitted = { await reload() }`.
- `MealMomentModel` (`Etel/MealMoment.swift:83`): `opened()`, `willClose()`, `composerDone(_ saved: MealSaved?, current: Bool)`, `surfaceClosed()`, `arrive(_:)`; `hostStore`, `onToast`, `onClear`, `onRefresh`. Presented via `.mealMoment(moment)` modifier (`:176`) — reward sheet (`MealMomentSheet`) then optional full-screen `MealMomentDetail`.
- `MealJobWatcher` (`Etel/MealJobWatcher.swift:10`): `offer: PendingDraft?` (drawer), `observe(_ cards:)`, `static anyWaiting(_:)`, `finishInBackground(box:)`, `notifyReady`.
- `FoodOutbox` (`BoopCore/Etel/FoodOutbox.swift`, = `ritmus.food`): `pendingDrafts()`, `retry(_ id)`, `discard(_ id)`, `flush()`, `retryPhoto(_ id, attacher:) -> Bool`, `photoData(_ ref)`, `finishSave(_:meal:)`.
- `PendingDraft` (`BoopCore/Etel/MealDraft.swift:43`): `id, capturedAt, date, text?, barcode?, photoRef?, state: .waiting | .failed(String) | .ready(MealDraft) | .photoWaiting(mealId:), kind: .meal|.drink, hasPhoto`. `enum PendingCardAction { case save, edit, retry, discard, retryPhoto }` (`Etel/EtelMa.swift:675`).
- `EvadMenuStore` (`BoopCore/Evad/EvadMenuStore.swift`): `week: EvadMenuWeek?` (`.status` "seeding"/"none"/"proposed"/else approved, `.weekStart`, `.days[].meals`), `list: EvadShoppingList?` (`items[].removed/.checked`), `menuProblem`, `showsNextWeek`, `loadMenu()`, `loadList()`.
- Glucose helper: `glucoseDayCurve(meals:[(at:Double,band:GlucoseLevel?)], from:to:step:) -> [Double?]` (`BoopCore/Etel/GlucoseDayCurve.swift:20`).
- `FoodClient` methods Kaja calls directly: `kajaDay`, `setKajaGoal(_ key:String,_ value:Double?, date:String?) async throws -> KajaGoal` (value in server units — ml for water, `nil` = back to auto), `pantry(query:)`, `recipes()`, `usuals()`.

### 2.6 When loading happens
- First appear `.task` (`:199`): `store.load(today)` → `etel.loadDay(now: Date())` → `etel.loadWords` (sequential; only if `store == nil && food != nil`).
- Day pick/calendar → `select(d)` (`:244`): `store.select` then `etel.loadDay(now: noon of d)` + `loadWords`.
- `reload()` (`:305`): `store.refresh()` + `etel.loadDay` + `loadWords`. Triggered by pull-to-refresh, composer sheet `onDismiss`/save, meal edit/delete commit (`onChanged`), recipe logged, pantry "eat", card save, moment `onRefresh`, scene `.active` only refreshes jobs (not the day).
- Job polling `.task { watchJobs() }` (`:190,274`): every 2 s while any card is `.waiting`, else every 15 s → `etel.refreshPending(ritmus?.food)` + `watcher.observe`. Sub-pages re-attach the same loop via `KajaSubPageChrome` (`:382`).
- Scene `.background` → `watcher.finishInBackground(box:)`; `.active` → `box.flush()` + refresh jobs (`:191-198`).
- Weekly menu: `.task(id: evad == nil)` (`:119`) waits for `evad.loading` to end then `evad.load()`; `.task(id: evad?.overview == nil)` (`:130`) loads `evad.menu.loadMenu()/loadList()`. Both skipped when `HiddenAreas.isHidden(.menu)` (currently NOT hidden: `Shell/HiddenAreas.swift:15`).
- Factor 7-day timeline: `loadFactorWeek(count: 14)` on tapping a factor (`:251`): per missing day `food.kajaDay(s, week: false)` in a task group (max 63 days).

---------------------------------------------------------------------------------------------------------------------------------------------

## 3. Content inventory of the main page (`KajaPage`, top → bottom)

Container: `ScrollView` → `VStack(spacing: VK.gap)`; bottom padding 120; `.background(VK.ground)`; nav = `.vkPageBar(onBack: onClose) { VKCalendarButton(action: onCalendar) }` (`KajaPage:511`) — calendar glass circle in the top-left/trailing bar.

### 3.1 Hero (`KVHero`, `:517`) on `VKHeroPanel(tone: .kaja)`
1. `VKPageHead("Kaja", line: dateLine)` — `dateLine` = (`"Ma · "` if today) + Hungarian `"MMMM d., EEEE"` of `model.date`.
2. **Week strip** `VKWeekStrip(days:hue:.kaja,onPick:)` (only `if !days.isEmpty`): 7 days from `model.week` (Mon–Sun; letters H K Sze Cs P Szo V); number = day of month; mark `.ring(score/100)` when day has score else `.none`; `isToday` only when shown day is today; `isSelected = d.date == model.date`. Tap → `onPick(date)` → `select`. VoiceOver label `"<letter> <n>, pontszám <s>"` / `"zárva"` / `"nincs pontszám"`.
3. If `stale`: caption `Label("Nincs net — a legutóbb mentett állapot", wifi.slash)`.
4. **Dial**: `HStack{ KVFork(); VKDialRing(value: score, word: dayWord, hue:.kaja, state: locked ? .locked : (score==nil ? .nodata : .normal), size:168, accessibilityName:"Kaja-pontszám"); KVKnife() }` (drawn cutlery, `KajaCutlery.swift`). Whole HStack is one button (`.onTapGesture` → `onScore` → `onOpen(.score)`), a11y: combined, `.isButton`, hint "Megnyitja, miből áll a pontszám".
5. **Sentence under dial** (priority): locked+today → "Rögzíts még **N kcal**-t a mai pontszámhoz." (N = `kcalToUnlock`); locked+past → "Kevés rögzítés ezen a napon."; score present → `model.summary` ("Legtöbbet ad: x. Legtöbbet von le: y." / "…Semmi nem húzza le." / "Ehhez a naphoz még kevés az adat."); else today "Még nem rögzítettél ma." / past "Erre a napra nincs rögzítés."

### 3.2 Job cards (`KajaJobCards`, `KajaJobCards.swift:10`) — only `if !pending.isEmpty`
One card per `PendingDraft`: header icon+label+capture time (`HH:mm`), title `kajaJobTitle(card)` (ready → `draftTitle(draft)`; else typed text; else "Fotó az étkezésről"/"Étkezés"), line `kajaJobLine(card, online:)`. States:
- `.waiting`: label "Boop elemzi" (online, icon sparkles, `KajaJobProgress` moving line, still under Reduce Motion) or "A telefonon van" (offline, wifi.slash); line "Szólok, ha kész — addig mehetsz tovább." / "Nincs net — a telefonon van, elküldöm, amint lesz."
- `.ready(draft)`: "Kész · jóváhagyásra vár"; line `kajaReadySummary` ("6 tétel · 512 kcal · egynél nem vagyok biztos"); buttons **Megnézem** (`.edit`) / **Elvetem** (`.discard`).
- `.failed(why)`: "Nem sikerült", line = `why`; **Újra** (`.retry`) / **Elvetem**.
- `.photoWaiting`: "A fotó még a telefonon van"; **Fotó feltöltése** (`.retryPhoto`).
- Discard asks first: `confirmationDialog "Biztosan elveted? A kártya és a fotó véglegesen törlődik."` (Elvetem destructive / Mégsem).
Actions → `KajaRoot.cardAction` (`:288`): `.edit` → `composer = MealStart(entrance: .pick, card: card)`; `.retry` → `box.retry` + refresh + `box.flush()` + refresh; `.discard` → `box.discard`; `.save` → `etel.saveCard(card, box:)` then `moment.composerDone(saved, current: true)`, refresh jobs, `reload()` (**no `.save` button is rendered on this page** — only edit/retry/discard/retryPhoto; save happens inside the composer after "Megnézem"); `.retryPhoto` → `box.retryPhoto(card.id, attacher: food)` toast "A fotó felment" / "A fotót most nem tudom feltölteni".

### 3.3 Two small cards (`KVSmallCards`, `:593`) — side by side, `VKGlassCard(padding:14)`
- **Minőség**: icon `rosette`; value = `qualityWord` capitalised (nil when locked → "–" + "zárva", or no data → "–" + "nincs adat"); `VKTickBar(fraction: qualityFraction, count:22)`; sub = "`N` pozitív tényező" (N = factors with points > 0).
- **Vércukorhatás**: icon `waveform.path.ecg`; value = `glucoseWord` capitalised; bar fraction `max(0.05, 1 - spikes/3)`; sub "nem volt nagy kiugrás" (spikes 0) / "`N` várható kiugrás".
No tap (a11y combined).

### 3.4 Search door (`KVSearchButton`, `:625`) — always
Row "Receptek, ételek, kamra" / "Keress, és egy érintéssel rögzítsd"; tap → `onOpen(.search)`. Hint "Megnyitja a kereső oldalt".

### 3.5 Weekly menu / list card (`KVWeekCard`, `:649`) — only if `menu != nil`
`menu` is passed only when `!HiddenAreas.isHidden(.menu) && evad?.overview != nil` (i.e. a running Rutin season exists) (`:229`). Door 1 "Heti menü" (art `kaja-edzes-calendar`) line `menuLine`: no week → "Töltöm" / "Most nem tudom betölteni" (menuProblem); status `seeding` "Válaszd ki a recepteket hozzá"; `none` "<E hét|Jövő hét> · még nincs menü"; `proposed` "… · jóváhagyásra vár"; else "… · jóváhagyva". Door 2 "Bevásárlólista" (art `kaja-veg-fruit`) only if `menu.list != nil`: "Még üres" or "`checked` / `live` a kosárban". Taps → `onWeek(.menu | .list)`.

### 3.6 Kaja-célok card (`KVGoalsCard`, `:697`) — always; whole card is a button → `onOpen(.goals)`
`VKCardHead(icon "target", title "Kaja-célok", trailing "`met` / `of` teljesült")`; three groups (uppercase caption + `KVGoalBar(compact)` rows): "Energia és makrók" (all `goalsEnergy`: kcal, protein, carbs, fat), "Érd el" (first 3 of `goalsTarget`, "+N további cél" if more), "Ne lépd túl" (all `goalsLimit`).
`KVGoalBar` (`:726`, internal, reusable): drawn icon `goal.art`, name, "saját cél" tag if `own`, "`v` / `goal` `unit`" (`v` rounded; <10 shown with 1 decimal, comma), "nincs adat" if value nil; capsule bar (limit: red when over + tick at the end; target: Kaja lime). Water in litres.

### 3.7 Makrók card (`KVMacroCard`, `:769`) — always; tint fat/protein
Title "Makrók" + segmented `g | %` toggle (`@State grams` lives in `KajaPage`, default true; **not persisted**). Three columns Zsír (`.fat`, 9 kcal/g), Szénhidrát (`.carbs`, 4), Fehérje (`.protein`, 4): `VKDots(fraction: v/goal, cols:8, rows:6)` (note: divides by goal — goal 0 → inf/NaN risk, UNVERIFIED), value "`N g`" or "`N %`" (`v*kcalPer/total*100`, total = f*9+c*4+p*4), `VKMacroIcon` + word, "cél `N` g".

### 3.8 Nettó energia card (`KVNetEnergyCard`, `:817`) — always
`net = model.net ?? eaten - (burned ?? 0)`; big `VKNumber("\(net)", unit:"kcal")`; caption "Nettó energia" or "Evett energia (nincs mozgásadat)" when `burned == nil`; right: "égetett" (bolt art `burnedEnergyArt = "kaja-edzes-bolt"`, value or "–") and "evett" (kcal art, `eaten`). `KVNetScale(net)` (gradient scale −1500…+1500 with a knob, a11y hidden) only when `burned != nil || eaten > 0`.

### 3.9 Glucose day curve (`KVGlucoseCard`, `:884`) — only `if !model.meals.isEmpty`
Head "Vércukorhatás ma" (**literal "ma" even on past days**) + "becsült" badge; `KVGlucoseCurve(meals:from:6,to:23,now: model.nowHour ?? 23,onMeal:)` 120 pt tall: curve from `glucoseDayCurve` per meal band (gaps break the line), one 30 pt tappable marker per meal (colour by band; tap → `onMeal(id)`; label "<name>, HH:mm, vércukorhatás: <word|nincs adat>"), "now" hairline for today, hour labels 6/10/14/18/22. Legend: "szépen simít"/"szelídebb domb"/"megdobja". Struct `KVGlucoseCurve` is `internal` and re-usable (`:910`, params `meals, from, to, now, hourLabels=true, onMeal`).

### 3.10 "Minőségi tényezők" (`VKSectionTitle` + `KVFactorList`, `:986`) — always, ALL 23 keys
`KVFactor.all(model.factors)` → one `Button` row (`KVFactorRow`, `:998`) each: `VKGlossIcon(symbol, hue, art: key)`, name, `KVFactorBar` (70×12; positive = hue fill; limit = tick at 35 % + red overflow), whole points text (`+n` green / `−n` red / `0`, "–" + a11y "nincs adat" when `!hasData`), chevron. Rows with no data are dimmed (0.5/0.35). Tap → `onFactor(f)` (KajaRoot sets `factor = f`, starts `loadFactorWeek()`). `KVFactorRow.signed` gives the decimal text used on the detail page.

### 3.11 "Idővonal" (`VKSectionTitle` + empty text + `KVDayGrid`, `:1062`)
- If no meals: line "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." (today) / "Erre a napra nincs rögzített étkezés." (past).
- `KVDayGrid`: card with rows 06:00 … 22:00 (17 rows × 58 pt). Each row: "`HH:00`", a **+ button** (`accessibilityLabel "Étkezés rögzítése \(h) órára"`) → `onAdd(h)` → `composer = MealStart(entrance: .pick, at: at(h))` where `at(hour)` = that hour on the shown day **only if in the past** (else nil = "now") (`:239`); hairline. Water-coloured "now" line for today (06–23). Meals overlaid at `y(hour)` as small cards (`mealCard`): `VKGlossIcon(m.icon)`, name, 4 `VKMacroChip` (kcal/protein/carbs/fat, icon + number), `VKMiniScore(score)` ring; tap → `onMeal(id)`; a11y label "HH:mm, name, N kilokalória, pontszám S". Meals before 06 / after 23 are clamped into the grid (`y()` clamps hour to [6, 22.5]); **two meals within the same hour overlap** (fixed absolute offset, no collision handling — UNVERIFIED visually).

### 3.12 Floating "+" 
Not in `KajaPage`: provided by the shell overlay (`VilagosShell:104-107`, `VKFloatingPlus(raised:true){ openCapture() }`) and by `KajaSubPageChrome` on sub-pages (`KajaPage:382-393`). It opens the **global capture panel** (§6.2), not `KajaRoot.composer`.

### 3.13 Not on the page (but in the old Étel room — lost from view)
No water button, no plan windows ("most: ebéd"), no supplements, no weekly (Hét) chart, no pantry/recipe tabs, no skip — see §10.

---------------------------------------------------------------------------------------------------------------------------------------------

## 4. States

| State | Where decided | What shows |
|---|---|---|
| First load / day switch with no cache | `page` (`KajaPage.swift:216-235`): `model == nil || ReviewSwitch.holdLoading` → `KajaEmptyState(problem:loading:onClose:onRetry:)` (`:396`) | skeleton shaped like the page (`KajaEmptyState.skeleton` `:422`): head "Kaja"/"Töltöm a napot", 7 bones, dial bone, 2 small cards, a wide card, goals card; `VKShimmer`, a11y "Töltöm a napot". Fades into the page (`.animation(VKMotion.reveal, value: store?.day == nil)`) |
| Failed, no cache | `store.problem != nil && !loading` | wifi.slash (offline) / exclamation icon, "Nincs net, és ez a nap még nincs elmentve." / "Most nem tudom betölteni a napot.", `VKButton("Újra")` → `reload()`; back via `vkPageBar` |
| Cached day, refresh failed/offline | `store.stale` (set when day != nil and fetch fails; also while cached shown before server answer) | page stays, caption "Nincs net — a legutóbb mentett állapot" in hero. **Also visible for ~the load time of every cached open (stale = true until fresh arrives)** |
| Empty day (today) | `KajaDay` with `locked == true`, no meals, `score nil` | dial `.locked`, "Rögzíts még N kcal-t…", small cards "–/zárva", goal bars "nincs adat", glucose card hidden, timeline helper text |
| Past day | `model.isToday == false` | no "Ma ·", no now-line/`nowHour`, copy variants (past), `+` on any hour opens at that hour (`at()`), "Vércukorhatás ma" still literal |
| Locked | `locked` | dial locked state, quality/glucose cards "–" "zárva", no summary |
| No data for a factor | `KVFactor.hasData == false` | row listed, dimmed, "–" |
| Offline + capture | `online = ritmus?.online ?? true` passed to job cards | waiting cards say "A telefonon van"; composer shows `OfflineChip` and queues the capture ("Elteszem a telefonon") |
| AI draft running / ready / failed | `etel.pending` (`PendingDraft.state`) | job cards §3.2; ready → once-per-card drawer `KajaReadyDrawer` (`.sheet(item: $watcher.offer)`, detent 330: "Kész a naplózás — megnézed?", **Megnézem** → composer on that card after 450 ms, **Később**) + local notification when backgrounded |
| Deleted meal | `MealUndo` | meal removed from `etel.day` immediately, toast "Töröltem: <title>" + action "Visszavonás" for 6 s, then server delete, then `reload()`. NB: the Kaja page's own `KajaDay` is only refreshed after commit (`onCommitted → reload`) — the timeline still shows the meal until then (KajaDay is separate from `etel.day`) |
| Feature flags | `HiddenAreas.isHidden(.menu)` (false now); `RutinFeature.enabled` (default ON; UserDefaults `rutinEnabled`) swaps goal editor "Átírom" for "A Rutinban módosítod" (`KajaSubpages:579`); `ReviewSwitch.holdLoading` (DEBUG `-holdLoading YES`) |
| Toast | `@State toast` + `.vkToast($toast, action: undo.action(for: toast)) { undo.undo() }` (`KajaPage:182`) | also used by sub-pages (`KajaSubPageChrome`) |

---------------------------------------------------------------------------------------------------------------------------------------------

## 5. Date handling
- Selected day lives in **`KajaStore.date`** (`yyyy-MM-dd`, food calendar `food?.calendar ?? .current`); there is no other selected-day state. `KajaRoot.today` recomputed on each read (`:56`) — a page left open past midnight does not roll over until something calls `select/refresh` (and `refresh` reloads the *same* date).
- Week strip = `KajaDay.week` of the loaded day (server returns Mon–Sun containing the date; each with `score`, `locked`); no swipe/paging — moving to another week is only via the calendar sheet. Future days in the strip are tappable (`select` accepts any string) — UNVERIFIED how the server answers a future date; the calendar sheet blocks them (`latest: Date()`).
- Calendar: `calendarOpen` → `.sheet { VKCalendarSheet(selected: date(store?.date ?? today), hue: .kaja, latest: Date()) { picked in calendarOpen = false; Task { await select(ymd(picked)) } }.vkSheetStyle() }` (`KajaPage:175`). `VKCalendarSheet` supports `marks:Set<String>` (dots) — not used here (no day markers beyond the strip's rings).
- A day change reloads: `KajaStore.load` (cache then server), `etel.loadDay(now: noon of day)`, `etel.loadWords` (coach words + photos); it does NOT reset sub-page state, `factorDays` (recomputed when `factorDays.last != d`), job cards (always today's queue: `etel.pending` is global, not per day).
- `date(_:)` → noon on the date (`:61`); `at(hour)` builds the "eaten at" time; "future hour → nil → now".
- Meal day assignment for new meals comes from the composer's `capturedAt` (`MealStart.at`) → `draft.date`; logging while looking at a past day with the global "+" logs **now**, not that day (only the timeline `+` passes `at`).

---------------------------------------------------------------------------------------------------------------------------------------------

## 6. Reachable routes

### 6.1 Pushed (NavigationStack destinations declared on `KajaRoot`, `:75-118`) — all from the Kaja stack, back = `.vkPageBar`
| Route | View · file:line | Inputs | Opened by |
|---|---|---|---|
| Score page | `KajaScorePage(model:onClose:onMeal:)` `KajaSubpages.swift:15` | `KVModel` | dial tap (`Sub.score`). Shows dial 130, "Így jön ki" (sum of + / − factor points, stacked colour bar), "Étkezésenként" (time, name, `VKMiniScore`, tap → meal), "A hét napjai" bar chart + week-average sentence, "Hogyan számolunk?" copy |
| Goals page | `KajaGoalsPage(model:onClose:onSet:)` `:539` → sheet `KVGoalEditor(goal:onSet:onDone:)` `:598` (`.vkSheetStyle([.medium])`) | `onSet = KajaRoot.setGoal(key, value) async -> Bool` → `food.setKajaGoal(key, value, date: store.date)` + `store.applied(g)`; failure toast "Most nem sikerült elmenteni — próbáld újra." | goals card (`Sub.goals`). Per goal: `KVGoalBar` + "Automatikus: x unit"/"Automatikusan számolva" + "Átírom" (hidden when `RutinFeature.enabled`) ; editor: decimal field (water in l ×1000), **Mentem**, **Vissza az automatikusra** (when `own`) |
| Search page | `KajaSearchPage(onClose:onLog:onOpenRecipe:onOpenPantry:)` `:317` | loads `food.recipes()/usuals()/pantry()`; `pantry(query:)` debounced 300 ms | search door (`Sub.search`). Mode pills Mind/Receptek/Szokásos/Kamra; filters Kedvencek/Magas fehérje/15 perc alatt/Van itthon; rows with macro chips; row tap = open recipe/pantry page (or log if usual), "+" = log (`onLog(MealStart)` → composer). Skeleton, empty, failed ("Most nem érem el a listákat…") states |
| Factor page | `KajaFactorPage(factor:model:days:week:dayMeals:onSwitch:onMore:onClose:onMeal:)` `:141` | `factorDays/factorWeek/factorMeals`; `KVFactorPills` (switch factor), `KVFactorWeekChart` (7+ day strip, `onMore` loads 14 more days, max 63), `KVFactorCopy.of(key,isLimit:)` (HU what/why/tips per key) | factor row tap; `Binding(isPresented: factor != nil)` (`:96`) |
| Weekly menu | `EtelMenuPage(crumb:"Kaja", close:, openRecipes:{ week=nil; sub=.search }, picture:{ etel.picture(of:$0) }, look: EtelLook.kaja)` `Etel/EtelMenu.swift:248` | env `EvadStore` | `onWeek(.menu)`; `start == .menu` |
| Shopping list | `EtelListPage(crumb:"Kaja", close:, openMenu:{ week = .menu })` `Etel/EtelList.swift:273` (sub `past`/`staples`) | env `EvadStore` | `onWeek(.list)`; `start == .list` |
| Meal detail | `MealDetailPage(store: etel, initial: Meal, label: etelSlotLabel(slot), onSaved:, onDelete:, onClose:)` `Etel/MealDetailPage.swift:9` | `BoopCore.Meal` from `etel.day.meals`; env `\.nkRoomLook = .kaja` | `onMeal(UUID)` from timeline, glucose marker, score page, factor page. `detailMeal` (from Kaja page) vs `subMeal` (from sub-page) |
| Recipe detail | `RecipeDetailPage(recipeId:store:onLogged:onClose:)` `Etel/RecipeDetail.swift:22` | `KajaRecipeRef(id)` | search row, menu |
| Pantry item | `PantryItemDetailSheet(row:store:onEat:onToast:onRefine:)` `Etel/PantryItemDetail.swift:9` (pushed page despite the name) | `PantryRow` | search row; `onEat(LookupItem)` → composer `.serving`; `onRefine(route)` → `PantryAddSheet` |
Every pushed Étel page gets `.environment(\.nkRoomLook, EtelLook.kaja).vkPage()` (`KajaItemPages`, `:343`).

### 6.2 Sheets / covers declared on `KajaRoot`
- **Meal composer** `.sheet(item: $composer)` → `MealComposerSheet(start: MealStart, look: EtelLook.kaja, onDone:)` (`Etel/Composer.swift:~535`); on dismiss `moment.surfaceClosed(); reload()`; `.onAppear { moment.opened() }`. **The main "log a meal" flow — see 6.3.**
- **Meal moment** `.mealMoment(moment)` (`MealMoment.swift:176`): after a scored (non-drink) save → `MealMomentSheet(moment:onDetails:)` (Kaja dial, five stars, verdict, 4 values; `presentationDetents [.height(content+footer)]`, `.large` at accessibility sizes) → "Részletek" → `fullScreenCover` `MealMomentDetail(meal:undo:hostStore:onSaved:onClose:)` (`Etel/MealMomentDetail.swift`). Drinks and unscored meals give a toast instead.
- **Calendar** sheet (above). **Ready drawer** `KajaReadyDrawer` (above). **Kamra sheet** `.sheet(item: $kamraSheet)` `:140`: `.refine(row, route)` / `.add(route)` → `PantryAddSheet(route:profile:replacing:onSaved:)` (`Etel/PantryAdd.swift:153`; detent `.large`, EtelGround background); `.item` is a no-op placeholder.
- Confirmation dialog for discarding a job card (in `KajaJobCards`).

### 6.3 Data-entry flows
**A. Log a meal (composer), step by step** (`Etel/Composer.swift`)
1. Entry points to `MealStart` (`:24`; `entrance: .pick|.photo|.text|.recipe|.pantry|.barcode|.usual|.serving|.drink|.edit`, plus `text, card, serving, editing, at, recipe, usual`):
   - timeline hour "+" → `MealStart(entrance:.pick, at: pastHourOrNil)` (`KajaPage:227`);
   - search page "+" / usual row → `MealStart(entrance:.recipe, recipe:)` / `.usual, usual:` / `.serving, serving:` (`KajaSubpages:360-384`) → `KajaRoot.composer`;
   - pantry detail "Eat" → `.serving` (after 450 ms); job card "Megnézem" / drawer "Megnézem" → `MealStart(entrance:.pick, card:)`; meal detail "Javítás" → `MealStart(entrance:.edit, editing: meal)` (opens in `MealDetailPage`'s own sheet);
   - **global "+"** (shell `CapturePanel`, `Capture/CaptureSheet.swift`): chips Fotó / Szöveg / Vonalkód / Recept / Kamra / Ital (`allFoodChips` `:116-120` → `.meal(entrance, text:)`) → shell-level `MealComposerSheet` (`ShellView.swift:170-180`, its own `MealMomentModel`), + doors Víz (`WaterSheet`), Kiegészítők (`SupplementsSheet`), Edzés, Sport, Súly, Alvás, Napló… (`CaptureSheet.allDoors`, `QuickSheets.swift:75,328`).
2. **Pick** stage (`Composer.swift:733`): title "Mit ettél?"/"Mit ittál?" (Ital), eyebrow "Rögzítés · <slot> · HH:mm"; offline chip; `MealTimeRow` (when he ate; default now / `at`); drink mode shows "SZOKÁSOS ITALAID" chips; **photo zone** (camera `CameraPicker` full-screen cover or library; "Másik kép"/"Törlöm"); **words** text field (+ dictation); optional barcode pill; submit button "Kiszámolom (a fotóból/leírásból)" or "Elteszem a telefonon" (offline); below "VAGY LEÍRÁS NÉLKÜL": Recept · Kamra · Vonalkód · Szokásos entrances.
3. **Submit** (`MealComposerModel.submit`, `:272`): offline → `keep(.offline)` queues in `FoodOutbox` (stage `.queued` "Eltettem" + chip); online with text/photo and `backgroundJobs == true` (always true in the app) → enqueued as a **background server job** and the sheet **closes at once** with toast "Köszi, elküldtem — szólok, ha kész." (`model.sent`) → the capture appears as a *job card* (§3.2); barcode-only stays instant (lookup, no AI). Otherwise stage `.working` ("Nézem a tányért"/"Egy pillanat", ≥2.6 s) → `.draft`.
4. **Draft** stage ("Ezt látom" / "Nézd át" for adopted cards / "Javítás" when editing): editable items (name, amount, unit, kcal contribution), uncertain lines open `DraftSwapSheet` ("Melyik volt?"), add more (recipe/pantry/barcode/photo/text), drop items, change time; **save** (`save()` `:499`): `food.save(draft, clientRef:, capturedAt:)` (idempotent via `clientRef`), parks the draft as a card first (`ensureParked`), `finishSave`, uploads photo (if it fails → "a fotó még a telefonon vár" + `.photoWaiting` card). Correction path `saveCorrection` → `food.updateMeal(id, with:, at:)`, toast "<title> javítva · N kcal".
5. **Result** → `MealSaved` (`MealMoment.swift:15`): scored meal → `.moment` (reward sheet); drink/unscored → `.toast("<title> rögzítve · N kcal")`. Host callback: `moment.composerDone(saved, current:)`; `composer = nil`; `reload()`.
   Failure strings: "Nincs net — a vázlat itt marad…", "Újra be kell jelentkezned…", rejected-save sentence naming deleted pantry/recipe sources, "Nem sikerült elmenteni — próbáld újra."
6. Other recipe/pantry list stages: `.recipes` "Melyik receptet?", `.pantry` "Mit a kamrából?", `.barcode` "Vonalkód" (`BarcodeScanner.swift`), `.serving` "Mennyit ettél belőle?" (`ServingConfirm.swift`), `.usuals` "Szokásos".

**B. Other writes reachable from this page:** goal override (`setKajaGoal`, §6.1); delete meal (MealDetailPage "Törlés" → `MealUndo.delete` deferred 6 s); meal correction ("Javítás"); pantry add/refine (`PantryAddSheet` → `food.addFood/replaceFood/...`); recipe "log" from `RecipeDetailPage` (`onLogged`); job card save/retry/discard/photo retry (`FoodOutbox`).

### 6.4 Étel sub-pages kept as-is (what/where/inputs only)
`MealDetailPage` (`MealDetailPage.swift:9`; scores via `ScoreHeroCard/ScoreTilesCard/GlucoseCard` in `ScoreBlocks.swift`/`GlucoseViews.swift`; drawers `ScoreDimensionDetail` (`:68`), `GlucoseDetail` (`GlucoseViews:167`) as sheets with `.dimension(entry)`/`.glucose`; ingredients via `EtelIngredientRow`) · `MealMomentSheet`/`MealMomentDetail` · `RecipeDetailPage` (`RecipeDetail.swift:22`, also `RecipeScoreCard`, `RecipeReviewBody`) · `PantryItemDetailSheet` · `PantryAddSheet` (+ `ReviewOtherPicker`) · `EtelMenuPage` / `EtelListPage` · `KajaSearchPage`. **Not reachable from Kaja** (only inside `EtelRoom`, §10): `RecipeImportSheet`/`RecipeWorkshop`/`CookedCapture` (recipe creation), `SkipSheet(window:store:food:onDone:)` (`SkipSheet.swift:57`), `RhythmSettings`, `SensitivitySettings` (`SensitivitySettings.swift`), `SupplementEditSheet`/`SupplementGroups`, `EtelHet`/`HetDaySheet` (week tab), `EtelKamra`, `EtelReceptek`, `EtelMa` (plan windows). `DietSettingsSheet(food:onDone:)` (`DietSettings.swift:89`) is reachable from `TestadatokPage.swift:200`.

---------------------------------------------------------------------------------------------------------------------------------------------

## 7. Reusable subviews & look mechanisms

| Name | file:line | Inputs / notes |
|---|---|---|
| `KajaPage` | `Kaja/KajaPage.swift:462` | whole page, pure (model + closures); easiest to keep and re-skin from inside |
| `KVHero` (private), `KVSmallCards`, `KVSearchButton`, `KVWeekCard`, `KVGoalsCard`, `KVMacroCard`, `KVNetEnergyCard`, `KVNetScale`, `KVGlucoseCard` (all `private struct`) | `:517-905` | **private** — cannot be embedded without changing access level or copying; each takes `model: KVModel` |
| `KVGoalBar(goal:compact:)` | `:726` | internal; drawn icon + bar |
| `KVGlucoseCurve(meals:from:to:now:hourLabels:onMeal:)` | `:910` | internal; heavy drawing |
| `KVFactorList(factors:onTap:)`, `KVFactorRow(factor:)`, `KVFactorBar(points:max:limit:hue:)` | `:986-1058` | internal |
| `KVDayGrid(model:onMeal:onAdd:)` | `:1062` | internal; hour grid + meal cards |
| `KVFork`, `KVKnife` | `KajaCutlery.swift:6,26` | Canvas-drawn cutlery, `accessibilityHidden` |
| `KajaJobCards(cards:online:onAction:)`, `KajaJobProgress`, `KajaReadyDrawer(card:onOpen:onLater:)` | `KajaJobCards.swift:10,128,141` | internal |
| `KajaEmptyState(problem:loading:onClose:onRetry:)` | `KajaPage.swift:396` | skeleton/error |
| `KVModel`, `KVFactor`, `KVGoal`, `KVMeal` | `KajaViewModel.swift` | view-model layer (no UI) — reuse as the data contract |
| `VKDialRing(value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:)` | `BoopDesign/Vilagos/VKDialRing.swift:71` | `VKDialState` .normal/.locked/.nodata |
| `VKWeekStrip(days:[VKWeekDay],hue:onPick:)`, `VKWeekDay(date:letter:number:isToday:isSelected:mark:accessibility:)`, `VKWeekDayMark` | `VKWeekStrip.swift:4,43,92` | marks `.ring(Double)`, `.none`, done/planned/missed |
| `VKCalendarSheet(selected:hue:marks:latest:onPick:)`, `VKCalendarButton(action:)` | `VKCalendar.swift:24,5` | |
| `VKMiniScore(score:size:hue:)` | `VKGlass.swift:172` | |
| `VKMacro` (`typealias DayMacro` in `Etel/EtelPalette.swift:9`) `.art/.word/.unit/.hue/.spokenUnit`; `VKMacroIcon`, `VKMacroTile`, `VKMacroChip(macro:amount:iconSize:font:capsule:)` | `BoopDesign/Vilagos/VKMacro.swift` | drawn icons in `Assets.xcassets/Kaja` (`kaja-*`) |
| `VKGlassCard`, `VKGlass(radius:)`, `.vkTint(_:at:strength:)`, `VKGlossIcon(symbol:hue:size:art:)`, `VKCardHead`, `VKSectionTitle`, `VKNumber`, `VKTickBar`, `VKDots`, `VKHeroPanel(tone:)`, `VKPageHead`, `VKSkeleton/VKBone/VKSkeletonCard/.vkShimmer`, `VKButton`, `vkToast`, `vkSheetStyle`, `VKFloatingPlus`, `vkPageBar`, `vkPage` | `BoopDesign/Vilagos/*` | Világos kit |
| Étel look kit: `EtelScoreRing`, `EtelPill`, `EtelMacroTiles`, `EtelNovaScale`, `EtelMedallion`, `EtelSheetCard`, `EtelFilterChips` (`EtelFaces.swift`), `EtelScoreIcon`, `EtelPoints`, `EtelMacroLine`, `EtelLevelBar` (`EtelMarks.swift`), `EtelDish`, `EtelArtTile`, `EtelGroupTile` (`EtelArt.swift`, drawn food art, catalog `EtelArt.xcassets`; `food-<group art>` names via `EtelGroup.of(category).art`), `GlucoseCurve/GlucoseCard`, `ScoreHeroCard/ScoreTilesCard/Rosette`, `MealCard.swift` `DimensionGrid` | `Boop/Etel/*` | parameterised by `NKRoomLook` |

**Look-parameter mechanisms**
- `NKRoomLook` (`BoopDesign/Napkelte/RoomLook.swift:15`) via `.environment(\.nkRoomLook, …)`: `card: NKCardPaint?` (fill/edge/shine), `ground:[Color]?`, `accent`, `hot`, `soft`, `naturalPhotos`, `landOpacity`, `landFades`, `headInk`, `headShade`, `proseScales`. Étel pages read it for cards/ground/lit colours.
- `EtelLook` (`Etel/EtelLook.swift:6`): `room` (teal Étel look), **`kaja`** (grey Világos ground + cards, lime `VKHue.kaja.text` hot/accent; `card.shine == true` is the sentinel the pages test: `look.card?.shine == true` ⇒ "Kaja" crumb, lime tint — `MealDetailPage:~26`, `Composer.swift:605,1272,1340`). `EtelLook.soft`, `.lit`; `EtelTone` per-meal-type tints (`bright`, `tile`, `paint()`), `EtelPalette` (`dimension(id)`, `dayMacro`). A new look should add another `NKRoomLook` factory and pass it everywhere `EtelLook.kaja` is used (KajaRoot: `:111,116,158,165,172,359,375`; `MealComposerSheet(look:)` param; `MealMomentDetail` hard-codes `EtelLook.kaja` at `MealMoment.swift:195`; `MealDetailPage` sheet picks `kaja` vs `room` by `shine`; `EtelMenuPage(look:)`).
- Hue: `VKHue.kaja` (`strong/light/text`, `VKTokens.swift:72`), `Hue.fuel` (Napkelte hue for the old room / `NKSheetFrame(hue: .fuel, …)` in composer sheets — those sheets always render Napkelte `.fuel` frames inside regardless of look).
- Colours as data: `KVFactor.hue`, `KajaHue.water`, `VK.protein/carbs/fat/terheles/…`.

---------------------------------------------------------------------------------------------------------------------------------------------

## 8. DEBUG preview flags (launch arguments → `UserDefaults`)
Preview user data comes from **`PreviewTransport`** (`Boop/Connect/PreviewTransport.swift`, 1788 lines): enabled when `-preview <anything>` is set (`RootView.swift:182-196`: `makeClient(transport: PreviewTransport())`, `FoodClient`, `RitmusEnvironment.preview`, `ServerCache`, `EvadStore(EvadPreviewFixtures)`; `NapView` uses `-preview shell`). Kaja fixture: operation `getKajaDay` (`:427-464`) = three meals (Zabkása áfonyával 07:40, Csirkés bulgursaláta 12:50, a dinner), score 74, quality "jó" 0.76, glucose "egy kiugrás" 1 spike, energy 1820/640/1180, 10 goals, varied contributors per day, week scores [68,81,59,77,63,70,72]; `setKajaGoal` keeps goals in a static dict for the run.
| Flag | Effect on this area |
|---|---|
| `-vtab ma\|naplo\|edzes\|test` | start tab (`VilagosShell.applyPreview` `:204`) |
| `-previewRoom etel` (+ `-previewRoomSub menu\|list`) | pushes the Kaja page (and the sub-page) over the visible tab (`:215-218`) |
| `-etelDay empty` | Kaja: nothing eaten, locked score (`kcalToUnlock 960`), goals "nincs adat", no meals/factors (`:430`); Étel day empty (`:474`) |
| `-etelDay over \| photo \| pair \| error \| deletefail` | day over budget / photo meal / two meals in one window / `getFuelDay`+`getFuelPlan` 500 / `deleteMeal` refused (`PreviewTransport:53-56,391-486`). Note `error` hits `getFuelDay` (feeds `etel.day`, i.e. meal taps → "Ezt az étkezést még töltöm") but NOT `getKajaDay` |
| `-mealCase low\|mid\|sweet\|nofibre\|zerocarb\|noitems\|parts\|longtitle\|drink\|noscore\|noenvelope` | meal detail variants (`:279-321`) |
| `-mealDim <dimension id>\|glucose` | opens a drawer on the meal page (`MealDetailPage.swift:78`) |
| `-etelCompose photo\|scan\|draft` | composer with sample photo/words (`Composer.swift:~690`) |
| `-previewMealMoment <case>` | reward sheet sample after 1.5 s (`ShellView.swift:164`) |
| `-previewFoodOffline YES` (also settable live with `defaults write`) | `draftMealFromAi`, `createMeal`, `lookupPantryItem` fail offline (`:48-50`) |
| `-previewOffline YES` | ritmus ops offline (`:35`), `RitmusPreview` pending |
| `-previewDrinks`, `-previewRecovery` | seeded drinks / kímélő recovery period (`:266, :210`) |
| `-holdLoading YES` | `ReviewSwitch.holdLoading`: Kaja (and Ma, Testadatok) stay on the skeleton (`KajaPage:217,401`) |
| `-rutinEnabled YES\|NO` | `RutinFeature.enabled` → goal editor wording; weekly menu card needs the fixture season (`EvadPreviewFixtures`) |
| `-etelTab`, `-etelMenuOnly` | old EtelRoom only (`EtelRoom:1067-1070`) |
No dedicated launch flag injects job cards (pending drafts) — UNVERIFIED (grep for "pendingDrafts" seeds found none).

---------------------------------------------------------------------------------------------------------------------------------------------

## 9. Accessibility already present (keep)
- Week strip days: element label "`H 14`, pontszám 74" / "zárva" / "nincs pontszám", `.isButton` + `.isSelected` (`VKWeekStrip.swift:80-83`, `KVHero.days` `:542`).
- Dial + cutlery: combined button with name "Kaja-pontszám", hint "Megnyitja, miből áll a pontszám"; forks/knife `accessibilityHidden`.
- Small cards `.accessibilityElement(children: .combine)`; search door hint "Megnyitja a kereső oldalt"; week-card doors combined, art + chevron hidden; goal bars combined; factor rows combined (value "nincs adat" when empty); `KVNetScale` hidden (numbers repeat as text).
- Glucose chart: container label "Becsült vércukorhatás a nap során, étkezésenként"; each marker a 30 pt button with "name, time, vércukorhatás: …".
- Timeline: hour `+` labelled "Étkezés rögzítése N órára" (34 pt tap target); meal card combined label "HH:mm, name, N kilokalória, pontszám S".
- Calendar button label "Naptár"/hint "Nap választása" (`VKCalendarButton`); week strip/calendar button capped at `.xxLarge` dynamic type (`dynamicTypeSize(...xxLarge)`).
- Reduce Motion: skeleton fade `.easeInOut` vs `VKMotion.reveal`; `KajaJobProgress` static; `KajaRoot.anim`; `MealMomentSheet` settles at once.
- Job cards: `.accessibilityElement(children: .contain)`, progress labelled "Boop elemzi az étkezést"; ready drawer focus.
- Search page: field label "Keresés", "Törlés", mode/filter pills `.isSelected`, row hints ("Megnyitja: megnézheted és szerkesztheted" / "Rögzítem"), per-row "<title> rögzítése".
- Goal editor: "Új cél, <unit>", "<name> célját átírom"; section headers; `MealRowActions` VoiceOver actions in old room.
- Sheets use `.presentationDetents` with `.large` at accessibility type sizes (MealMomentSheet). No emoji, no "Mezo" in visible strings (project rule).

---------------------------------------------------------------------------------------------------------------------------------------------

## 10. Traps / non-obvious behaviour
1. **Naming: "Kaja" is hard-coded** in visible strings (`VKPageHead("Kaja")`, "Kaja-pontszám", "Kaja-célok", crumbs `"Kaja"` passed to `EtelMenuPage/EtelListPage`, `MealDetailPage` crumb switch, Ma label "KAJA" `MaNapCarousel:56`, "Megnyitja a Kaja oldalt", skeleton line, `KajaEmptyState` head). The rename to "Étel" touches all, plus ShellPage zoom ids and the `"kaja"` notification route / cache endpoint key (keep keys).
2. **Global "+" does not refresh the Kaja page.** A meal saved from the shell composer calls `ritmus.shellMealDone()` (bumps `shellMealTick`, `ShellView.swift:126`); only the old `EtelRoom` observes it (`EtelRoom.swift:1347`). `KajaRoot` has no `shellMealTick`/`mealDraftsTick` observer → the day (score, timeline, eaten kcal) stays stale until pull-to-refresh/day switch/another reload (job cards do refresh via the 2/15 s poll). UNVERIFIED at runtime but no code path found. A new Étel tab should observe `ritmus?.shellMealTick` (and `mealDraftsTick`) like Ma/Napló do (`MaPage:111`, `NaploPage:75`).
3. **Two separate data sets:** page numbers come from `KajaDay` (server aggregate), but taps resolve meals from `EtelStore.day` (`FoodDay`). If the latter has not loaded/failed (`-etelDay error`), a tap shows toast "Ezt az étkezést még töltöm — próbáld újra egy pillanat múlva." (`KajaPage:326`). Keep both loaded or resolve by id with a fallback fetch.
4. **Day switch blanks the whole page** (`KajaStore.load` sets `day = nil` on date change; `page` falls to the skeleton when `model == nil`) — week strip disappears for uncached days.
5. **`store` is only created if `food != nil` at first `.task`** (`:200`); a nil client leaves `store == nil` → skeleton forever (no retry creates the store).
6. **Pending cards are global, not per day** (`etel.pending` = whole queue) — shown on whatever day is selected.
7. **Two ways to the composer:** `KajaRoot.composer` (hour "+", search, cards) vs the shell's composer (floating "+"). Each has its own `MealMomentModel`/gate; the reward sheet is presented by whichever composer saved. `.mealMoment` is attached to KajaRoot at `:174` (and sub-pages are pushed *inside* its stack, so the sheet still presents).
8. **450 ms sleeps between presentations** (pantry "eat"/"refine", ready drawer → composer, `start` menu/list push) — SwiftUI drops a presentation requested while another is dismissing. Keep when re-skinning.
9. **Past-day logging:** only the timeline "+" can backdate (`at(hour)` nil for future hours). The composer's capture is dated by `capturedAt`; server refuses captures older than 7 days (`PendingDraft.isTooOld`, composer `redated` notice).
10. **`KVMacroCard` `grams` toggle is local `@State` in `KajaPage`** (resets when the page is recreated); `VKDots(fraction: v/goal)` has no guard for goal 0.
11. **Goal edit rights:** with `RutinFeature.enabled` (default ON) the "Átírom" button is hidden → `KVGoalEditor`/`onSet` unreachable in production; goals "are set in the Rutin". Keep `setGoal` anyway (preview `-rutinEnabled NO`).
12. **Hidden functionality vs the old room:** `HiddenAreas` (`Shell/HiddenAreas.swift:12`) hides penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok (not `menu`). `EtelRoom` is only instantiated from `NapView` drill for `.fuel` (`Nap/NapView.swift:65`), and `NapView(initialRoom:)` in the shell is built only for `.mozgas` and non-fuel rooms (`VilagosShell.swift:122,134`; `roomPage` short-circuits `.fuel` to Kaja); `Kezdolap/KezdolapView.swift:123-129` is the only other NapView user (no instantiation found — UNVERIFIED if live). So today, from the shell, these have **no door**: plan windows/"most ebéd" suggestions, `SkipSheet`, drinks quick row, supplements list/ticks (still reachable via the "+" `SupplementsSheet`), `WaterSheet` (via "+"), `RhythmSettings`, `SensitivitySettings`, `kimelo` (recovery) sheet, recipe import/workshop/"Ezt főztem", pantry browse tab, the Hét chart/week page. `DietSettingsSheet` remains via Testadatok. The rebuild must decide whether to restore them — the brief says "not one function may be lost".
13. **Sub-page chrome:** pushed sub-pages receive their own "+" overlay, toast and job watcher (`KajaSubPageChrome`); a new main tab layout must keep `.task { watchJobs }` alive while any food sub-page is open (the poll is cancelled when the page leaves).
14. **Photos:** meal pictures are NOT in `KVMeal`; they come from `etel.picture(of:)` after `loadWords` (arrive after numbers; never block). The Kaja timeline currently shows no photos.
15. **Time zone / calendar:** all day strings via `FoodClient.calendar`; `KVModel` hour from `KajaMeal.at` in that calendar. `KajaMeal.at == nil` → hour 12.
16. **Midnight:** `today` is recomputed per access but the store's `date` is not auto-advanced; a Kaja page left open overnight shows yesterday as selected "today" flag mismatch (isToday false after midnight).
17. **Napló also builds a food summary** (`Naplo/NaploPage.swift:75,150-165`: `food.kajaDay(on:week:false)` + `etel.loadDay`) — separate store, same endpoint/cache key.

---------------------------------------------------------------------------------------------------------------------------------------------

## 11. Ma page's food summary & link into the page
- Where built: `Boop/Ma/MaPage.swift:45,111,132-137,262-265` — `@State kaja: KajaDay?` loaded by `loadFood()` = `food.kajaDay(on: Date(), week: false)` (+ `etel.loadDay(now: Date())`), reloaded on `scenePhase .active` and on `ritmus?.mealDraftsTick`. Today only (`kajaPoints: pastDay == nil ? kaja?.score : nil`).
- Rendered by `MaNapCarousel` (`Ma/MaNapCarousel.swift:5`, "A mai napod", `VKSceneCarousel` of `.kaja | .sport | .health`; past day: `.kaja, .sport`) → `MaKajaSlide(brief:points:onOpen:)` (`:62`): label "KAJA" + pill "`N` pont" (only if score), drawn `kaja-meal-main` art, big "`kcalSoFar` / `kcalTarget` kcal" and three `VKMacroChip` + `MaMacroBar` (protein/carbs/fat grams vs targets) — numbers from **`brief.day`** (`Brief.day.kcalSoFar/kcalTarget/proteinG/proteinTarget/carbsG/fatG`, `BoopCore/Morning/Brief.swift:97`), not from `KajaDay`; a11y "Kaja: X a Y kilokalóriából. Fehérje… pont" + hint "Megnyitja a Kaja oldalt".
- Link: tap → `onKaja` → `onRoom(RoomEntry(.fuel))` → shell push of `KajaRoot` (zoom transition source `ShellPage.room(RoomEntry(.fuel))`). Ma also has a day `MaTimeline` / MaWall food rows (`Nap/MaWall.swift:241` `onEtelRoom`) — not audited.
