# Audit 02 — Nutrition ("Kaja" / "Étel") functional parity contract

Read-only audit, branch `spike/atlas-atrium`. Paths are relative to `ios/Boop/` unless prefixed `BoopKit/`.
Marks: **[read]** = verified in code, **[inferred]** = deduced, not executed. Nothing was built or run.

## 0. Headline

- The LIVE nutrition page on this branch is **`KajaRoot`** (`Kaja/KajaPage.swift:10`), reached as `RoomEntry(.fuel)` pushed onto a tab's stack by `VilagosShell.roomPage` (`Shell/VilagosShell.swift:127-130`). [read]
- The **Étel room** (`EtelRoom`, `Etel/EtelRoom.swift:1037`, tabs Ma · Receptek · Kamra · Hét) is **legacy/unreachable in the shipping UI**: its only construction site is `NapView`'s `drill` closure (`Nap/NapView.swift:65`), and `NapView` is now used only for the Edzés tab (`initialRoom: .mozgas`, `VilagosShell.swift:100`) and for non-fuel rooms (`roomPageReal`, line 134). `ShellView` comment: the orb-ring home "stays in the code, unreferenced" (`Shell/ShellView.swift:136`). [read; "unreachable" is inferred from call-site search]
- **Kaja is a reduced page.** It does NOT contain: plan windows / Megeszem / Kihagyom, kímélő mode (banner, start, end), water card, supplements card, drinks card, Receptek tab (library, ÚJ RECEPT: Ezt főztem / Linkből / Fotóból / Receptműhely, best picks, "Menübe jöhet"), Kamra tab (4 add routes, shelf browse, catalog search, settings list), Hét tab (week stepper, observation, day carousel, details, HetDaySheet), nor any entry to Amit kerülök (SensitivitySheet) or the supplement list editor (SupplementEditSheet). Those exist only in `EtelRoom`. Diet + Rhythm settings are still reachable from Test › Testadatok (`Testadatok/TestadatokPage.swift:200,203`). Water and supplement ticks are reachable from the global "+" panel (`Shell/ShellView.swift:103-104`). [read]
- **Recommendation for the "Étel" tab:** host/draw from **`KajaRoot`** as the data spine (it is the current live nutrition page, with its day/score/goals/factors/timeline/search/menu/list/composer/meal-page wiring, all of which must keep working), and **graft in the EtelRoom-only functionality** (Section 2B) from `EtelStore` + the existing `EtelMa/EtelReceptek/EtelKamra/EtelHet` views or their pure logic, because "nothing may be lost" includes features that today live only in the dormant room. Do not construct `EtelRoom` as the tab root: it brings its own `NKAreaPage` chrome (Napkelte look) and `@SceneStorage("etel.tab")`.

## 1. Entry points and construction

### 1.1 How nutrition is reached today

| Entry | Code | Lands on |
|---|---|---|
| Ma tab, "A mai napod" carousel, **Kaja slide** tap | `Ma/MaNapCarousel.swift:29,62-103` → `onKaja` → `MaPage.swift:264` `onRoom(RoomEntry(.fuel))` → `VilagosShell.swift:68` `open(.room($0, over: nil))` → `push(.room(e))` on the visible tab | `KajaRoot` (pushed page, zoom transition `vkZoomSource(ShellPage.room(RoomEntry(.fuel)))`) |
| Boop chat card `etel` / `lista` / `menu` | `VilagosShell.swift:146-148` `openScreen` → `push(.room(RoomEntry(.fuel[, sub:"list"/"menu"])))` | `KajaRoot(start: .list/.menu)` which pushes the menu/list page 450 ms after appearing (`KajaPage.swift:119-124`) |
| Szokások card (breakfast habit) | `Szokasok/SzokasokKit.swift:23` → `RoomEntry(.fuel)` via `onOpenLog: onRoom($0.room)` (`MaPage.swift:247`) | `KajaRoot` |
| Any `BoopDestination.room(RoomEntry(.fuel,…))` (notifications, widgets, router) | `shellPlace(for:)` `Shell/HiddenAreas.swift:70-82` default branch → `.room(e, over: nil)` | `KajaRoot` on the current tab |
| Global "+" panel (food chips Fotó · Szöveg · Vonalkód · Recept · Kamra · Ital; quick doors Víz, Kiegészítők) | `Capture/CaptureSheet.swift:96-131`; handled `ShellView.handle` (`ShellView.swift:48-72`) → `meal = MealStart(entrance:)` → `MealComposerSheet` at shell level (`ShellView.swift:174-183`) | Composer sheet over whatever page is open (not Kaja-specific) |
| Naplo tab "Kaja-pontszám" row | `Naplo/NaploPage.swift:317` | display only, no navigation [read] |
| Rutin / Évad weekly review | `Evad/Review/WeeklyReviewFlow.swift:85` `EtelMenuPage`; `Rutin/RutinSteps.swift:1136` `RecipeWorkshopSheet`; `DietSettingsSheet` from Rutin env | stays as is |

`HiddenAreas.hidden` hides penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok but **not** `.menu` (`Shell/HiddenAreas.swift:12-18`), so the weekly menu/list are live.
`VKTab` has only `ma, naplo, edzes, test` (`BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift:4`); the new Étel tab means a 5th case plus a `tabPage` case in `VilagosShell.tabPage` (`VilagosShell.swift:78-100`) and `shellPlace(for:)` mapping `.room(.fuel)` → `.tab(.etel)` (today default branch pushes a room). [inferred design consequence]

### 1.2 Live root: `KajaRoot`

```swift
struct KajaRoot: View {                       // Kaja/KajaPage.swift:10
    let onClose: () -> Void                   // the pushed page's back / „home"; for a TAB root pass {} and hide the back button
    var start: Week? = nil                    // .menu | .list: pushes EtelMenuPage / EtelListPage once, 450 ms after appear
    // Environment it reads:
    @Environment(\.foodClient) FoodClient?    // REQUIRED; nil => the page stays on KajaEmptyState (skeleton/forever)
    @Environment(\.serverCache) ServerCache?  // KajaStore read cache (7 days)
    @Environment(RitmusEnvironment.self) RitmusEnvironment?   // .online, .food (FoodOutbox)
    @Environment(EvadStore.self) EvadStore?   // weekly menu card + menu/list pages; nil => no menu card
    @Environment(\.openCapture) () -> Void    // the shell's "+" panel (used by pushed sub-pages' floating plus)
    @Environment(\.scenePhase), (\.accessibilityReduceMotion)
}
```
Owned state: `KajaStore` (day), `EtelStore` (meal photos, coach words, pending drafts, recipes, shelf, profile), `MealUndo`, `MealMomentModel`, `MealJobWatcher`, plus ~15 presentation `@State`s (`KajaPage.swift:17-52`). Injected via the shell environment in `RootView.swift:106-129`. No init other than `KajaRoot(onClose:, start:)`.

`KajaPage` (the scroll body) is a separate pure view: `KajaPage(model: KVModel, stale: Bool, onClose:, onPick: (String)->Void, onCalendar:, onOpen: (KajaRoot.Sub)->Void, onMeal: (UUID)->Void, onFactor: (KVFactor)->Void, onAdd: (Int)->Void, pending: [PendingDraft] = [], online: Bool = true, onCard: (PendingCardAction, PendingDraft)->Void, menu: EvadMenuStore? = nil, onWeek: (KajaRoot.Week)->Void)` (`KajaPage.swift:462-478`). It can be re-hosted as is, or its private sub-cards re-implemented from `KVModel`.

### 1.3 Dormant: `EtelRoom`

`EtelRoom(tab: EtelTab = .ma)` (`Etel/EtelRoom.swift:1075`). Needs `\.foodClient`, `RitmusEnvironment?`, `EvadStore?`, `\.closeRoom`/`\.dismiss`, `\.openDestination`, `\.roomEntry`. Owns `EtelStore`, composer, `MealMomentModel`, sheets for recipes/kamra/settings/het-day/dimension. `@SceneStorage("etel.tab")`. Wraps content in `NKAreaPage(hue: .fuel …)` with Napkelte head, four tabs, three actions (Étkezés rögzítése, Ital rögzítése, Frissítés), `onAsk: openDestination(.chat)`. Hét tab is shown unless `HiddenAreas.isHidden(.menu)` (not hidden now).

### 1.4 Look parameters (traps)

- `EtelLook.room` (teal Napkelte glass) vs `EtelLook.kaja` (Világos grey + lime) (`Etel/EtelLook.swift:13,31`) via `@Environment(\.nkRoomLook)` (`BoopKit/Sources/BoopDesign/Napkelte/RoomLook.swift:51`).
- Every Kaja destination re-applies `.environment(\.nkRoomLook, EtelLook.kaja)` explicitly: meal/recipe/pantry pages (`KajaPage.swift:343-379`), menu/list (`:107-117`), composer (`:164-173`), pantry sheet (`:140-157`), plus `.presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.kaja) }`. `MealComposerSheet(start:, look: EtelLook.kaja, onDone:)` also takes it as a parameter (`Etel/Composer.swift:563-568`) and `MealDetailPage` reads it to choose crumb "Kaja" vs "Étel" and the composer's look (`MealDetailPage.swift:12,64`). `MealMomentPresenter`'s details cover is hard-wired to `EtelLook.kaja` (`MealMoment.swift:187`).
- If the new Étel tab uses a new look, any hosted sheet/page must be handed `EtelLook.kaja` (or the new `NKRoomLook`) explicitly, otherwise it falls back to `NKRoomLook()` default. [read; effect on a new look inferred]

## 2. Inventory of the main page(s)

### 2A. Live: Kaja page (top to bottom) — `Kaja/KajaPage.swift`, model `Kaja/KajaViewModel.swift`

Data: one server read per day `KajaDay` (`BoopKit/.../Etel/KajaModels.swift`), via `FoodClient.kajaDay(_ ymd, week:)` (`KajaClient.swift:7`) wrapped by `KajaStore(cache:fetch:)` (cache-first, then fresh; failed refresh keeps cache and sets `stale`). Meals/photos/coach words from a parallel `EtelStore.loadDay(food:now:)` + `loadWords`. View model `KVModel(KajaDay, today:, now:, calendar:)`.

| # | Element | Data shown | Source / computed | Interaction → destination | Conditional / states | Past-day | AI? |
|---|---|---|---|---|---|---|---|
| 0 | Nav bar | back chevron; calendar button (`VKCalendarButton`) | `vkPageBar(onBack:)` `:505` | back → `onClose`; calendar → `VKCalendarSheet(selected:, hue: .kaja, latest: Date())` sheet (`:175`) → `select(ymd)` | — | calendar is the day picker | no |
| 1 | Hero panel head | "Kaja"; date line "Ma · november 30., hétfő" (hu_HU `MMMM d., EEEE`) | `KVHero.dateLine` `:529` | — | — | "Ma ·" prefix only if today | no |
| 2 | Week strip (`VKWeekStrip`) | 7 days H K Sze Cs P Szo V, number, today dot, selected, score ring (score/100) | `KajaDay.week[]` (date, score?, locked) | tap a day → `store.select(date:)` + `etel.loadDay(now: that day)` | hidden if `week` empty; VoiceOver "pontszám N / zárva / nincs pontszám" | selected day highlighted | server computed |
| 3 | Stale chip | "Nincs net — a legutóbb mentett állapot" | `KajaStore.stale` | — | only when cached data shown after failed fetch | — | no |
| 4 | Dial (`VKDialRing`, 168) between fork and knife | day score 0–100, word: ≥80 "kiváló nap", ≥65 "jó nap", ≥45 "közepes nap", else "gyenge nap" | `KajaDay.score`, `KVModel.dayWord` | tap whole group → `KajaScorePage` (push) | states `.locked` (score closed until 40 % of kcal goal logged, per `KajaScorePage` copy), `.nodata`, `.normal` | same | server-computed score |
| 5 | Summary line | locked+today: "Rögzíts még **N kcal**-t a mai pontszámhoz."; locked past: "Kevés rögzítés ezen a napon."; score: "Legtöbbet ad: x. Legtöbbet von le: y."; none: "Még nem rögzítettél ma." / "Erre a napra nincs rögzítés." | `KVModel.summary` (max positive / most negative factor), `kcalToUnlock` | — | per state | past variants | no |
| 6 | **Job cards** (`KajaJobCards`, `Kaja/KajaJobCards.swift`) | per capture: label (Boop elemzi / A telefonon van / Kész · jóváhagyásra vár / Nem sikerült / A fotó még a telefonon van), time, title, line ("6 tétel · 512 kcal · egynél nem vagyok biztos"), progress sweep | `EtelStore.pending: [PendingDraft]` from `FoodOutbox.pendingDrafts()`; polled every 2 s while any `.waiting`, else 15 s (`watchJobs` `:262`) | `.ready`: Megnézem → composer opened on the card (`MealStart(entrance:.pick, card:)`), Elvetem → confirm dialog "Biztosan elveted?…" → `box.discard`; `.failed`: Újra (`retry`+`flush`), Elvetem; `.photoWaiting`: Fotó feltöltése (`retryPhoto` → toast "A fotó felment"/"A fotót most nem tudom feltölteni"); `.waiting` online: moving line, offline: wifi.slash | shown only if `!pending.isEmpty`; offline text "Nincs net — a telefonon van, elküldöm, amint lesz." | pending list is not day-scoped | analysis is AI (server job) |
| 7 | Small cards ×2 (`KVSmallCards`) | **Minőség**: word (Kaja-style sentence case) + 22-tick bar + "N pozitív tényező"; **Vércukorhatás**: word + bar + "nem volt nagy kiugrás"/"N várható kiugrás" | `KajaDay.quality{word,fraction}`, `glucose{word,spikes}`; bar `max(0.05, 1 - spikes/3)` | not tappable | locked → "–" + "zárva"; no data → "–" + "nincs adat" | same | server (rule engine) |
| 8 | Search door (`KVSearchButton`) | "Receptek, ételek, kamra · Keress, és egy érintéssel rögzítsd" | static | → `KajaSearchPage` (push, `sub = .search`) | always | — | no |
| 9 | Week card (`KVWeekCard`) | rows "Heti menü" (line: "E hét/Jövő hét · még nincs menü / jóváhagyásra vár / jóváhagyva", "Válaszd ki a recepteket hozzá", "Töröm/Most nem tudom betölteni") and "Bevásárlólista" ("Még üres" / "N / M a kosárban") | `EvadMenuStore` (`menu.week.status`, `menu.list.items`) | → `EtelMenuPage(crumb:"Kaja", close:, openRecipes:, picture:, look: EtelLook.kaja)` / `EtelListPage(crumb:"Kaja", close:, openMenu:)` pushed via `navigationDestination(item: $week)` | **only if** `!HiddenAreas.isHidden(.menu)` and `evad?.overview != nil` (a running Rutin season); list row only if `menu.list != nil` | not day-scoped | menu generated by server |
| 10 | **Kaja-célok** card (`KVGoalsCard`) | head "N / M teljesült"; groups "Energia és makrók" (kcal, protein, carbs, fat), "Érd el" (first 3 of fiber, water, creatine, … "+N további cél"), "Ne lépd túl" (sugar, salt, satfat) as bars `érték / cél unit`, "saját cél" tag, over limit in red | `KajaDay.goals[]`→`KVGoal` (water ml→l); `met`: target ≥ 90 % of goal, limit ≤ goal | tap → `KajaGoalsPage` (push) | "nincs adat" per goal with nil value | per day | server |
| 11 | **Makrók** card (`KVMacroCard`) | 3 columns Zsír / Szénhidrát / Fehérje: dot grid fill, `g` or `%` (kcal share, 9/4/4 kcal per g), "cél N g" | `KajaDay.macros` p,c,f + targets | g/% segmented toggle (local `@State grams`, resets on page rebuild) | — | per day | no |
| 12 | **Nettó energia** card | big `net kcal` ("Nettó energia" or "Evett energia (nincs mozgásadat)"), égetett (bolt, `–` if nil), evett; −1500…+1500 gradient scale with marker | `KajaDay.energy {eatenKcal, activeKcal?, netKcal?}` (net = `net ?? eaten − burned`) | not tappable | scale only if burned≠nil or eaten>0; **link to training/recovery**: active kcal comes from movement data | per day | no |
| 13 | **Vércukorhatás ma** card (`KVGlucoseCard`) | estimated day curve 06–23 h with a marker dot per meal (color by band: low "szépen simít", mid "szelídebb domb", high "megdobja"), "becsült" badge, now line, hour labels 6/10/14/18/22 | `glucoseDayCurve(meals:[(hour, band)])` in `BoopCore`; `KajaMeal.glucoseBand` | tap a marker → `onMeal(id)` → meal page | **only if** `!model.meals.isEmpty`; title says "ma" even on past days [read: `:889`] | now line only on today | server band, curve is local math |
| 14 | Section "Minőségi tényezők" + `KVFactorList` | up to 23 rows in fixed set (fiber, plants, legumes, unprocessed, protein, protein-spread, post-workout, macro-balance, water, regularity, veg-fruit, wholegrain, omega3, micros, sugar, salt, satfat, upf, glucose-spike, late-eating, alcohol, processed-meat, fried; + `sensitivity` only if server sends it): gloss icon, name, bar, signed points ("+5", "−3", "0", "–"), chevron | `KajaDay.contributors[]` → `KVFactor` sorted by |points|, missing keys appended with `hasData=false` (dimmed) | tap → `KajaFactorPage` (push, with 7-day timeline) | rows always listed | per day | server rule engine |
| 15 | Section "Idővonal" + empty line | today: "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod."; past: "Erre a napra nincs rögzített étkezés." | — | — | when `meals.isEmpty` | variant | no |
| 16 | **Day grid** (`KVDayGrid`) | hours 06:00–22:00, 58 pt rows, a "+" per hour, meal cards at their time (icon by slot, name, macro chips kcal/protein/carbs/fat, `VKMiniScore`), water-blue now line | `KVModel.meals` (hour from `KajaMeal.at`) | "+" → composer `MealStart(entrance:.pick, at: t)` (`at(hour)`: past hours today, any hour of a past day; a future hour on today opens as "now"); meal card → `MealDetailPage` | VoiceOver per meal "HH:MM, name, N kilokalória, pontszám N" | all hours selectable on past days | meal score AI/rule |

Page-level behaviour: `.refreshable { reload() }` pull-to-refresh (`:225`); toast with "Visszavonás" (`vkToast`, `MealUndo`); loading = `KajaEmptyState` skeleton (page-shaped bones; `-holdLoading YES` keeps it, `ReviewSwitch.holdLoading`), error/offline-without-cache = icon + "Nincs net, és ez a nap még nincs elmentve." / "Most nem tudom betölteni a napot." + Újra (`:396-440`). Over-budget is **not** modelled on Kaja (no budget concept; limit goals turn red). Kímélő/GUIDANCE mode is **not read** anywhere in `Kaja/**`. [read]

Sub-pages (all pushed, all in `Kaja/KajaSubpages.swift`): see §4.

### 2B. EtelRoom-only content (dormant, but the parity contract must keep it reachable)

Head (`NKAreaPage`, `EtelRoom.swift:1171-1188`): eyebrow "Étel · {tab}", orb level, big points `etelDayPoints(day)`, headline/sentence from `etelVerdict`/`etelTabVerdict` ("N kalória van még hátra" / "Ma a keret fölött jársz." / "Ma nincs kalóriakeret" / "Betöltöm a mai étkezéseid"), tabs with Ma badge = pending count, actions Étkezés rögzítése · Ital rögzítése · Frissítés, Ma-tab head overridden by the open window "Most: ebéd" + its suggestion.

**Ma tab** (`Etel/EtelMa.swift`), order of render:

| Element | Data (format) | Source / compute | Interaction | Conditions / states |
|---|---|---|---|---|
| `PendingMealCards` (`Etel/PendingMeals.swift`) | same capture cards as Kaja, with Mentem one-tap save | `store.pending` | Mentem → `store.saveCard` → meal moment; Javítom → composer on card; Újra; Elvetem (confirm); Fotó újra | only when pending |
| KÍMÉLŐ NAP highlight | "Ma nincs kalóriakeret · Azt egyél, ami jólesik… A napot nem értékelem." + "Kikapcsolom a kímélő módot" | `day.fuelMode == "GUIDANCE"` | → `store.endKimelo()` toast | only on a kímélő day |
| Hero (`NKPagedHero`, 2 pages) | p1: ring `még N kcal fér bele` / `a kereten túl −N kcal` / (kímélő) `ma nincs keret N kcal megvan`; "megetted / a kereted", "fehérje / a célod"; 3 macro bars "120/176 g" (eaten only on kímélő); p2 "A NAP MENETE" curve (eaten, planned, target) + note, or "A nap menete az első étkezés után rajzolódik ki." | `FoodDay.consumed/targets`, `FuelPlan.remaining`; `etelRingCentre`, `etelRingFraction`, `etelDayCurve` (`Etel/EtelLogic.swift:441,522,533`) | swipe pages | over budget = negative number in normal colour, never red (owner rule); skeleton "MA EDDIG" with Újra on failure |
| Capture tiles | Fotó (primary) · Leírom · Szokásos | — | `onCapture(.photo/.text/.usual)` → composer | — |
| One glass card per plan window (`windowCards`) | name, `from–to`, MOST badge, total "520 / 600 kcal", logged meal rows (dish photo/art, title, time[+kcal when ≥2 meals], macro line, points ring), or open window body (suggestion text + reason, **Megeszem**, **Kihagyom**, camera), or skipped row (**Visszavonom**), or quiet "Kész, a részletei nincsenek itt." | `FuelPlan.windows[]` (`PlanWindow`: slot, label, from, to, budget, state done/now/pending/missed/skipped, loggedMealIds, suggestion{kind recipe/ingredients, text, reason}); `etelWindowItems(plan:day:)` | "+" per window → composer at window time (`etelWindowCaptureTime`); meal row tap → `MealDetailPage` (nav push); swipe-left Törlés (long swipe deletes) / long-press Megnyitás·Javítás·Törlés / VoiceOver actions (`MealRowActions`; Javítás disabled offline); Kihagyom → `SkipSheet`; Visszavonom → `store.unskip` | Kihagyom hidden on kímélő day; empty line from `etelWindowsEmptyLine`; **training-day budget** appears only in Hét (below) |
| ITALOK card | drink rows (name, "HH:MM · N kcal · N g fehérje", pill "ital") + total kcal | `etelDrinks(day)` (slot == "drink") | row → meal page; same row actions | only if drinks exist; drinks take no window and get no score (composer copy "Beszámít a napi keretbe és a görbébe, de étkezési ablakot nem foglal, és pontot sem kap.") |
| VÍZ card | `ml / target ml`, bar, **+250**, **+500** | `day.consumed.water/targets.water`; `store.addWater(ml)` optimistic, rolls back on failure with idempotent retry key | toast "Víz +250 ml" / "Nem sikerült elküldeni — próbáld újra" | failed state "A vízbevitelt most nem látom." |
| KIEGÉSZÍTŐK card | one row per daypart group "Reggeli mellé · 3" + summary, button **Bevettem** / **Bevéve** (tap again = undo) ; empty text + "A lista szerkesztése" | `EtelStore.groups` from `FoodProtocol` + stash; taken set per day (`SupplementTakenStore`), ticks go through the offline outbox (`SupplementTickHub`) | → `SupplementEditSheet`; toast "x: mind a N bevéve" / "Visszavontam" / "Még küldöm — utána visszavonhatod" | busy disables button; linked reminders ticked |
| Ask row | "Kérdezd meg Boopot az étkezésedről" | — | → `openDestination(.chat)` | — |

**Receptek tab** (`Etel/EtelReceptek.swift`): hero "A RECEPTKÖNYVED" 3 stats (`recipeStats`) + slot mix bar; **ÚJ RECEPT** 4 tiles: Ezt főztem (lit) · Linkből · Fotóból · Receptműhely; carousel **A LEGJOBBAK NEKED** (`recipeTopPicks`, by score); **A KÖNYVTÁRAD** (count, search, slot chips, "Menübe jöhet · N" toggle when a Rutin season exists, rows: photo, name, `etelSlotLabel · kcal · g fehérje`, allergen badges, score ring, tap → `RecipeDetailPage`); empty "Még nincs mentett recepted…".

**Kamra tab** (`Etel/EtelKamra.swift`): hero "A POLCOD" 3 stats + NOVA mix bar; **FELVESZEK EGYET** Vonalkód · Link · Címkefotó · Kézzel → `PantryAddSheet(route:)`; **A KAMRÁD** search (shelf + catalog after ≥2 chars, 350 ms debounce), category chips, rows with "becsült" tag + sensitivity flags + score ring, paging +40; tap → `PantryItemDetailSheet`; **BEÁLLÍTÁSOK** (`EtelSettingsList`): Amit kerülök · Étrend-beállítások · Napi ritmus · Kímélő mód · Kiegészítők listája.

**Hét tab** (`Etel/EtelHet.swift`) — see §7.

### 2C. Ma tab today (food summary)

`MaKajaSlide` (`Ma/MaNapCarousel.swift:62-104`): food photo art, "KAJA" label, optional pill "N pont" (= `KajaDay.score`, today only, loaded by `MaPage.loadFood` `:132-136` via `food.kajaDay(on: Date(), week: false)`), big `kcalSoFar` / `kcalTarget` kcal, three macro chips with bars (protein / carbs ≈ 50 % of kcal target ÷ 4 / fat ≈ 30 % ÷ 9). Source: **`Brief.day`** (`kcalSoFar, kcalTarget, proteinG, proteinTarget, carbsG, fatG`), not the Kaja store. Tap → Kaja page. Slides shown: today `[kaja, sport, health]`, past day `[kaja, sport]` with no points. `MaTimeline` lists meals (kcal/protein chips from `brief.day.meals`), no navigation. `MaRutinScene` shows `trainDayKcal` ("kcal edzésnapon"). [read]

## 3. Capture flows

All food capture goes through one sheet: **`MealComposerSheet(start: MealStart, look: NKRoomLook = EtelLook.room, onDone: (MealSaved?) -> Void)`** (`Etel/Composer.swift:563`), `MealStart.Entrance` = `pick, photo, text, recipe, pantry, barcode, usual, serving, drink, edit` (`:25`). Stages: `pick, working, draft, queued, recipes, pantry, barcode, serving, usuals`. It reads `\.foodClient` (missing → "Most nem érem el · Jelentkezz be újra") and `RitmusEnvironment` (outbox + online). Sheet detent `.large`, `interactiveDismissDisabled` while `.working` or saving, `presentationBackground { EtelGround() }`, corner radius 34.

| Flow | Steps | Confirmation / result | Offline / outbox |
|---|---|---|---|
| **Photo** | entrance `.photo` → camera (`PhotoCapture.cameraAvailable`, else library picker) → pick page (time row "MealTimeRow", photo zone, words) → "Boop elemzi" (online: **background job**, sheet closes with toast "Köszi, elküldtem — szólok, ha kész."; card appears as job card; `MealJobWatcher` drawer "Kész a naplózás — megnézed?" + local notification if backgrounded) → open card → draft ("Ezt látom"/"Nézd át") with items, "Melyik volt?" swap (`DraftSwapSheet`), rename/remove, badges vs sensitivity → Mentem | `MealSaved.of(...)`: scored non-drink meal → **meal moment sheet** (Kaja dial, 5 stars, verdict, 4 values, "Részletek" → `MealMomentDetail` cover); else toast | no net or slow server or model down → `outbox.enqueueMeal`, stage `.queued` ("Eltettem"), chip "Nincs net — a telefonon van, elküldöm, amint lesz." / "A szerver most lassú — elküldtem…" / "Most nem tudok számolni…"; photo stored via `outbox.storePhoto` |
| **Text ("Leírom"/"Szöveg")** | entrance `.text` (keyboard focus) → words → same job path | same | same |
| **Barcode** | `.barcode` → `BarcodeScanView` (VisionKit `DataScanner`, EAN/UPC) → `food.lookup(barcode:)` → found → **ServingConfirm** (per 100 g / label serving / own grams, allergen sentence vs profile) → draft; unknown code → honest screen offering the label photo carrying the code | as above; barcode alone is instant (no model) | lookup needs net |
| **Recipe** | `.recipe` → list "Melyik receptet?" (search + filters) → recipe draft (`useRecipe`) | as above | — |
| **Pantry** | `.pantry` → "Mit a kamrából?" → serving confirm in grams | as above | — |
| **Usuals (Szokásos)** | `.usual` → "Szokásos" list (count-ranked) → chosen usual's items | as above | — |
| **Drinks (Ital)** | `.drink` → "Mit ittál?" + usual drinks chips (`loadUsualDrinks`) → draft; `kind == .drink`: slot "drink", no window, no score | toast only (no meal sheet) | same |
| **Serving ("Megeszem belőle")** | from pantry item page or search row → `MealStart(entrance:.serving, serving: LookupItem)` | as above | — |
| **Edit ("Javítás")** | `MealStart(entrance:.edit, editing: meal)` from a meal row/page → pre-filled draft, saves over (`updateMeal`) | correction = toast, never the moment sheet; never parked | — |
| **Adopt a card** | job card Megnézem/Javítom → `MealStart(card:)` → draft or failed values | Mentem | — |
| **Ezt főztem** (recipe) | Receptek tile → `CookedCaptureSheet(food:, profile:, start: .input/.filled/.review, onSaved:, onSavedLog:)`: speak/type + up to 6 photos → Elemzés → recipe review (rows with "Másik" `ReviewOtherPicker`, "+ Kamrába") → Mentem / "Mentem, és rögzítem mára" | recipe saved to library (+ optional one serving logged → meal moment) | needs net |
| **Recipe import** | Linkből / Fotóból (and text mode) → `RecipeImportHost(mode: .link/.text/.photo, food:, profile:, onSaved:)` → `RecipeImportSheet` review → save | toast "{name} elmentve" | needs net |
| **Receptműhely** | `RecipeWorkshopSheet(food:, profile:, ask:, onSaved:)`: one-turn chat with Boop → draft → same review | same | needs net |
| **Pantry add** | Vonalkód / Link / Címkefotó / Kézzel → `PantryAddSheet(route:, profile:, prefillName:, replacing:, onSaved:)` → one confirm (editable facts per 100 g; "nincs adat" kept for unknowns; a doubtful reading must be looked at); "Pontosítom" (`replacing:`) replaces facts of an estimated food | toast "x a kamrádban" / "x: a pontos adatok a kamrádban" | needs net |
| **Quick logs (from "+")** | Víz → `WaterSheet`; Kiegészítők → `SupplementsSheet` (ticks via outbox) | toast | outbox |
| **Skip / kímélő** | Kihagyom → `SkipSheet(window:, store:, food:, onDone:)` chips Nem vagyok éhes · Nincs időm · Gyomorrontás · Beteg vagyok · Úton vagyok · Egyéb (+ free text); under it kímélő on/off (Beteg / Gyomorrontás / Úton) | skipped kcal leave the budget; only today + last 7 days | "Nincs net — ehhez kell" |

Page hosts must also host the **meal-moment presenter**: `@State MealMomentModel`, `.mealMoment(moment)`, wiring `moment.onToast/onClear/onRefresh/hostStore`, `moment.opened()` on composer appear, `moment.surfaceClosed()` on dismiss, `moment.composerDone(saved, current:)` (`KajaPage.swift:164-174,206-212`). The shell has its own for the "+" path (`ShellView.swift:36,153-165`).

## 4. Sub-pages and sheets

| Name | View + init | Presented as | Reachable from (live) |
|---|---|---|---|
| Score page | `KajaScorePage(model: KVModel, onClose:, onMeal:)` `KajaSubpages.swift:15` — dial 130, "Így jön ki" +/−, per-meal list, week bars, "Hogyan számolunk?" | `navigationDestination(item: $sub)` push | dial tap |
| Factor page | `KajaFactorPage(factor:, model:, days: [String], week: [String:[KVFactor]], dayMeals: [String:[KVMeal]], onSwitch:, onMore:, onClose:, onMeal:)` `:141` — pill row, 7-day (up to 63) chart, hero card, "Ami ma adta/lehúzta", tips, "Mit mér és miért" (`KVFactorCopy`) | `navigationDestination(isPresented:)` | factor row tap (loads `loadFactorWeek` = N parallel `kajaDay(week:false)`) |
| Search page | `KajaSearchPage(onClose:, onLog: (MealStart)->Void, onOpenRecipe: (UUID)->Void, onOpenPantry: (PantryRow)->Void)` `:317` — modes Mind/Receptek/Szokásos/Kamra, filters Kedvencek/Magas fehérje/15 perc alatt/Van itthon, rows with macro chips, "+" logs | push (`sub = .search`) | search door |
| Goals page | `KajaGoalsPage(model:, onClose:, onSet: (String, Double?) async -> Bool)` `:539` + `KVGoalEditor` sheet (`.medium`) | push; editor sheet | goals card; edit hidden when `RutinFeature.enabled` ("A Rutinban módosítod") |
| Meal page | `MealDetailPage(store: EtelStore, initial: Meal, label: String, onSaved:, onDelete: (Meal,String)->Void, onClose:)` `Etel/MealDetailPage.swift:9` — photo head, macro tiles, Boop's evaluation, 8 dimension tiles (→ `DimensionSheet`/`ScoreDimensionDetail` drawers), blood-sugar card (`GlucoseCard` → `GlucoseDetail`), ingredients, Javítás / Törlés bar | push (`KajaItemPages`) | day grid card, glucose marker, score page, factor page rows |
| Recipe page | `RecipeDetailPage(recipeId:, store:, onLogged:, onClose:)` `Etel/RecipeDetail.swift:22` — photo set/remove, score card (`RecipeScoreCard`), "Megeszem 1 adagot", `EtelMenuToggleRow`, hozzávalók, elkészítés, EDDIG log | push | search page recipe row |
| Pantry page | `PantryItemDetailSheet(row:, store:, onEat: (LookupItem)->Void, onToast:, onRefine: (PantryAddRoute)->Void)` `Etel/PantryItemDetail.swift:9` — facts, NOVA, allergen lines, provenance, Megeszem / "+ Kamrába" / Pontosítom | push in Kaja, sheet in Étel room | search page pantry row |
| Pantry add / refine | `PantryAddSheet` (see §3) | `.sheet(item: $kamraSheet)` `.large` | **only `.refine`** from the pantry page in Kaja; `.add` route is not wired in Kaja |
| Composer | `MealComposerSheet` | sheet | "+" hour, job card, search "+" |
| Meal moment | `MealMomentSheet(moment:, onDetails:)` + `MealMomentDetail(meal:, undo:, hostStore:, onSaved:, onClose:)` | sheet + fullScreenCover via `.mealMoment(model)` | after a scored save |
| Calendar | `VKCalendarSheet(selected:, hue:.kaja, latest:, onPick)` | sheet | nav bar button |
| Ready drawer | `KajaReadyDrawer(card:, onOpen:, onLater:)` | `.sheet(item: $watcher.offer)` `.height(330)` | auto, when an analysis completes while the page is open |
| Weekly menu | `EtelMenuPage(crumb: String = "Étel", close:, openRecipes:, picture:, look: = EtelLook.room)` `Etel/EtelMenu.swift:248` (+ `EvadSwapSheet`) | push; needs `.environment(evad)` | week card, chat card, `start: .menu` |
| Shopping list | `EtelListPage(crumb: = "Étel › Hét", close:, openMenu:)` `Etel/EtelList.swift:273` (+ `EvadPastListsPage`, `EvadStaplesPage`) | push | week card, `start: .list` |
| *EtelRoom-only:* Hét day | `HetDaySheet(day: HetDay, store:)` `EtelHet.swift:660` | `.large` sheet | day card |
| *EtelRoom-only:* Dimension | `DimensionSheet(selection:)` | sheet | dimension tiles in MealCard |
| *EtelRoom-only:* Settings | `SensitivitySheet(food:, onSaved: (SensitivityProfile,String)->Void)`, `DietSettingsSheet(food:, onSaved: (String)->Void)` (reads `RutinHub`, `EvadStore` env), `RhythmSheet(food:, onSaved:)`, `SkipSheet(window:, store:, food:, onDone:)`, `SupplementEditSheet(store:)` | `.sheet(item: $etelSheet) { … }.etelSheetStyle()` | settings list at the foot of Kamra, window cards, supplement card |

## 5. Settings reachable from nutrition

| Setting | View | Fields | Reachable today (live) | In EtelRoom |
|---|---|---|---|---|
| Amit kerülök | `SensitivitySheet` | EU-14 allergens, own words, 3 levels, NOVA max-level rule; saves a `SensitivityProfile` that badges everywhere read | **nowhere** [read] | Kamra › BEÁLLÍTÁSOK |
| Étrend-beállítások | `DietSettingsSheet` | macro split preset/own, protein tier, water, fibre, live preview of the day targets, Rutin link | Test › Testadatok (`TestadatokPage.swift:200`) | Kamra › BEÁLLÍTÁSOK |
| Napi ritmus | `RhythmSheet` | meals per day (3 + N snacks), last-caffeine time | Test › Testadatok (`:203`) | Kamra › BEÁLLÍTÁSOK |
| Kímélő mód | `SkipSheet(window: nil, …)` | start (Beteg / Gyomorrontás / Úton) and end; shows `KimeloPeriod` | **nowhere** (also a Kaja-score-free mode) | Kamra › BEÁLLÍTÁSOK, Ma tab highlight |
| Kiegészítők listája | `SupplementEditSheet` | add/remove/re-dose, daypart, "Emlékeztess" reminder row | **nowhere** (ticking is in "+") | Ma tab card, Kamra › BEÁLLÍTÁSOK |
| Kaja-célok | `KajaGoalsPage` + `KVGoalEditor` | per-goal override / "Vissza az automatikusra" via `food.setKajaGoal(key, value, date:)` | Kaja goals card (editing disabled while `RutinFeature.enabled`) | — |
| Menü "Menübe jöhet" | `EtelMenuToggleRow` on recipe page | whether a recipe is in the season menu | recipe page | recipe page |

## 6. Scores and quality

| Score | Scale / display | Produced by | Explained by |
|---|---|---|---|
| **Kaja day score** | 0–100 integer, `VKDialRing` + word (kiváló/jó/közepes/gyenge nap); locked until 40 % of kcal goal logged | server `KajaDay.score` | `KajaScorePage` (plus/minus sums, stacked contributor bar, "Hogyan számolunk?"), factor list |
| **Contributors/factors** | signed points per key (limits subtract), `max`, `valueText`, `mealIds` | server `KajaDay.contributors` | `KajaFactorPage` + `KVFactorCopy` (what / why / tips per key) |
| **Quality / glucose words** | words + fraction / spikes count | server | small cards, no drill-down |
| **Meal score** | `Meal.score` 0…1 → `mealPoints` = round(×100); `VKMiniScore` / `EtelPoints` / `EtelScoreRing` / rosette; 5 stars in the moment sheet | server rule engine + AI note | `MealDetailPage`: `ScoreHeroCard` (verdict, confidence), `ScoreTilesCard` 8 dimensions (macro, micro, who, fat_quality, nova, plant_diversity, energy_density, context, portion — `etelDimensionOrder`), each opens `DimensionSheet`/`ScoreDimensionDetail` (MIT MÉR · MIÉRT ENNYI · A SZÁMOK · HONNAN JÖN · ÍGY JAVÍTHATÓ); a dimension with weight 0 reads "nincs adat" |
| **Glucose band** | low/mid/high, band word only, never a number | `glucoseResponse(of: Meal)` (BoopCore, local rules) | `GlucoseCard` → `GlucoseDetail` drawer; `glucoseNext` coach tips vs computed swaps |
| **Recipe score ("fit")** | 0–100 ring; ranks among own recipes (≥3 scored) | server `Recipe.fit` + `RecipeScoreLogic` local math ("Ha ma megennéd" day bars, "A receptjeid között") | `RecipeScoreCard`, dimension detail pages, `RecipeTipRow` |
| **Pantry food score** | `store.shelfPoints(row)` | server `PantryRow.score` | item page breakdown (`pantryBreakdown`) |
| **Hét day score** | mean of the day's meal scores (points) | `EtelStore.loadWeek` (reads each day's meals) | HetDay pill "N pont az étkezések átlaga"; failure line "a pontszám most nem jött meg" |

## 7. Trends / week (Hét) and observations

Kaja: only the week strip (7 score rings), the score page's "A hét napjai" bars + average line ("A heti átlagod N — ez M ponttal jobb/gyengébb"), the factor page's 7–63-day per-factor timeline (`KVFactorWeekChart`), and `KajaGoal.weekAvg` (decoded, not shown in the live goals card [read: only used by the model]).

EtelRoom Hét tab (`EtelHet.swift`, `hetWeek(...)` pure builder at `:131`): week stepper (Monday–Sunday, ‹ 52 weeks back, never future; `hetRangeLabel`, `hetWeekAgo` "ez a hét / múlt hét / N hete"); hero with 3 numbers (avg kcal vs mean target, avg protein, avg score) over a kcal/protein bar chart (swipe; target dashed line, "átlagos cél" when targets vary); **observation** "A HÉT EGY MONDATBAN" (`hetObservation`: protein shortfall on ≥ half of judged days → "A fehérje N napból M alkalommal elmaradt · Átlagosan X g hiányzott…"; else over budget (>110 %) on ≥ half → "N napból M alkalommal a keret fölött jártál"; else ≥2 skipped days; else "A hét rendben van"; nil with < 2 judged days); **A NAPOK** carousel (day card: kcal / target, protein, pills "edzésnap", "kímélő nap · nem értékelem", "még tart", "még előtted", "nincs rögzítés", "étkezés kihagyva · −N kcal a keretből", score) → `HetDaySheet`; **A HÉT RÉSZLETEI** (rögzített napok N/7, értékelt, kímélő, kihagyott étkezés, "Edzésnap · N · nagyobb kerettel", macro means, note "A mai nap és a kímélő napok nem számítanak bele az átlagokba."). Judging uses the server's `EvadAdherenceDay` when available (`store.weekAdherence`), else local rule (finished, logged, not kímélő). Menu and list cards (`EtelMenuCard`, `EtelListCard`) sit above when a Rutin season exists. Empty: "Erre a hétre még nincs adat…".

## 8. Reuse seams

### 8.1 Views that can be hosted unchanged (each needs `\.foodClient`; most need `EtelStore`)

- `KajaRoot(onClose:, start:)` — whole live page (§1.2).
- `KajaPage(model:…)` — pure scroll body; `KajaEmptyState(problem:, loading:, onClose:, onRetry:)`; `KajaJobCards(cards:, online:, onAction:)`.
- Pure cards (all `Kaja/KajaPage.swift`): `KVGoalBar(goal:, compact:)`, `KVGlucoseCurve(meals:, from:, to:, now:, hourLabels:, onMeal:)`, `KVFactorList(factors:, onTap:)`, `KVFactorRow(factor:)`, `KVFactorBar`, `KVDayGrid(model:, onMeal:, onAdd:)`; (`KVHero`, `KVSmallCards`, `KVSearchButton`, `KVWeekCard`, `KVGoalsCard`, `KVMacroCard`, `KVNetEnergyCard`, `KVGlucoseCard` are `private`: copy or relax access).
- Sub-pages: `KajaScorePage`, `KajaFactorPage`, `KajaSearchPage`, `KajaGoalsPage`, `KVGoalEditor` (§4).
- Item pages: `MealDetailPage`, `RecipeDetailPage`, `PantryItemDetailSheet`, `PantryAddSheet`, `EtelMenuPage`, `EtelListPage`, `MealComposerSheet`, `.mealMoment(_:)`, `CookedCaptureSheet`, `RecipeImportHost`/`RecipeImportSheet`, `RecipeWorkshopSheet`, `SensitivitySheet`, `DietSettingsSheet`, `RhythmSheet`, `SkipSheet`, `SupplementEditSheet`, `HetDaySheet`, `DimensionSheet`.
- Tab bodies (inside any ScrollView/VStack, they emit rows not a page): `EtelMa(store:, onToast:, onRetry:, onCapture:, onCompose:, onDelete:, onCard:, onSheet:, onAsk:)`, `EtelReceptek(store:, onImport:, onWorkshop:, onCooked:, onOpen:, onRetry:, menuOnly: Binding<Bool>)`, `EtelKamra(store:, onAdd:, onOpen:, onRetry:, onSheet:)`, `EtelHet(store:, onOpen:, onRetry:, onStep:)`, `EtelSettingsList(store:, onSheet:)`, `PendingMealCards(store:, onSave:, onEdit:, onRetry:, onDiscard:, onRetryPhoto:)`, `EtelMenuCard(menu:, open:)`, `EtelListCard(menu:, open:)`. They are drawn in the Napkelte look (`NKSectionCard`, `etelSoft`, `nkGlass`) so on a new look they are hostable but visually foreign.

### 8.2 Stores and pure logic

| Object | Key published properties | Key async actions |
|---|---|---|
| `KajaStore(cache: ServerCache?, fetch: (String) async throws -> KajaDay)` (`BoopKit/.../Etel/KajaStore.swift`) | `day: KajaDay?`, `date`, `stale`, `loading`, `problem: FoodFetchError?` | `load(date:)`, `select(date:)`, `refresh()`, `applied(goal)`; KajaRoot builds it as `KajaStore(cache: cache) { try await food.kajaDay($0) }` |
| `EtelStore` (`Etel/EtelRoom.swift:35`, `@Observable @MainActor`, `init(taken:tick:reminders:)` all optional) | `day: FoodDay?`, `dayProblem`, `plan: FuelPlan?`, `planProblem`, `coach: [UUID: MealCoach]`, `photos`, `pending`, `pendingPhotos`, `recipes`/`recipesLoaded`/`recipesProblem`, `profile: SensitivityProfile?`, `shelf`/`shelfLoaded`/`shelfProblem`, `week: FuelWeek?`/`weekOffset`/`weekScores`/`weekAdherence`, `groups`/`protocolRows`/`takenIds`/`busy`, `loading`, `clock`, `ymd` | `load(food:now:extras:)` (day+plan+supplements; `extras:false` = light read), `loadDay`, `loadWords`, `loadRecipes`, `loadShelf`, `loadWeek`/`stepWeek(delta, food:, evad:, now:)`, `refreshPending(box)`, `saveCard(card, box:)`, `addWater(ml)`, `toggle(group)`, `startKimelo/endKimelo`, `unskip(window)`, `logRecipe`, `removeLocally/undoDelete/commitDelete/commitAllDeletes`, `shelfAdded/shelfReplaced`, `recipeSaved`, `profileSaved`, `picture(of:)`, `loadLarge` |
| `FoodClient` (`BoopKit/.../Etel/FoodClient.swift`, `\.foodClient`) | — | `day`, `plan`, `week(from:)`, `coach`, `draft`, `save`, `updateMeal`, `deleteMeal`, `lookup(barcode:)`, `recipes`, `recipe`, `importRecipe`, `cooked`, `createRecipe`, `workshop`, `pantry(query:)`, `addFood`, `quickAddPantry`, `setFacts`, `replaceFood`, `stash`, `water`, `skip/undoSkip`, `sensitivity/setSensitivity`, `dietSettings/setDietSettings/previewDietSettings`, `fuelSettings/setFuelSettings`, `recovery/startKimelo/endKimelo`, `protocol`, `tickGroup(Intakes)`, `deleteIntake`, photo get/attach/delete, plus `kajaDay(_:week:)`, `kajaDay(on:week:)`, `setKajaGoal(_:_:date:)` (`KajaClient.swift`) |
| `MealUndo` (`Etel/MealMomentDetail.swift`) | `pending`, `line` | `delete(meal, title:, in: store)` (optimistic remove, server delete after the toast's ~6 s), `undo()`, `commitAllNow()`; callbacks `onToast/onClear/onCommitted` |
| `MealMomentModel` | `presented`, `details` | `arrive(_:)`, `composerDone(_:current:)`, `opened()/willClose()/surfaceClosed()`; `hostStore`, `onToast/onClear/onRefresh` |
| `MealJobWatcher` | `offer: PendingDraft?` | `observe(cards)`, `finishInBackground(box:)`, `static anyWaiting` |
| Pure builders | | `KVModel(KajaDay, today:, now:, calendar:)`, `KVFactor.all(_:)`, `KVGoal`, `glucoseDayCurve(meals:from:to:step:)`, `glucoseResponse(of:)`, `etelVerdict(day:plan:problem:)`, `etelTabVerdict`, `etelRingCentre/Fraction`, `etelWindowItems(plan:day:)`, `etelWindowTotal`, `etelWindow(of:plan:)`, `etelMealLabel`, `etelWindowCaptureTime`, `etelDrinks/etelDrinkKcal`, `etelDayCurve`, `etelDayPoints`, `mealPoints`, `dimensionRow`, `hetWeek(_:scores:today:scoreFailures:adherence:)`, `hetObservation`, `hetStats`, `hetVerdict`, `recipeStats/recipeTopPicks/recipeSlotMix`, `shelfStats/shelfNovaMix/filterShelf/shelfCategories`, `pantrySensitivity`, `draftBadges`, `supplementGroups`, `huInt` (thin-space thousands, U+2212 minus) |

Preview mode: `Connect/PreviewTransport.swift:427-475` answers `getKajaDay` (3 meals, score 74; `-etelDay empty` → locked, 0 kcal, 960 to unlock) and `getFuelDay`/plan/week variants (`-etelDay over|empty|error|deletefail|photo|pair`, `-previewDrinks YES`, `-previewRecovery YES`).

## 9. Cross-domain links found in code

| Link | Where | What |
|---|---|---|
| Training → food | Kaja net-energy card (`activeKcal` burned, bolt icon); `post-workout` factor (protein within 2 h of a workout); Hét: `FuelDayRollup.plannedMovementKcal` → "edzésnap · +N kcal keret" pill, "Edzésnap · N · nagyobb kerettel"; weekly menu "Edzésnapon többet eszel, pihenőnapon kevesebbet" (`EtelMenu.swift:54`); Rutin scene `trainDayKcal` "kcal edzésnapon" (`MaScenes.swift:122`); recipe slots "edzés előtt/után jó" (`EtelReceptek.swift:135`); supplement dayparts pre/post_workout |
| Sleep → food | `late-eating` factor ("Mennyit ettél a szokásos lefekvésed előtti három órában", `KVFactorCopy`); rhythm setting "koffein-stop"; `alcohol` factor copy "rontja az alvást"; README mentions Évad "Alvás → Étel number" (not located in Etel code [not verified]) |
| Recovery / kímélő | `FoodDay.fuelMode` (GUIDANCE/MAINTENANCE/ESTIMATE), `recoveryCategory`, `recoveryDay`; ring "ma nincs keret", no skip button, no score on Hét; `HetDay.kimelo`; **Kaja ignores `fuelMode` entirely** (§2A) |
| Wellbeing | none found in nutrition code besides the above [not verified beyond grep] |
| Sport skip | `SportSkipSheet` (separate) — not part of nutrition |
| Chat | EtelRoom "Kérdezd meg Boopot az étkezésedről" row → `openDestination(.chat)`; chat cards open Étel (`openScreen("etel"|"lista"|"menu")`); the shell has a global "Kérdezd Boopot" accessory (`VilagosShell.swift:63`) |

## 10. Traps for the Étel tab build

1. **Page-level presentations.** All sheets/covers/destinations hang on `KajaRoot` itself (boop-ios §9: read flags at page level). Re-hosting `KajaPage` alone loses ~15 `@State` presentation bindings; `KajaRoot` also has `.navigationDestination` modifiers that need a surrounding `NavigationStack` (the tab provides one via `VilagosShell`, `:47-58`).
2. **Pushed vs presented.** Shell docs: rooms/scores/chat are *pushed*, never presented, so the shell's own sheets stay free (`VilagosShell.swift:3-6`). A root tab page with its own `.sheet`s is fine; do not use `.fullScreenCover` while the shell's "+" panel overlay is up.
3. **Back / chrome.** `KajaPage` uses `.vkPageBar(onBack: onClose)` and `VKPageHead("Kaja")` / skeleton "Kaja"; shell adds `VKFloatingPlus` only to pushed rooms (`shellPage .room`, `:111-113`). A tab needs `onBack: nil`, and the tab bar already carries the "+" (`openCapture`).
4. **Stale after global "+".** `KajaRoot` does NOT observe `ritmus.shellMealTick` / `mealDraftsTick`; a tab stays mounted, so a meal saved through the shell composer would not refresh it (EtelRoom does: `EtelRoom.swift:1345-1347`; Ma does for drafts: `MaPage.swift:111`). Add both observers. [read; consequence inferred]
5. **Deferred deletes.** `MealUndo` holds a delete for ~6 s; `EtelRoom` commits on disappear/background (`:1184-1190`), `KajaRoot` does not. With a tab, switching tabs fires `onDisappear` while a delete waits — decide explicitly (commit on `scenePhase == .background` as the shell does, `ShellView.swift:166`).
6. **Job watcher scope.** `MealJobWatcher` (drawer + background notification) lives inside `KajaRoot`; with a persistent tab it runs while the tab is mounted only. `watchJobs` polls 2 s/15 s for the life of the view.
7. **Day navigation** exists only in Kaja (week strip + calendar); `EtelStore` is always "today" (`load(now:)`); Kaja loads `etel.loadDay(now: picked)` for photos. Mixing both stores means two day reads per selection.
8. **Water/supplements/drinks/plan/kímélő only in `EtelStore.load(extras:)`**, which Kaja never calls (`loadDay` + `loadWords` only). A merged page must call `load(food:now:)` for today.
9. **Look.** `MealComposerSheet(look:)` defaults to `EtelLook.room`; pushed pages inherit nothing automatically — hand `nkRoomLook` to every destination/sheet (§1.4). `EtelGround()` is the sheet background.
10. **Preview-mode quirks.** `-previewHome etel|…`, `-etelTab`, `-previewDrill/-previewOrb` are read in `KezdolapView` / `MaiView`, which the 4-tab shell no longer launches (`Kezdolap/KezdolapView.swift:341`, `Nap/MaiView.swift:206-215`) → **they do not open the live Kaja page** on this branch [read; "do not work" inferred]. Working flags: `-preview shell -vtab ma|naplo|edzes|test` and `-previewRoom etel [-previewRoomSub menu|list]` (`VilagosShell.swift:217-221`) → `KajaRoot`; `-previewOpen meal|drink|barcode|mealText|capture|water|supplements`; `-previewMealMoment ot|ketto|foto`; `-holdLoading YES`; `-previewOffline YES`; `-previewEmpty YES`; `-etelDay empty` (server answers; Kaja locked); `-previewRecovery YES` has no Kaja effect. A new `-vtab etel` needs adding.
11. **Hét visibility** uses `HiddenAreas.isHidden(.menu)` (false now) in three places (`EtelRoom.swift:1109,1141,1174`; `KajaPage.swift:109,120`); the weekly menu card needs `EvadStore.overview != nil`.
12. **Over-budget convention (Étel):** negative number, normal colour, never red, no streaks, adherence-neutral copy; limit goals on Kaja do go red.
13. **Number format:** `huInt` uses U+00A0 thousands and U+2212 minus; day line uses hu_HU `MMMM d., EEEE`; water goals show litres in Kaja, ml in Étel.
14. **Accessibility already built**: large-Dynamic-Type layout switches (`ViewThatFits`, `AnyLayout`) in Étel Ma; VoiceOver labels per meal/goal; reduced-motion handling in dial/progress. Parity checks should include these.

## 11. Not verified / open questions

- Whether any non-obvious path still instantiates `NapView` with `hue == .fuel` (e.g. a deep link or `-previewDrill fuel`); call-site search found none besides `NapView.swift:65`. [not exercised]
- Exact scoring rules of the Kaja server (weights, 40 % unlock) beyond the in-app copy.
- Whether `GUIDANCE` kímélő days should change the Kaja page (it currently ignores `fuelMode`; the Étel Ma tab is the only place that honours it).
- Behaviour of `.environment(\.nkRoomLook, …)` inheritance into `navigationDestination` in `EtelRoom` (it does not re-apply per destination, unlike Kaja) — not tested.
- The Sensitivity/Supplement/Kímélő screens have **no live entry** today; whether that is intentional (owner hid them) or a regression of the Kaja swap is unknown; contract assumes they must stay reachable.
- Past-day behaviour of job cards, Hét and water/supplements (EtelStore is today-only).
- No simulator run, so rendering, skeleton timing and animation claims are from code only.
