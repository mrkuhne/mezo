> Baseline inventory reused read-only from the sibling experiment branch `spike/atlas-tengerszem` (same baseline commit `ebdd02570`, written 2026-12-13). Paths/lines are valid for this branch too. Zúzmara-specific parity mapping lives in `../03-funkcioterkep.md`.

# Audit 02 — the food area ("Kaja" / "Étel") as it is today

Scope: `ios/Boop/Kaja/**`, `ios/Boop/Etel/**`, `ios/BoopKit/Sources/BoopCore/Etel/**`, plus the shell / Ma / capture plumbing that reaches them.
All paths are relative to `ios/` unless they start with `docs/`. Line numbers are from the worktree at `ebdd02570`.
Read-only audit; nothing was built or run.

---

## 0. Executive summary (read this first)

1. **The live top-level food surface is `KajaRoot` → `KajaPage` (`Boop/Kaja/KajaPage.swift:10`, `:462`).** `EtelRoom` (`Boop/Etel/EtelRoom.swift:1037`) is **orphaned**: its only constructor call is `NapView.swift:65`, inside the `drill:` closure of `MaiView`, and the live shell never routes a `.fuel` hue there (see §1.2). The old four-tab Étel room (Ma · Receptek · Kamra · Hét) is dead code in the running app, but all its *deep screens* are still compiled and some are still reused by Kaja.
2. **Food has no tab today.** `VKTab` = `ma, naplo, edzes, test` (`BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift:4`). Food is a *pushed page* (`ShellPage.room(RoomEntry(.fuel))`) on whichever tab's `NavigationStack` opened it.
3. **Big parity gap between the two surfaces.** The old `EtelMa` tab shows things the live `KajaPage` does **not**: "kcal left" budget ring, plan windows with open-window suggestion + *Megeszem* / *Kihagyom*, kímélő ("ma nincs keret") banner and mode, drinks card, water card with +250/+500, supplements card with *Bevettem*, swipe-to-delete / edit on meal rows, the "ask Boop" row, the Hét tab (week bars, past-day sheet), Receptek tab (import / workshop / "Ezt főztem"), Kamra tab (add food by barcode/link/label/manual, settings list). In the live app those capabilities are reachable only through other doors (the shell's "+" panel, TestadatokPage for diet/rhythm settings, the Rutin wizard) or **not at all** (sensitivity profile, kímélő mode, supplement-list editing, recipe import, "Ezt főztem", Kamra add-food, Hét tab) — see §5 "reachability". If "nothing may be lost" is measured against *what a user can do today*, the baseline is KajaPage + the doors listed in §5; if it is measured against *what the code can do*, the baseline also includes the EtelRoom-only items.
4. **Kaja shows one server aggregate per day** (`KajaDay`, one `GET kaja/{date}`), cached per day, plus a second store (`EtelStore.day`, `FoodDay`) loaded only for meal-detail / composer / pending-job purposes. Two reads, two id spaces that must match (`KajaMeal.id` ↔ `FoodDay.meals[].id`); tapping a meal before `etel.loadDay` finishes shows a toast (`KajaPage.swift:322-328`).
5. **No Kaja unit tests** exist in `BoopTests` (only `KajaStoreTests` / `KajaClientTests` in `BoopKit`); `KVModel`, `KVFactor`, `KajaPage` are untested.

---

## 1. How food is reached today

### 1.1 Entry points (all end in `RoomEntry(.fuel[, sub:])`)

| Door | Anchor | What happens |
|---|---|---|
| Ma → "A mai napod" carousel → Kaja slide | `Boop/Ma/MaNapCarousel.swift:29` (`MaKajaSlide`, `:62`), wired `Boop/Ma/MaPage.swift:263-265` `onKaja: { onRoom(RoomEntry(.fuel)) }` | `VilagosShell.tabPage(.ma)` passes `onRoom: { open(.room($0, over: nil)) }` (`VilagosShell.swift:99-100`). Slide shows `kcalSoFar / kcalTarget kcal`, P/C/F chips+bars from the *brief* (`brief.day`), and the Kaja score pill from `MaPage.kaja?.score` (loaded by `food.kajaDay(on: Date(), week: false)`, `MaPage.swift:132-137`). Card has `.vkZoomSource(ShellPage.room(RoomEntry(.fuel)))`. |
| Szokások (habit chains) breakfast log | `Boop/Szokasok/SzokasokKit.swift:23` | `RoomEntry(.fuel)` |
| Boop chat cards (server's closed list of screen names) | `VilagosShell.swift:146-148` | `"etel"` → `RoomEntry(.fuel)`; `"lista"` → `RoomEntry(.fuel, sub: "list")`; `"menu"` → `RoomEntry(.fuel, sub: "menu")` |
| Meal-analysis local notification tap | `Boop/Nap/BedtimeReminder.swift:202` (route string `MealJobWatcher.notificationRoute = "kaja"`, `Boop/Etel/MealJobWatcher.swift:16`) | `RitmusRouter.shared.go(.room(RoomEntry(.fuel)))` |
| Évad plan card `"food"` | `Boop/Evad/EvadTerv.swift:9` | `.room(RoomEntry(.fuel))` |
| Old ring-home door / Kezdőlap | `Boop/Kezdolap/KezdolapView.swift:346` (unreferenced home) | — |
| Wall / Ma-wall menu card | `Boop/Nap/MaWall.swift:264` `RoomEntry(.fuel, tab: "Hét", sub: "menu")` (old Nap wall, not in live shell) | — |
| Capture "+" panel meal chips | `Boop/Capture/CaptureSheet.swift:117-122` | open the composer, **not** the Kaja page (see §4) |

### 1.2 Routing

* `BoopDestination.room(RoomEntry)` → `shellPlace(for:)` (`Boop/Shell/HiddenAreas.swift:70-83`): `.mozgas` → tab Edzés; `.alvas/.suly` → room over Test tab; **default (including `.fuel`) → `.room(e, over: nil)`** = push on the *currently visible* tab.
* `VilagosShell.open(.room)` → `push(.room(e), on: tab)` (`VilagosShell.swift:170-175`), a `ShellPage.room(RoomEntry)` value on that tab's `paths[tab]` stack (`:11-15`, enum at `:230`).
* `shellPage(.room)` (`:111-115`) → `roomPage(entry)` and adds `.environment(\.nkFloatingPlus, true)` + `VKFloatingPlus(raised: true) { openCapture() }` overlay.
* **`roomPage` (`VilagosShell.swift:127-131`)**: `if entry.hue == .fuel { KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:))) } else { roomPageReal(entry) }`. This is the *only* place that decides; `.fuel` never reaches `NapView`/`EtelRoom` from here.
* `ShellPage` pages get `.vkZoomPage(p).vkPage()` (`:57-59`) — `vkPage` hides the tab bar for pushed pages; the "Kérdezd Boopot" accessory is switched off while any page is pushed (`:73`, `:233`).

### 1.3 Why `EtelRoom` is dead

`EtelRoom()` appears only in `Boop/Nap/NapView.swift:63-65` (inside `MaiView`'s `drill`). `NapView` is instantiated by the live shell in two spots: `edzesTab` (`VilagosShell.swift:122-126`, `initialRoom: .mozgas` → `MaiView` immediately drills `.mozgas`, `MaiView.swift:157-161`) and `roomPageReal` for non-fuel rooms. The old orb/lens-strip Ma that could `drill(.fuel)` (`MaPhases.swift:125,223`, `MaWall.swift:264`) is not mounted by the new shell. `KezdolapView` ("orb-ring home") is "unreferenced" per `ShellView.swift:135`. Consequence: `-previewHome etel` (handled only in `KezdolapView.swift:341`) no longer opens anything in the live shell (see §10).

### 1.4 Top-level view types and init parameters

```swift
// Boop/Kaja/KajaPage.swift:10  — the stateful host, owns every store
struct KajaRoot: View {
    let onClose: () -> Void                 // shell `pop`
    var start: Week?                        // .menu | .list : pushed 450 ms after appear (:122-126)
    enum Sub: String, Identifiable { case score, search, goals }      // :44
    enum Week: String, Identifiable, Hashable { case menu, list }      // :46
}

// Boop/Kaja/KajaPage.swift:462  — the stateless content, fed one model
struct KajaPage: View {
    let model: KVModel
    let stale: Bool
    let onClose: () -> Void
    let onPick: (String) -> Void            // week strip: "yyyy-MM-dd"
    let onCalendar: () -> Void
    let onOpen: (KajaRoot.Sub) -> Void
    let onMeal: (UUID) -> Void
    let onFactor: (KVFactor) -> Void
    let onAdd: (Int) -> Void                // hour 6..22 of the day grid
    var pending: [PendingDraft] = []
    var online = true
    var onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in }
    var menu: EvadMenuStore?                // nil = no running Rutin => no weekly-menu card
    var onWeek: (KajaRoot.Week) -> Void = { _ in }
    @State private var grams = true         // the g / % macro toggle is page-local state
}

struct KajaEmptyState: View {               // :396 — skeleton / offline / error
    let problem: FoodFetchError?; let loading: Bool; let onClose: () -> Void; let onRetry: () -> Void
}
```

`KajaPage` is a pure function of `KVModel` + a few arrays, which makes it a clean rebuild seam: **replace `KajaPage` (and its private `KV*` cards), keep `KajaRoot`'s state/plumbing**.

### 1.5 Stores / models / environment read by `KajaRoot`

| What | Type | Where created | How injected / read |
|---|---|---|---|
| Food API client | `FoodClient` (BoopCore struct) | `RootView.swift` (`food`), `.environment(\.foodClient, food)` at `RootView.swift:106` | `@Environment(\.foodClient) private var food` (key defined `EtelRoom.swift:9-17`) |
| Disk cache | `ServerCache` | `RootView` `cache` → `.environment(\.serverCache, cache)` `:109` | `@Environment(\.serverCache) private var cache` |
| Day-aggregate store | `KajaStore` (`@Observable @MainActor`, BoopCore) | `@State private var store: KajaStore?` built in `.task` `KajaPage.swift:199-212`: `KajaStore(cache: cache) { try await food.kajaDay($0) }` | local |
| Meal/recipe/pantry/pending/coach store | `EtelStore` (`@MainActor @Observable`, defined in `EtelRoom.swift:35`) | `@State private var etel = EtelStore()` `:19` | local; passed into `MealDetailPage(store:)`, `RecipeDetailPage(store:)`, `PantryItemDetailSheet(store:)`, `MealMomentModel.hostStore` |
| Offline outbox + online flag | `RitmusEnvironment` (`ritmus.food: FoodOutbox`, `ritmus.online`) | `RootView` → `.environment(ritmus)` `:105` | `@Environment(RitmusEnvironment.self) private var ritmus: RitmusEnvironment?` |
| Season / weekly menu | `EvadStore` (`.overview`, `.menu: EvadMenuStore`, `.load()`) | `RootView` → `.environment(evad)` `:114` | `@Environment(EvadStore.self) private var evad: EvadStore?` ; re-injected into pushed pages (`:115`) |
| Meal result sheet model | `MealMomentModel` | `@State private var moment` `:23` | `.mealMoment(moment)` modifier `:174` |
| Delete-with-undo | `MealUndo` | `@State private var undo` `:20` | toast action "Visszavonás" `:181`, passed to `MealDetailPage` via `KajaItemPages` |
| Background-analysis watcher | `MealJobWatcher` | `@State private var watcher` `:35` | `watcher.offer` drives the ready drawer `:183` |
| Open "+" panel | `\.openCapture` | `ShellView.swift:158` `.environment(\.openCapture, { capturing = true })` | `@Environment(\.openCapture)` — used only by sub-page chrome `:332`; the shell already draws the floating "+" |
| Scene phase | `@Environment(\.scenePhase)` | | background → `watcher.finishInBackground(box:)`, active → `box.flush()` + `refreshJobs()` `:191-198` |
| Reduce motion | `@Environment(\.accessibilityReduceMotion)` | | `anim`, `.animation(reduceMotion ? nil : VKMotion.reveal, value: store?.day == nil)` `:67` |
| Hidden-area flag | `HiddenAreas.isHidden(.menu)` | `Boop/Shell/HiddenAreas.swift:17` — **menu is un-hidden** (`hidden = allCases − [.menu]`) | gates the weekly-menu card and its loads |

`KajaRoot` does **not** use `BoopClock.now()` anywhere (it uses `Date()` and `food?.calendar`), unlike `EtelRoom` (`BoopClock.now()`); preview clocks (`-previewPhase`) therefore do not move Kaja's "now line".

---

## 2. The live top-level surface, top to bottom

State machine (`KajaRoot.page`, `KajaPage.swift:213-232`):

```
if let model (= store.day mapped through KVModel) && !ReviewSwitch.holdLoading
    KajaPage(...).refreshable { await reload() }
else
    KajaEmptyState(problem: store?.problem, loading: store?.loading ?? true, onClose:) { reload }
```

`KVModel` (`Boop/Kaja/KajaViewModel.swift:~170`) is built as `KVModel(dayFromServer, today: ymd(Date()), now: Date(), calendar: cal)`; nothing is invented, a missing value stays `nil` ("nincs adat", never 0).

### 2.0 Page chrome
* `ScrollView` → `VStack(spacing: VK.gap)`; content inset `padding(.horizontal, 16)`, bottom `padding(.bottom, 120)` (`:493-508`).
* `.vkPageBar(onBack: onClose) { VKCalendarButton(action: onCalendar) }` — back button top-left, calendar button top-right.
* Background `VK.ground`. Toast: `.vkToast($toast, action: undo.action(for: toast)) { undo.undo() }` (`:181`).
* Shell overlay: floating "+" (`VKFloatingPlus`) from `VilagosShell.shellPage` — not part of KajaPage.

### 2.1 Loading / error / offline (page-level)

| State | Trigger | View |
|---|---|---|
| Loading skeleton | `store.day == nil && problem == nil` (or `-holdLoading YES`) | `KajaEmptyState.skeleton` `:420-455`: `VKPageHead("Kaja", line: "Töltöm a napot")`, 7 week-strip bones, 168 pt dial bone, two small-card bones, a search-row bone, a goals-card bone, all `VKSkeleton`/`vkShimmer`, accessibility label "Töltöm a napot" |
| Hard error, no cache | `store.problem != nil`, no cached day | `VKPageHead("Kaja")`, SF symbol `wifi.slash` (offline) or `exclamationmark.triangle`, text "Nincs net, és ez a nap még nincs elmentve." / "Most nem tudom betölteni a napot.", `VKButton("Újra", primary: false)` → `reload()` (`:401-415`) |
| Stale cached day | read failed but a day exists, or cache shown while fresh read in flight | `KVHero` shows `Label("Nincs net — a legutóbb mentett állapot", systemImage: "wifi.slash")` (`:549`). `KajaStore.stale = true` also while the fresh fetch is in flight, so the label can flash briefly. **No other card shows a per-card error**: Kaja has a single all-or-nothing day read. |
| Pull-to-refresh | `.refreshable` on `KajaPage` (`:230`) | `reload()`: `store.refresh()` + `etel.loadDay(now: date(store.date))` + `etel.loadWords`. (The old EtelRoom explicitly has *no* pull-to-refresh, `EtelRoom.swift:1235-1237`; Kaja does.) |

### 2.2 Section list in order (all inside `KajaPage.body`, `:471-508`)

| # | Section | View type (file:line) | Shown when | Data & computation |
|---|---|---|---|---|
| 1 | **Hero panel**: title, date line, week strip, offline label, dial between cutlery, one-line summary | `KVHero` (`KajaPage.swift:517`) on `VKHeroPanel(tone: .kaja)` | always | see §2.3 |
| 2 | **Job cards** (Boop analysing / ready / failed / on phone / photo waiting) | `KajaJobCards` (`KajaJobCards.swift:8`) | `!pending.isEmpty` | `etel.pending: [PendingDraft]` (all days, **not filtered to the selected day**); see §4 |
| 3 | **Small cards** Minőség · Vércukorhatás (two-up) | `KVSmallCards` (`:593`) | always | Minőség: `qualityWord` (server `quality.word`, capitalised by `kajaSentence`) + tick bar `qualityFraction` + sub `"\(positive factor count) pozitív tényező"`. Vércukorhatás: `glucoseWord` + sub `"nem volt nagy kiugrás"` / `"\(spikes) várható kiugrás"` + bar `max(0.05, 1 − spikes/3)`. Locked day: value "–", sub "zárva"; no data: "nincs adat". Not tappable. Icons `rosette`, `waveform.path.ecg`. |
| 4 | **Search door** "Receptek, ételek, kamra" | `KVSearchButton` (`:625`) | always | tap → `sub = .search` |
| 5 | **Week doors**: Heti menü, Bevásárlólista | `KVWeekCard` (`:649`) | `menu != nil` = `!HiddenAreas.isHidden(.menu) && evad?.overview != nil` (i.e. a running Rutin season). Shopping-list row only if `menu.list != nil` | menu line: loading "Töltöm" / failed "Most nem tudom betölteni" / by `week.status`: `seeding` "Válaszd ki a recepteket hozzá", `none` "{E hét\|Jövő hét} · még nincs menü", `proposed` "… · jóváhagyásra vár", else "… · jóváhagyva" (`showsNextWeek` picks the prefix). List line: `"\(checked) / \(live) a kosárban"` (live = items not `removed`) or "Még üres". Art `kaja-edzes-calendar`, `kaja-veg-fruit` |
| 6 | **Kaja-célok** card | `KVGoalsCard` (`:697`) tint lime | always | header trailing `"\(met) / \(of) teljesült"` (`model.goalsMet` over `goalsEnergy+goalsTarget+goalsLimit`, `KVGoal.met` = target: `value ≥ 0.9·goal`; limit: `value ≤ goal`; nil if no value). Groups: "Energia és makrók" (all), "Érd el" (first 3 + "+N további cél"), "Ne lépd túl" (all). Row = `KVGoalBar(compact: true)` (`:726`): drawn icon (`KVGoal.art`, `KajaMacro.swift:14`), name, optional "saját cél", `"{value} / {goal} {unit}"` (1-decimal below 10, comma) or "nincs adat", capsule bar (target: lime; limit: grey, red when over, with a tick at the limit). Water is converted ml→l. Tap → `sub = .goals` |
| 7 | **Makrók** card | `KVMacroCard` (`:769`) tints `VK.fat` + `VK.protein` | always | `g / %` capsule toggle (`@State grams`, **resets on re-entry**). Three columns **Zsír · Szénhidrát · Fehérje** (in that order): `VKDots(fraction: v/goal, 8×6)`, value `"{Int(v)} g"` or `"{share} %"` where share = `v·kcalPer / (f·9 + c·4 + p·4)·100` (kcalPer 9/4/4), `VKMacroIcon` + word, `"cél {Int(goal)} g"`. **Division by `goal` is unguarded** (goal 0 ⇒ inf fraction). |
| 8 | **Nettó energia** card | `KVNetEnergyCard` (`:817`) tints `VK.terheles`+`VK.alvas` | always | `net = model.net ?? eaten − (burned ?? 0)`; big `VKNumber("\(net)", unit: "kcal")`; caption "Nettó energia", or "Evett energia (nincs mozgásadat)" when `burned == nil`; right side `égetett` (`kaja-edzes-bolt`, `"–"` if nil) and `evett` (`DayMacro.kcal.art`); `KVNetScale` (`:852`) −1500…+1500 gradient scale with knob at `clamp(net)`, shown if `burned != nil || eaten > 0`; the scale is `accessibilityHidden`. **Over-budget is not shown here**; it is only visible as the kcal goal bar in the Goals card. |
| 9 | **Vércukorhatás ma** glucose day curve | `KVGlucoseCard` (`:884`) + `KVGlucoseCurve` (`:910`) | `!model.meals.isEmpty` | badge "becsült"; curve = `glucoseDayCurve(meals: [(at: hour, band: glucose)], from: 6, to: min(now,23), step: 0.05)` (BoopCore `GlucoseDayCurve.swift`); a run of known points is drawn, an unknown band breaks the line; per-meal marker button (30 pt hit area), colour by `GlucoseLevel` (low lime / mid `VK.terheles2` / high `VK.terheles`, unknown grey) → `onMeal(id)`; "now" vertical line only today; hour labels 6/10/14/18/22; legend "szépen simít / szelídebb domb / megdobja". Title says "ma" even for past days. |
| 10 | **Minőségi tényezők** | `VKSectionTitle` + `KVFactorList` (`:986`) → `KVFactorRow` (`:998`) | always (all 23 listed factors even without data) | rows = `KVFactor.all(model.factors)`: server factors sorted by `|points|` desc, then every factor in `KVFactor.order` the server did not send as `KVFactor(missing:)` (`hasData == false`: dimmed icon, bar 35 %, "–"). Row: `VKGlossIcon` (art `factor.key` asset `kaja-<key>`), name (`KVFactor.table`, `KajaViewModel.swift:~62`), `KVFactorBar` (positive: lime-to-hue fill; limit: tick at 35 %, red segment beyond), signed rounded points ("+8", "−3", "0"; green/red/grey), chevron. Tap → `onFactor(f)` |
| 11 | **Idővonal** | `VKSectionTitle("Idővonal")` + empty line + `KVDayGrid` (`:1062`) | always | If `meals.isEmpty`: "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." (today) / "Erre a napra nincs rögzített étkezés." (other day). Grid 06:00–22:00 (17 rows, 58 pt each): per hour a `+` button (44 pt hit, a11y "Étkezés rögzítése {h} órára") → `onAdd(h)`; "now" line `KajaHue.water` blue (today only, `nowHour ∈ [6,23)`); each meal an absolutely-offset glass card at `y(hour)` (clamped 6…22:30): `VKGlossIcon(m.icon)` (slot → cup/takeout/mug/fork SF symbols), name, four `VKMacroChip`s (kcal, p, c, f; `Int`), `VKMiniScore(score)` (0–100 ring, "–" if nil). Two meals in the same hour **overlap** (no collision handling). a11y label "{HH:mm}, {name}, {kcal} kilokalória, pontszám {score}". Drinks have slot `drink` and are in this list like meals (icon `mug.fill`) |

### 2.3 The hero (section 1) in detail — `KVHero` (`KajaPage.swift:517-591`)

Top to bottom inside the hero panel:
1. `VKPageHead("Kaja", line: dateLine)`; `dateLine` = `(isToday ? "Ma · " : "") + "MMMM d., EEEE"` in `hu_HU`.
2. `VKWeekStrip(days:hue: .kaja, onPick:)` if `!days.isEmpty`. Each `VKWeekDay`: letter from `["H","K","Sze","Cs","P","Szo","V"][i%7]` (**positional: assumes the server's week starts Monday**), `number` = day of month, `isSelected = (d.date == model.date)`, **`isToday = d.date == todayKey` where `todayKey = model.isToday ? model.date : ""` — so the "today" underline disappears when a past day is selected**, `mark = d.score.map { .ring(score/100) } ?? .none` (so locked days and no-data days both render a quiet dot; only the a11y string differs: "pontszám N" / "zárva" / "nincs pontszám"). No food-specific planned/missed marks exist.
3. Stale label (above).
4. **Dial row**: `KVFork` — `VKDialRing(value: score, word: dayWord, hue: .kaja, state: locked ? .locked : (score == nil ? .nodata : .normal), size: 168, accessibilityName: "Kaja-pontszám")` — `KVKnife`. The whole row is one tap target (`contentShape`, `onTapGesture(onScore)`, a11y `.isButton`, hint "Megnyitja, miből áll a pontszám"). `dayWord`: `score ≥ 80` "kiváló nap", `≥ 65` "jó nap", `≥ 45` "közepes nap", else "gyenge nap"; nil when locked.
5. One sentence: locked+today "Rögzíts még **{kcalToUnlock} kcal**-t a mai pontszámhoz." (bold number); locked+past "Kevés rögzítés ezen a napon."; scored → `KVModel.summary` ("Legtöbbet ad: {factor}. Legtöbbet von le: {factor}." / "… Semmi nem húzza le." / only the minus / "Ehhez a naphoz még kevés az adat."); not scored "Még nem rögzítettél ma." / "Erre a napra nincs rögzítés.".

### 2.4 What the live page does **not** show (but `EtelMa` did / the data exists)

* Remaining kcal / "a kereten túl −N" budget ring (EtelMa hero), eaten-of-budget as a number outside the goals card.
* Plan windows (reggeli/ebéd/vacsora/snack windows with `from–to`, per-window budget, `MOST` badge, open-window suggestion `PlanSuggestion{kind, recipeId, text, reason}`, *Megeszem* / *Kihagyom* / *Visszavonom*), `FuelPlan.tip: PlanTip` (loaded by `EtelStore` but never rendered anywhere, not even in EtelMa).
* Kímélő day (`FoodDay.fuelMode == "GUIDANCE"`, banner "KÍMÉLŐ NAP / Ma nincs kalóriakeret", hidden bars, "Kikapcsolom a kímélő módot"). **`KajaDay` carries no fuel-mode field**; Kaja cannot show it. (`-previewRecovery YES` changes only the old plan/day payloads.)
* Drinks card ("ITALOK", kcal sum) and water card (ml / target, +250 / +500 buttons, bar). Water appears in Kaja only as a goal row (litres) and the "Víz" factor; the quick buttons live in the shell "+" panel (`WaterSheet`).
* Supplements card (groups, *Bevettem*, list edit). Only creatine as a goal row + the "Vitaminok, ásványi anyagok" factor; ticking lives in the shell "+" panel (`SupplementsSheet`).
* Meal-row swipe-to-delete / context menu (Megnyitás / Javítás / Törlés) — in Kaja the only delete/edit is inside `MealDetailPage`.
* Ask-Boop row (`NKAskRow`) — replaced by the shell's "Kérdezd Boopot" accessory on tab roots only.
* Day curve of eaten kcal vs plan (`etelDayCurve`); Hét/Receptek/Kamra tabs.

---

## 3. Interactions on the top-level surface

| Control | Where | Model action | Destination (type + init) |
|---|---|---|---|
| Back | `vkPageBar(onBack:)` | `onClose` = shell `pop()` (`VilagosShell.swift:~190`) | pops the `ShellPage.room` |
| Calendar button | `VKCalendarButton(action: onCalendar)` | `calendarOpen = true` | `.sheet`: `VKCalendarSheet(selected: date(store.date), hue: .kaja, latest: Date()) { picked in calendarOpen = false; Task { await select(ymd(picked)) } }.vkSheetStyle()` (`KajaPage.swift:175-181`) |
| Week-strip day | `VKWeekStrip` `onPick` | `select(_ d: String) async` (`:244`): `store.select(date:)`, then `etel.loadDay(food:now: date(d))`, `etel.loadWords(food:)` | stays on page; hero/cards re-render |
| Dial row tap | `KVHero` | `onOpen(.score)` → `sub = .score` | `navigationDestination(item: $sub)` → `KajaScorePage(model: KVModel, onClose: { sub = nil }, onMeal: openMeal)` (`:84-85`, struct `KajaSubpages.swift:15`) |
| Job card **Megnézem** (state `.ready`) | `KajaJobCard` | `onAction(.edit)` → `composer = MealStart(entrance: .pick, card: card)` | `.sheet(item: $composer)` → `MealComposerSheet(start:look: EtelLook.kaja) { saved in … }` (`:164-173`) |
| Job card **Újra** (`.failed`) | | `box.retry(card.id); refreshJobs(); box.flush(); refreshJobs()` | — |
| Job card **Elvetem** | `KajaJobCards` confirmationDialog "Biztosan elveted? A kártya és a fotó véglegesen törlődik." | `box.discard(card.id)`; `refreshJobs()` | — |
| Job card **Fotó feltöltése** (`.photoWaiting`) | | `box.retryPhoto(card.id, attacher: food)` → toast "A fotó felment" / "A fotót most nem tudom feltölteni" | — |
| (`.save` case exists in `cardAction` but **no Kaja job card button emits it**; the dormant `PendingMealCards` has *Mentem*) | `KajaPage.swift:292-296` | `etel.saveCard(card, box:)` → `moment.composerDone(saved, current: true)` | — |
| Ready drawer | `.sheet(item: $watcher.offer)` | *Megnézem*: `watcher.offer = nil`, after 450 ms `composer = MealStart(entrance: .pick, card:)`; *Később*: `watcher.offer = nil` | `KajaReadyDrawer(card: PendingDraft, onOpen:, onLater:)` `.vkSheetStyle([.height(330)])` (`KajaJobCards.swift:141`) |
| Search door | `KVSearchButton` | `sub = .search` | `KajaSearchPage(onClose:, onLog: { composer = $0 }, onOpenRecipe: { id in … subRecipe = KajaRecipeRef(id:) }, onOpenPantry: { subPantry = KajaPantryRef(row:) })` (`KajaSubpages.swift:317`) |
| Heti menü | `KVWeekCard` | `week = .menu` | `EtelMenuPage(crumb: "Kaja", close: { week = nil }, openRecipes: { week = nil; sub = .search }, picture: { etel.picture(of: $0) }, look: EtelLook.kaja)` + `.environment(evad)`, `.environment(\.nkRoomLook, EtelLook.kaja)`, `.vkPage()` (`:107-117`) |
| Bevásárlólista | `KVWeekCard` | `week = .list` | `EtelListPage(crumb: "Kaja", close: { week = nil }, openMenu: { week = .menu })` |
| Goals card | `KVGoalsCard` | `sub = .goals` | `KajaGoalsPage(model:, onClose:, onSet: setGoal)` (`:539`); `setGoal(_ key: String, _ value: Double?) async -> Bool` → `food.setKajaGoal(key, value, date: store.date)` → `store.applied(goal)` (patch + refresh); failure toast "Most nem sikerült elmenteni — próbáld újra." The editor `KVGoalEditor` sheet (`.vkSheetStyle([.medium])`) is offered only when `!RutinFeature.enabled` (otherwise the row says "A Rutinban módosítod"). |
| Macro g/% | `KVMacroCard` | local `@State grams` | — |
| Glucose marker | `KVGlucoseCurve` | `onMeal(m.id)` | see meal row |
| Factor row | `KVFactorList` | `factor = f; Task { await loadFactorWeek() }` (14 days, grows by +14 via `onMore`, max 63; each missing day = a parallel `food.kajaDay(s, week: false)`) | `navigationDestination(isPresented:)` → `KajaFactorPage(factor:model:days:week:dayMeals:onSwitch:onMore:onClose:onMeal:)` (`:96-106`, struct `KajaSubpages.swift:141`), with `KVFactorPills`, `KVFactorWeekChart`, `KVFactorCopy.of(key,isLimit:)` static Hungarian copy |
| Timeline meal card / glucose marker / score-page meal row / factor-page meal row | `onMeal` → `openMeal(_ id: UUID)` (`:322`) | looks the id up in `etel.day.meals`; found → `detailMeal = m` (or `subMeal = m` when a sub-page/factor page is open so back returns there); not found → toast "Ezt az étkezést még töltöm — próbáld újra egy pillanat múlva." | `navigationDestination(item: $meal)` → `MealDetailPage(store: etel, initial: m, label: etelSlotLabel(m.slot), onSaved: onChanged, onDelete: { meal, title in undo.delete(meal, title: title, in: etel) }, onClose: { meal = nil }).environment(\.nkRoomLook, EtelLook.kaja).vkPage()` via `KajaItemPages` (`:343-380`) |
| Hour "+" | `KVDayGrid` | `onAdd(h)`: `composer = MealStart(entrance: .pick, at: at(h))`; `at(h)`: `nil` if the hour is not in the past of *now* for the shown day (future hour ⇒ "as now"), else `date(store.date)` set to `h:00` (any hour of a past day) (`:239-242`) | same composer sheet |
| Pull to refresh | `.refreshable` | `reload()` | — |
| Undo toast "Visszavonás" | `.vkToast` | `undo.undo()` | — |
| Floating "+" (shell) | `VKFloatingPlus(raised: true) { openCapture() }` over every pushed room | `capturing = true` | shell `CapturePanel` — §4 |
| Swipe / context menu on meal rows | **none on Kaja** | — | — |

Closing the composer (`onDismiss`): `moment.surfaceClosed(); Task { await reload() }` (always reloads). Composer `onDone`: `moment.composerDone(saved, current: composer?.id == start.id)`; `if current { composer = nil }`; `reload()`.

---

## 4. Capture flows

### 4.1 Entry points

| Flow | Entry | `MealStart` | Opened by |
|---|---|---|---|
| **Photo** | "+" panel chip "Fotó" (`CaptureSheet.swift:119` `.meal(.photo, text: "")`) | `MealStart(entrance: .photo)` → composer auto-calls `choosePhoto()` (camera if `PhotoCapture.cameraAvailable`, else library) (`Composer.swift:~705-720`) | shell composer sheet (`ShellView.swift:174-184`) |
| **Text** | chip "Szöveg" | `.text` → focuses the text field | shell |
| **Barcode** | chip "Vonalkód" | `.barcode` → stage `.barcode` (`BarcodeScanView`, VisionKit `BarcodeScanner` `UIViewControllerRepresentable`, `BarcodeScanModel(lookup: food.lookup(barcode:))`); found → `ServingConfirm` ("Mennyit ettél belőle?") → joins draft; unknown → label photo or words | shell |
| **Recipe** | chip "Recept" (also *Szokásos*/recipe via Kaja search) | `.recipe` → list stage; Kaja search passes `start.recipe = r` ⇒ composer opens straight on the draft (`useRecipe`) | shell / Kaja search |
| **Pantry** | chip "Kamra" | `.pantry` → list stage; pantry rows in Kaja search pass `.serving` with `LookupItem` | shell / Kaja search / pantry item "Megeszem belőle" |
| **Usuals** | composer entrance "Szokásos" (no "+" chip) and Kaja search mode "Szokásos" | `.usual` / `start.usual = u` → `chooseUsual` | composer / Kaja search |
| **Drink** | chip "Ital" | `.drink` ⇒ `kind == .drink`: slot always `drink`, unscored, no window, usual-drink chips ("SZOKÁSOS ITALAID"), note "Beszámít a napi keretbe és a görbébe, de étkezési ablakot nem foglal, és pontot sem kap." | shell |
| **Water** | "+" panel door "Víz" (`.quick(.water)`) → `WaterSheet(onDone:)` (`QuickSheets.swift:75`): amounts via `food.water(ml:date:clientRef:capturedAt:)` | — | shell `quickSheet` |
| **Supplements** | door "Kiegészítők" → `SupplementsSheet(onDone:)` (`QuickSheets.swift:328`) = the old room's one-tap *Bevettem* groups | — | shell |
| **"Ezt főztem"** | only `RecipeSheet.cooked` in dormant `EtelRoom` → `CookedCaptureSheet(food:profile:start:onSaved:onSavedLog:)` (`CookedCapture.swift:22`); **unreachable in the live app** | — | — |
| **Backdated** | (a) Kaja hour "+" on the day grid → `MealStart(at:)`; (b) composer `MealTimeRow` ("Mikor?" chips / time) → `MealComposerModel.setTime(_:)`; a capture >7 days old is re-dated to today (`redated` line "Ez a rögzítés több mint egy hete készült, a szerver már nem fogadja el a régi napra — a mai napra kerül."); `PendingDraft.isTooOld(now:calendar:)` | `MealStart.at: Date?` | Kaja page / composer |
| **Edit (Javítás)** | `MealDetailPage` action bar → `MealStart(entrance: .edit, editing: meal)` → `MealComposerModel.beginEdit` → `food.updateMeal(_:with:at:)` (`FoodClient.swift:191`); needs net (`etelEditOfflineLine` "Javítani és törölni net kell — most nincs.", buttons dimmed) | | `MealDetailPage` |
| **Delete (Törlés)** | `MealDetailPage` → `onClose()` then `onDelete(meal, title)` → `MealUndo.delete` (local removal, 6 s "Visszavonás" toast, then `food.deleteMeal`); `EtelStore.removeLocally / undoDelete / commitDelete / commitAllDeletes`; committed on background (`ShellView.swift:171`) | | `MealDetailPage` |

`MealStart` (`Composer.swift:24`):

```swift
struct MealStart: Identifiable {
    enum Entrance: Equatable { case pick, photo, text, recipe, pantry, barcode, usual, serving, drink, edit }
    let id = UUID()
    var entrance: Entrance = .pick
    var text = ""
    var card: PendingDraft?            // a confirmation card to look over
    var serving: LookupItem?           // shelf/catalog food → serving confirmation
    var editing: BoopCore.Meal?        // correction
    var at: Date?                      // backdated
    var recipe: Recipe?                // pre-chosen
    var usual: UsualMeal?
    var kind: MealKind { get }          // .drink | .meal
}
struct MealComposerSheet: View {       // Composer.swift:563
    let start: MealStart
    var look: NKRoomLook = EtelLook.room
    let onDone: (MealSaved?) -> Void   // nil = he backed out
}
```

Hosts of the composer: **Kaja page's own** (`KajaRoot.composer`, look `EtelLook.kaja`) for hour "+", job-card edit, search picks, pantry "eat", `.refine` flows; **the shell's** (`ShellView.meal`, look `EtelLook.kaja`, `ShellView.swift:174`) for everything from the "+" panel. Both present with `.presentationDetents([.large])`, `EtelGround()` background, corner radius 34.

### 4.2 Composer stages and the offline/background path

`MealComposerModel.Stage = pick | working | draft | queued | recipes | pantry | barcode | serving | usuals` (`Composer.swift:50`). The host forces `m.backgroundJobs = true` and `m.minWorking = 2600 ms`.

* `submit()` → `performSubmit()` (`:272`): `online() == false` → `keep(words:why: .offline)`; if `backgroundJobs && !editing && barcode == nil && (text non-empty || photo)` → `keep(why: .sent)` (**text and photo captures always become server jobs**, the sheet closes with toast "Köszi, elküldtem — szólok, ha kész." via `model.sent` → `onDone(.toast(…))`); barcode-only stays synchronous. Synchronous path: `stage = .working` (`MealScanView` shows the photo with rotating phrases, "Semmi nem mentődik el, amíg át nem nézted."), `drafter.draft(date:text:photo:barcode:)` → `stage = .draft`, `ensureParked()` (drafts are parked in the outbox before any save). Errors: `.offline` → keep; `.slow` → keep "A szerver most lassú — elküldtem, szólok, ha kész."; `.unavailable` → keep "Most nem tudok számolni · a telefonon van, később újra próbálom"; unauthorized/other → back to `.pick` with a problem line.
* `keep(...)`: `outbox.storePhoto`, `outbox.enqueueMeal(draft: MealCapture(text:barcode:kind:slot:), photoRef:capturedAt:)`; stage `.queued`, chip texts: "Nincs net — a telefonon van, elküldöm, amint lesz." etc.; `changed()` → `ritmus.mealDraftsChanged()` → `mealDraftsTick += 1` (`RitmusEnvironment.swift:215-218`).
* `.draft` stage: editable items (`DraftItem{source: recipe|pantry|estimate, needsReview, alternatives}`), uncertain line → `DraftSwapSheet(item:onPick:)` ("Melyik volt?"), add-more (recipe / shelf / barcode / photo / words) via `addMore(_:)`, allergen/sensitivity badges (`draftBadges(for:profile:)`, `draftNotice`), `save()` → `food.save(draft, clientRef:, capturedAt:)` (idempotent by `clientRef`) → `MealSaved`.
* Confirmation card lifecycle (`PendingDraft.State`): `.waiting` → `.ready(MealDraft)` | `.failed(String)` | `.photoWaiting(mealId:)`. `FoodOutbox` (`BoopCore/Etel/FoodOutbox.swift:86`): `enqueueMeal`, `pendingDrafts()`, `flush()`, `retry(_:)`, `discard(_:)`, `park(...)`, `finishSave(_:meal:)`, `retryPhoto(_:attacher:)`, `photoData(_:)`, `sweepOrphans`. Server-side jobs: `DraftJobRunner` (`DraftJobs.swift`).
* **Job cards on Kaja** (`KajaJobCard`, `KajaJobCards.swift:31`): header icon + label + capture time; headline `kajaJobTitle` (draft title / typed words / "Fotó az étkezésről" / "Étkezés"); line `kajaJobLine`; per state:

| State | Icon / label | Line | Controls |
|---|---|---|---|
| `.waiting`, online | `sparkles` "Boop elemzi" | "Szólok, ha kész — addig mehetsz tovább." | `KajaJobProgress` (4 pt moving gradient line; static under Reduce Motion; a11y "Boop elemzi az étkezést") |
| `.waiting`, offline | `wifi.slash` "A telefonon van" | "Nincs net — a telefonon van, elküldöm, amint lesz." | none (no discard either) |
| `.ready(d)` | `checkmark.circle.fill` "Kész · jóváhagyásra vár" | `kajaReadySummary`: "N tétel · 512 kcal · egynél nem vagyok biztos" (or "N tételnél …") | *Megnézem*, *Elvetem* |
| `.failed(why)` | `exclamationmark.triangle` "Nem sikerült" | the server's text | *Újra*, *Elvetem* |
| `.photoWaiting` | `photo` "A fotó még a telefonon van" | "Az étkezés elmentve, a fotó feltöltése még hátravan." | *Fotó feltöltése* |

Polling: `KajaRoot.watchJobs()` (`:275`) loops `refreshJobs()` every **2 s while any card is `.waiting`, else every 15 s**; it is started by the root `.task` **and again by every sub-page's `KajaSubPageChrome.task { watch() }`** (`:391`), so up to several concurrent loops while sub-pages are pushed (they die with their views). `refreshJobs` = `etel.refreshPending(ritmus?.food)` + `watcher.observe(etel.pending)`.

### 4.3 Result / "meal moment"

`MealMomentModel` (`MealMoment.swift`) is the one presenter per host (shell, Kaja root, recipe page). `MealSaved = .moment(MealMoment, toast:) | .toast(String)`; `MealSaved.of(meal,toast:quiet:)`: a **moment (sheet) only for a non-drink meal with a score**, else a toast. `MealMomentGate` serialises "composer closing → sheet opens → details cover". Sheet = `MealMomentSheet(moment:onDetails:)` (`MealMomentSheet.swift`): Kaja dial with the meal score, **5 drawn stars** (`MealResult(score:)` → `points = round(score·100)`, `stars = clamp(ceil(points/20), 1, 5)`, verdict "Hibátlan választás." / "Erős tányér." / "Rendben van." / "Ez is számít." / "Rögzítve — minden adat segít."), four macro values on glass, `quiet` lines (e.g. "a fotó még a telefonon vár", "<recept> elmentve"), one 1-second ceremony pass (`CeremonyPass`), a light haptic, Reduce Motion shows the end state. *Részletek* → sheet closes, then `fullScreenCover` `MealMomentDetail(meal:undo:hostStore:onSaved:onClose:)`. If the sheet cannot appear within 1.5 s (another presentation up) it falls back to the toast (`shownTimeout`). `-previewMealMoment ot|ketto|foto` exercises it.

Job saved from card via the dormant path `EtelStore.saveCard(_:box:)` (`EtelRoom.swift:753`) produces `.saved(.of(meal, toast: "<title> rögzítve · N kcal" + " · a fotó még a telefonon vár"?, quiet:))`.

**Trap — day refresh after a "+"-panel save:** the shell's composer (`ShellView.mealDone`, `:117-127`) calls `ritmus?.shellMealDone()` (`shellMealTick += 1`), which `EtelRoom` listened to (`EtelRoom.swift:1347`) but **`KajaRoot` does not observe `shellMealTick` or `mealDraftsTick`**. A meal saved through the "+" panel while Kaja is on screen does not refresh the Kaja day until pull-to-refresh / re-entry / scene re-activate; only pending cards update (via the poll). Verify on device before relying on it.

---

## 5. Route table — every deeper food screen

"Live" = reachable in the shipping shell today. "Dormant" = only inside `EtelRoom`/`MaiView` (unreferenced) — still compiled and tested.

| # | Screen | View type + init (file:line) | Entered from | Purpose | Status |
|---|---|---|---|---|---|
| 1 | Score page | `KajaScorePage(model: KVModel, onClose: () -> Void, onMeal: (UUID) -> Void)` `KajaSubpages.swift:15` | dial tap | dial 130 pt, week-average sentence, "Így jön ki" +/− totals and coloured stack bar, meals list, 7-day bars, "Hogyan számolunk?" | live |
| 2 | Factor page | `KajaFactorPage(factor:model:days:week:dayMeals:onSwitch:onMore:onClose:onMeal:)` `:141` (+ `KVFactorPills` `:656`, `KVFactorWeekChart` `:693`, `KVFactorCopy.of` `:280`) | factor row | one contributor over 14–63 days, tappable day, what/why/tips copy, meals that gave/took points | live |
| 3 | Search page | `KajaSearchPage(onClose:onLog:onOpenRecipe:onOpenPantry:)` `:317` | search door; menu page "N recept a menüben" | one search over `food.recipes()`, `food.usuals()`, `food.pantry(query:)`; pills Mind/Receptek/Szokásos/Kamra; filters Kedvencek / Magas fehérje (≥25 g recipe per serving, ≥15 g pantry) / 15 perc alatt / Van itthon; row tap opens recipe/pantry page, "+" logs via composer | live |
| 4 | Goals page | `KajaGoalsPage(model:onClose:onSet:)` `:539` → `KVGoalEditor(goal:onSet:…)` sheet `:598` | goals card | all goals in three groups with "Automatikus: …"; edit (or "A Rutinban módosítod" when `RutinFeature.enabled`) | live |
| 5 | Weekly menu | `EtelMenuPage(crumb:close:openRecipes:picture:look:)` `EtelMenu.swift:248` (+ `EtelMenuBody`, `EvadSwapSheet(meal:menu:close:)`) | week card; chat `"menu"`; `start: .menu` | the season's menu for this/next week, swap a meal, approve | live (needs `evad.overview`) |
| 6 | Shopping list | `EtelListPage(crumb:close:openMenu:)` `EtelList.swift:273` (+ `EvadPastListsPage`, `EvadStaplesPage`) | week card; chat `"lista"` | tick items, past lists, staples | live (needs `menu.list`) |
| 7 | Meal page | `MealDetailPage(store:initial:label:onSaved:onDelete:onClose:)` `MealDetailPage.swift:8` | any meal tap | photo head, facts pills, `EtelMacroTiles`, `ScoreHeroCard` (0–100 rosette + verdict + confidence), `ScoreTilesCard` (8 dimension tiles), `GlucoseCard`, "MIBŐL ÁLLT" ingredients (recipe-part groups), action bar Javítás / Törlés | live |
| 8 | Dimension drawer | `ScoreDimensionDetail(entry:subject:isWeak:isStrong:tips:note:close:)` `ScoreDimensionDetail.swift:68` (as `.sheet`, `MealDrawer.dimension`) | tile tap on meal page | explanation of one of the 8 dimensions + Boop note + tips that lift it | live |
| 9 | Glucose drawer | `GlucoseDetail(response:coachTips:close:)` `GlucoseViews.swift:167` (`MealDrawer.glucose`) | `GlucoseCard` | expected curve, facts, "most" tip, expectations, "Legközelebb" improve steps | live |
| 10 | Recipe page | `RecipeDetailPage(recipeId:store:onLogged:onClose:)` `RecipeDetail.swift:22` (+ `RecipeScoreCard`) | search recipe row; (dormant Receptek) | recipe with photo, steps, score card (dimensions, day impact, rank, vote, prose poll), log one serving | live |
| 11 | Pantry item page | `PantryItemDetailSheet(row:store:onEat:onToast:onRefine:)` `PantryItemDetail.swift:9` (pushed as a page from Kaja, sheet in dormant room) | search pantry row | facts, breakdown, sensitivity badges, "Megeszem belőle" → composer `.serving`, "Pontosítom" → `PantryAddSheet(.refine)` | live |
| 12 | Pantry add / refine | `PantryAddSheet(route: PantryAddRoute, profile:, prefillName:, replacing:, onSaved:)` `PantryAdd.swift:153`; `PantryAddRoute = barcode|link|label|manual` (`EtelKamra.swift:234`) | **refine**: pantry page (live); **add**: Kamra tab "FELVESZEK EGYET" (dormant) | add or replace a food's facts (barcode / link / label photo / manual) | refine live, add dormant |
| 13 | Composer | `MealComposerSheet` (see §4) incl. `DraftSwapSheet(item:onPick:)`, `ServingConfirm(onConfirm:onBack:)`, `BarcodeScanView(model:profile:onServing:onLabelPhoto:onWords:onBack:)`, `CameraPicker(onPick:onCancel:)`, `.mealPhotoLibrary` | hour "+", cards, "+" panel | capture | live |
| 14 | Meal result sheet + details | `MealMomentSheet(moment:onDetails:)`; `MealMomentDetail(meal:undo:hostStore:onSaved:onClose:)` (fullScreenCover) | after a scored save | stars + verdict; full meal page | live |
| 15 | Ready drawer | `KajaReadyDrawer(card:onOpen:onLater:)` | background job done while in app | "Kész a naplózás — megnézed?" | live |
| 16 | Calendar | `VKCalendarSheet(selected:hue:latest:onPick)` | calendar button | choose any day ≤ today | live |
| 17 | Quick sheets | `WaterSheet(onDone:)`, `SupplementsSheet(onDone:)` (`QuickSheets.swift:75`, `:328`) | shell "+" panel | water / supplement groups | live (shell) |
| 18 | Diet settings | `DietSettingsSheet(food: FoodClient?, onSaved: (String) -> Void)` `DietSettings.swift:89` (uses `RutinHub`, `EvadStore`; with Rutin on the split is read-only + "A Rutinban módosítod" → `RutinWizardCover` at the "arány" step) | `TestadatokPage.swift:200` (Test tab data page); dormant Kamra settings row | macro split, protein tier, water/fibre targets with preview (`DietPreview`) | live (via Test) |
| 19 | Rhythm settings | `RhythmSheet(food:onSaved:)` `RhythmSettings.swift:58` (meals/day, caffeine cut-off; meals/day read-only with Rutin) | `TestadatokPage` | `FuelSettings` | live (via Test) |
| 20 | Recipe workshop | `RecipeWorkshopSheet(food:profile:onSaved:ask:)` `RecipeWorkshop.swift:61` | `RutinSteps.swift` (Rutin wizard "írj recepteket ezekből"); dormant Receptek | AI chat that drafts a recipe → `RecipeImportModel` review → save | live (via Rutin) |
| 21 | Sensitivity | `SensitivitySheet(food:onSaved: (SensitivityProfile, String) -> Void)` `SensitivitySettings.swift:112` | dormant Kamra settings "Amit kerülök" | allergens / intolerances / NOVA rule; feeds every badge | **dormant only** |
| 22 | Skip / kímélő | `SkipSheet(window: PlanWindow?, store:, food:, onDone:)` `SkipSheet.swift:57` | dormant EtelMa "Kihagyom" (window) and Kamra "Kímélő mód" (nil) | skip a window with a reason (`SkipReason`), or start/end kímélő period | **dormant only** |
| 23 | Supplement list | `SupplementEditSheet(store:)` `SupplementGroups.swift:9` | dormant EtelMa "A lista szerkesztése", Kamra settings | add/remove/dose protocol items by group | **dormant only** |
| 24 | Recipe import | `RecipeImportHost` → `RecipeImportSheet(model:profile:onSaved:onSavedLog:)` `RecipeImport.swift:638` (`RecipeImportModel.Mode = link|text|photo`; review via `RecipeReviewBody.swift`, `ReviewOtherPicker`) | dormant Receptek entrances | import by link / text / photo → review each ingredient match → save (+log) | **dormant only** |
| 25 | "Ezt főztem" | `CookedCaptureSheet(food:profile:start:onSaved:onSavedLog:)` `CookedCapture.swift:22`, model `CookedCaptureModel` (BoopCore) | dormant Receptek | photos + words of a cooked dish → recipe review | **dormant only** |
| 26 | Hét tab + day sheet | `EtelHet(store:onOpen:onRetry:onStep:)` `EtelHet.swift:261`; `HetDaySheet(day:store:)` `:660`; `EtelMenuCard(menu:open:)`, `EtelListCard(menu:open:)` | dormant | week bars, judged days (server adherence), averages, training days, "A HÉT EGY MONDATBAN"; past-day detail | **dormant only** |
| 27 | Receptek tab | `EtelReceptek(store:onImport:onWorkshop:onCooked:onOpen:onRetry:menuOnly:)` `EtelReceptek.swift:176` | dormant | library, stats (count / mean score / flagged), "Menübe jöhet" filter | **dormant only** (Kaja search replaces browsing) |
| 28 | Kamra tab | `EtelKamra(store:onAdd:onOpen:onRetry:onSheet:)` `EtelKamra.swift:242` | dormant | shelf stats, processing mix bar, search, catalog, `EtelSettingsList` (5 rows) | **dormant only** |
| 29 | Dimension sheet (older) | `DimensionSheet(selection: DimensionSelection)` `DimensionSheet.swift:7` | dormant EtelRoom | older per-meal dimension sheet | dormant |

Counts: **29 rows** (16 live incl. shell quick sheets and the three borrowed from Test/Rutin; 13 dormant/partly dormant). Reusable as-is by a rebuilt top level: rows 1–16 (they take `KVModel`/`EtelStore` and callbacks, not a host).

Navigation mechanism to preserve: Kaja's pushes use `navigationDestination(item:)` / `(isPresented:)` **on `KajaRoot`** (so it must sit inside a `NavigationStack`; today that is the tab's stack from `VilagosShell`). `KajaItemPages` is applied **twice** (once on the root, once on each of the sub-pages' destination) so meal/recipe/pantry pages opened from a sub-page return to that sub-page; copy that pattern. Pantry→composer and pantry→refine hand-offs wait **450 ms** (`Task.sleep`) so two presentations never swap in one tick.

---

## 6. Day / week handling

* Selected day = `KajaStore.date: String` (`"yyyy-MM-dd"`, `private(set)`, starts `""`; `load(date: today)` on first task). `today = ymd(Date())` using `food.calendar`.
* `KajaStore.load(date:)` (`BoopCore/Etel/KajaStore.swift:31`): if the date changed, `day = nil` (skeleton), `problem = nil`; serve `cache.get(KajaDay.self, endpoint: "kaja", date:, maxAge: 7 days)` and set `stale = true`; then `loading = true`, fetch, on success `stale = false` and `cache.put`; on failure `problem = error as? FoodFetchError ?? .server`, `stale = day != nil`. `select(date:)` = `load`. `refresh()` = `load(date: date)`. Stale-while-revalidate; a late answer for another date is dropped (`guard self.date == date`).
* `select(_:)` in the host (`:244`) also moves `EtelStore` to that day (`loadDay(now: date(d))` where `date()` is noon of that day) and reloads Boop's words/photos.
* Week = `KajaDay.week: [WeekDay{date, score: Int?, locked: Bool}]` (7 entries returned with the day unless `week: false`). Strip mark semantics are score-only: ring of `score/100` or a quiet dot; **locked** days are not visually distinguished from empty days (a11y only). The strip can show **future days** (score nil) and they are tappable; the server answers for them like an empty day. The calendar sheet caps at today (`latest: Date()`).
* Past day behaviour (`KVModel.isToday == false`): `nowHour = nil` ⇒ no "now" lines and the curve runs to 23:00; hero sentence variants ("Kevés rögzítés ezen a napon." / "Erre a napra nincs rögzítés."); empty timeline copy "Erre a napra nincs rögzített étkezés."; hour "+" accepts **every** hour as a backdated time (`at(_:)`), today only past hours; today underline hidden (quirk, §2.3); week-average sentence on the score page; goal values are that day's. Meal pages/pantry/recipe pages work as on today. Deleting/editing a past meal works the same (needs net).
* Pending job cards ignore the selected day (all outbox drafts show).
* `locked` (server): the day has too few kcal for a score; `kcalToUnlock` is the missing kcal. `Locked` ⇒ dial state `.locked`, small cards show "–/zárva", score page hides "Így jön ki".

---

## 7. AI in food (data types and where rendered)

| Feature | Data | Where rendered |
|---|---|---|
| **Photo / text recognition → draft** | `MealDraft` (`items: [DraftItem{source: .recipe/.pantry/.estimate, needsReview, alternatives: [DraftAlternative], …}]`, `total: Macros`, `slot`, `date`, `photo`), produced by `FoodClient.draft(date:text:photo:barcode:[clientRef:])` or a server job (`DraftJobRunner`); offline/slow keeps `MealCapture` in `FoodOutbox` | Composer `.working` (`MealScanView`), `.draft` (`draftView`), Kaja `KajaJobCards`, `KajaReadyDrawer`, dormant `PendingMealCards`; uncertain rows → `DraftSwapSheet` "Melyik volt?"; badges/notice from `draftBadges`, `draftNotice` |
| **Meal score (deterministic)** | `Meal.score: Double?` (0…1, "mean of today's meal scores" for the dormant orb: `etelDayPoints`), `Meal.breakdown: MealBreakdown{value, confidence, tagline, summary, dimensions: [ScoreDimension], improve: [MealImprove{text, impact, dimension?}]}`; 8 dimensions in fixed order (`etelDimensionOrder`: macro/Makrók, nova/Feldolgozottság, who/WHO, micro/Rost, fat_quality/Zsírminőség, plant_diversity/Növényi változatosság, energy_density/Energiasűrűség, context/Napi helyzet; a ninth `portion` appears in `ScoreDimensionLook`); a dimension with weight 0 or missing reads "nincs adat", never 0 | `MealDetailPage` (`ScoreHeroCard`, `ScoreTilesCard`, `ScoreDimensionDetail`), `VKMiniScore` on the Kaja timeline, `MealMomentSheet` stars |
| **Boop's written words** | `MealCoach{tagline, summary, improve, dimensionNotes: [id: String], glucoseTips: [GlucoseTip]?}` — `food.coach(date)` loaded by `EtelStore.loadCoach` inside `loadWords` (Kaja calls it on every select/reload) | `mealVerdict`, `mealSummary`, `mealDimensionNote`, `GlucoseDetail(coachTips:)` — coach text overrides the envelope's |
| **Glucose response** | local, deterministic `glucoseResponse(c:sugarG:fiberG:p:f:) -> GlucoseResponse?` (band `GlucoseLevel{low,mid,high}` never a number; unknown sugar = 30 % of carbs and says so; unknown carbs ⇒ no card); server `KajaMeal.glucoseBand` for the day curve | `GlucoseCard`/`GlucoseDetail` on the meal page; `KVGlucoseCard` on Kaja |
| **Day quality / glucose words** | `KajaDay.quality{word,fraction}`, `glucose{word,spikes}`, `contributors[{key, sign, points, max, valueText, mealIds}]` | hero summary, small cards, factor list/page; static explanations `KVFactorCopy` (Hungarian, hand-written, 24 keys) |
| **Plan suggestions** | `FuelPlan.windows[].suggestion: PlanSuggestion{kind: recipe/ingredients, recipeId?, text, reason}`, `FuelPlan.tip: PlanTip` (never rendered) | only dormant `EtelMa.openBody` |
| **Recipe AI** | `RecipeBreakdown` + prose (`RecipeProsePoll`, states `-receptState`), `food.workshop(message:history:draft:) -> WorkshopReply`, `importRecipe(_:)`, `cooked(text:photos:)`, `readLabel(_:)`, `scrapeFood(url:)` | `RecipeScoreCard`, `RecipeWorkshopSheet`, `RecipeImportSheet`, `CookedCaptureSheet`, `PantryAddSheet` |
| **Weekly menu proposals** | `EvadMenuWeek.status` seeding/none/proposed/approved; Boop proposes in chat | `KVWeekCard`, `EtelMenuPage` |
| **Ask Boop** | `openDestination(.chat)`; shell accessory "Kérdezd Boopot" | dormant `NKAskRow`; shell bottom accessory (tab roots only) |
| **Dictation** | `Dictating` / `VoiceDictation` | composer / workshop mic |

---

## 8. Links to training / recovery / wellbeing data

* **Active energy**: `KajaDay.energy.activeKcal` (from the movement data; nil when none) and `netKcal` → Nettó energia card ("égetett", bolt icon `kaja-edzes-bolt`, `burnedEnergyArt`).
* **Post-workout eating** factor ("Edzés utáni evés", `post-workout`, protein within two hours after the session; tip "Készíts elő egy fehérjedús uzsonnát az edzés napjára.").
* **Late eating** factor vs the user's usual bedtime ("Mennyit ettél a szokásos lefekvésed előtti három órában"), **regularity** factor (usual eating windows), **alcohol** factor ("Jelölted-e alkoholt a napra"), **water** and **glucose-spike** factors.
* **Goal computation**: goals page copy says targets come from "a korod, a súlyod és az edzésnapjaid alapján"; training days get a larger budget (dormant `EtelHet`: "edzésnap · +N kcal keret", `plannedMovementKcal`, `trainingDays`).
* **Season / Rutin**: macro split, meals per day and goal overrides are edited in the Rutin when `RutinFeature.enabled` (`KajaGoalsPage`, `RhythmSheet`, `DietSettingsSheet`); the weekly menu and shopping list exist only with a running season (`evad.overview != nil`).
* **Recovery / kímélő**: `FoodDay.fuelMode` (`GUIDANCE|MAINTENANCE|ESTIMATE`), `recoveryCategory`, `recoveryDay`, `skippedKcal` (dormant EtelRoom only; Kaja has no field). `KimeloPeriod`, `food.recovery()/startKimelo/endKimelo`. `RitmusEnvironment` treats `.recovery` as a meal-affecting change (`:436`).
* **Short night / sleep**: no direct short-night intake rule in the food UI; the "late-eating" factor is the only sleep link. (Search found no sport-day-snack or short-night special-casing in `ios/Boop/Etel` or `Kaja`; any such suggestion would come inside the server's `PlanSuggestion.reason`, shown only on the dormant EtelMa.)
* **Supplement slots** include `pre_workout` / `post_workout` dayparts (`supplementDayparts`, `EtelLogic.swift:230`) and reminders (`ReminderStore`, `pruneLinkedReminders`).
* Ma's own food rows (`MaCards.swift:48-52`) read meals from the brief; Napló's catch-up (`NaploCatchUp`) and Ma's carousel use `kajaDay(on:week:false)` for the score only.

---

## 9. API reference — types the top-level view consumes

### 9.1 `KajaDay` and friends (`BoopKit/Sources/BoopCore/Etel/KajaModels.swift`)

```swift
public struct KajaDay: Codable, Equatable, Sendable {
    public var date: String            // "yyyy-MM-dd"
    public var locked: Bool
    public var kcalToUnlock: Int
    public var score: Int?             // 0…100
    public var quality: Quality?       // { word: String, fraction: Double }
    public var glucose: Glucose?       // { word: String, spikes: Int }
    public var energy: Energy          // { eatenKcal: Int, activeKcal: Int?, netKcal: Int? }
    public var macros: Macros          // { p, c, f, targetP, targetC, targetF: Int }   (grams)
    public var goals: [KajaGoal]
    public var contributors: [KajaContributor]
    public var meals: [KajaMeal]
    public var week: [WeekDay]         // { date, score: Int?, locked: Bool }
    public func goal(_ key: String) -> KajaGoal?
    public func meal(_ id: UUID) -> KajaMeal?
}
public struct KajaGoal { key: String; group: Group(.energy/.target/.limit); unit: String; value: Double?; target: Double; autoTarget: Double; own: Bool; weekAvg: Double? }
public struct KajaContributor { key: String; sign: Int; points: Double; max: Double; valueText: String; mealIds: [UUID]; isPositive: Bool }
public struct KajaMeal { id: UUID; at: Date?; name: String; slot: String; kcal, p, c, f: Int; score: Int?; glucoseBand: GlucoseLevel?; hasPhoto: Bool }
```

Goal keys seen: energy `kcal, protein, carbs, fat`; targets `fiber, water (ml→l in UI), creatine, potassium, magnesium, calcium, iron, zinc, vitc, vitd, b12, folate`; limits `sugar, salt, satfat` (names `KVGoal.names`).
Factor keys (`KVFactor.order`, 23, + `sensitivity` only when sent): fiber, plants, legumes, unprocessed, protein, protein-spread, post-workout, macro-balance, water, regularity, veg-fruit, wholegrain, omega3, micros, sugar, salt, satfat, upf, glucose-spike, late-eating, alcohol, processed-meat, fried.

### 9.2 View models built from it (`Boop/Kaja/KajaViewModel.swift`)

| Type | Key properties |
|---|---|
| `KVModel` | `date, isToday, locked, score: Int?, kcalToUnlock, eaten: Int, kcalGoal: Int, burned: Int?, net: Int?, fat/carbs/protein: Double, fatGoal/carbsGoal/proteinGoal: Double, qualityWord: String?, qualityFraction: Double, glucoseWord: String?, spikes: Int, meals: [KVMeal] (sorted by hour), factors: [KVFactor], goalsEnergy/goalsTarget/goalsLimit: [KVGoal], week: [KajaDay.WeekDay], nowHour: Double? (today only)`; computed `goalsMet: (Int, Int)`, `dayWord: String?`, `summary: String`; `static time(_ h: Double) -> String` ("HH:mm") |
| `KVMeal` | `id: UUID, hour: Double (7.5 = 07:30; 12 if `at` nil), name, kcal/p/c/f: Int, icon: String (SF symbol by slot), glucose: GlucoseLevel?, score: Int?` |
| `KVFactor` | `key, icon, name, points: Double (signed), max, note: String (server `valueText`), mealIds, isLimit, hasData`; `hue: Color` per key; `static all(_:)`, `order`, `table`; `init(_ c: KajaContributor)`, `init(missing:)` |
| `KVGoal` | `key, name, value: Double?, goal, auto, unit ("l" for water), kind: .target/.limit, weekAvg: Double?, own`; `met: Bool?`; `art: String` (`KajaMacro.swift:14`) |

### 9.3 `EtelStore` (`Boop/Etel/EtelRoom.swift:35`) — what Kaja uses

`day: FoodDay?`, `dayProblem`, `pending: [PendingDraft]`, `pendingPhotos: [UUID: UIImage]`, `coach: [UUID: MealCoach]`, `photos`, `recipes`, `profile: SensitivityProfile?`, `shelf: [PantryRow]`; functions `loadDay(food:now:)`, `loadWords(food:)`, `refreshPending(_ box: FoodOutbox?)`, `saveCard(_:box:) -> MealSaveOutcome`, `removeLocally(_:)`, `undoDelete(_:)`, `commitDelete(_:)`, `commitAllDeletes()`, `loadRecipes(food:)`, `shelfReplaced(_:)`, `shelfAdded(_:)`, `picture(of: Meal)`, `picture(of: EvadMenuMeal)`, `largeKey(of:)`, `large(_:)`, `loadLarge(_:food:)`, `logRecipe(_:clientRef:)`. Dormant-only members: `plan`, `week`, `weekScores`, `weekAdherence`, `groups`, `taken`, `toggle(_:)`, `addWater(_:)`, `startKimelo/endKimelo`, `unskip`, supplement editing.

### 9.4 Food models used (`BoopCore/Etel/FoodModels.swift`)

```swift
Macros { kcal, p, c, f: Double }          MacroSet { kcal, p, c, f, water: Double }
Meal { id, slot: String, loggedAt: Date, mealDate: String, title: String?, macros: Macros, score: Double?, items: [MealItem], hasPhoto: Bool, breakdown: MealBreakdown? }
FoodDay { date, targets: MacroSet, consumed: MacroSet, meals: [Meal], fuelMode: String?, recoveryCategory, recoveryDay, skippedKcal: Int }
FuelPlan { date, windows: [PlanWindow], remaining: Macros?, tip: PlanTip? }
PlanWindow { slot, kind: .meal/.snack, label, from, to: "HH:mm", budget: Macros?, state: .done/.now/.pending/.missed/.skipped, loggedMealIds: [UUID], suggestion: PlanSuggestion? }
MealBreakdown { value, confidence: Double, tagline?, summary?, dimensions: [ScoreDimension], improve: [MealImprove] }
MealCoach { mealId, tagline?, summary?, improve, dimensionNotes: [String:String], glucoseTips: [GlucoseTip]? }
PendingDraft { id, capturedAt, date, text?, barcode?, photoRef?, state: .waiting/.failed(String)/.ready(MealDraft)/.photoWaiting(mealId:), kind: .meal/.drink; isTooOld(now:calendar:) }
MealKind { meal, drink (fixedSlot "drink") }
FoodFetchError { offline, unauthorized, slow, unavailable, notFound, rejected, server }   // etelProblemLine(_:) gives the Hungarian line
SupplementGroup { key, label, count, summary }   // dormant
```

Client surface: `FoodClient` (`BoopCore/Etel/FoodClient.swift:19`) — `day, plan, week(from:), usuals(slot:), coach, draft, save, updateMeal, deleteMeal, lookup(barcode:), recipes(), recipe(_:), importRecipe, cooked, createRecipe, recipeBreakdown, workshop, pantry(query:), scrapeFood, readLabel, addFood, addFromCatalog, quickAddPantry, setFacts, replaceFood, pantryBreakdown, stash, water(ml:date:clientRef:capturedAt:), skip/undoSkip, sensitivity/setSensitivity, dietSettings/setDietSettings/previewDietSettings, fuelSettings/setFuelSettings, recovery/startKimelo/endKimelo, protocol/…/tickGroup, photo(mealId:)/attachPhoto/deletePhoto`; `KajaClient.swift`: `kajaDay(_:week:)`, `kajaDay(on:week:)`, `setKajaGoal(_:_:date:)`.

### 9.5 Kit pieces the page uses (`BoopKit/Sources/BoopDesign/Vilagos`)

`VKPageHead(_:line:)`, `.vkPageBar(onBack:trailing:)`, `VKHeroPanel(tone: .kaja)`, `VKWeekStrip(days:hue:onPick:)` with `VKWeekDay(date:letter:number:isToday:isSelected:mark:dot:accessibility:)`, `VKWeekDay.Mark = done|planned|missed|none|ring(Double)`, `VKCalendarButton`, `VKCalendarSheet`, `VKDialRing(value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:)`, `VKGlassCard`, `VKGlass(radius:)`, `.vkTint(_:at:strength:)`, `VKCardHead`, `VKTickBar`, `VKDots`, `VKMacroChip`, `VKMacroIcon`, `VKMiniScore(score:size:hue:)`, `VKGlossIcon(symbol:hue:size:art:)`, `VKSectionTitle`, `VKNumber`, `VKButton(_:primary:action:)`, `VKSkeleton`, `VKSkeletonCard`, `VKBone`, `.vkShimmer()`, `.vkToast`, `.vkSheetStyle([detents])`, `VKFloatingPlus(raised:action:)`, `.vkPage()`, `.vkZoomPage/.vkZoomSource`.

---

## 10. DEBUG launch flags and whether they work today

Source: `ios/README.md:40-112`. The live shell is `VilagosShell`; the orb-ring home that read `-previewHome` is unreferenced.

| Flag | Works with live Kaja? | Notes |
|---|---|---|
| `-preview shell` | yes (required) | signs in the preview user; `PreviewTransport` serves `getKajaDay` (`:427-464`) — three meals, score 74, every card filled, goals set in-run persist (`kajaOwn`) |
| `-previewRoom etel [-previewRoomSub menu\|list]` | **yes — the only way to land on Kaja** | `VilagosShell.applyPreview` `:218-221` pushes `.room(RoomEntry(.fuel, sub:))`; sub `menu`/`list` opens the pages (needs `evad.overview`, i.e. a season in the preview) |
| `-vtab ma\|naplo\|edzes\|test` | yes | starts on a tab; Kaja still needs a push |
| `-previewHome etel` | **no** (only `KezdolapView.swift:341`, unreferenced) | README rows for `-previewHome etel …` are stale for the live shell |
| `-holdLoading YES` | **yes** | `ReviewSwitch.holdLoading` read at `KajaPage.swift:217` and `KajaEmptyState.waiting` `:401` — keeps the Kaja skeleton |
| `-etelDay empty` | yes for Kaja | `getKajaDay` empty branch: nothing eaten, score `null`, `locked: true`, `kcalToUnlock: 960`, empty goals values, no meals/contributors |
| `-etelDay over\|error\|deletefail\|photo\|pair`, `-previewRecovery`, `-previewDrinks` | affect only the **`FoodDay`/plan payloads** (`EtelStore`); **`getKajaDay` ignores them** — Kaja shows no over-budget, error, or kímélő state through any flag | `photo` changes the meal photo served; affects `MealDetailPage` if reached by tapping |
| `-etelSheet meal` | **no** | the hook lives in dormant `EtelMa.swift:50-54`; `-etelSheet detail\|import\|…` live in `EtelRoom` (dormant) |
| `-mealCase low\|mid\|sweet\|nofibre\|zerocarb\|noitems\|noscore\|noenvelope\|nocoach\|missing\|english\|parts\|longtitle\|drink` | data side works (`PreviewTransport.mealCase`, `:279`), but nothing opens the meal page automatically — **tap a meal** |
| `-mealDim <dimension id>\|glucose` | yes once the meal page is open (`MealDetailPage.swift:78-86`) | opens the drawer after 1 s |
| `-previewOffline YES` | partly | food outbox/ritmus ops go offline (composer queues, job cards show "A telefonon van"); `getKajaDay` itself still answers, so the Kaja "Nincs net" empty state is not reachable by flag |
| `-previewMealMoment ot\|ketto\|foto` | yes | `ShellView.swift:164-169` shared presenter |
| `-previewOpen drink` | yes (shell composer in drink mode) | |
| `-etelTab`, `-etelMenuOnly`, `-etelReview`, `-etelCompose photo\|scan\|draft` | `-etelCompose` works inside any composer (`Composer.swift:~690`); the others are `EtelRoom`-only | |
| `-receptState slow\|error\|writing\|failed` | yes on the recipe page (`PreviewTransport.swift:31`) | |
| `-previewWhen tegnap` | yes for Water/Supplement quick sheets and the drink composer | |

**Mounting outside its current host:** `KajaRoot` needs (a) a `NavigationStack` ancestor (it uses `navigationDestination`), (b) `@Environment` objects `foodClient`, `serverCache`, `RitmusEnvironment`, `EvadStore`, `openCapture`, (c) the shell's `.environment(\.nkFloatingPlus, true)` + floating "+" overlay (otherwise no capture door on the page), (d) `closeRoom`/`pop` via `onClose`. As a tab root, all `-preview shell` data flags keep working because they sit in `PreviewTransport`; but **`-previewRoom etel` pushes onto the current tab** — a new tab needs a flag (e.g. `-vtab etel`) added to `VilagosShell.applyPreview` (`:208`). `ReviewSwitch.holdLoading` is host-independent.

---

## 11. Data-bearing look specifics and art

* **Macro colours** (`BoopKit/.../VKTokens.swift:32-34`, `VKMacro.hue` `VKMacro.swift:8-33`): protein `#F26185` (pink), carbs `#FAB833` (amber), fat `#669EFA` (blue), kcal = Kaja lime `VKHue.kaja.light` (`strong` `#8CCC38`-ish dark / `#6BB31F` light; text on light `#3D7008`). Drawn macro icons: `kaja-macro-kcal` (flame), `kaja-protein` (drumstick), `kaja-macro-carbs` (loaf), `kaja-macro-fat` (avocado). `DayMacro` is a typealias of `VKMacro` (`EtelPalette.swift:9`). The dormant Étel palette used different macro colours (`EtelPalette.dayMacro`: kcal `main`, protein `coral`, carbs `honey`, fat `mint`). Kaja order is **Zsír · Szénhidrát · Fehérje**; EtelMa/Hét order was **Fehérje · Szénhidrát · Zsír**.
* **Burned energy = bolt, eaten = flame** (owner rule 2026-12-08): `burnedEnergyArt = "kaja-edzes-bolt"`, `DayMacro.kcal.art`.
* **Glucose band colours**: low lime (`VKHue.kaja.strong`), mid `VK.terheles2`, high `VK.terheles`, unknown `VK.ink3`; "now" line and water colour `KajaHue.water` `rgb(0.36, 0.70, 0.98)`.
* **Factor colours**: per key (`KVFactor.hue`), e.g. fiber lime-green, plants/veg-fruit green, protein = `VK.protein`, water = `KajaHue.water`, sugar pink, salt blue-grey, satfat amber, upf/processed-meat red-orange, glucose-spike/fried orange, late-eating `VK.alvas2`, alcohol plum, default grey.
* **Goal bars**: target lime; limit grey, `VK.worse` (`#ED5C45`) when over; positive points `VK.better` (`#21A86B`), negative `VK.worse`.
* **Score icon/ring**: `VKMiniScore` (34 pt, 3.5 pt ring in `VKHue.kaja.strong`, number in rounded font, "–" for nil); the big dial is `VKDialRing` with the cutlery glyph (`KVFork` 26×112, `KVKnife` 22×112, `Canvas`, `accessibilityHidden`). Meal-result "stars" are five drawn stars (`MealMomentSheet`), computed from `MealResult`. Small cards use SF symbols `rosette` and `waveform.path.ecg`.
* **Drawn-food resolver `EtelArt`** (`Boop/Etel/EtelArt.swift`): `etelFoodWords: [(art, words)]` (13 groups: palacsinta, leves, salata, hal, csirke, teszta, tojas, kasa, tejtermek, ital, magvak, kenyer, gyumolcs), `etelFoodArt(_ name: String, slot: String? = nil) -> String` (diacritics-folded, noun-first, short words must be prefixes, `slot == "drink"` ⇒ `ital`, fallback by slot: breakfast `kasa`, lunch `csirke`, dinner `salata`, snack `gyumolcs`, else `tanyer`); `EtelDish(image:art:tone:size:quiet:)` (photo in natural colour or `food-<art>` on a tone tile), `EtelArtTile`, `EtelGroupTile(category:size:)` (pantry food groups via `EtelGroup.of(category).art`). **Kaja's own timeline does NOT use `EtelArt`**; it uses `VKGlossIcon(symbol: m.icon)`. Only the search page's pantry rows use `food-<EtelGroup art>` pictures (`UIImage(named:)` guard).
* **`EtelArt.xcassets`** (`ios/Boop/Etel/EtelArt.xcassets`, 21 imagesets): `food-csirke, food-csoki, food-fuszer, food-gabona, food-gyumolcs, food-hal, food-huvelyes, food-ital, food-kasa, food-kenyer, food-leves, food-magvak, food-olaj, food-palacsinta, food-sajt, food-salata, food-tanyer, food-tejtermek, food-teszta, food-tojas, food-zoldseg` (written by `ios/tools/genfood.py`; `EtelLookTests` checks every name has one).
* **Kaja 3D icons** (`ios/Boop/Assets.xcassets/Kaja/`, asset names `kaja-*`): meals `kaja-meal-main, kaja-meal-breakfast, kaja-meal-snack, kaja-meal-drink`; macros `kaja-macro-kcal, kaja-macro-carbs, kaja-macro-fat, kaja-protein, kaja-macro-balance`; factors `kaja-fiber, kaja-plants, kaja-legumes, kaja-unprocessed, kaja-protein-spread, kaja-post-workout, kaja-water, kaja-regularity, kaja-veg-fruit, kaja-wholegrain, kaja-omega3, kaja-micros, kaja-sugar, kaja-salt, kaja-satfat, kaja-upf, kaja-glucose-spike, kaja-late-eating, kaja-alcohol, kaja-processed-meat, kaja-fried, kaja-sensitivity`; search `kaja-search-pantry, kaja-search-recipe, kaja-search-usual`; training bolt/calendar etc. `kaja-edzes-*` (17: barbell, blocks, bolt, calendar, check, dumbbell, flame, medal, note, play, run, skip, spark, star, swap, timer, trophy); general `kaja-ikon-*` (~38: photo, text, barcode, supplements, gallery, mic, search, …). `kaja-meal-main` is the big photo on Ma's carousel slide.
* **Look objects**: `EtelLook.kaja` (`EtelLook.swift`: grey ground, `shine: true` card paint, accent `VKHue.kaja.strong`, hot `VKHue.kaja.text`) is what every pushed page/sheet from Kaja wears via `\.nkRoomLook`; `EtelLook.room` (teal ground) is the dormant room's look. `EtelGround()` is the sheet background.
* **Glyph vocabulary** used by the Kaja page chrome: SF symbols (rosette, waveform.path.ecg, magnifyingglass, target, plus, wifi.slash, exclamationmark.triangle, checkmark.circle.fill, sparkles, photo) + the drawn assets above.

---

## 12. Accessibility, motion, tests, traps

### 12.1 Accessibility and motion already present
* Dial row: one combined button with hint "Megnyitja, miből áll a pontszám"; dial `accessibilityName: "Kaja-pontszám"`; week strip days have `accessibility: "{letter} {n}, pontszám N|zárva|nincs pontszám"`.
* Small cards, goal bars, factor rows: `.accessibilityElement(children: .combine)`; factor "–" has label "nincs adat"; art icons `accessibilityHidden`; the net scale and factor bars hidden.
* Timeline meal card label "HH:mm, name, N kilokalória, pontszám S"; hour "+" "Étkezés rögzítése H órára"; glucose markers "name, HH:mm, vércukorhatás: word".
* Search page: `accessibilityLabel`/`Hint` per row ("Megnyitja: megnézheted és szerkesztheted" / "Rögzítem"), selected traits on pills/filters.
* Motion: `anim` uses `.easeInOut(0.2)` under Reduce Motion; skeleton → content `.animation(reduceMotion ? nil : VKMotion.reveal)`; `KajaJobProgress` still bar under Reduce Motion; `MealMomentSheet` settles instantly under Reduce Motion (`pass.skip()`); `MealDetailPage` blur animation gated.
* Not done on Kaja (found, not fixed): no `typeSize.isAccessibilitySize` re-layout (the old EtelMa had `AnyLayout` fallbacks): `KVSmallCards` two-up HStack, `KVMacroCard` three columns, `KVDayGrid` fixed 58 pt hour height / 11-pt chips, `KVHero` 168 pt dial. Macro card % branch unguarded for zero goals.

### 12.2 Tests covering food
* `BoopKit/Tests/BoopCoreTests`: `KajaStoreTests`, `KajaClientTests`, `FoodClientTests`, `FoodOutboxTests`, `FoodPhotoStoreTests`, `FoodPhotoPartTests`, `FoodRecipeClientTests`, `FoodSettingsClientTests`, `FoodShelfClientTests`, `GlucoseDayCurveTests`, `GlucoseResponseTests`, `MealCaptureKindTests`, `MealDraftPantryTests`, `MealEditTests`, `MealResultTests`, `DraftJobRunnerTests`, `DraftSwapTests`, `CookedCaptureModelTests`, `SupplementTickTests`, `RecipeIngredientLinesTests`.
* `ios/BoopTests`: `EtelStoreTests`, `EtelStoreDeleteTests`, `EtelRoomReloadTests`, `EtelMaTests`, `EtelHetTests`, `EtelKamraTests`, `EtelReceptekTests`, `EtelMenuTests`, `EtelLookTests` (asset names), `EtelPictureTests`, `EtelDrinkRowsTests`, `EtelSettingsTests`, `EtelPreviewDefaultsSuite`, `IsolatedEtelStore`, `FoodPreviewTests`, `MaFoodRowsTests`, `MealComposerTests`, `MealComposerDrinkTests`, `MealComposerEditTests`, `MealOfflineBarTests`, `MealDetailPageTests`, `MealMomentTests`, `MealMomentPageTests`, `MealJobWatcherTests`, `MealScoreLogicTests`, `ScoreBlocksTests`, `GlucoseDrawerTests`, `RecipeDetailPageTests`, `RecipeImportReviewTests`, `RecipeReviewTests`, `RecipeScoreLogicTests`, `CookedCaptureViewTests`, `DietSettingsPreviewTests`, `SupplementGroupTests`, `HiddenAreasTests` (mentions Kaja).
* **Gap:** nothing tests `KVModel`, `KVFactor`, `KVGoal`, `KajaRoot`, `KajaPage`, `KajaSearchPage`, `KajaJobCards` helpers (`kajaJobTitle`, `kajaJobLine`, `kajaReadySummary`, `kajaSentence`).

### 12.3 Traps for a rebuild
1. **Page-level presentations** (`docs/features/boop-ios.md` §9): all of `KajaRoot`'s sheets/covers/destinations hang on the root *not* on the cards, and read their flags with copied-value bindings (`Binding(get: { [c = composer] in c }, …)` in EtelRoom; `KajaRoot` uses `@State` directly) because a plain binding passed down left presentations unpresented. A new page that hosts cards must keep presenters at its root and never present from inside a card inside a lazy container. Two presentations never swap in one tick (450 ms `Task.sleep` hand-offs).
2. **`KajaItemPages` double application** (root + each sub-page) — drop one and meal pages opened from the score/factor/search sub-pages push on the wrong level and back goes to the main page.
3. **`MealJobWatcher`** (`@State watcher`): one-per-host, persists "offered" and "notified" capture ids in `UserDefaults` (`boop.mealJobs.offered`, `.notified`); `finishInBackground(box:)` takes a `UIBackgroundTask` (budget 25 s) and posts a local notification per newly ready capture (route "kaja"). Moving food to a tab must keep exactly one watcher alive for the app's life, otherwise (a) drawers re-offer, (b) notifications for captures made while another tab is open are missed (today the watcher exists only while the Kaja page is on screen, so jobs finishing while on another tab are notified only if the app backgrounds with Kaja mounted — **verify; likely a pre-existing gap**).
4. **Timers/polls**: `watchJobs` 2 s / 15 s loops (root + each sub-page chrome); `.task(id: evad == nil)` waits for `evad.loading` in 150 ms steps then `evad.load()`; `.task(id: evad?.overview == nil)` loads menu + list; `start: Week?` handled after a 450 ms sleep so a second push waits for the first; `MealMomentModel.shownTimeout = 1.5 s` fallback to toast; `MealUndo.seconds = 6.0` deferred server delete, committed on background/exit (`commitAllNow` only wired in `ShellView.swift:171` and `EtelRoom`; Kaja relies on the shell's `onChange(of: scenePhase)`).
5. **No refresh on shell-composer saves** (see §4.3) and **pending cards not day-filtered**.
6. **Two stores, two id spaces:** `KajaDay.meals[].id` must exist in `EtelStore.day.meals` for the meal page; after a delete, `reload()` re-reads both; during the 6 s undo window `EtelStore` hides the meal locally but `KajaStore.day` still lists it until `onCommitted → reload()`.
7. **Week strip is positional** (letters assume Monday-first; today-underline only when viewing today).
8. **`@State grams`** in `KajaPage` is lost when the page re-mounts; `@SceneStorage("etel.tab")` existed only for the dormant room — a new food tab has no remembered sub-state except the selected tab (`@SceneStorage("vtab")`, `VilagosShell.swift:12`).
9. **Tab bar & accessory**: tab root pages sit under `.overlay { BarFloor() }`; the "Kérdezd Boopot" accessory is enabled only when the tab's stack is empty; the floating "+" is added only for pushed rooms (`nkFloatingPlus` env) — a tab root gets the system "+" tab (`Tab("Rögzítés", value: .plus)`), so remove the double "+" when promoting. `VKTab` is `CaseIterable` and drives `ForEach`, `paths: [VKTab: [ShellPage]]`, `-vtab`, `select(_:)`, and `shellPlace(for:)` — adding `.etel` there and routing `.room(.fuel)` to `.tab(.etel)` (like `.mozgas → .tab(.edzes)`) is the natural seam; then `paths = [:]` on tab open (`:166`) and `route()` semantics change (a `.room(RoomEntry(.fuel, sub:))` request must select the tab then push `sub` with the 450 ms delay).
10. **Zoom transition** `vkZoomSource(ShellPage.room(RoomEntry(.fuel)))` on Ma's Kaja slide exists only because food is a pushed page; as a tab it must be replaced by `select(.etel)`.
11. **Past-day semantics live in `KVModel`/`KVDayGrid`**: a rebuild that keeps `KVModel` keeps them for free; one that re-derives from `KajaDay` must re-implement `nowHour` (today only), `at(_:)` (past-hours rule), locked copy and empty copy.
12. **Kaja uses `Date()`**, the dormant room `BoopClock.now()`: a rebuild that reads `BoopClock` changes preview behaviour; decide deliberately.
13. **Hidden areas**: `HiddenAreas.isHidden(.menu)` is false now; `.penz/.level/.evad/.energia/.formaRoom/.kapacitas/.emlekeztetok` hidden. The menu card additionally needs `evad.overview != nil`.
14. **`KVNetEnergyCard` uses `model.net ?? eaten − burned`**; zero/`nil` handling for burned shows "–" not 0.
15. **Kaja's `KVMacroCard` goal division**, `KVGoalBar` `fmt` rounds `<10` non-integers to 1 decimal with comma, others `Int(v.rounded())`; Hungarian thousands in `huInt` (`EtelLogic.swift:10`) is used by the dormant views and job-card summary but not by Kaja's own numbers (`"\(net)"` unformatted).
16. **Preview data only fully covers the happy day**; no flag produces Kaja's offline/error, stale, or over-budget look — add flags if the new design needs to be reviewed in those states (e.g. read `UserDefaults "kajaState"` in `PreviewTransport.getKajaDay`).

---

## Appendix A — dormant `EtelMa` content (the "other" top-level page) for parity decisions

Order in `EtelMa.body` (`EtelMa.swift:35-66`): `PendingMealCards` (photo head, macro chips, notice, *Mentem/Átnézem/Újra/Elvetem/Fotó*) → optional kímélő `NKHighlight` → hero `NKPagedHero` [page 1 ring ("még N kcal fér bele" / "a kereten túl −N" / "ma nincs keret"), eaten/target stats "megetted … a kereted …", "fehérje … a célod …", three macro bars `eaten/target g`; page 2 "A NAP MENETE" curve `etelDayCurve` with legend megetted / a mai terv / a kereted + `curve.note`] → capture tiles *Fotó · Leírom · Szokásos* → plan-window cards (state `done/now/pending/missed/skipped`, `MOST` badge, `"{kcal} / {budget} kcal"`, logged meal rows with `EtelDish` + `EtelMacroLine` + `EtelPoints`, open window: suggestion + *Megeszem* / *Kihagyom* / camera, skipped: *Visszavonom*, "+" per window at `etelWindowCaptureTime`) → ITALOK card → VÍZ card (+250/+500 → `store.addWater`) → KIEGÉSZÍTŐK card (*Bevettem*/*Bevéve* → `store.toggle(group)`, "A lista szerkesztése") → `NKAskRow`. Meal rows: tap opens `MealDetailPage`, swipe-left reveals *Törlés* (88 pt reveal / 200 pt commit, only online), context menu Megnyitás/Javítás/Törlés, VoiceOver actions "Javítás"/"Törlés" (offline announcement "Ehhez internet kell…"). Head (`NKAreaPage`) showed the verdict `etelVerdict` ("N kalória van még hátra" + farthest macro sentence), orb level = eaten/target, `display` = mean meal score, header actions *Étkezés rögzítése*, *Ital rögzítése*, *Frissítés*. Per-block states `NKBlockState.loading/.failed(text, retry)/.ready` (each card had its own *Újra*). These are the "loading/empty/error/offline/over budget/kímélő" states the owner may expect the new page to keep; the live Kaja page has only the global skeleton/error/stale trio.

## Appendix B — files read (anchors)

`Boop/Shell/VilagosShell.swift`, `ShellView.swift`, `HiddenAreas.swift`, `BoopDestination.swift`; `Boop/Ma/MaPage.swift`, `MaNapCarousel.swift`, `MaCards.swift`; `Boop/Nap/NapView.swift`; `Boop/Kaja/*` (all 6); `Boop/Etel/{EtelRoom, EtelMa, MealDetailPage, MealMoment, MealMomentSheet, MealJobWatcher, PendingMeals, Composer (partial), EtelLogic, EtelArt, EtelLook, EtelPalette, MealScoreLogic, ScoreBlocks, EtelKamra/Het/Receptek (headers), …}`; `Boop/Capture/{CaptureSheet, QuickSheets}`; `BoopKit/Sources/BoopCore/Etel/{KajaModels, KajaStore, KajaClient, FoodModels, MealDraft, MealResult, GlucoseResponse, FoodOutbox (signatures)}`; `BoopKit/Sources/BoopDesign/Vilagos/{VKMacro, VKWeekStrip, VKDialRing, VKGlass, VKPage, VKTokens, VKChrome}`; `Boop/Connect/PreviewTransport.swift` (getKajaDay); `Boop/ReviewSwitch.swift`; `ios/README.md:40-112`.
