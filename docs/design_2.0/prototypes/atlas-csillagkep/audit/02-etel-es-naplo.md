<!-- Recon report (subagent, 2026-12-13, baseline ebdd02570). Read-only inventory; anchors are path:line at the baseline. -->

## Recon report: food (Kaja/Étel) + Napló inventory (read-only; paths relative to the worktree root)

### Headline findings (read first)
- **The live food page is `KajaRoot`, not `EtelRoom`.** `VilagosShell.roomPage` sends any `RoomEntry(.fuel)` to `KajaRoot` (`ios/Boop/Shell/VilagosShell.swift:127-131`). The old four-tab Étel room (`EtelRoom`, Ma · Receptek · Kamra · Hét) is only mounted by `NapView` (`ios/Boop/Nap/NapView.swift:63-65`), which the new shell never routes to for fuel. **Functions that live only inside `EtelRoom` are orphaned today**, so a new "Étel" tab must re-home them:
  - Receptek list and Kamra list
  - Hét tab and `HetDaySheet`
  - `SensitivitySheet` (allergens)
  - `SupplementEditSheet`
  - `SkipSheet` / kímélő
  - `RecipeImportHost`, `CookedCaptureSheet`
  - `PantryAddSheet(.add)`: Kaja declares it but nothing opens it except the `.refine` route.
  - `DietSettingsSheet` and `RhythmSheet` also exist in Testadatok (`ios/Boop/Testadatok/TestadatokPage.swift:200,203`).
  - `RecipeWorkshopSheet` also exists in Rutin (`ios/Boop/Rutin/RutinSteps.swift:1136`).
- Water, supplements ticking, sport and journal quick sheets are reached through the global "+" (`CaptureSheet`) and the Napló rows.
- `HiddenAreas.isHidden(.menu)` is false (the weekly menu is back); Recept/Kamra capture chips are un-hidden (`ios/Boop/Shell/HiddenAreas.swift:15,43-46`).

### A. KAJA page (`KajaRoot` → `KajaPage`, `ios/Boop/Kaja/KajaPage.swift`)
**Data and state**
- `KajaStore(cache:, fetch: food.kajaDay)` is created in `.task` (`KajaPage.swift:~196`).
- It exposes `day: KajaDay?`, `date`, `stale`, `loading`, `problem: FoodFetchError?` and `load/select/refresh/applied`.
- `KVModel(KajaDay, today:, now:, calendar:)` (`KajaViewModel.swift:182`) holds:
  - `date, isToday, locked, score?, kcalToUnlock, eaten, kcalGoal, burned?, net?`
  - `fat/carbs/protein` plus their goals
  - `qualityWord, qualityFraction, glucoseWord, spikes`
  - `meals: [KVMeal]` (`id, hour, name, kcal, p, c, f, icon, glucose, score`)
  - `factors: [KVFactor]` (`key, name, points, max, note, mealIds, isLimit`)
  - `goalsEnergy / goalsTarget / goalsLimit: [KVGoal]` and `week: [KajaDay.WeekDay]`
  - `dayWord`, `summary`, `goalsMet`
- `EtelStore` supplies the full meals (`etel.day`), pending drafts (`etel.pending`), photos and `loadWords`.

**Sections in order** (`KajaPage.body`, lines 462-515)
1. **Hero** (`KVHero`)
   - Title "Kaja" plus the date line ("Ma · december 13., vasárnap").
   - `VKWeekStrip` with a score ring per day. Tapping a day calls `select(d)`.
   - Stale banner "Nincs net — a legutóbb mentett állapot".
   - `VKDialRing` of `score` (168 pt, flanked by fork and knife), with states locked / nodata / normal. Tapping the dial opens `KajaScorePage`.
   - Sub-line, one of three:
     - locked and today: "Rögzíts még N kcal-t…"
     - locked and past: "Kevés rögzítés ezen a napon."
     - otherwise the `summary` ("Legtöbbet ad … / von le …"), or the no-record line.
   - The top-bar calendar button opens `VKCalendarSheet` (sheet, `.vkSheetStyle`).
2. **`KajaJobCards`** (only if `pending` is non-empty): background AI analysis cards.
   - States: waiting ("Boop elemzi" / offline "A telefonon van"), ready, failed, photoWaiting.
   - Buttons: Megnézem (edit → composer on that card), Elvetem (with a confirmation dialog), Újra, Fotó feltöltése.
   - The "Kész a naplózás" drawer (`KajaReadyDrawer`, sheet, height 330) opens through `watcher.offer`.
   - Polling runs every 2 s while analysing, otherwise every 15 s (`watchJobs`).
3. **`KVSmallCards`**: Minőség (`qualityWord`, tick bar, "N pozitív tényező") and Vércukorhatás (`glucoseWord`, "N várható kiugrás"). Shows "–" with "zárva" or "nincs adat". Not tappable.
4. **`KVSearchButton`** "Receptek, ételek, kamra": pushes `KajaSearchPage` (`sub = .search`).
5. **`KVWeekCard`** (only if `evad.overview != nil` and the menu isn't hidden): doors "Heti menü" and "Bevásárlólista (x / y a kosárban)". They push `EtelMenuPage` / `EtelListPage(crumb:"Kaja")`.
6. **`KVGoalsCard`** "Kaja-célok", "k / n teljesült": top goals via `KVGoalBar`, then "+N további cél". Pushes `KajaGoalsPage`.
7. **`KVMacroCard`** "Makrók": fat/carbs/protein with g or kcal share, a grams-vs-% toggle (`@State grams`), and "cél N g".
8. **`KVNetEnergyCard`**: eaten, burned and net (`net ?? eaten - burned`) on `KVNetScale`.
9. **`KVGlucoseCard`** "Vércukorhatás ma", "becsült" (only if `meals` is non-empty): `KVGlucoseCurve` with a tappable meal chip, which calls `onMeal`.
10. **"Minőségi tényezők"** (`KVFactorList`): one tappable row per factor. Pushes `KajaFactorPage`.
11. **"Idővonal"** (`KVDayGrid`): an hour grid, with an empty-state line (today: "Még nem rögzítettél ma…"; past: "Erre a napra nincs rögzített étkezés.").
    - A "+" on an hour opens the composer with `MealStart(entrance:.pick, at:)`. `at()` returns nil for future hours, so the meal is logged as now.
    - A meal card calls `openMeal(id)`.

**States**
- Pull-to-refresh: `.refreshable { reload() }`.
- First load: `KajaEmptyState` (skeleton). With a problem it shows "Nincs net, és ez a nap még nincs elmentve." or "Most nem tudom betölteni a napot." plus an Újra button. `-holdLoading YES` forces the skeleton.
- Past day: same page. The dial reads "Kevés rögzítés…" when locked. Goals and the glucose card use that day's data. `etel.loadDay(now: date(d))`.

**Pushes and sheets hung on `KajaRoot`**
- Pushes (`navigationDestination`): `KajaSearchPage(onClose,onLog,onOpenRecipe,onOpenPantry)`, `KajaGoalsPage(model,onClose,onSet)`, `KajaScorePage(model,onClose,onMeal)`, `KajaFactorPage(factor,model,days,week,dayMeals,onSwitch,onMore,onClose,onMeal)`, `EtelMenuPage`, `EtelListPage`.
- Item pages via `KajaItemPages`: `MealDetailPage`, `RecipeDetailPage`, `PantryItemDetailSheet` (pushed as a page).
- Sheets:
  - `MealComposerSheet(start:look: EtelLook.kaja)`
  - `PantryAddSheet` (refine/add)
  - `VKCalendarSheet`
  - `KajaReadyDrawer`
  - `.mealMoment(moment)`, the meal-result reward sheet
- Toast with "Visszavonás" (`MealUndo`).
- Sub-pages add a floating "+" (`VKFloatingPlus` → `openCapture()`).

**Sub-pages**
- **`KajaScorePage`**: stacked contributor bar and "Minden színes szelet…", "Étkezésenként" (meal rows → `onMeal`), "A hét napjai", "Hogyan számolunk?".
- **`KajaFactorPage`**: factor pills, a week chart with infinite scroll back (`onMore`, max 63 days), "Ami ma adta/lehúzta", "Hogyan javíts rajta / kerüld", "Mit mér és miért". Meals tap to `onMeal`.
- **`KajaGoalsPage`**: goals grouped energy/target/limit. "Átírom" opens `KVGoalEditor`, which saves through `setGoal` → `food.setKajaGoal(key,value,date:)`. Goals that are not editable show "A Rutinban módosítod".
- **`KajaSearchPage`**: one search field ("Recept, étel, termék"), a mode switch and filter pills over recipes, usuals and pantry.
  - Row tap opens the recipe page or the pantry page, or logs the item (`onLog(MealStart)`).
  - A "+" log button on each row calls `onLog`.
  - Data comes from `food.recipes()`, `food.usuals()`, `food.pantry()`, and `food.pantry(query:)` for typed queries.

**Meal detail (`MealDetailPage`, `ios/Boop/Etel/MealDetailPage.swift:9`)**
- Photo (`store.largeKey`), `ScoreHeroCard` (`entries`, points, `mealVerdict`), dimension rows opening `ScoreDimensionDetail` in a drawer sheet, a glucose drawer, ingredient/item list, "Javítás" (composer `.edit`), and delete (via the `onDelete` closure → `MealUndo.delete`).
- Skip is a separate flow: `SkipSheet` (window skip / kímélő). It is only wired in `EtelRoom`, plus `EtelStore.unskip`.

### A. ÉTEL ROOM (legacy, `ios/Boop/Etel/EtelRoom.swift:1037`; the code you can lift)
- `init(tab: EtelTab = .ma)`; tabs come from `EtelTab` (`EtelLogic.swift:22`: Ma, Receptek, Kamra, Hét). `HiddenAreas` makes Hét fall back to Ma if hidden.
- Header actions: "Étkezés rögzítése", "Ital rögzítése", "Frissítés" (no pull-to-refresh).
- **Ma tab** (`EtelMa.swift:10`), in order:
  1. `PendingMealCards`
  2. kímélő-day highlight (`NKHighlight`, "KÍMÉLŐ NAP", button ends it)
  3. `heroCard` with ring page and curve page (kcal, macros, glucose curve)
  4. `capture` tiles (photo / text / barcode / recipe / pantry / usual / drink via `onCapture(entrance)`)
  5. `windowCards`: plan windows with state now / pending / logged / skipped. Rows have swipe-delete, a context menu (Megnyitás / Javítás / Törlés), "Megeszem", "Kihagyom" → `SkipSheet`, "Visszavonom" (unskip), and a window "+" with `at:`.
  6. "ITALOK" (drinks, kcal total)
  7. "VÍZ": `store.addWater(ml)` with +N buttons
  8. "KIEGÉSZÍTŐK": group ticks via `store.toggle(g)` and "A lista szerkesztése" → `SupplementEditSheet`
  9. `NKAskRow` "Kérdezd meg Boopot…"
- **`EtelReceptek`** (`onImport(mode: link/text)`, `onWorkshop`, `onCooked`, `onOpen → RecipeDetailPage`, `menuOnly` binding). **`EtelKamra`** (`onAdd(PantryAddRoute: link/label/manual/barcode)`, `onOpen → PantryItemDetailSheet`). **`EtelHet`** (`stepWeek`, `HetDaySheet`; plus `EtelMenuCard` / `EtelListCard`).
- `EtelStore` (`@Observable`, defined in `EtelRoom.swift`) holds: `day`, `plan`, `week`, `weekScores`, `shelf`, `recipes`, `profile`, `groups`, `protocolRows`, `taken`, `pending`, `coach`, `photos`. Methods: `load`, `loadDay`, `loadWords`, `loadShelf`, `loadWeek`, `loadRecipes`, `addWater`, `toggle`, `skip/unskip`, `endKimelo`, `saveCard`, `refreshPending`, delete/undo (`removeLocally`, `commitDelete`).
- Sheet enums in the same file: `EtelSheet {sensitivity,diet,rhythm,kimelo,supplements,skip(PlanWindow)}`, `RecipeSheet {importer(mode),workshop,cooked(CookedStart)}`, `KamraSheet {item,add,refine}`.

### A. NAPLÓ page (`ios/Boop/Naplo/NaploPage.swift`, tab `.naplo` in `VilagosShell.swift:86-88`)
Signature: `NaploPage(onTab: (VKTab)->Void, onHeted: ()->Void)`. It reads `RitmusEnvironment` (nil → `NaploPlaceholderCards` + A heted row), `MorningStore`, `foodClient`, `openPick`, `AHetedStore`, `DayReviewStore`. Selected day: `@State selected: String?` (nil = today). `pick(day)` resets `pastBrief`, `markNote`, `kaja`, then calls `loadFood()` and `loadPastBrief()`.

**Sections in order**
1. **Hero** (`VKHeroPanel(.naplo)`): `VKCalendarButton` (→ `VKCalendarSheet`, with entry-dot marks for the last 90 days, hue `.terheles`), title "Napló", date line, `NaploWeekStrip` (Mon-Sun, marks, swipe week `onWeek`).
2. **Boop a napról** (`NapErtekelesCard`): only on past days with `dayReviews.review(for:)`. Loaded by `dayReviews.load(d)`.
3. **`NaploFourScene`** "A nap négy bejelentkezése": `done/4 kész`, the four moments from `DayFour.build`, each with a state.
   - Tap a done moment: `VKCheckInDetail` (answers, note, figures, pending flag).
   - "Most kitöltöm" (`onNow` → `openPick(.cover(.checkin | .este))`).
   - Missed within 7 days: "Pótlom" (`onCatchUp` → `fullScreenCover(item: $catchUpCover)`: `CheckinView(env, catchUp:)` for a moment, `EsteView(env, brief, date)` for the 20:00 close).
   - "Új bejelentkezés" (today only, overwrites).
4. **`NaploAverageCarousel`** "A napod átlaga": pages from `NaploDayAverages.build(day:previous:)`, with the 4-moment dials and a comparison line ("magasabb a heti 5,8-es átlagodnál").
5. **`AHetedNaploRow`** → `onHeted` (push `aHeted`).
6. **"Kézi rögzítés"** (title adds "· ezen a napon" on past days):
   - Víz: `etel.day.consumed.water / targets.water`, "+2 dl" button → `etel.addWater(200)`. Shows "most nem elérhető" or "–" when there is no data.
   - Koffein and Alkohol: steppers (`env.stepDayMark`), writable only within the 7 days back to today (`markWritable`).
   - Kiegészítők (today only): arrow → `openPick(.quick(.supplements))`.
   - "Sport rögzítése" → `openPick(.quick(.sport))`.
   - `markNote` error line.
7. **"Mai bejegyzések" / "Bejegyzések"** (`NaploJournalCard`): field "Mi történt ma?", Mentés → `env.captureJournal(text:at:)`. "Hozzáírás" / "Másik napra" → `openPick(.quick(.journal))`. A keyboard toolbar has Mentés and Kész.
8. **"Automatikus"** (`NaploRow`s from `NaploNumbers`): Lépés (ring vs goal), Edzés (arrow → `onTab(.edzes)`), Kardió, Stressz ("x / 10" with a tone word), **Kaja-pontszám** ("n / 100", ring; "még zárva" / "nincs pontszám" / "–"; not tappable).

**Past day:** same stack. Adds the review card, "ezen a napon" titles, no Kiegészítők row, no "Új bejelentkezés". Food comes from `kajaDay(on: noon)` and `etel.loadDay(now: noon)`.

**Loading and offline:** `env == nil` shows placeholders. Water shows a dash or "most nem elérhető". Journal save error: "Most nem sikerült elmenteni — próbáld újra." Marks are queued offline (`NaploMarks.swift`).

**Not used by `NaploPage` (legacy Nap room):** `NapokTab` (last-14-days list), `NaploDayDetail`, `NaploCatchUpBlock`, `NaploGymCover`.

### B. Capture flows (all from the global "+" `CaptureSheet`, `ios/Boop/Capture/CaptureSheet.swift:63`)
- Meal chips: `allFoodChips` = Fotó, Szöveg, Vonalkód, Recept, Kamra, Ital. Each maps to `CapturePick.meal(entrance, text:)` → `MealStart` → `MealComposerSheet`.
- `MealStart.Entrance`: `pick, photo, text, recipe, pantry, barcode, usual, serving, drink, edit` (`Composer.swift:24-45`).
- Composer stages: `pick, working, draft, queued, recipes, pantry, barcode, serving, usuals`. Photo AI goes through `FoodOutbox` / `MealDraftSender` / `DraftJobs`, then a `PendingDraft` card, then save. Barcode: `BarcodeScanner`. Serving: `ServingConfirm`. Swap: `DraftSwapSheet`.
- The shell hangs the composer sheet (`ShellView.swift:56,175`) and the quick sheets: `WaterSheet`, `SupplementsSheet`, and more.
- Where the composer is also hung: `KajaRoot`, `EtelRoom`, `MealDetailPage` (edit), `ShellView`. Env closures `openCapture`, `openPick(CapturePick)` and `openMeal(MealStart)` (`CaptureSheet.swift:35-60`) let a view in the new tab open it **without owning a sheet**.

### C. Embedding from a new parent
- **Date:** Kaja keeps `KajaStore.date` (`yyyy-MM-dd` string); Napló keeps `selected: String?`; `EtelStore.loadDay(food:now: Date)` takes a Date. Calendar is `food.calendar`.
- **Environment needed (injected at `RootView.swift:103-126`):** `\.foodClient` (`FoodClient?`), `\.serverCache`, `RitmusEnvironment` (`.food` outbox, `.online`, `mealDraftsTick`, `.ledger`, `.today`, `.calendar`, `.dayMarks`), `MorningStore`, `EvadStore`, `AHetedStore`, `DayReviewStore`, `\.openCapture/openPick/openMeal`.
- **Look:** pass `.environment(\.nkRoomLook, EtelLook.kaja)` to the item pages. The Kaja root also wraps pushes in `.vkPage()`.
- **Signatures:**
  - `MealComposerSheet(start: MealStart, look: NKRoomLook = EtelLook.room, onDone: (MealSaved?) -> Void)`
  - `MealDetailPage(store: EtelStore, initial: Meal, label: String, onSaved: ()->Void, onDelete: (Meal,String)->Void, onClose: ()->Void)`
  - `RecipeDetailPage(recipeId: UUID, store: EtelStore, onLogged:, onClose:)`
  - `PantryItemDetailSheet(row:, store:, onEat: (LookupItem)->Void, onToast:, onRefine:)`
  - `PantryAddSheet(route:, profile:, replacing:?, prefillName:?, onAdded/onSaved:)`
  - `EtelMenuPage(crumb:, close:, openRecipes:, picture:, look:)` and `EtelListPage(crumb:, close:, openMenu:)`
  - `EtelMa(store:onToast:onRetry:onCapture:onCompose:onDelete:onCard:onSheet:onAsk:)`
  - `EtelReceptek(store:onImport:onWorkshop:onCooked:onOpen:onRetry:menuOnly:)`
  - `EtelKamra(store:onAdd:onOpen:onRetry:onSheet:)`
  - `EtelHet(store:onOpen:onRetry:onStep:)`
  - `SensitivitySheet(food:) { profile, text in }`, `DietSettingsSheet(food:) { text in }`, `RhythmSheet(food:) { text in }`, `SkipSheet(window:store:food:) { text in }`, `SupplementEditSheet(store:)`, `RecipeImportHost(mode:food:profile:onSaved:)`, `RecipeWorkshopSheet(food:profile:onSaved:)`, `CookedCaptureSheet(food:profile:start:onSaved:onSavedLog:)`.
- **Helpers that must be hosted by the new parent** (copy from `KajaRoot`): `MealMomentModel` + `.mealMoment(moment)`, `MealUndo` + `.vkToast`, `MealJobWatcher`.

### D. Non-visual pieces (`ios/BoopKit/Sources/BoopCore`)
- **`Etel/KajaStore.swift`** `KajaStore` (`day, date, stale, loading, problem`).
- **`Etel/KajaModels.swift`**: `KajaDay` (`score, locked, kcalToUnlock, quality, glucose, energy{eatenKcal,activeKcal,netKcal}, macros{p,c,f,targetP/C/F}, goals, contributors, meals, week`), `KajaGoal`, `KajaContributor`, `KajaMeal`.
- **`Etel/FoodClient.swift`**: `FoodClient` (day, plan, week, usuals, coach, draft/save/updateMeal/deleteMeal, lookup(barcode:), recipes and import/workshop/cooked, pantry/stash, water, skip/undoSkip, sensitivity, diet/fuel settings, kimelo, protocol/tickGroup, `kajaDay`, `setKajaGoal`).
- **`Etel/FoodModels.swift`**: `Meal, FoodDay, FuelPlan, PlanWindow, Recipe, PantryRow, SensitivityProfile, MealBreakdown, FuelWeek, UsualMeal, StashRow, DietSettings, FuelSettings, FoodProtocol`.
- **Others:** `MealDraft.swift` (`PendingDraft`, `MealKind`), `DraftJobs.swift`, `FoodOutbox.swift`, `GlucoseDayCurve.swift`, `GlucoseResponse.swift`, `SensitivityRules.swift` (badges), `SupplementTick.swift` (`SupplementTakenStore`), `CookedCaptureModel.swift`, `Dictation.swift`, `MealResult.swift`, `FoodPhotoStore.swift`.
- **View-layer models in `ios/Boop` (not BoopCore):** `KVModel`, `EtelStore` (in `EtelRoom.swift`), `MealComposerModel` (`Composer.swift:49`), `MealMomentModel` (`MealMoment.swift:83`), pure helpers in `EtelLogic.swift` and `MealScoreLogic.swift`.
- **Journal / check-in:**
  - `Ritmus/DayFour.swift` (`DayFour.build`, `Moment`, `State`)
  - `Ritmus/NaploDays.swift`, `NaploNumbers.swift`, `NaploCatchUps.swift`
  - `Ritmus/DayLedger.swift` (`LedgerCheckIn`, `LedgerJournal`), `DayMarks.swift`
  - `Ritmus/CheckInQuestions.swift`, `CheckInSlot.swift`, `QuestionFlow.swift`, `CheckinSeries.swift`, `CheckinMood.swift`, `CheckinInsights.swift`
  - `Ritmus/VoiceJournal.swift`
  - `Napertekeles/DayReview.swift` (`DayReviewStore`)
  - View-side: `NaploWeek`, `NaploDayAverages.build`.

### E. DEBUG launch flags
- **Launch form:** `xcrun simctl launch <sim> io.mrkuhne.boop -preview shell …` (`ios/README.md:42-56`). `PreviewTransport` (`ios/Boop/Connect/PreviewTransport.swift`) serves invented food data: meals, drinks, recipes, pantry, sensitivity.
- **Shell:**
  - `-vtab ma|naplo|edzes|test`
  - `-previewRoom etel -previewRoomSub menu|list` pushes Kaja
  - `-previewOpen meal|drink|barcode|mealText|capture|water|supplements|sport|journal|checkin|checkinDone|este|esteDone|naploDay`
  - `-previewMealMoment ot|ketto|foto`
  - `-previewCatchup`
  - `-previewAHeted page|reward|empty|offline|naplo`
- **Napló:** `-naploDay yyyy-MM-dd`, `-naploScroll manual|auto`, `-naploCalendar YES`.
- **Kaja / loading:** `-holdLoading YES` (skeletons for Ma/Kaja/Testadatok).
- **Étel room (only effective if `EtelRoom` is mounted):**
  - `-etelTab Ma|Receptek|Kamra|Hét`, `-etelMenuOnly`
  - `-etelSheet detail|detail2|import|text|workshop|cooked|cooked-filled|cooked-review|kamra-estimated|kamra-item|kamra-catalog|add-link|add-label|add-manual|add-barcode|usuals|compose|compose-recipe|compose-pantry|compose-drink|sensitivity|diet|rhythm|kimelo|supplements|skip|het-day|meal`
  - `-etelCompose photo|scan|draft`, `-mealDim`, `-receptDim`, `-etelImportRun`, `-etelReview`, `-etelWorkshopAsk`, `-previewCode`, `-previewServing`, `-receptState slow|error|writing|failed`.
- **Ma:** `-maScroll`, `-maCalendar`, `-previewVitals`.

### Where food shows on Ma
- `MaPage` keeps its own `EtelStore` and `kaja: KajaDay?` (`ios/Boop/Ma/MaPage.swift:43-45,133-136`); `loadFood()` runs on `ritmus.mealDraftsTick`.
- `MaKajaSlide` (`ios/Boop/Ma/MaNapCarousel.swift:62-102`): "KAJA" label with "N pont" pill, `kcalSoFar / kcalTarget kcal`, and protein/carbs/fat bars from `brief.day`. Tapping calls `onKaja` → `RoomEntry(.fuel)` → Kaja.
- Ma's timeline shows meal cards from `brief.day.meals` (`MaCards.swift:48-52`, icon `meal-main`).
- The Ma wall (`MaWall.swift:241,264`) has `etel-supplements` → `onEtelRoom` and `.etelMenu` → `.room(RoomEntry(.fuel, tab:"Hét", sub:"menu"))`.

### Traps
- **Routing:** `RoomEntry(.fuel)` is referenced from many places (chat `openScreen` "etel" / "lista" / "menu" at `VilagosShell.swift:146-148`, notification route `"kaja"`, the Szokások breakfast habit, reminders, Ma). A new tab needs one choke point (`roomPage`).
- **Adding a tab:** `VKTab` is the tab enum (4 cases); `paths[VKTab]`, `shellPlace(for:)`, `ShellView.openScreen` and the zoom id (`vkZoomPage`) all key on it.
- **Presentations:** sheets and covers must hang at page level (`boop-ios.md` §9). Pushed pages hide the tab bar via `.vkPage()`. Don't present from inside a sheet.
- **Past day:** `loadFactorWeek` fans out parallel `kajaDay(_, week:false)` reads. Keep `KajaStore.select` and `etel.loadDay(now:)` in sync (see `KajaRoot.select`).
- **Gates:** `node scripts/gen-codemap.mjs` / `--check` and `node scripts/lint-docs.mjs` after file moves. `xcodebuild test` for iOS. Don't leave "Mezo" or emoji in visible strings.

### Staleness flags
- The `VilagosShell.swift` header comment ("Napló, Edzés and Test are placeholders until S3–S5…") is stale: Napló is real (`NaploPage`).
- `EtelRoom.swift:1-1060` docs and `EtelMa` still describe the four-tab Étel room, but it is no longer reachable for fuel in the new shell (dead-ish code).
- I did not read `docs/features/boop-ios.md` in full (it is ~114 KB); anchors above come from the Swift.
