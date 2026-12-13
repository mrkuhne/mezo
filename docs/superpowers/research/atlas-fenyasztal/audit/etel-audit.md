# Boop food area ("Kaja" today, to become "Étel") — function inventory

Audited from code in worktree `.../awesome-neumann-e043a2`, 2026-12-13. Read-only; nothing built or run. Everything below is from code unless marked "not verified". Paths are relative to `ios/`. Hungarian UI strings are quoted as they appear.

## 0. Headline findings (read first)

1. **The food page today is `KajaRoot` -> `KajaPage`** (`Boop/Kaja/KajaPage.swift:10`, `:462`). It is pushed onto the current tab's stack by the shell (`Boop/Shell/VilagosShell.swift:127-130`) for any `RoomEntry(.fuel)`. It is not a tab. Its title is "Kaja".
2. **There is NO `KajaViewModel` class.** `Boop/Kaja/KajaViewModel.swift` only holds plain value types (`KVModel`, `KVFactor`, `KVGoal`, `KVMeal`, `KajaHue`) that turn the server's `KajaDay` into display values. All behaviour (day selection, reload, opening meals, job polling, saving goals) is **private code inside `KajaRoot`**, with `@State` stores. `KajaPage` is a pure presentational view fed by a `KVModel` plus ~10 closures. So "a new view on the same view model" means: **a new view with the same init signature as `KajaPage`, dropped into `KajaRoot.page`** (section 4).
3. **The old Étel room (`EtelRoom`, tabs Ma/Hét/Receptek/Kamra, `Boop/Etel/EtelRoom.swift:1037`) is unreachable.** Its only host is `NapView`'s `drill` (`Boop/Nap/NapView.swift:63-65`), which `VilagosShell.roomPage` bypasses for `.fuel` (`VilagosShell.swift:127-131`); the other path is the unreferenced `KezdolapView` (`Shell/ShellView.swift:136`: "stays in the code, unreferenced"). The Étel room's own features (supplement list editor, skip/kímélő mode, "Ezt főztem", recipe import, pantry add routes, sensitivity editor, Hét week bars, drinks/water cards) therefore have **no door today** (table 2.3).
4. Many reusable screens from `Etel/` ARE reachable from Kaja: meal composer, meal page, recipe page, pantry item page, pantry "Pontosítom" sheet, weekly menu + shopping list, meal-result sheet, score dimension drawers, glucose drawer, "Melyik volt?" swap sheet (sections 2.1, 2.2).
5. **Water, supplements, drink, photo/text/barcode/recipe/pantry capture are NOT on the Kaja page itself.** They come from the global "+" panel (`Capture/CaptureSheet.swift`), which the shell floats over every pushed room page including Kaja (`VilagosShell.swift:105-108`). Kaja only shows water as the "Víz" goal bar and "Víz" quality factor.
6. README flags `-previewHome etel`, `-etelTab`, `-etelSheet`, `-mealDim` (with `-etelSheet meal`) are **dead in the current shell** (read only inside `EtelRoom`/`EtelMa`/`KezdolapView`). Working flags: section 7.

---

## 1. Page structure of Kaja today (top to bottom)

Scroll view, `VStack(spacing: VK.gap)`, bottom padding 120 (`KajaPage.body`, `KajaPage.swift:483-515`). Nav bar (`.vkPageBar(onBack:)`): back arrow = `onClose` (pops the stack) and a calendar button (`VKCalendarButton`) in the page bar = `onCalendar` (exact position not verified). A floating "+" (`VKFloatingPlus`, raised) sits over the page = global capture panel (`VilagosShell.swift:107`). Pull-to-refresh = `reload()`.

| # | Block | What it shows | What you can do -> where it leads | When visible |
|---|---|---|---|---|
| 1 | **Hero panel** `KVHero` (`:517`) on `VKHeroPanel(.kaja)` | `VKPageHead("Kaja", line: dateLine)`: date line "MMMM d., EEEE" in hu_HU, prefixed "Ma · " when the shown day is today. **Week strip** (`VKWeekStrip`): 7 days Mon-Sun from the server (`model.week`), letters H K Sze Cs P Szo V, day number, a ring mark = that day's score/100 (no mark when the day has no score), selected day highlighted, today marked. **Dial** (`VKDialRing`, size 168): score 0-100 in the ring plus one word: >=80 "kiváló nap", >=65 "jó nap", >=45 "közepes nap", else "gyenge nap"; flanked by drawn fork (`KVFork`) and knife (`KVKnife`) (`KajaCutlery.swift`). **One sentence under the dial** (see states). | Tap a week day -> `onPick(date)` = load that day (`KajaRoot.select`). Tap dial/cutlery -> `onScore` -> pushes **Kaja-pontszám page** (2.1 #1). Calendar button -> calendar sheet. | Always (once the day has loaded). |
| 1a | Hero line states | Locked today: "Rögzíts még **N kcal**-t a mai pontszámhoz." (N = `kcalToUnlock`). Locked past day: "Kevés rögzítés ezen a napon." Scored: summary "Legtöbbet ad: <factor>. Legtöbbet von le: <factor>." (variants: only plus -> "...Semmi nem húzza le."; only minus; none -> "Ehhez a naphoz még kevés az adat."). No score, not locked: today "Még nem rögzítettél ma." / past "Erre a napra nincs rögzítés." Dial state: `.locked` / `.nodata` / `.normal`. | - | Always. |
| 1b | Stale line | "Nincs net — a legutóbb mentett állapot" with wifi.slash icon | - | `store.stale` (a refresh failed but a cached day is shown). |
| 2 | **Job cards** `KajaJobCards` (`KajaJobCards.swift:8`) | One glass card per background capture (`PendingDraft`): state label + time of capture, title (draft title, else the typed text, else "Fotó az étkezésről"/"Étkezés"), one line, and per state: **waiting**: "Boop elemzi" + animated progress line, "Szólok, ha kész — addig mehetsz tovább." (offline: label "A telefonon van", line "Nincs net — a telefonon van, elküldöm, amint lesz.", no progress line). **ready**: "Kész · jóváhagyásra vár", summary "6 tétel · 512 kcal · egynél nem vagyok biztos". **failed**: "Nem sikerült" + reason text. **photoWaiting**: "A fotó még a telefonon van" / "Az étkezés elmentve, a fotó feltöltése még hátravan." | ready: **Megnézem** -> opens composer on the draft (`MealStart(entrance:.pick, card:)`); **Elvetem** -> confirmation "Biztosan elveted? A kártya és a fotó véglegesen törlődik." (Elvetem / Mégsem). failed: **Újra** (retry + flush), **Elvetem**. photoWaiting: **Fotó feltöltése** (toast "A fotó felment" / "A fotót most nem tudom feltölteni"). | `pending` non-empty (from `EtelStore.pending`, refreshed every 2 s while any is waiting else every 15 s, plus on app-active). |
| 3 | **Small cards** `KVSmallCards` (`:593`), two side by side | **Minőség**: one word (server `quality.word`, first letter capitalised, e.g. "Jó"), tick bar (`quality.fraction`), "N pozitív tényező" (count of factors with points>0). **Vércukorhatás**: one word (server `glucose.word`, e.g. "Egy kiugrás"), tick bar `max(0.05, 1 - spikes/3)`, "nem volt nagy kiugrás" or "N várható kiugrás". | Not tappable. | Always. Locked day: value "–" and "zárva"; no data: "–" and "nincs adat". |
| 4 | **Search door** `KVSearchButton` (`:625`) | Magnifier, "Receptek, ételek, kamra", "Keress, és egy érintéssel rögzítsd" | -> **Keresés page** (2.1 #3) | Always. |
| 5 | **Weekly menu / shopping list card** `KVWeekCard` (`:649`) | Row "Heti menü" + status line: "Töltöm" / "Most nem tudom betölteni" / "Válaszd ki a recepteket hozzá" (seeding) / "E hét · még nincs menü" / "Jövő hét · jóváhagyásra vár" / "... · jóváhagyva". If a list exists: row "Bevásárlólista" + "Még üres" or "K / N a kosárban". | -> Heti menü page / Bevásárlólista page (2.1 #5, #6) | Only when a running Rutin exists (`evad?.overview != nil`) and area `.menu` not hidden (it is not). Else the `menu` parameter is nil and the card is absent. The list row only when `menu.list != nil`. |
| 6 | **Kaja-célok card** `KVGoalsCard` (`:697`) | Header "Kaja-célok" + "M / N teljesült" (goals with a value that meet target: target kind value >= 90 % of goal, limit kind value <= goal). Three groups, each goal as `KVGoalBar` (drawn icon, name, "saját cél" tag if overridden, "value / goal unit", capsule bar; limit bars show a tick at the limit and turn red when over; no value -> "nincs adat"): **ENERGIA ÉS MAKRÓK** (kcal, protein, carbs, fat), **ÉRD EL** (first 3 targets; "+N további cél"), **NE LÉPD TÚL** (sugar, salt, satfat). Water in litres, kcal/g otherwise. | Whole card tap -> **Kaja-célok page** (2.1 #4) | Always. |
| 7 | **Makrók card** `KVMacroCard` (`:769`) | Title "Makrók", **g / %** segmented switch (local `@State grams`). Three columns Zsír, Szénhidrát, Fehérje: dot matrix (8x6, `v/goal`), value "N g" or "N %" (share of kcal: g x 9/4/4 over the total), drawn macro icon + word, "cél N g". | Toggle g/% (no navigation). | Always. |
| 8 | **Nettó energia card** `KVNetEnergyCard` (`:817`) | Big number `net` kcal (`model.net`, else eaten - burned), label "Nettó energia", or "Evett energia (nincs mozgásadat)" when burned is nil. Right: "égetett" (bolt icon, active kcal or "–") and "evett" (kcal icon, eaten kcal). Scale `KVNetScale`: gradient bar -1500...+1500 with a knob, labels -1500 -750 0 +750 +1500 (hidden from VoiceOver). | Not tappable. | Always; the scale only when `burned != nil || eaten > 0`. |
| 9 | **Vércukorhatás ma card** `KVGlucoseCard` (`:884`) | Head "Vércukorhatás ma" with pill "becsült" (estimated). Curve `KVGlucoseCurve` over 06:00-23:00 (hour labels 6, 10, 14, 18, 22), built client-side by `glucoseDayCurve` from each meal's band; gaps break the line; a "now" line (today only); one dot per meal at its time coloured by band. Legend: "szépen simít" (low), "szelídebb domb" (mid), "megdobja" (high). | Tap a meal dot -> that meal's page (`onMeal`). | `!model.meals.isEmpty`. Title says "ma" even for past days (curve then spans the whole day). |
| 10 | **Section "Minőségi tényezők" + factor list** `KVFactorList` (`:986`) | Every factor, always listed: sent ones sorted by |points|, then the unsent ones with dash and dimmed (note "Ehhez a naphoz még nincs adat."). Row: drawn icon in the factor's own colour, name, bar (`KVFactorBar`; limits show a threshold tick, red when over), whole points "+8" / "−3" / "0" (green/red/grey). 23 listed keys in fixed order: fiber, plants, legumes, unprocessed, protein, protein-spread, post-workout, macro-balance, water, regularity, veg-fruit, wholegrain, omega3, micros, sugar, salt, satfat, upf, glucose-spike, late-eating, alcohol, processed-meat, fried; plus "sensitivity" (Érzékenység) only if the server sends it. Hungarian names are in `KVFactor.table` (`KajaViewModel.swift:61-86`). | Tap a row -> **factor page** (2.1 #2). | Always. |
| 11 | **Section "Idővonal" + day grid** `KVDayGrid` (`:1062`) | Hour grid 06:00-22:00 (58 pt rows), a "+" on every hour, a blue "now" line on today, meals as small cards positioned at their time: slot icon (cup = breakfast, bag = snack, mug = drink, fork = rest), name, four macro chips (kcal, protein, carbs, fat), mini score badge (`VKMiniScore`). Meals outside 6-23 clamp to the edges. Empty text above the grid: today "Még nem rögzítettél ma. Az órák melletti + jellel bármikorra beírhatod." / past "Erre a napra nincs rögzített étkezés." | Tap a meal -> **meal page** (2.1 #7). Tap "+" on an hour -> meal composer at pick stage stamped to that hour (`onAdd(hour)`; see section 5 for the time rule). | Always. |

### Page-level states

| State | What the user sees | Code |
|---|---|---|
| First load (no cache) | `KajaEmptyState` skeleton: head "Kaja" / "Töltöm a napot", week-strip bones, dial bone, card bones | `KajaPage.swift:396-460`; forced by `-holdLoading YES` (`ReviewSwitch.swift`) |
| Load failed, nothing cached | Page with head, icon and text: offline "Nincs net, és ez a nap még nincs elmentve." (wifi.slash) / other "Most nem tudom betölteni a napot." (triangle); button **Újra** (reload); back button | same |
| Cached day, refresh failed | Full page + stale line (1b) | `KajaStore.stale` |
| Cached day, refresh running | Full page immediately (cache up to 7 days old for any day), fresh data replaces it | `KajaStore.load` (BoopKit `Etel/KajaStore.swift`) |
| Locked day (under 40 % of the kcal goal logged) | Dial locked, small cards "–" / "zárva", unlock sentence | `KVModel.locked`; copy in `KajaScorePage` "Hogyan számolunk?" |
| Empty day | Dial no-data, "Még nem rögzítettél ma", empty timeline text, glucose card hidden | |
| Past day | Same page; "Ma · " prefix gone; no "now" line; fully editable (section 5) | |
| Offline | Job cards switch to "A telefonon van"; composer shows an offline chip; day read falls back to cache | `online` param from `RitmusEnvironment.online` |

---

## 2. Every reachable sub-page, sheet and flow

### 2.1 Pushed pages and sheets opened from the Kaja page (all verified call sites)

| # | Name | How you get there | What it does | Entry point (type, file:line) |
|---|---|---|---|---|
| 1 | **Kaja-pontszám** page | Tap dial/cutlery | Dial (130) + word + "A heti átlagod N — ez M ponttal jobb/gyengébb" line; card "Így jön ki" (sum of positives "+X", of negatives "−Y", total score, a segmented bar with one slice per factor: coloured positives, red negatives); section "Étkezésenként" (time, name, mini score; tap -> meal page); section "A hét napjai" (bar chart of the 7 scores, letters); "Hogyan számolunk?" explanation text (positives total max 100, limits subtract, missing data drops out, opens at 40 % of kcal goal). | `KajaScorePage(model:onClose:onMeal:)` `Kaja/KajaSubpages.swift:15`; opened by `KajaRoot.sub = .score` (`KajaPage.swift:79-81`) |
| 2 | **Factor page** (one quality factor) | Tap a factor row | Pill row of all factors (switch factor in place), 7-day (up to 63 days, "more" loads +14) bar chart of the factor (tap a day to look at that day), hero card (points, value text, max), "Ami ma adta" / "Ami ma lehúzta" (meals that gave/cost points; tap -> meal page), "Hogyan javíts rajta"/"Hogyan kerüld" tips, "Mit mér és miért" copy per key (`KVFactorCopy.of`, 24 texts), "Vissza a naphoz" when another day is picked. | `KajaFactorPage(factor:model:days:week:dayMeals:onSwitch:onMore:onClose:onMeal:)` `KajaSubpages.swift:141`; `KVFactorPills` `:656`; `KVFactorWeekChart` `:693`; presented by `navigationDestination(isPresented:)` `KajaPage.swift:93-103`; data via `KajaRoot.loadFactorWeek` (`:253`) |
| 3 | **Keresés** page | Search door | Text field "Recept, étel, termék"; mode pills **Mind / Receptek / Szokásos / Kamra**; filter chips **Kedvencek, Magas fehérje (recipe >=25 g/serving, pantry >=15 g), 15 perc alatt, Van itthon**; result rows (recipe "recept · N perc · adagonként", usual "szokásos · N×", pantry "kamra · brand · 100 g-onként") with kcal/protein chips. Row tap opens the thing (recipe page / pantry item page); the "+" on a row logs it (opens the composer pre-filled). Pantry query also searches the catalog server-side (300 ms debounce). States: skeleton "Töltöm a listát"; "Nincs találat ezekkel a szűrőkkel." / "Nincs találat erre: „x”."; load fail "Most nem érem el a listákat. Húzd le, vagy próbáld újra később." | `KajaSearchPage(onClose:onLog:onOpenRecipe:onOpenPantry:)` `KajaSubpages.swift:317`; reads `food.recipes()`, `usuals()`, `pantry()` |
| 4 | **Kaja-célok** page | Goals card | Intro text; sections Energia és makrók / Érd el (ALL targets, incl. micros the server sends: creatine, potassium, magnesium, calcium, iron, zinc, vitc, vitd, b12, folate) / Ne lépd túl; each with a bar and "Automatikus: N unit" or "Automatikusan számolva". Edit: **"Átírom"** opens `KVGoalEditor` (number field, **Mentem**, **Vissza az automatikusra** when overridden). **But**: with `RutinFeature.enabled` (default true, `Rutin/RutinHub.swift:7-12`) the button is replaced by the text "A Rutinban módosítod", so today goals are read-only here. | `KajaGoalsPage(model:onClose:onSet:)` `KajaSubpages.swift:539`; `KVGoalEditor` `:598`; save = `KajaRoot.setGoal` -> `FoodClient.setKajaGoal`; failure toast "Most nem sikerült elmenteni — próbáld újra." |
| 5 | **Heti menü** page | Week card row (or chat "menu" card, or shell route sub "menu") | Weekly menu of the running Rutin: status banners (seeding: "Kiválasztom" -> goes to search; none: "Összeállítom most"; proposed: "Jóváhagyom" + "Kérek másikat"; approved: "Jövő heti menü"), paged carousel "A hét napjai" with meal cards (tap -> `EvadSwapSheet` "Mi legyen helyette?"), "Offline vagy, ez a N menü." line, info row "N recept jöhet menübe". Menu generation is AI/server side. | `EtelMenuPage(crumb:close:openRecipes:picture:look:)` `Etel/EtelMenu.swift:248` (body `EtelMenuBody` `:13`, swap `EvadSwapSheet` `:181`); presented by `KajaRoot.week` (`KajaPage.swift:106-117`) |
| 6 | **Bevásárlólista** page | Week card row / shell sub "list" | Items from the approved menu (tick = in the basket, remove), staples chips, "Megosztás" (share), links "Korábbi listák" -> `EvadPastListsPage` (`EtelList.swift:144`) and "Szokásos tételek" -> `EvadStaplesPage` (`:203`), link to the menu. | `EtelListPage(crumb:close:openMenu:)` `Etel/EtelList.swift:273` |
| 7 | **Meal page** (logged meal or drink) | Tap a meal (timeline, glucose dot, score page row, factor page row, "Részletek" in the result sheet) | Photo head, pills (slot, time, "N tétel"), macro tiles "EZ AZ ÉTKEZÉS"/"EZ AZ ITAL", Boop's verdict + summary + score (`ScoreHeroCard`), **8 dimension tiles** (Makrók, Feldolgozottság (NOVA), WHO, Rost, Zsírminőség, Növényi változatosság, Energiasűrűség, Napi helyzet; "nincs adat" when missing) each opening a drawer, blood-sugar card -> drawer, "MIBŐL ÁLLT" ingredient rows grouped by recipe. Bottom bar: **Javítás** (opens composer pre-filled, saves over the meal) and **Törlés** (page closes, toast "Töröltem: x" with **Visszavonás** for 6 s, then server delete). Offline: both buttons dimmed with a line (`etelEditOfflineLine`). | `MealDetailPage(store:initial:label:onSaved:onDelete:onClose:)` `Etel/MealDetailPage.swift:9`; wrapper `KajaItemPages` `KajaPage.swift:343-380`; delete = `MealUndo.delete` (`Etel/MealMomentDetail.swift:58`) |
| 8 | Dimension drawer | Tap a dimension tile (meal, recipe or pantry page) | What it measures, why this number, coverage, Boop's note, weakest/strongest flag, "improve" tips. | `ScoreDimensionDetail` `Etel/ScoreDimensionDetail.swift:68` (called from MealDetailPage:128, RecipeDetail:235, PantryItemDetail:49) |
| 9 | Blood-sugar drawer | Blood-sugar card on the meal page | The meal's estimated response curve + coach tips. | `GlucoseDetail` `Etel/GlucoseViews.swift:167` (MealDetailPage:133) |
| 10 | **Recipe page** | Search row (recipe) | Photo head, pills (category, time, servings, NOVA), "EGY ADAG" macros, "Menübe jöhet" toggle (menu eligibility), photo add/replace/delete (camera or library, "Fotó törlése" dialog), score card with 8 dimensions + rank + tips + thumb vote (AI-written explanation, polled), sensitivity warnings, ingredients, steps, history of when it was logged. Bottom bar **Megeszem 1 adagot** (logs one serving now -> result sheet). No recipe edit/delete in this page (not found in code). | `RecipeDetailPage(recipeId:store:onLogged:onClose:)` `Etel/RecipeDetail.swift:22`; score card `RecipeScoreCard` `RecipeScoreCard.swift:9` |
| 11 | **Pantry item page** | Search row (pantry) | Category pill, facts per 100 g/ml, NOVA, score + dimensions (shelf/catalog), "PONTOSÍTOM" card when shelf facts are estimated. Buttons: **Megeszem belőle** (-> composer serving confirmation), **A kamrámba** (catalog food -> shelf; toast "x a kamrádban"/"Nincs net — ehhez kell"), **Pontosítom** -> pantry add sheet in replace mode. No shelf-item delete in code. | `PantryItemDetailSheet(row:store:onEat:onToast:onRefine:)` `Etel/PantryItemDetail.swift:9` |
| 12 | **Pantry add/refine sheet** | "Pontosítom" on an estimated shelf food | Routes: barcode / link / label photo / manual; stages route -> reading ("Egy pillanat") -> confirm ("Nézd át") -> saved; toast "x: a pontos adatok a kamrádban". Only the *refine* route is reachable; the "add a new food" entry (`.add`) is wired but nothing in Kaja sets it. | `PantryAddSheet(route:profile:replacing:onSaved:)` `Etel/PantryAdd.swift:153`; `KamraSheet` handling `KajaPage.swift:135-160` |
| 13 | **Meal composer sheet** | Hour "+", search "+", job card "Megnézem", meal page "Javítás", ready-drawer, and the global "+" food chips | See section 3. | `MealComposerSheet(start:look:onDone:)` `Etel/Composer.swift:563`; `MealStart` `:24`; hosts: `KajaRoot` (`KajaPage.swift:164-173`) and `ShellView` (`Shell/ShellView.swift:174`) |
| 14 | **Meal result sheet** (after a save with a score, not for drinks) | Automatic after saving | "A NAPOD RÉSZE LETT", meal title, time, "BOOP ÉRTÉKELÉSE", verdict + quiet lines (e.g. "a fotó még a telefonon vár"), buttons **Részletek** (opens meal page after the sheet closes) and **Vissza a naphoz**. Presenter handles races; falls back to a toast. | `MealMomentSheet` `Etel/MealMomentSheet.swift:9`; `MealMomentModel` `Etel/MealMoment.swift:83`; `.mealMoment(moment)` `KajaPage.swift:174`; details page `MealMomentDetail` `Etel/MealMomentDetail.swift:8` |
| 15 | **"Kész a naplózás" drawer** | Auto, when a background analysis becomes ready while the app is open (once per capture) | "Boop · kész", "Kész a naplózás — megnézed?", slot - title - summary; **Megnézem** (-> composer on the draft) / **Később**. Also a local notification when the app went to background first (route "kaja"). | `KajaReadyDrawer` `Kaja/KajaJobCards.swift:141`; `MealJobWatcher` `Etel/MealJobWatcher.swift:11` |
| 16 | **Calendar sheet** | Calendar button | Month grid (Mon-first, hu_HU), future days not pickable (`latest: Date()`), "Ma" button. | `VKCalendarSheet(selected:hue:latest:onPick:)` `BoopKit/Sources/BoopDesign/Vilagos/VKCalendar.swift:24`; `KajaPage.swift:176-181` |
| 17 | "Melyik volt?" swap sheet | A line in a composer draft marked uncertain | Alternatives for one draft line. | `DraftSwapSheet` `Etel/DraftSwapSheet.swift:7` (Composer.swift:655) |
| 18 | Barcode scanner | Composer "Vonalkód" | Live camera scan (VisionKit) or typed code (8-14 digits); results: looking / found -> serving confirmation / miss -> "Lefotózom a címkét" / "Leírom szavakkal" / failed (offline vs error) with "Újra". | `BarcodeScanView` `Etel/BarcodeScanner.swift:154`; `ServingConfirm` `Etel/ServingConfirm.swift:10` |
| 19 | Camera / library | Composer photo, recipe photo, pantry label | `CameraPicker` `Etel/PhotoCapture.swift:15` (`PhotoCapture.cameraAvailable` else library `.mealPhotoLibrary`). |
| 20 | Toast + undo | Delete, goal save failure, recipe/pantry messages | `.vkToast($toast, action: undo.action(for:))` with "Visszavonás" (`KajaPage.swift:182`, `KajaSubPageChrome` `:382`). |

### 2.2 Doors outside the Kaja page that feed food (reachable)

| Name | How you get there | What it does | Entry point |
|---|---|---|---|
| Global "+" panel, group **Étkezés** | Floating "+" (shell tab-bar "+" or the floating plus on pushed pages) | Six chips: **Fotó, Szöveg, Vonalkód, Recept, Kamra, Ital** -> each opens the meal composer at that entrance (`MealStart` stamped "now"). | `CaptureSheet` `Capture/CaptureSheet.swift:63`; chips `allFoodChips` `:116-122`; handling `Shell/ShellView.swift:62-96` |
| "+" panel, **Víz** | "+" > Gyors rögzítés | Sheet "Víz" "Mennyit ittál?": 100 / 200 / 300 / 500 / 750 ml (labels via `waterLabel`); one tap sends `food.water(ml:date:now…)`; toast "Víz +N ml". Offline: "Nincs net — a vizet csak nettel tudom elküldeni. Próbáld újra, ha van." (no outbox). Hint text still says "Az Étel szoba Ma lapján ugyanez a számláló áll." (stale, that screen is gone). | `WaterSheet` `Capture/QuickSheets.swift:75` |
| "+" panel, **Kiegészítők** | "+" > Gyors rögzítés (also Napló row "Kiegészítők", today only) | Sheet listing the user's supplement groups (reggel, napközben, este...) each "N tétel" with **Bevettem** / "Bevéve" toggle (one tap = whole group, second tap undoes). Empty: "Még nincs kiegészítő listád — Az Étel szoba beállításaiban állítod össze" (that editor is unreachable, see 2.3). Linked reminders are ticked too. | `SupplementsSheet` `Capture/QuickSheets.swift:328`; logic `EtelStore.toggle` (`EtelRoom.swift:877`) |
| Ma "A mai napod" Kaja slide | Ma page carousel | Kcal so far / target and macro bars, "N pont"; tap -> Kaja page. | `MaKajaSlide` `Ma/MaNapCarousel.swift:62`; `MaPage.swift:264` -> `onRoom(RoomEntry(.fuel))` |
| Napló rows | Napló page | "Víz" row with value "X / Y" and a **+2 dl** button (`EtelStore.addWater(200)`), "Kiegészítők" row (-> supplements sheet), "Kaja-pontszám" row (score ring, not tappable), Koffein / Alkohol day-mark steppers, past-day sheet shows the meal photos. | `Naplo/NaploPage.swift:256-321`; `Naplo/NapokTab.swift:231-300` |
| Chat cards | Boop chat | Screen links "etel" -> Kaja, "lista" -> shopping list, "menu" -> menu (`VilagosShell.openScreen` `:142-150`); action cards for meal, water, supplement, recipe, menu, pantry, food settings exist (`BoopChat/ChatActionCard.swift`; behaviour not verified in detail). Chat attach sheet has "Étel rögzítése" (`ChatPhotos.swift:40`). | |
| Testadatok (Test tab) | Test tab > Testadatok page > "Kaja beállítások" card | **Kaja beállítások** -> `DietSettingsSheet` (macro split preset/own, protein tier, water, fibre, live preview of day targets; Mentem); **Koffein-stop** (Rutin on) or **Napi ritmus** (Rutin off) -> `RhythmSheet` (meals+snacks per day, last caffeine time). | `TestadatokPage.swift:530-546`, sheets `:199-204`; `DietSettingsSheet` `Etel/DietSettings.swift:89`; `RhythmSheet` `Etel/RhythmSettings.swift:58` |
| Rutin wizard recipe step | Rutin setup | "Receptműhely": Boop invents a recipe from a request within the user's rules (one chat turn at a time) -> review -> save. | `RecipeWorkshopSheet` `Etel/RecipeWorkshop.swift:61`, used at `Rutin/RutinSteps.swift:1136` |
| Weekly review flow | Sunday "Heti átnézés" | Opens `EtelMenuPage` | `Evad/Review/WeeklyReviewFlow.swift:85` |
| Habit chain | Szokások breakfast step | Maps to `RoomEntry(.fuel)` -> Kaja | `Szokasok/SzokasokKit.swift:23` |
| Meal-ready notification | Tap | `RitmusRouter.go(.room(RoomEntry(.fuel)))` -> Kaja | `Nap/BedtimeReminder.swift:202` |

### 2.3 Code that exists but is UNREACHABLE today (no door; all inside the dead `EtelRoom`)

| Feature | Type, file:line | Notes |
|---|---|---|
| The Étel room shell (tabs Ma / Hét / Receptek / Kamra) | `EtelRoom` `Etel/EtelRoom.swift:1037`; tab enum `EtelTab` `EtelLogic.swift:22` | Host only via `NapView` drill / `KezdolapView` (unreferenced). |
| Étel "Ma" tab: kcal ring hero + curve, "ways to record" row, one card per planned window (breakfast etc., with skip), drinks, water counter (add), supplement group tick cards, pending cards, ask row | `EtelMa` `Etel/EtelMa.swift:10`; `PendingMealCards` `PendingMeals.swift:9` | The water *counter display* and "Ital" list are no longer shown anywhere in the new shell. |
| Hét tab: 7 days vs water-line, protein, day scores, skipped meals, kímélő days, totals, week stepper, day sheet | `EtelHet` `EtelHet.swift:261`; `HetDaySheet` `:660` | |
| Receptek tab: library, filters, mix bars, **import** (link / pasted text / photo -> review) and **workshop**, **"Ezt főztem"** | `EtelReceptek` `EtelReceptek.swift:176`; `RecipeImportSheet` `RecipeImport.swift:638` (modes link/text/photo); `CookedCaptureSheet` `CookedCapture.swift:22` (say/type what you cooked + up to 6 photos + "Elemzés" -> same review); host `RecipeImportHost` `EtelRoom.swift:1021` | Workshop alone is reachable via Rutin. Review pieces `ReviewBody`, `ReviewOtherPicker` are only used by these. |
| Kamra tab: shelf search, categories, catalog, four add routes (barcode, link, label photo, manual) | `EtelKamra` `EtelKamra.swift:242`; add `PantryAddSheet` (only the *refine* mode is reachable) | |
| "Amit kerülök" (allergen levels, own words, NOVA rule) | `SensitivitySheet` `SensitivitySettings.swift:112` | Only in `EtelRoom.swift:1269`. Sensitivity still *applies* (composer reads `food.sensitivity()`, badges) but cannot be edited here; chat "foodSettings" card is the other writer (not verified). |
| Supplement list editor (add / remove / re-dose) | `SupplementEditSheet` `SupplementGroups.swift:9` | Only in `EtelRoom.swift:1279`; the "+" Kiegészítők sheet says it is set up there. |
| "Kihagyod?" meal skip with reason + kímélő mód on/off | `SkipSheet` `SkipSheet.swift:57`; `EtelStore.startKimelo/endKimelo/unskip` | Only in `EtelRoom.swift:1275-1277`. |
| Dimension sheet from the old room, `EtelMenuCard`/`EtelListCard` in Hét | `DimensionSheet` `DimensionSheet.swift:7`; cards `EtelMenu.swift:279`, `EtelList.swift:303` | Replaced in Kaja by the week card. |

---

## 3. Data-entry flows

All meal capture goes through ONE composer: `MealComposerSheet` -> `MealComposerHost` (private, `Composer.swift:~590`) -> `MealComposerModel` (`:49`). Sheet title "Rögzítés · <slot> · <HH:mm>" (drink: "Ital · HH:mm"); `NKSheetFrame(hue:.fuel)`; opened in Kaja look (`EtelLook.kaja`) from both hosts. Stages: `pick, working, draft, queued, recipes, pantry, barcode, serving, usuals`. Entrances (`MealStart.Entrance`): `pick, photo, text, recipe, pantry, barcode, usual, serving, drink, edit`.

**Common pick stage ("Mit ettél?" / drink "Mit ittál?")**: offline chip if offline; **time row** `MealTimeRow` "MIKOR ETTED/ITTAD": chips Most / fél órája / 1 órája / 2 órája / Tegnap / Más időpont (compact date+time picker, range: start of day 6 days ago up to now; the server refuses older, so older times are clamped; a redated old capture shows "Ez a rögzítés több mint egy hete készült, ... a mai napra kerül."); photo zone ("Fotózd le a tányért" / "Fotózd le a poharat", button "Fotózok" or "Képet választok" when no camera, "Képtárból"; once chosen: thumbnail, "Másik kép", "Törlöm"); words field ("VAGY ÍRD LE" / "SEGÍTS BOOPNAK A FOTÓHOZ"); optional barcode pill "Vonalkód: N — a vázlathoz teszem" with "Töröl"; submit button "Kiszámolom" / "Kiszámolom a fotóból" / "...a fotóból és a leírásból" (offline: "Elteszem a telefonon"); "VAGY LEÍRÁS NÉLKÜL" entrances **Recept, Kamra, Vonalkód, Szokásos**; in drink mode "SZOKÁSOS ITALAID" chips (one tap) with teaching copy.

| Flow | Steps | Confirmation / pending / offline |
|---|---|---|
| **Photo** ("+" > Fotó; hour "+" then photo) | Opens straight into the camera (library if no camera). Photo is shrunk to JPEG, long edge 1600 px. Optionally add words and time. Tap "Kiszámolom". | In the app `backgroundJobs = true`: online photo/text goes to the outbox as a **server AI job**, the sheet closes at once with toast "Köszi, elküldtem — szólok, ha kész." The Kaja page then shows the job card (waiting -> ready). Nothing is saved without the user's tap on the ready card ("Megnézem" -> draft -> **Mentem**). Offline: stored on the phone (photo file + queue), stage "Eltettem": "A fotó/leírás a telefonodon van. Amint lesz net, kiszámolom, és egy koppintással jóváhagyod — addig semmi nem mentődik el." + **Rendben** (toast "Eltettem a telefonra"). Slow server: chip "A szerver most lassú — elküldtem, szólok, ha kész."; model down: "Most nem tudok számolni · a telefonon van, később újra próbálom". |
| **Text** ("+" > Szöveg) | Keyboard focused in the words field; same submit as photo. | Same job/offline rules. |
| **Barcode** ("+" > Vonalkód) | Scanner (or typed 8-14 digits) -> lookup in the user's catalog then a public database -> found: **serving confirmation** (mode switch Adag-alap/"basis", "serving" if the product has one, "Grammra"/"Saját"; slider+number; live macro summary "73 kcal · F 9 g · Sz 4 g · Zs 2 g"; **Hozzáadom**; warning when no nutrition data; note that public serving data is often the whole box) -> goes into the draft. Unknown code: "Se nálad, se a nyilvános adatbázisban nincs meg ez a kód" -> **Lefotózom a címkét** (label photo, code rides along) or **Leírom szavakkal**. Lookup failure: offline vs generic text, **Újra**. | A barcode alone is an instant lookup (no AI job, no queue). Barcode + words/photo goes through the job path. Offline lookup fails with a clear "ez nem azt jelenti, hogy nincs meg" line (no queueing of the lookup). |
| **Recipe** ("+" > Recept, or search row "+") | Stage "Melyik receptet?": list with search + filter chips, tap a recipe -> `useRecipe` (loads the shelf too) -> draft with that recipe's parts at one serving (editable amounts). From the Kaja search, the recipe arrives pre-chosen (`MealStart.recipe`). | Saves via the same draft. The recipe page's own **Megeszem 1 adagot** bypasses the composer (`EtelStore.logRecipe`, result sheet). |
| **Pantry** ("+" > Kamra) | Stage "Mit a kamrából?" list; a pick opens the serving confirmation ("Mennyit ettél belőle?") in grams -> draft. From the Kaja search "+" or the pantry page "Megeszem belőle" it arrives with `serving` set. | Same. **Adding new foods to the pantry from here is not possible** (only the page's "A kamrámba" for catalog foods and "Pontosítom"). |
| **Usual meal** (composer "Szokásos", Kaja search mode "Szokásos") | `usuals` ranked by the server; pick -> draft from its own lines, or only its name when no lines (note says it will be re-estimated). | Same. |
| **Drink** ("+" > Ital) | Composer in drink mode (slot always `drink`, title "Mit ittál?", usual-drink chips), same photo/text path; drinks get no meal-result sheet (toast only). | Same job/offline rules. |
| **Draft review** (stage `draft`, titles "Ezt látom" / "Nézd át" / "Javítás") | Card "A TÁNYÉRON" N items: each line has amount stepper, rename, remove ("Töröl"), "melyik volt?" swap on uncertain lines, allergen/sensitivity badges, source tag; "ÖSSZESEN" kcal + macros; "HOZZÁTESZEK MÉG": Fotó, Recept, Kamra, Vonalkód or a "…vagy írd le, mi volt még" line that re-calls AI and merges. Buttons **Mentem** / "Mentem…" and **Mégsem** (for an adopted card: **Elvetem** with the confirmation). | Draft is **parked on the phone before any save is tried** (never lost). Save errors keep the draft: offline "Nincs net — a vázlat itt marad, próbáld újra, amint van."; rejected (source deleted): long line naming the tied items; unauthorized "Újra be kell jelentkezned, aztán mentsd újra."; other "Nem sikerült elmenteni — próbáld újra." Save is idempotent (`clientRef`). A photo that did not upload yields the quiet line "a fotó még a telefonon vár" and a `photoWaiting` card. |
| **Meal correction** (meal page Javítás) | `MealStart(entrance:.edit, editing: meal)` opens straight on the draft ("Javítás"); saves over the meal (never a new one); photo stays. Offline blocked in the UI. | Toast "<title> javítva · N kcal"; errors "Ezt az étkezést közben törölted, nincs mit javítani." etc. |
| **Water** | See 2.2. One tap amount; no pending queue (online only) from the "+" sheet. | Toast "Víz +N ml". |
| **Supplements** | See 2.2. Tap a group = intake logged (outbox "tick", linked reminder ticked); second tap undoes. | Queued tick via `SupplementTickHub`; result line under the card. |
| **"Ezt főztem"** | UNREACHABLE (2.3). | |
| **Recipe import (link/text/photo)** | UNREACHABLE (2.3). Workshop only inside Rutin. | |
| **Pantry add** | Only "refine an estimated shelf food" and "catalog -> shelf" are reachable. Refine: route barcode/link/label/manual -> "Egy pillanat" read -> "Nézd át" -> save; errors: offline "Nincs net — a számok itt maradnak...", conflict "Ez a vonalkód már egy másik ételé.", rejected, unauthorized. | |

---

## 4. Code integration map (for a re-skin on the same logic)

### 4.1 What is pure presentation and what has logic

| Type | File:line | Kind |
|---|---|---|
| `KajaRoot` | `KajaPage.swift:10` | **Logic host.** Owns every store, sheet and navigation destination. Must stay (or be renamed) — a new page plugs into its `page` property. |
| `KajaPage` | `:462` | **Presentational** (only `@State grams`). Takes `KVModel` + closures. THE view to replace. |
| `KVHero`, `KVSmallCards`, `KVSearchButton`, `KVWeekCard`, `KVGoalsCard`, `KVMacroCard`, `KVNetEnergyCard`, `KVNetScale`, `KVGlucoseCard` | `:517-884` | **`private struct`s in KajaPage.swift** — not usable from another file unless access is relaxed to `internal`. Presentational. |
| `KVGoalBar`, `KVGlucoseCurve`, `KVFactorList`, `KVFactorRow`, `KVFactorBar`, `KVDayGrid`, `KVSubHead` | `:726`, `:910`, `:986`, `:998`, `:1032`, `:1062`, `Subpages:7` | internal, presentational, reusable as is. |
| `KajaJobCards` (+ private `KajaJobCard`), `KajaJobProgress`, `KajaReadyDrawer`, `KajaEmptyState` | `KajaJobCards.swift:8,118,141`; `KajaPage.swift:396` | Presentational with closures (job cards own only a discard-confirmation `@State`). |
| `KajaScorePage`, `KajaFactorPage`, `KajaSearchPage`, `KajaGoalsPage`, `KVGoalEditor` | `Subpages:15,141,317,539,598` | Sub-pages. `KajaSearchPage` has logic (loads recipes/usuals/pantry itself via `@Environment(\.foodClient)`); `KVGoalEditor` calls `onSet`. |
| `KVModel`, `KVFactor`, `KVGoal`, `KVMeal`, `KajaHue`, `kajaSentence` | `KajaViewModel.swift` | Value types = the real "view model" (pure mapping from `KajaDay`). |
| `KajaStore` | `BoopKit/Sources/BoopCore/Etel/KajaStore.swift:7` | `@Observable @MainActor` day store: `day, date, stale, loading, problem`; `load(date:)`, `select(date:)`, `refresh()`, `applied(_ goal:)`. Cache: `ServerCache`, endpoint "kaja", maxAge 7 days. |
| `EtelStore` | `Etel/EtelRoom.swift:35` | `@Observable @MainActor` food day store (separate from `KajaStore`): `day: FoodDay?` (full meals for the meal pages), `pending` captures, `recipes`, `shelf`, `profile`, `coach` (Boop verdicts per meal), photos; Kaja uses `loadDay`, `loadWords`, `refreshPending`, `saveCard`, `loadRecipes`, `shelfAdded/Replaced`, `picture(of:)`, `removeLocally/undoDelete/commitDelete`, `addWater`, `toggle` (supplements). |
| `MealUndo`, `MealMomentModel`, `MealJobWatcher` | `MealMomentDetail.swift:58`, `MealMoment.swift:83`, `MealJobWatcher.swift:11` | Small `@Observable` helpers owned by `KajaRoot`. |

### 4.2 `KajaRoot` — exact signature and environment

```swift
struct KajaRoot: View {
    let onClose: () -> Void
    var start: Week?                                  // .menu | .list: pushes that page ~450 ms after appearing
    // memberwise: KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))   // VilagosShell.swift:129
    enum Sub: String, Identifiable { case score, search, goals }
    enum Week: String, Identifiable, Hashable { case menu, list }
}
```
Environment read: `\.foodClient` (`FoodClient?`), `\.serverCache`, `RitmusEnvironment?` (`.food` = `FoodOutbox`, `.online`), `\.accessibilityReduceMotion`, `\.scenePhase`, `\.openCapture` (opens the global "+"), `EvadStore?` (menu/list; `evad.overview`, `evad.menu`). Sets `\.nkRoomLook = EtelLook.kaja` on child pages. `@State` it owns: `KajaStore?`, `EtelStore`, `MealUndo`, `MealMomentModel`, `MealJobWatcher`, sub/factor/week/meal/recipe/pantry/composer/kamraSheet/calendar/toast states.

### 4.3 `KajaPage` — the init a new "Étel" page must keep

```swift
KajaPage(model: KVModel,                 // the day as display values (nil model => KajaRoot shows KajaEmptyState instead)
         stale: Bool,                    // KajaStore.stale
         onClose: () -> Void,
         onPick: (String) -> Void,       // "yyyy-MM-dd" week-strip tap -> KajaRoot.select
         onCalendar: () -> Void,         // opens the calendar sheet
         onOpen: (KajaRoot.Sub) -> Void, // .score / .search / .goals
         onMeal: (UUID) -> Void,         // open a logged meal by id (KajaRoot.openMeal)
         onFactor: (KVFactor) -> Void,   // open factor page (+ starts loadFactorWeek)
         onAdd: (Int) -> Void,           // hour 6...22: composer at that hour
         pending: [PendingDraft] = [],   // background capture cards (EtelStore.pending)
         online: Bool = true,
         onCard: (PendingCardAction, PendingDraft) -> Void = { _, _ in },   // .edit .retry .discard .retryPhoto (.save exists, Kaja cards never emit it)
         menu: EvadMenuStore? = nil,     // nil = hide the menu/list card
         onWeek: (KajaRoot.Week) -> Void = { _ in })
```
Call site: `KajaRoot.page` (`KajaPage.swift:216-236`). **Re-skin recipe:** create `EtelPage` (new file) with this exact initializer, change the one line in `KajaRoot.page` to construct it; keep `.refreshable { await reload() }` and the sub-page/sheet plumbing untouched. Everything else (score page, factor page, search, goals, composer, meal/recipe/pantry pages, job drawer, calendar, toasts, undo) keeps working because they hang off `KajaRoot`, not off `KajaPage`. To re-skin the sub-pages too, replace those views one by one; their inits are listed in 2.1.

What the new page may call/read (nothing else is needed):
- Data: `KVModel` fields — `date, isToday, locked, score, kcalToUnlock, eaten, kcalGoal, burned, net, fat/carbs/protein (+Goal), qualityWord, qualityFraction, glucoseWord, spikes, meals:[KVMeal], factors:[KVFactor], goalsEnergy/Target/Limit:[KVGoal], week:[KajaDay.WeekDay], nowHour`; computed `goalsMet`, `dayWord`, `summary`; static `KVModel.time(_:)`; `KVFactor.all(_:)` (full ordered list incl. missing), `.hue`, `.icon`, `.name`, `.points/.max/.note/.isLimit/.hasData/.mealIds`; `KVGoal` (`value, goal, auto, unit, kind, weekAvg, own, met, art`); `KVMeal` (`id, hour, name, kcal,p,c,f, icon, glucose, score`).
- Actions: only the closures above. No other logic must be duplicated.
- Water/supplements/capture are NOT in `KajaPage`'s closures. To put "+ víz", "kiegészítők" or capture buttons on the new page, call the **environment**: `@Environment(\.openCapture)` (whole panel) or `@Environment(\.openPick)` (`CapturePick`, `Capture/CaptureSheet.swift:56`) with e.g. `.quick(.water)`, `.quick(.supplements)`, `.meal(.photo, text: "")`, `.meal(.text, text: "")`, `.meal(.barcode, text: "")`, `.meal(.recipe, text: "")`, `.meal(.pantry, text: "")`, `.meal(.drink, text: "")`; `@Environment(\.openMeal)` takes a `MealStart` directly. These are handled in `ShellView.handle` (`ShellView.swift:62-96`) and open at "now" (not the displayed day).
- Showing a water/supplement count needs data the Kaja page does not load: water value is in `KVModel.goalsTarget` ("water" goal, litres); supplement/ drink state would need `EtelStore.day`/`groups` (not exposed through `KajaPage`; `KajaRoot` would have to pass them).

### 4.4 `KajaRoot` private functions (the logic; extract before reuse)

| Function | One line |
|---|---|
| `cal`, `today`, `ymd(_:)`, `date(_:)` | day <-> "yyyy-MM-dd" using `food.calendar` (food's calendar, else `.current`) |
| `model` (computed) | `store.day.map { KVModel($0, today:, now:, calendar:) }` |
| `page` (@ViewBuilder) | builds `KajaPage` or `KajaEmptyState`; holds `.refreshable` |
| `select(_ d:)` | `store.select(date:)` then `etel.loadDay(food, now: that day)` + `loadWords` |
| `reload()` | `store.refresh()` + reload `etel` day and words (called after every save/delete/undo commit) |
| `at(_ hour:)` | hour on the shown day as a `Date` if already past, else nil ("now") |
| `loadFactorWeek(count:)` | reads up to 63 days (14 first) of `kajaDay(_, week:false)` in parallel for the factor page; keeps `factorWeek/factorMeals/factorDays` |
| `watchJobs()` / `refreshJobs()` | loop: `etel.refreshPending(ritmus.food)` + `watcher.observe`; sleeps 2 s while analysing else 15 s; also started by every sub-page chrome |
| `cardAction(_:_:)` | job-card taps: edit -> composer; retry -> `box.retry` + `flush`; discard -> `box.discard`; save -> `etel.saveCard` + moment; retryPhoto -> `box.retryPhoto(attacher: food)` |
| `openMeal(_ id:)` | finds the `BoopCore.Meal` in `etel.day` (else toast "Ezt az étkezést még töltöm — próbáld újra egy pillanat múlva."); pushes it on the right level (`detailMeal` or `subMeal`) |
| `setGoal(_ key:_ value:) async -> Bool` | `food.setKajaGoal` + `store.applied`; toast on error |
| `itemPages(...)` / `subPage` | view modifiers adding meal/recipe/pantry destinations and the sub-page chrome (toast + undo + floating "+" + job watch) |
| scene-phase `.task`/`.onChange` | background: `watcher.finishInBackground(box:)`; active: `box.flush()` + `refreshJobs()` |
| first `.task` | creates `KajaStore(cache:fetch:)`, wires `undo`/`moment` callbacks, loads today + `etel.loadDay` + `loadWords` |
| `.task(id: evad == nil)` x2 | loads `evad` and, when an overview exists, `evad.menu.loadMenu()/loadList()` |

### 4.5 Data models (BoopKit `BoopCore/Etel/`)
`KajaDay` (`KajaModels.swift:6`: date, locked, kcalToUnlock, score?, quality?, glucose?, energy{eatenKcal, activeKcal?, netKcal?}, macros{p,c,f,targetP/C/F}, goals[], contributors[], meals[], week[]), `KajaGoal`, `KajaContributor`, `KajaMeal`; `FoodClient.kajaDay(_:week:)`, `kajaDay(on:week:)`, `setKajaGoal`; `FoodDay`/`Meal`/`MealItem` (`FoodModels.swift`), `MealDraft`, `PendingDraft` (`MealDraft.swift:43`), `FoodOutbox` (`FoodOutbox.swift`), `DraftJobs.swift`, `GlucoseDayCurve.swift`, `Recipe`, `PantryRow`, `UsualMeal`, `SensitivityProfile`.

---

## 5. Date handling

- **Selection mechanisms (only two):** the server-provided **week strip** in the hero (Mon-Sun week of the shown day; each cell shows that day's score ring) and the **calendar sheet** (month grid, `latest: Date()` so no future dates; "Ma" button). No swipe between days, no "previous/next day" arrows, no week stepper. Both call `KajaRoot.select(ymd)`.
- **Week strip can reach future days of the current week** (cells for later days exist, score nil); code does not block tapping them (`KajaRoot.select` has no guard). The server answer for a future day is not verified.
- **Initial day:** today (`today = ymd(Date())` in `food.calendar`). `store.load(date:)` shows the cached day at once (cache up to 7 days, marks `stale`), then the server read replaces it. A new selection clears `day` first (skeleton) unless cached.
- **Today vs past** (`KVModel.isToday`): only today gets "Ma · " in the date line, the "now" line on the hour grid and glucose curve (`nowHour`), the "Rögzíts még N kcal-t" unlock sentence (past days say "Kevés rögzítés ezen a napon."), and the today wording of empty texts. The glucose card is still titled "ma" on past days.
- **Past days are NOT read-only.** All writes work: edit (Javítás) and delete (Visszavonás) a meal of that day (the meal page reads `etel.day`, which `select` reloads for the shown day); hour "+" logs onto that day; the goals page edit would use `date: store.date` (but is disabled by Rutin). The factor page can look back 7-63 days.
- **Hour "+" rule (`KajaRoot.at(hour)`):** shown day at that hour, only if that moment is already past; otherwise `at` = nil and the composer stamps **now**. Consequences: a "+" on a future hour of today logs "now"; on a **future day** (via the week strip) it also logs now (i.e. onto today). Composer clamps any given time to the last 6 days (`earliestTime`), so "+" on a day older than ~6 days logs on the earliest allowed day, not the shown one (trap; not shown in UI).
- **Global "+" and the sub-page "+"** always capture "now" (or the user's time row choice), regardless of the Kaja day being shown. After a save `reload()` re-reads the shown day (the new meal may not appear if it belongs to another day).
- Pending-capture cards are not filtered by the shown day (they show on any day).
- Meal times/ordering: `KVModel.meals` sorted by hour; `KajaMeal.at` nil -> hour 12.

---

## 6. Connections to other areas

| Area | What exists in code |
|---|---|
| **Ma** | "A mai napod" carousel Kaja slide (kcal so far / goal, 3 macro bars from the **brief**, "N pont" from `kajaDay(on:week:false).score`) -> Kaja (`Ma/MaNapCarousel.swift:62`, `MaPage.swift:132-136, 263`). Past-day Ma shows the Kaja + Sport slides only. Ma Idővonal lists meals as non-interactive items with kcal/protein chips (`Ma/MaCards.swift:48`). Ma re-reads food on `mealDraftsTick`. A Szokások habit step can open Kaja (`SzokasokKit.swift:23`). |
| **Napló** | "Víz" row (value, +2 dl button), "Kiegészítők" row (today), "Kaja-pontszám" row (ring, "még zárva" / "nincs pontszám"), Koffein/Alkohol day-mark steppers (writable from 7 days back to today), past-day sheet shows that day's meal photos (`NaploPage.swift:240-321`, `NapokTab.swift`). The "alcohol" quality factor on Kaja reads the alcohol mark ("Jelölted-e alkoholt a napra", copy in `KVFactorCopy`; server-side link, not verified in iOS code). |
| **"+" sheet** | Étkezés group (6 chips) + Víz, Kiegészítők (section 2.2). Hidden: Kiadás, Emlékeztető (`HiddenAreas`). |
| **Chat** | Screen links to Kaja/list/menu; action cards for meal, water, supplement, recipe, menu, pantry, food settings; photo-attach row "Étel rögzítése" (details not verified). |
| **Test / Testadatok** | Kaja beállítások (diet), Koffein-stop / Napi ritmus (meals per day), `fuelSettings`; with Rutin on, meals-per-day lives in the Rutin. |
| **Rutin / Évad** | Goals are edited only in the Rutin ("A Rutinban módosítod"); weekly menu + list exist only with a running Rutin; Rutin recipe step hosts the Receptműhely; Rutin food model reads `fuelSettings`. |
| **Training** | Net-energy card uses active kcal (`energy.activeKcal`, drawn bolt, `burnedEnergyArt`); quality factor "Edzés utáni evés" (post-workout, protein within 2 h after a workout; server computed); goals/targets are computed from age, weight and training days (goals page copy). No navigation from food to Edzés and none back. |
| **Recovery / sleep** | Factor "Késői evés" (food in the 3 h before usual bedtime) and "Alkohol" copy mention sleep/recovery; no navigation. Server `FuelDay` has recovery/kímélő fields used by the dead room (`SkipSheet`, `-previewRecovery`); `KajaDay` has none, so Kaja shows no kímélő state (not verified server side). |
| **Wellbeing / mood** | No food link found in code. |
| **Notifications** | Local notification "N tétel, K kcal. Megnézed?" when a background analysis finishes while backgrounded; tap opens Kaja (`MealJobWatcher.swift:60-80`, `BedtimeReminder.swift:186-202`). |
| **Weekly review (Heti átnézés)** | Embeds `EtelMenuPage` (`WeeklyReviewFlow.swift:85`). |
| **Widgets / Watch** | Not checked. |

---

## 7. DEBUG preview launch flags (simulator; `xcrun simctl launch <sim> io.mrkuhne.boop <flags>`)

Verified in code (current shell):

| Goal | Flags |
|---|---|
| Sign in the preview user (needed for all) | `-preview shell` (`ios/README.md:52`) |
| Open Kaja directly | `-preview shell -previewRoom etel` (`VilagosShell.applyPreview` `Shell/VilagosShell.swift:218-221`; pushes the Kaja page onto the current tab; combine with `-vtab ma|naplo|edzes|test`) |
| Kaja then the weekly menu / shopping list | `-previewRoom etel -previewRoomSub menu` / `-previewRoomSub list` (sub is read as `KajaRoot.Week`; the menu card still needs the preview Rutin/Evad to have an overview, probably true with default `evadState`, not verified) |
| Loading skeleton | `-holdLoading YES` (`ReviewSwitch.swift`) |
| Locked / empty day (score locked, no meals, "Rögzíts még 960 kcal-t") | `-etelDay empty` (PreviewTransport `getKajaDay`, `Connect/PreviewTransport.swift:427-431`) |
| Day with data (default) | no flag: score 74, 3 meals, 10 goals, contributors, week strip with scores (invented) |
| Offline behaviour of captures (job cards "A telefonon van", composer offline chip) | `-previewOffline YES`. Note it does not make the Kaja day read fail (only ritmus/testadatok ops). Runtime variant for food writes: `defaults write io.mrkuhne.boop previewFoodOffline -bool YES` cuts `draftMealFromAi`, `createMeal`, `lookupPantryItem` (`PreviewTransport.swift:48-52`) |
| Meal delete refused | `-etelDay deletefail` |
| Meal data cases for the meal page | `-etelDay over|photo|pair`, `-mealCase low|mid|sweet|nofibre|zerocarb|noitems|noscore|noenvelope|nocoach|missing|english|parts|longtitle|drink`, `-previewDrinks YES` shape the **`getFuelDay`** data (the meal page's source), not `getKajaDay`'s three fixed meals; the Kaja timeline meals are the seed ids, so whether a tapped Kaja meal shows these cases is **not verified**. |
| `-etelDay error` | fails `getFuelDay`/`getFuelPlan` only, so Kaja still loads but tapping a meal gives the "Ezt az étkezést még töltöm" toast (inference) |
| Composer | `-preview shell -previewOpen meal` (pick), `-previewOpen drink`, `-previewOpen barcode`, `-previewOpen mealText` (text pre-filled "csirkemell rizzsel és brokkolival") (`ShellView.swift:304-313`); `-etelCompose photo|scan|draft` inside the composer (sample photo and words; `scan` holds the working view 20 s; `Composer.swift:~690`) |
| "+" panel and quick sheets | `-previewOpen capture`; `-previewOpen water|supplements` |
| Meal result sheet | `-previewMealMoment ot|ketto|foto` (`ShellView.swift:165`; opens 1.5 s after launch) |
| Recipe page states | `-receptState slow|error|writing|failed` (README; reachable via Kaja search > recipe) |
| Scroll position | `-previewScroll N` |
| Look | `-boop.appearance light` |
| Recovery day | `-previewRecovery YES` (affects the Étel/plan data; no Kaja effect found) |

**Dead in the current shell** (README lists them, but the readers are unreachable code): `-previewHome etel` (read only by `KezdolapView`, `Kezdolap/KezdolapView.swift:341`), `-etelTab Ma|Hét|Receptek|Kamra` (`EtelRoom.swift:1077`), `-etelSheet ...` (`EtelRoom.swift:1295`, `EtelMa.swift:52`), `-mealDim ...` (needs the `-etelSheet meal` path), `-etelReview`, `-etelMenuOnly`. The preview user data is invented; no real data is touched.
There are no Kaja-specific flags other than `-previewRoom etel`, `-previewRoomSub`, `-holdLoading` and `-etelDay`.

---

## 8. AI features in the food area (today)

| Feature | Trigger | While waiting | On failure |
|---|---|---|---|
| **Meal draft from photo and/or text** (server AI job, `draftMealFromAi` / `submitMealDraftJob`) | Composer "Kiszámolom" (photo, text or both; drink too) | Online: sheet closes immediately, toast "Köszi, elküldtem — szólok, ha kész.", page shows a job card "Boop elemzi" with a moving progress line (still under reduced motion), polled every 2 s; when ready a drawer "Kész a naplózás — megnézed?" and, if backgrounded, a local notification. (The legacy in-sheet wait view `MealScanView` "Nézem a tányért", min 2.6 s, runs only for barcode-with-nothing-else/no-job paths.) | Offline: card "A telefonon van" and it is sent when the net returns (flaky net retries quietly). Slow: "A szerver most lassú — elküldtem...". Model down: "Most nem tudok számolni · a telefonon van, később újra próbálom". Failed card: "Nem sikerült" + the reason ("A rögzítés nem olvasható." / "A fotó már nincs a telefonon." / "A szerver nem fogadta el a rögzítést." / "N próbálkozás után sem sikerült elküldeni." / "Több mint 7 napos, a szerver már nem fogadja el.") with **Újra** / **Elvetem**. Draft never saves without a tap. |
| **Add more to an open draft** (words or photo merged by AI) | "HOZZÁTESZEK MÉG" field/photo in the draft | the draft shows the working state | problem line in the sheet |
| **Uncertain-line alternatives** ("Melyik volt?") | tap an uncertain draft line | - | - (alternatives come with the draft) |
| **Meal score, 8 dimensions, Boop's verdict and summary** (server scoring + coach text, `food.coach`) | Automatic after save; read by `loadWords` on every day load | Meal page shows the numbers first; coach text appears when loaded | A meal without envelope/coach still shows tiles with "nincs adat"; no spinner copy verified |
| **Meal-result sheet "BOOP ÉRTÉKELÉSE"** | after a scored save | - | falls back to a toast |
| **Blood-sugar band per meal and day estimate** | server band per meal, client curve | - | "nincs adat" markers, line breaks at unknown bands; card labelled "becsült" |
| **Recipe evaluation** (score card with AI-written explanation, polled until written) | Opening a recipe page | a "writing" state on the score card (polled; `RecipeProsePoll.maxWait`), then a manual "Megnézem újra" after the timeout (exact waiting copy not verified) | Card states "Most nem sikerült megírnom a magyarázatot. Nézz vissza később." / unavailable with retry button |
| **Barcode lookup** (catalog then public DB; not an LLM) and **label-photo reading** for pantry/unknown barcodes (AI) | Scanner / "Lefotózom a címkét" / "Pontosítom" | "Megkeresem a N kódot." / pantry "Egy pillanat" | per-state texts in section 3 |
| **Usual meals ranking** and re-estimation of name-only usuals | composer "Szokásos" / Kaja search mode | list skeleton | `listProblem` line |
| **Weekly menu generation** ("Összeállítom most", "Kérek másikat", "Jövő heti menü") and swap alternatives | Menu page | menu store loading ("Töltöm") | "Most nem tudom betölteni" + retry; offline shows the cached menu with "Offline vagy, ez a N menü." |
| **Quality factor copy, score summary sentence** | static app text (`KVFactorCopy`) plus server `valueText` | - | - |
| **Recipe import (link/text/photo), "Ezt főztem", Receptműhely** | unreachable except the workshop inside the Rutin wizard | - | - |
| **Chat meal/menu/pantry cards** | Boop chat | not verified | not verified |

---

## 9. Things the redesign should know (summary of traps)

1. Replace `KajaPage` only; keep `KajaRoot`. `KVHero` etc. are file-private, copy or relax access.
2. A real "Étel" main page should decide where water, supplements, drinks, and the capture entrances live: today none of them is on the page, only in the "+" panel; the water counter and supplement state have no display anywhere in the new shell.
3. Functions with no door today (2.3): supplement list editing, skip/kímélő mode, "Ezt főztem", recipe import, adding pantry foods, allergen/sensitivity editing, Hét week view, drinks list. They need new entry points if the design should keep them.
4. Goals are read-only in the page while Rutin is on; water goal in litres in UI, millilitres on the wire.
5. Past days are fully editable; future-day / old-day "+" logs to another day silently (section 5).
6. "Kaja" is the user-visible name in titles/crumbs/toasts ("Kaja", "KAJA", `crumb: "Kaja"`, "Kaja-pontszám", "Kaja-célok", "Kaja beállítások"); the project rule bans the word "Mezo" in visible strings but "Étel" appears in a few stale texts ("Az Étel szoba...", "Étel" crumb in `MealDetailPage` outside the Kaja look).
