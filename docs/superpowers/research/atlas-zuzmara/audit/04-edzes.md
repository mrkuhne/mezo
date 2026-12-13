> Baseline inventory reused read-only from the sibling experiment branch `spike/atlas-tengerszem` (same baseline commit `ebdd02570`, written 2026-12-13). Paths/lines are valid for this branch too. Zúzmara-specific parity mapping lives in `../03-funkcioterkep.md`.

# Audit 04 — the Edzés (Training) tab page

Read-only audit of the SwiftUI Edzés tab as mounted by `VilagosShell` on branch `spike/atlas-tengerszem`. All paths are
relative to `ios/`. Line numbers are from this worktree (HEAD `ebdd02570`). Nothing was built or run.

Verified against the head start (`origin/spike/boop-atlas-ma:docs/superpowers/research/boop-arculat/15-fooldalak-funkcio-osszefoglalo.md` §3): it is accurate
for what the tab shows. This document adds the code anchors, the signatures, and the things the head start does not
say (section 0).

---------------------------------------------------------------------------------------------------------------

## 0. Read this first: five facts that change how you rebuild

1. **The "page" is not a self-contained view.** The tab is `NapView(initialRoom: .mozgas)` → `MaiView` → `EdzesRoom`
   → (because env `edzesVilagos == true`) `vilagosFace` → `EdzesFulView(model:actions:)`. `EdzesFulView` is a *pure
   view over a value model*. **All state, all presentations (sheets, covers, pushes), all stores and all actions live
   in `EdzesRoom`** (`Boop/Edzes/EdzesRoom.swift`, 1572 lines). A rebuilt view that only replaces `EdzesFulView` and
   feeds the same `EdzesFulModel` + `EdzesFulActions` loses nothing; anything the model does not carry has to be
   added to the model (see section 9 and the "dropped" list in section 3.X).
2. **The tab is gated by the morning brief.** `NapView` first runs `napScreen(...)` (`Nap/NapView.swift:284`): with no
   `MorningStore` brief the whole Edzés tab is replaced by Nap's own empty/loading/problem page (`NapView.page`,
   `Nap/NapView.swift:141`) — "Boop összerakja a reggeledet…" / retry / not-connected / offline. So **loading, problem,
   offline and "Health not connected" states of the tab are `NapView`'s, not `EdzesFulView`'s**; only once a `brief`
   exists is `EdzesRoom` created. (`forceBrief` in DEBUG `-preview shell`.) The rebuild must keep this wrapper or
   reproduce those states.
3. **The Világos face drops several things the old Napkelte `EdzesRoom` showed.** The old room (`NKAreaPage`, still
   compiled, `if vilagos {…} else {…}` at `EdzesRoom.swift:158-180`) had four tabs Ma · Mezociklus · Gyakorlatok ·
   Előzmények, the exercise carousel, the "A mai terhelés" body-map page, "Hol tartasz", "Következik", "Az Edzés
   terület" menu, the week carousel, the muscles card, the week-review entrance, the two tiles, ask rows, and three
   toolbar actions (Keresés toast, Beállítások = GymSheet, Pihenő vége = RestEndSheet). **In the Világos face none of
   those are reachable from the tab** except: GymSheet (slider button), the Mezociklus list (card). See 3.X.
   Consequently `EdzesPage.builder/.review/.blockLoad`, `showRestEnd`, the exercise carousel, and `yearPlan` are
   *still wired in EdzesRoom* but have **no trigger in the Világos face** (only `.newBlock` and `yearPlan` can still be
   reached through `MezoHomePage`'s `onNewBlock`/`onYear` callbacks).
4. **The body map on this page is a per-muscle-group *thumbnail*, not a full-body figure.** `VKMuscleMark` crops onto one
   group of the single unisex MuscleMap artwork (front or back, whichever carries more of the group). There are **no
   male/female variants**; the profile sex field (`TDProfile.sex`, `"M"|"F"`) exists but is not read by any body
   drawing.
5. **Old launch flags partly dead.** `-previewHome edzes` is a `KezdolapView` flag; `KezdolapView` is "kept,
   unreferenced" since S1, so `-previewHome` no longer affects the shell. The Edzés tab is reached with
   `-vtab edzes` (+ `-preview shell`). The in-room flags (`-previewEdzesPlayer`, `-previewEdzesBriefing`, …) are read
   straight from `UserDefaults` inside `EdzesRoom.task`, so they still work once the tab is mounted. See section 7.

---------------------------------------------------------------------------------------------------------------

## 1. Entry

### 1.1 Mount chain

| Step | Type / location | Notes |
|---|---|---|
| Shell | `struct VilagosShell: View` `Boop/Shell/VilagosShell.swift:12` rendered by `ShellView` (`Shell/ShellView.swift`) | `TabView(selection:)`, 4 tabs `VKTab.allCases` (ma, naplo, edzes, test) + the separate `+` (`ShellTab.plus`, `role: plusRole`). Each tab has its own `NavigationStack(path: [ShellPage])`; visited tabs stay alive (so the Edzés tab keeps `EdzesRoom` state, including a running player, when you switch away). |
| Tab page | `tabPage(.edzes)` `VilagosShell.swift:88-93`: `if let v = EdzesFulFixture.asked { EdzesFulFixtureTab(variant: v) } else { edzesTab }` (DEBUG), else `edzesTab` | Fixture branch is DEBUG-only, `-edzesFul <variant>`. |
| `edzesTab` | `VilagosShell.swift:121-125` | `NapView(initialRoom: .mozgas, onHome: { select(.ma) }).environment(\.roomEntry, RoomEntry(.mozgas)).environment(\.edzesVilagos, true)` |
| NapView | `struct NapView: View` `Nap/NapView.swift:8`; init-by-properties: `var initialRoom: Hue? = nil`, `var initialNapTab: NapTab = .ma`, `var onHome: (@MainActor @Sendable () -> Void)? = nil` | In `.mai` branch builds `MaiView(brief:initialRoom:onHome:initialNapTab:)`; `MaiView` (`Nap/MaiView.swift:157-160`) with `initialRoom != nil && onHome != nil` renders `drill(initialRoom, ctx)` directly, no nav stack, `.environment(\.closeRoom, onHome)`. `drill` → `EdzesRoom()` for `hue == .mozgas` (`NapView.swift:67-69`). |
| Room | `struct EdzesRoom: View`, `init(tab: EdzesTab = .ma)` `EdzesRoom.swift:128` | `EdzesTab` only matters to the old face (`@SceneStorage("edzes.tab")`). |
| Face | `vilagosFace` `EdzesRoom.swift:~498-532` → `EdzesFulView(model: fulModel, actions: fulActions)` | `fulModel` (`:560`) and `fulActions` (`:660`) are computed properties on the room. |
| View | `struct EdzesFulView: View { let model: EdzesFulModel; let actions: EdzesFulActions }` `EdzesFul/EdzesFulView.swift:13` | The only thing a visual rebuild must replace. |
| Other entries to the tab | `shellPlace(for:)` `Shell/HiddenAreas.swift:70`: any `BoopDestination.room(e)` with `e.hue == .mozgas` → `.tab(.edzes)`; shell `openScreen("edzes")` (chat cards) → `open(.tab(.edzes))`; `router.workoutAsked` change → `open(.tab(.edzes))` (`VilagosShell.swift:71`) | Going to a tab clears `paths = [:]` (closes every pushed page). |

### 1.2 Environment objects / injected dependencies read by `EdzesRoom` (`EdzesRoom.swift:70-125`)

Injection happens once in `RootView.swift:104-123` (`.environment(morning)`, `(ritmus)`, `\.trainClient`, `\.planClient`,
`\.serverCache`, `\.workoutFolder`, `(evad)`, `(rutin)`, `(sport)`), plus `RitmusRouter` and `KapacitasStore`.

| Property | Type | Env key | Created (where) | Used for |
|---|---|---|---|---|
| `train` | `TrainClient?` | `\.trainClient` (`EdzesStore.swift:13`) | `RootView` (`train`) | today/block/week/records/movementDays |
| `plan` | `PlanClient?` | `\.planClient` | `session.planClient` | block builder, mezociklusok, week review, year plan, custom workouts, `sportRecovery()` |
| `cache` | `ServerCache?` | `\.serverCache` (`:19`) | `RootView` | offline fallbacks, `train-movement-days` cache |
| `workoutFolder` | `URL?` | `\.workoutFolder` (`:27`) | per-user folder when session signs in (may arrive late; `.onChange(of: workoutFolder, initial: true)` attaches) | persistence of the running workout (`workout.json`, `workout-finished.json`) |
| `ritmus` | `RitmusEnvironment?` | `@Environment(RitmusEnvironment.self)` | RootView | outbox (set/finish writes), `sendNow()`, `edzesTick` (server-side start/finish ping) |
| `morning` | `MorningStore?` | `@Environment(MorningStore.self)` | RootView | `brief` (`brief.day.session`, `brief.day.sport`, `brief.date`), `load(date:)` |
| `evad` | `EvadStore?` | env | RootView | season gym days for `NewBlockModel` |
| `rutinHub` | `RutinHub?` | env | RootView | Rutin wizard launch (`startLaunch()`) |
| `router` | `RitmusRouter?` | env | RootView | "back to the workout" (`workoutAsked`, `workoutReady`, `takeWorkout()`, `workoutRoomAppeared/Disappeared`) |
| `sportStore` | `SportStore?` | env (`RootView.swift:269` creates `SportStore(client:cache:)`) | RootView | `week` (SportOverview, with pending logs merged), `schedule.weeksLoad`, `bodyWeek.body`, `lastRpe`, `noteLogged` |
| `roomEntry` | `RoomEntry?` | `\.roomEntry` | `edzesTab` sets `RoomEntry(.mozgas)` | `sub == "evesterv"` → open year plan; `sub == "mezo"` → open Mezociklus list (Ma wall's long-pause card) — taken once (`tookEntry`) |
| `openDestination` | `(BoopDestination)->Void` | `\.openDestination` | shell | sport room, chat |
| `closeRoom`, `dismiss`, `dynamicTypeSize` | | | | |
| `vilagos` | `Bool` | `\.edzesVilagos` (`EdzesFulLayers.swift:13`) | `edzesTab` sets `true` | face switch |

Own `@State` created by the room (`EdzesRoom.swift:98-125`): `store: EdzesStore?` (created in `.task`:
`EdzesStore(client: train, cache: cache, folder: workoutFolder, saveVideo: plan?.techniqueVideos.save)`),
`toast`, `page: EdzesPage?`, `weekReview: WeekReviewModel?`, `builder: BlockBuilderModel?`, `yearPlan: YearPlanCover?`,
`rutinLaunch: RutinLaunch?`, `year: YearPlanModel?`, `phase: WorkoutPhase`, `closingNotes: ClosingNotes?`, `noteOpen`,
`finishSent: UUID?`, `previewEnergy` (DEBUG), `released: Set<UUID>`, `showGym`, `showRestEnd`, `showOtherDays`,
`mezo: MezociklusokModel?`, `mezoFlow: MezoFlowState`, and the Világos-specific `fulDay: String?` (selected day,
nil = today), `fulLayer: EdzesFulLayer?`, `fulMovementDay: String`, `movementDays: Set<String>`, `fulCalendar`,
`fulSportLog`, `fulRecovery: WireSportRecovery?`.

`.environment(store?.videos)` (`TechniqueVideoModel`) is applied at the bottom of the room *and* re-applied to the pushed
layers (`fulLayerView(...).environment(store?.videos)`).

### 1.3 Data loading on appear (`EdzesRoom.task`, `:337-418`, and `vilagosFace.task`, `:~535`)

Sequential awaits: `store.load()` (today) → `store.endIfFinishedOnServer()` → `loadWeek()` (`store.loadWeek(queued:)`)
→ `store.loadRecords()` → `store.loadBlock()` → `store.loadCatalog()` → `store.loadGym()` → then (parallel)
`prepareBuilder(fresh:false)`, `year.load()`, `mezo.load()`, `weekReview.load()`. Face task: `plan.sportRecovery()` →
`fulRecovery`; `loadMovementDays()` (cache key `"train-movement-days"` then `train.movementDays(from:to:)` for the last 180 days);
`sportStore.load()`, `sportStore.schedule.load()`, `sportStore.bodyWeek.load()`.
**There is no `.refreshable` / pull-to-refresh anywhere on the tab** (grep confirmed); refresh = `edzesTick` change,
re-appearing, and the explicit `load(force:)` calls after actions.

---------------------------------------------------------------------------------------------------------------

## 2. Composition, top to bottom (`EdzesFulView.body`, `EdzesFulView.swift:17-61`)

`ScrollViewReader { ScrollView { VStack(spacing: 22) { Hero ; VStack(spacing: 30) { … } .padding(.horizontal, 16) } .padding(.bottom, 170) } }`
background `VK.ground`. Indicators hidden. DEBUG `.task` scrolls to `-edzesFulScroll muscles|bottom` (ids `"muscles"`,
`"bottom"`, `"loads"`).

Order:

| # | Block | View (file:line) | Always shown? |
|---|---|---|---|
| 1 | Hero: calendar button, title/day line, settings button, week strip | `EdzesFulHero` `EdzesFulView.swift:81` (private) | always |
| 2 | Today: skeleton / poster / card / nothing | `VKSkeleton` (`:23`), `EdzesPosterScene` (`EdzesFulScenes.swift:11`), `EdzesFulTodayCard` (`EdzesFulView.swift:~212`) | see 2.2 |
| 3 | Mezociklus card **or** build card | `EdzesFulMezoCard` (`:~337`) / `EdzesFulBuildCard` (`:~410`) | always one of the two |
| 4 | Free cards carousel (Egyedi edzés / Egyedi sport) | `EdzesFulFreeCards` (`:~283`, internal) | always |
| 5 | "A heted" carousel (Kardió, Izom, Sport slides) | `EdzesWeekCarousel` (`EdzesFulScenes.swift:~88`) | always (`id("loads")`) |
| 6 | "Izmok terhelése" card (8 muscle-group rows) | `EdzesFulMuscles` (`EdzesFulView.swift:~437`) | always (`id("muscles")`) |
| 7 | Spacer with two corner tints (scroll anchor `"bottom"`) | inline | always |

Page-level overlays/bars from the shell: `.overlay(alignment: .bottom){ BarFloor() }`, native tab bar (folds on
scroll-down: `.tabBarMinimizeBehavior(.onScrollDown)`), bottom accessory "Kérdezd Boopot" (`askBoopAccessory(shown: path.isEmpty)`)
→ `open(.chat)`. Toast `.nkToast($toast)` from `NapView` and `EdzesRoom`.

### 2.1 Hero — `EdzesFulHero` (`EdzesFulView.swift:81-111`)

`VKHeroPanel(tone: .terheles)` background (`VKHero.swift`). Row:
- `VKCalendarButton(action: actions.calendar)` (44pt glass circle, `calendar` SF symbol). Opens `VKCalendarSheet` (3.1).
- Title block: `Text("Edzés")` `.title2.bold` + `.isHeader`; subtitle `"\(model.dayTitle) · \(model.dateLine)"` (`dayTitle` = "Ma"/"Tegnap"/"Holnap"/weekday; `dateLine` = "december 10., csütörtök").
- Settings button (44pt glass circle, `slider.horizontal.3`), label "Mi van a termemben" → `actions.openSettings` → `GymSheet`.
- `EdzesFulWeekStrip(days:onPick:)` (see section 4).

No Terhelés ring is in the hero any more (the type comment still says so; `actions.openScore` is wired as a no-op `{}`).

### 2.2 Today block (`EdzesFulView.swift:21-39`)

Decision, exactly in this order:

1. `model.today.kind == .loading` → `VKSkeleton("Töltöm a mai edzésedet")` with `VKBone`s (90×12, 250×38, 130, three 40pt tiles, 54pt button), `.vkShimmer()`.
2. else `model.today.showsPoster` (`EdzesFulScenes.swift:~190`: `kind == .rest || (primary != .none && (kind == .workout || kind == .potlas))`) → `EdzesPosterScene(today:ageText:actions:)` with `.padding(.horizontal, -16)` (full bleed).
3. else `model.mezo != nil || model.today.kind != .none` → `EdzesFulTodayCard` with gym-orange tint.
4. else nothing ("With no mezociklus and nothing today the build card says it all").

So **no separate "Ma nincs edzés" card when there is no mezociklus** (only the build card). With a mezociklus and `kind == .none` the plain card shows "Ma nincs edzés".

**Poster** (`EdzesPosterScene`): eyebrow `VKEyebrow(today.label, hue.light)` + optional `badge`; title `42pt serif`; `focus ?? line` as title3; facts row (`value` as `.title` rounded monospaced, `label` caption) for each `EdzesFulFact`; progress `ProgressView(value:)` + "N % megvan" when `progress != nil`; primary capsule button (54pt): `.start` "Indítás" / `.resume` "Folytatom" / `.result` "Megnézem a mai eredményt" (calls `actions.result` for `.result`, else `actions.start`); secondary: `VKButton("Másik nap", icon arrow.left.arrow.right)` when `canPickOtherDay`; link "Aznapi mozgás" when `movement`; link "Mégis a mai napot csinálom" when `canTakeToday`; `ageText` footnote. Hue = `EdzesFulHue.gym` (`VKHue.terheles`, orange) or `.regeneracio` (green) for rest. Art: `Image("kaja-edzes-dumbbell")` (workout) or `Image("kaja-ikon-sleep")` (rest), rotated, offset, `accessibilityHidden`. Background `VKSceneBand` + `vkSceneFade()`.

Note: poster shows **"Másik nap" even when `primary == .none`?** — poster only appears with `primary != .none` or rest. For `rest` + `canPickOtherDay`, button "Másik nap" shows (label text on poster; card variant shows "Másik napot csinálok ma" link instead).

**Card** (`EdzesFulTodayCard`): head row: `EdzesFulGlyphOrb(icon:hue:size:30)` (icon by kind: rest `moon.zzz.fill`, sport `figure.volleyball`, done/past `checkmark`, else `dumbbell.fill`; uses `edzesIcon(...)` drawn glyph), `label.uppercased()` (caption bold, tracking 1.2), "FUT" capsule when `progress != nil`, trailing `badge` capsule else `ageText`. Title `.title.bold`; `focus ?? line`. Facts tiles (`HStack` with hairline dividers, `.combine` a11y). Progress `VKTickBar(fraction:hue:count: 36)` + "N% megvan" (a11y label "N százalék megvan"). Actions column: primary `VKButton` (`Indítás`/`Folytatom` with `.hue(gym)` + `play.fill`; `Megnézem a mai eredményt` secondary `medal.fill`); "Másik nap" (`VKButton`, max 150 wide) beside primary when `canPickOtherDay && primary != .none`; "Aznapi mozgás" `VKButton` (secondary, `figure.mixed.cardio`) when `movement && primary == .none` else a link when `movement && primary != .none`; "Másik napot csinálok ma" link when `canPickOtherDay && primary == .none`; "Mégis a mai napot csinálom" link when `canTakeToday`.

### 2.3 Mezociklus card / build card (`:337-435`)

- `model.mezo != nil` → `EdzesFulMezoCard(mezo:onOpen: actions.openMezo)`: whole card is one button (`VKGlassCard`), head `EdzesCardHead(icon: "chart.bar.fill", title: "Mezociklus", trailing: "\(week). hét / \(weeks)")`; `title` (title3 bold); `[split, dateText]` joined " · " (footnote); `EdzesFulWeekBars` — one bar per week, height = `loads[i]` (0…1, min 10pt of 86pt), label under it: current week shows `phases[i]` name (bold, lit), others "N."; styles: current = gradient+glow; `phases[i] == "Pihenőhét"` = dashed outline; past = 42% fill; future = track. A11y label "Mezociklus: <title>, <w>. hét a <n>-ből. <phase>", hint "Megnyitja a mezociklus részleteit". Tint `gym.light` bottom-trailing.
- else `EdzesFulBuildCard(onOpen: actions.buildOrStart)`: glyph `calendar.badge.plus`, caps "MEZOCIKLUS", title = `RutinFeature.enabled ? "Építsd fel a Rutinod" : "Mezociklus építése / indítása"`, body text switches on `RutinFeature.enabled` ("Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben." vs the template text), `VKButton(RutinFeature.enabled ? "Rutin építése" : "Építés vagy indítás", icon plus)`. `RutinFeature.enabled` = `UserDefaults "rutinEnabled"`, default `true` (`Rutin/RutinHub.swift:7-13`).

### 2.4 Free cards (`EdzesFulFreeCards`, `EdzesFulView.swift:~283-335`)

`VKSceneCarousel(items: cards, widthFraction: 0.8, height: 210)` (dots under; folds to a vertical stack at accessibility type sizes). Two cards, each one `Button`:

| id | eyebrow | title | line | cta | art (asset) | hue | action |
|---|---|---|---|---|---|---|---|
| gym | "Szabadon" | "Egyedi edzés" | "Egy saját edzésed, a blokkon kívül." | "Választok" | `kaja-edzes-barbell` (tilt −14) | gym | `actions.customWorkout` |
| sport | "Szabadon" | "Egyedi sport" | "Futás, röplabda, bármi, amit mozogtál." | "Rögzítem" | `kaja-ikon-ball` (tilt 12) | sport blue | `actions.customSport` |

A11y: element ignore children, label = title, hint = line, trait button.

### 2.5 "A heted" carousel (`EdzesWeekCarousel`, `EdzesFulScenes.swift:~88-190`)

`VKSectionTitle("A heted")` + `VKSceneCarousel(items: loads.map(.load) + [.sport], height: 330)`. Slides:

- **Load slide ×2** (`loads` = [Kardió, Izom] always, in that order): eyebrow "<title> terhelés"; status word (serif): `calibrating` "Tanulom" (ink3), `low` "Alacsony" (ink2), `optimal` "Optimális" (gym.light), `high` "Magas" (`VK.worse`); `VKDialRing(value: Double(l.value), max: Double(max(1,l.top)), word: nil, hue: .terheles, band: calibrating ? nil : low…high, size: 170, valueText: "\(l.value)", accessibilityName: l.title)`; footer "Még tanulom, kell néhány hét adat" or "Optimális sáv: \(low)–\(high)". Tile gradient: Kardió (title contains "kard") = `VK.worse`→gym.light; Izom = gym.strong→`VK.alvas`. A11y: ignore children, label = `l.accessibility` (e.g. "Kardió terhelés 342, optimális 280 és 410 között").
- **Sport slide**: eyebrow "Sport a héten"; big `done` count (56pt rounded) + `"/ \(planned) alkalom"` (if `planned > 0`) else "alkalom"; art `kaja-ikon-steps`; first **3** `sport.rows`: `checkmark.circle.fill` (`VK.better`) / `circle` (ink3), `name`, `when`; empty rows → "Ezen a héten nincs tervezett sport."; `TestActionRow(primary: "Részletek", onPrimary: actions.openSport, secondary: "Rögzítés", onSecondary: actions.logSport)` (`Test/TestPage.swift:269`, `ViewThatFits` horizontal/vertical).
- Note: `EdzesFulSport.Row.detail` ("90 perc · RPE 7"-style / "tervezett, 30 perc" / "kimaradt") is computed but **not rendered** by this slide (only name + when). Rows beyond 3 are not shown.

### 2.6 "Izmok terhelése" card (`EdzesFulMuscles`, `EdzesFulView.swift:~437-500`)

`VKGlassCard`; head `EdzesCardHead(icon: "figure.strengthtraining.traditional", title: "Izmok terhelése", arrow: false)` + legend dots "terem" (orange) / "sport" (blue). Empty (`muscles.isEmpty`) → "Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt." Else `LazyVGrid` 2 columns (1 column at accessibility type sizes), 24pt row spacing; each row (`EdzesFulMuscle`): `VKMuscleMark(muscles: tokens, level: 1, first: gym.strong, second: sport.strong, firstShare: gymShare/(gymShare+sportShare), crop: true)` 46×46; name (`.headline`, 1 line, 0.8 scale); "NN % terhelés" (`Int(min(level,1)*100)`); `EdzesFulSegmentBar(used: level, gymPart: gymShare/total)` — 10 capsules, `lit = round(level*10)`, first `round(lit*gymPart)` orange, rest of lit blue, others `VK.fg.opacity(0.12)`, max width 140. Row a11y: ignore children, label = `m.accessibility` ("Mell: 62 százalékos terhelés"). Always eight rows in the order `Mell, Hát, Váll, Bicepsz, Tricepsz, Comb, Far, Törzs` when any data exists (when recovery data exists but empty, eight rested groups at 0%).

### 2.X What the Világos face does NOT show (but the old room did, and the code still contains)

Present in `EdzesRoom` (old `NKAreaPage` face) — no trigger in the Világos face:
- today's exercises carousel `ExerciseCard` (`exercises`, `:~1000`): per exercise `SubMuscles.name(muscle)`, `name`, done tick (`isDone`: a logged non-skipped set in `workout.open/completed`), offline fallback from `brief.day.session.exercises` (`name`, `"N sorozat"`), `NKNoFreshData` on problem;
- `maStats`: perc · gyakorlat · éles sorozat from `edzesSummary(workout, brief:)` (the Világos facts are start time / "N perc" / exercise count instead — **no working-set count in the new face**);
- "A mai terhelés" page: `NKBodyMap(edzesBodyHeat(workout))` + top-5 muscles with working-set counts (`muscleLoadRows`) and cache age;
- küldetés (mission) count badge (`store.missions.count - released.count`, gold star) — missions still drive `WorkoutBriefing`;
- "Hol tartasz" arc (`edzesTimeline(block)` → `EdzesWeeksArc`), "Következik" card (`KovetkezikCard`, only when `!RutinFeature.enabled`), "Az Edzés terület" menu (Indítás/Folytatom/Megvolt, Gyakorlatok, Előzmények, Éves terv), ask rows "Kérdezd meg Boopot…";
- the Mezociklus tab: `MezoHero` (edit / restart / close / save-template / new / open planned), `WeekReviewEntrance`, week `DayCard` carousel, "Izmok ezen a héten" card → `BlockLoadPage`, `MezoTiles` (Mezociklusaim · Éves terv); Gyakorlatok and Előzmények = `NKNotLiveYet` placeholders.
- `pushed sub-pages` `EdzesPage.builder / .review / .blockLoad` (triggered only from those cards).
- toolbar: Keresés (a "soon" toast), Pihenő vége (`showRestEnd` → `RestEndSheet`).

Reachable in the Világos face only through `MezoHomePage` (the Mezociklus card): the block builder for the running one (`MezoHomePage` opens its own `BlockBuilderPage` editor cover, `MezoHomePage.swift:152`), restart/close/save-template, report, new block (`onNewBlock` → `openNewBlock()` → `EdzesPage.newBlock`), year (`onYear` → `openYearPlan()`). The weekly review deck (`WeekReviewDeck`) and `BlockLoadPage` have **no entry** from the Világos tab (the review is also launched elsewhere: Ma wall / reminders via `RitmusRouter.review`; `BlockLoadPage` only from the old Blokk tab and `PlanPreview`). Decide explicitly whether the redesign must re-expose them.

---------------------------------------------------------------------------------------------------------------

## 3. Interactions

### 3.1 Complete list (Világos face). "Action" = member of `EdzesFulActions` (`EdzesFulModel.swift:112-128`), wired in `EdzesRoom.fulActions` (`:660-678`).

| # | Control | Where | Action / handler | Result (destination type) |
|---|---|---|---|---|
| 1 | Calendar button | Hero | `actions.calendar` → `fulCalendar = true` | `.sheet`: `VKCalendarSheet(selected: Date, hue: .terheles, marks: Set<String>, latest: Date?, onPick: (Date)->Void)` (`BoopDesign/Vilagos/VKCalendar.swift:24`), `.vkSheetStyle()`. `selected = date(fulDay ?? today)`, `marks = fulCalendarMarks` (= `workout.weekDoneDates` ∪ `movementDays` ∪ dates where `sportStore.week.days[].gym/sport` has a done item), `latest = block.endDate`. Pick → `fulCalendar=false; fulPick(ymd)`. |
| 2 | Settings (slider) button, label "Mi van a termemben" | Hero | `actions.openSettings` → `showGym = true` | `.sheet`: `GymSheet(store: EdzesStore, hue: Hue)` (`Edzes/GymSettings.swift:86`) `.vkSheetStyle([.large])` (equipment profile; nine switches per head start) |
| 3 | Week strip day button ×7 | Hero | `actions.pickDay(date)` → `fulPick(date)`: `withAnimation(.smooth(0.25)) { fulDay = date == fulToday ? nil : date }` | in-place: the whole model re-derives for that day (section 4) |
| 4 | "Indítás" / "Folytatom" (poster capsule or card `VKButton`) | Today | `actions.start` → `startOrResume()` (`:1075`) | if `store.session != nil` → `phase = .playing` (player cover). Else guards: rest day w/o template → toast ("Ma nincs edzőtermi edzés — ma sport van: …" / "Ma nincs mit elkezdeni — a mezociklusod szerint pihenőnap."); no `workout` → toast "A mai edzéstervet nem érem el, így nem tudom elindítani."; `store.doneToday` → toast "A mai edzés már megvolt — a szerver nem indít belőle másodikat."; else `Task { await store.load(force:true) }` + `phase = .briefing` |
| 5 | Briefing "start" | covers | `WorkoutBriefing.onStart` → `running ? phase = .playing : beginWorkout()` (`:1101`): `store.startWorkout(date:released:)` → `OutboxItem?` enqueued via `enqueue(_)`; no session → toast; else `phase = .playing` | `.fullScreenCover` `WorkoutPlayer` |
| 6 | "Megnézem a mai eredményt" | Today (done) | `actions.result` → `phase = .result` | `.fullScreenCover` `WorkoutCeremony(session:hue:energy:closedAt:review: true, notes: nil, onDone:)` of `store.finishedToday` (only if the phone finished it today; `MaHeroPrimary.resolve` gives `.result` only when `hasResult`) |
| 7 | "Másik nap" / "Másik napot csinálok ma" | Today | `actions.otherDay` → `showOtherDays = true` | `.sheet`: `OtherDaySheet(choices: [OtherDayChoice], hue: Hue, onPick: (UUID)->Void)` `.vkSheetStyle()`. Pick → `showOtherDays=false; store.pick(id)` (returns message → toast) → the day's plan replaces today (`pickedDay`) and the card becomes `.potlas` |
| 8 | "Mégis a mai napot csinálom" | Today (potlás) | `actions.takeToday` → `released = []; store.pick(nil)` | in place: back to today's own plan |
| 9 | "Aznapi mozgás" | Today | `actions.movement` → `fulMovementDay = fulDay ?? fulToday; fulLayer = .movement` | `navigationDestination(item: $fulLayer)` push: `NapiMozgasPage(date:marks:train:cache:onBack:onPick:)` `.id(fulMovementDay)` (in-place day hop via `onPick`, `withAnimation(VKMotion.change)`) |
| 10 | Mezociklus card (whole) | Mezo | `actions.openMezo` → `mezoFlow.cover = .list` | push: `MezoHomePage(model:plan:hue:canCreate:onBack:onStarted:onChanged:onNewBlock:onYear:)` `.vkZoomPage("mezo-all")` (via `.mezoFlow(...)` modifier) |
| 11 | Build card button "Rutin építése"/"Építés vagy indítás" | Mezo | `actions.buildOrStart` → `openBuild()`: `RutinFeature.enabled && rutinHub != nil` → `rutinLaunch = rutinHub.startLaunch()` else `mezoFlow.cover = .list` | `.fullScreenCover(item: $rutinLaunch)` `RutinWizardCover(launch:hub:onDone:)`; closing runs `refreshAfterMezo()` |
| 12 | Free card "Egyedi edzés" → "Választok" | Free cards | `actions.customWorkout` → `fulLayer = .custom` | push: `EdzesFulCustomLayer(onBack:onStart:)` (3.3) |
| 13 | Free card "Egyedi sport" → "Rögzítem" | Free cards | `actions.customSport` → `fulSportLog = true` | `.sheet`: `SportLogSheet(tonight: SportTonight?, lastRpe: Int, withWhen: true, saved: (SportSessionPayload)->Void)` (`Sport/SportSheets.swift:34`) `.vkSheetStyle([.large])`; `saved`: `sportStore.noteLogged(payload)`, close, re-read `plan.sportRecovery()` into `fulRecovery`, toast `"<SportKind.name> · <n> perc rögzítve"` |
| 14 | Sport slide "Részletek" | A heted | `actions.openSport` → `openDestination(.room(RoomEntry(.sport)))` | `shellPlace` → pushes `SportRoom` onto the Edzés tab stack (`.room(e, over: nil)` → `ShellPage.room`) via `NapView(initialRoom:.sport)` → `SportRoom()` |
| 15 | Sport slide "Rögzítés" | A heted | `actions.logSport` → `fulSportLog = true` | same sheet as 13 |
| 16 | Carousels (free cards, A heted) | — | horizontal paging `ScrollView` `.viewAligned` + dots (hidden from a11y) | no model action |
| 17 | `actions.openScore` | — | `{}` (no-op) | unused |
| 18 | `actions.result`/`start` on poster | see 4/6 | | |

No long-press, no swipe actions, no context menus, no pull-to-refresh on this page (grep). The only gestures are tap and
horizontal carousel paging.

### 3.2 Page-level presentations owned by `EdzesRoom` (these keep working with any view)

All attached in `EdzesRoom.body` (`:158-335`) regardless of face. Order and type:

| Presentation | Trigger | Content |
|---|---|---|
| `.sheet(isPresented: $showRestEnd)` | none in Világos face | `RestEndSheet(hue:userKey:onChanged:)` `.vkSheetStyle([.large])` |
| `.sheet(isPresented: $showGym)` | #2 | `GymSheet` |
| `.navigationDestination(item: $page)` (`EdzesPage`: `.blockLoad`, `.builder`, `.review`, `.newBlock(NewBlockCover)`) | `openNewBlock()` (from MezoHomePage) etc. | `BlockLoadPage(block:hue:age:onBack)`; `BlockBuilderPage(model:lockedDay:onNewBlock:onClose)` `.vkZoomPage(PlanZoom.builder)`; `UjBlokkFlow(model:onClose:onCreated:onOpenSeason:)`; `WeekReviewDeck(model:onClose)` `.vkZoomPage(PlanZoom.review)`; each wrapped `.vkPage()` |
| `.fullScreenCover(item: $rutinLaunch)` | #11 | `RutinWizardCover(launch:hub:onDone)` |
| `.navigationDestination(item: $yearPlan)` | `openYearPlan()` | `EvesTervPage(model:onClose)` `.vkPage().vkZoomPage("edzes-year")` |
| `.mezoFlow($mezoFlow, model:plan:hue:toast:onNewBlock:onYear:onChanged)` | #10 | sheets `MezoRestartSheet`/`MezoCloseSheet`, push `MezoHomePage`/`MezoDetailPage(card:model:plan:hue:onBack:onStarted:onDeleted)`/`MezoReportPage(blockId:plan:hue:onBack)`, confirmationDialog "Felülírod a sablont?" (`Mentés a sablonba` / `Mégse`) |
| `.fullScreenCover` briefing | `shown == .briefing && workout != nil` | `WorkoutBriefing(workout:missions:hue:dayLine:released:running:onClose:onStart:)` (`Edzes/WorkoutBriefing.swift:19`) |
| `.fullScreenCover` player | `shown == .playing && store.session != nil` | `WorkoutPlayer(session: Binding, hue:photos:catalog:videos:recordsLoad:onLoadRecords:onMinimise:onFinish:onLogged:onEdited:onNote:onExerciseDone:onSkipped:onSwap:onBriefing:swap: SwapActions(...) gymSheet:)` (`Edzes/WorkoutPlayer.swift`) |
| `.fullScreenCover` ceremony | `shown == .ceremony && session != nil` | `WorkoutCeremony(session:hue:energy:closedAt:review:false notes:noteOpen:onDone:)` |
| `.fullScreenCover` result | `shown == .result && finishedToday != nil` | `WorkoutCeremony(... review: true ...)` |
| `.sheet(isPresented: $showOtherDays)` | #7 | `OtherDaySheet` |
| `vilagosFace` `.navigationDestination(item: $fulLayer)` | #9, #12 | `fulLayerView(layer).environment(store?.videos).nkToast($toast).vkPage()` |
| `vilagosFace` `.sheet($fulCalendar)` | #1 | `VKCalendarSheet` |
| `vilagosFace` `.sheet($fulSportLog)` | #13/#15 | `SportLogSheet` |

Per `boop-ios.md §9` the shell's own sheets and covers must stay free to present: rooms/pages are *pushed*, never
presented, hence `navigationDestination` for everything page-like.

### 3.3 Egyedi edzés layer (`EdzesFulLayer.custom`)

`EdzesFulCustomLayer(onBack: () -> Void, onStart: (String) -> Void)` (`EdzesFulLayers.swift:41`): container; env `\.planClient`.
Loads `plan.customWorkouts() -> [WireCustomWorkout]` (states: skeleton "Töltöm az edzéseidet" while `workouts == nil`;
problem text + "Újra" button: offline "Nincs net — a saját edzéseid akkor jönnek, ha újra elérem a szervert." / server "A
szerver most nem adta oda a saját edzéseidet." / no client "A saját edzéseidet most nem érem el."). Renders the pure
page `EdzesFulCustomPage(workouts:[EdzesFulCustomWorkout], onBack:onStart:onEdit:onNew:)` (`EdzesFulWeekPlan.swift:~12`):
`VKPageHead("Egyedi edzés")` + hero panel; "Új saját edzés" card with "Összeállítom" button; "Saját edzéseim" list, each card:
glyph, `name`, `detail` ("N gyakorlat · M sorozat" or "Még nincs benne gyakorlat"), `muscles` (focus words, `EdzesFulBuild.focus`), pencil edit button (label "<name> szerkesztése"), "Indítás" button. Edit/New → `.fullScreenCover(item: $editing)` `BlockBuilderPage(model: BlockBuilderModel(client: plan, source: .custom(id: …)), initialMode: .napok, custom: .init(back:onSaved:onDeleted), onClose:)` (toast "Elmentve"/"Törölve", reload). Start → room closure: refuses while a workout runs (toast "Már fut egy edzés — előbb fejezd be, utána indíthatod ezt."), `store.pick(UUID)` (error → toast), `fulLayer = nil`, 450 ms delay, `store.load(force:)`, `phase = .briefing`. `EdzesFulToast` (2.4 s auto-fade) overlay.

### 3.4 Workout lifecycle actions (all owned by the room; needed to keep a start/log flow intact)

`enqueueSet/Edit/Note/Feedback/Skip` → `OutboxItem`s via `ritmus.outbox.enqueue` + `ritmus.sendNow()`;
`openCeremony()` (`store.beginClosing()`, builds `ClosingNotes`, `phase = .ceremony`, `sendFinish()`), `sendFinish()`
(idempotent via `finishSent`, `OutboxItem.workoutWrite(.workoutFinish, payload: WorkoutFinishPayload(workoutRef:stars:verdict:))`),
`finishWorkout()` (`store.endWorkout()`, toast "Edzés lezárva", `store.load(force:)`, `loadWeek()`, `morning.load(date:)`),
`closed(_:)` using `coverClosed(_:now:)`/`shownPhase(_:closing:)` (`Edzes/WorkoutClosing.swift`) — **keep these guards**.

---------------------------------------------------------------------------------------------------------------

## 4. Header, week strip, day switching

- Title: "Edzés"; subtitle "<dayTitle> · <dateLine>". `dayTitle(selected, today:)`: "Ma" / "Tegnap" / "Holnap" / capitalised weekday name; `dateLine`: "<month> <day>., <weekday>" (Hungarian; `EdzesFulBuild.months`, `dayNames`).
- Calendar: `VKCalendarButton` → `VKCalendarSheet` (month grid; `marks` = days with done gym/sport/movement; `latest` = running block end date — future picks allowed only up to it; if there is no block, `latest == nil`).
- Strip: `EdzesFulWeekStrip` = 7 buttons Mon–Sun of the week **containing the selected day** (`EdzesFulBuild.weekDates(of: selected)`; Monday-first, Europe/Budapest). Per day (`EdzesFulDay`): `letter` ("H","K","Sze","Cs","P","Szo","V"), `number` (day of month), `gym: Mark`, `sport: Mark`, `isToday`, `isSelected`, `accessibility`.
  - Gym mark disc (`EdzesFulDayMark`, 30pt): `.done` = lit gradient disc with checkmark; `.planned` = ring (today: brighter + faint fill); `.missed` = dashed red ring (`VK.worse`); `.rest` = 8pt quiet dot.
  - Sport dot (6pt) under it: `.done` solid blue, `.planned` 45% blue, `.missed` red 70%, `.rest` clear.
  - Today (when not selected) gets a 14×3 `gym.light` capsule at the bottom; selected gets a rounded 12% glass fill + hairline.
  - A11y per day: `.ignore` children, label e.g. "ma, december 10., csütörtök, edzés tervezve, sport megvolt", traits button (+selected); whole strip `.dynamicTypeSize(...xxLarge)`.
- Mark semantics (`EdzesFulBuild.mark`, `EdzesFulBuilder.swift:~96`): lane items from `SportOverview.days[date].gym` / `.sport` (`SportLaneItem`), ignore `state == "SKIPPED"`; any live item `done` → `.done`; no live items → `.rest`; else `date < today` → `.missed` else `.planned`. Gym additionally forced `.done` if the date is in `gymDone = Set(workout.weekDoneDates)`.
- **The strip's data only covers the overview's week** (`SportOverview.weekStart…weekEnd`, usually the current week). Picking a day in another week (via calendar) yields lanes unknown → marks `.rest`, and the card says "Ennek a napnak az edzéseit a Napló mutatja." (past) / "Ezt a napot a naptárban nézheted meg." (future), with `movement` link if `movementDays.contains(date)` for past days.
- **What changes when another day is selected** (`fulDay != nil`): `fulModel` (`EdzesRoom.swift:560`) derives everything from `selected = fulDay ?? today`:
  - `dayTitle`, `dateLine`, `week` (re-based on the selected week; `isSelected`);
  - `today` card = `EdzesFulBuild.otherDay(selected, today:, overview:, gymDone:, movementDays:)` instead of `fulTodayCard` (no start/resume/progress/badge/facts; `primary == .none`, `canPickOtherDay == false`, `canTakeToday == false`);
  - **unchanged by selection**: `mezo`, `loads`, `muscles`, `sport` (always the current state / current week);
  - `calendar` pick of today resets `fulDay = nil`.
  - The selected day never alters the running workout; `startOrResume()` is unreachable for other days (no primary button).
- `otherDay` result matrix (`EdzesFulBuilder.swift:~135-185`): not known week & not done → `.past`/`.future` with title = `dateLine`; done (gymDone or item.done) → `.past` title `item.label ?? "Edzés megvolt"`, line `"<time> · <n> perc"` or "Ezen a napon megvolt az edzés."; planned gym item → `.past` line "Kimaradt" / `.future` line time·duration or "Tervezve"; sport only → `.sport` title sport label, line "Megvolt"/"Kimaradt"/time·duration/"Tervezve"; nothing → `.past`/`.future` title "Pihenőnap", line "Ezen a napon nem volt edzés." / "Erre a napra nincs edzés tervezve."
- Today (selected == today) additionally forces `card.movement = true` when not running and (`movementDays.contains(today)` or `store.finishedToday != nil`).

---------------------------------------------------------------------------------------------------------------

## 5. Body / muscle visualisation

- **Used on this page:** only `VKMuscleMark` (`BoopKit/Sources/BoopDesign/Vilagos/VKMuscleMark.swift`):
  `VKMuscleMark(muscles: [String], level: Double, first: Color, second: Color, firstShare: Double, crop: Bool = false)`.
  A SwiftUI `Canvas`; draws **vector paths** (not images) from the MuscleMap geometry (`NKBodyGeometry`, generated:
  `BoopDesign/Napkelte/BodyGeometry.gen.swift`, MIT, upstream melihcolpan/MuscleMap; parsed once into cached `Path`s by
  `NKBodyPaths` + `NKPath.parse`). Shape slugs per token in `NKBodyMapShapes.tokenShapes` (`Napkelte/BodyMap.swift:13-37`);
  legacy coarse keys map via `NKBodyMapShapes.legacy`; unmapped muscles stay dark ("never guessed").
- **Front or back:** one side per mark — whichever side carries more of the group's shapes (`side` computed from `shapes.filter{.back}`).
- **Crop:** `crop: true` zooms onto the lit shapes' bounding box ×1.45 (square); for both-sides groups keeps one (left) half.
- **Intensity encoding on the mark:** `level` is passed as `1` on this page (full opacity `0.35 + 0.65*level`); the colour is a vertical **two-stop split gradient** top→bottom: `first` (gym orange `VKHue.terheles.strong`) for `firstShare` of the height, then `second` (sport blue `EdzesFulHue.sport.strong = (0.30,0.55,0.97)`). Non-lit shapes are filled `VK.fg` 16% (crop) / 10%. The *amount* of load is **not** in the mark; it is the separate `EdzesFulSegmentBar` (10 pills) and the "NN %" text.
- **Group → tokens** (`EdzesFulBuild.Group`): Mell [chest-upper, chest-mid, chest-lower]; Hát [back-wide, back-mid]; Váll [shoulder-front, shoulder-side]; Bicepsz [biceps-long, biceps-short]; Tricepsz [triceps-long, triceps-lateral]; Comb [quad]; Far [glute]; Törzs [core]. (Calves, hamstrings, traps, lower back, rear delts have tokens in the artwork but are *not* a displayed group; `group(of:)` maps "ham"/"calf"/"leg" into Comb, "trap"/"lat"/"row" into Hát.)
- **Level source** (`fulModel.muscles`): preferred `EdzesFulBuild.muscles(recovery: WireSportRecovery)` — `GET /api/train/sport/recovery` (`PlanClient.sportRecovery()`), per group the most tired muscle's `fatigue` (0…1; "how used up now") and its `gymPart`/`sportPart` fractions ×1000 → shares; empty answer = eight rested groups. Fallback when the call failed/not deployed (`fulRecovery == nil`): `EdzesFulBuild.muscles(sportStore.bodyWeek.body: SportBodyWeek?)` — per group the max `together` of its muscles, shares from summed `gymLoad`/`sportLoad`; no load at all that week → `[]` (the empty text shows).
- **Sex variants:** none. One unisex artwork (front+back). Profile sex lives in `BoopCore/Testadatok/TestadatokWire.swift:13` — `TDProfile.sex: String?` (`"M"` | `"F"`), edited via `TDProfileEdit.sex`, stored via `TestadatokStore` (`Testadatok/TestadatokStore.swift:189` requires it for the server). Not referenced by `NKBodyMap`/`VKMuscleMark`. A full-body figure is used elsewhere: `NKBodyMap(_ heat: [NKBodyHeat], hue:)` (`BodyMap.swift:92`, front + back side by side, per-shape opacity) — old Ma hero page 2 ("A mai terhelés") and old Blokk; `MuscleCard.swift`, `EdzesBlokk.swift`, `Kereso/FinderDetail.swift`, `Kereso/FinderRow.swift`, `WeekReviewDeck.swift` use `VKMuscleMark`/`NKBodyMap` too (deep screens; untouched).
- A11y: `VKMuscleMark` `accessibilityHidden(true)`; the row carries the text.

---------------------------------------------------------------------------------------------------------------

## 6. Route table — deeper training screens reachable from the page

(Reach = what the Világos tab can open today. "old" = only the old room face.)

| Name | View type + init | Entered from | Presentation | Purpose |
|---|---|---|---|---|
| Eligazítás (briefing) | `WorkoutBriefing(workout: TodayWorkout, missions: [TrainMission], hue: Hue, dayLine: String?, released: Binding<Set<UUID>>, running: Bool = false, onClose:, onStart:)` `Edzes/WorkoutBriefing.swift:19` | Start button; player "briefing" button; custom workout start | fullScreenCover (phase `.briefing`) | today's plan overview, missions (let go = back to last week's numbers) |
| Edzéslejátszó (player) | `WorkoutPlayer(session: Binding<WorkoutSession>, hue:, photos: [String:String], catalog: [CatalogExercise], videos: TechniqueVideoModel, recordsLoad: RecordsLoad, onLoadRecords:, onMinimise:, onFinish:, onLogged:, onEdited:, onNote:, onExerciseDone:, onSkipped:, onSwap:, onBriefing:, swap: SwapActions, gymSheet: () -> AnyView)` `Edzes/WorkoutPlayer.swift` | Start/Folytatom, notification/Lock Screen "back to workout" | fullScreenCover (phase `.playing`) | log sets (kg/reps/RIR), rest timer, technique (`PlayerTechnique.swift`, `TechniqueVideo/`), notes, feedback, skip |
| Csere (swap) | `SwapSheet(exerciseId:outgoing:catalog:…)` (`Edzes/SwapSheet.swift`, presented `WorkoutPlayer.swift:1191`) | player | sheet in player | substitutes for an exercise (`store.substitutes(for:)`, missing-equipment `markMissing/undoMissing`, "nem esik jól" discomfort) |
| Rekordok | `RecordsSheet(name:hue:model:onAppearLoad:)` (`Edzes/RecordsSheet.swift`, `WorkoutPlayer.swift:1228`) | player | sheet in player | per-exercise records |
| Mi van a termemben | `GymSheet(store: EdzesStore, hue: Hue)` `Edzes/GymSettings.swift:86` | settings button; player `gymSheet` | `.sheet` `.large` | gym equipment profile |
| Pihenő vége | `RestEndSheet(hue:userKey:onChanged:)` | **old face only** (+ `-previewEdzesRestEnd`) | sheet | rest-end notification/alarm mode |
| Ceremony / result | `WorkoutCeremony(session:hue:energy: WorkoutEnergy?, closedAt: Date, review: Bool, notes: ClosingNotes?, noteOpen: Binding<Bool>, onDone:)` (+ `WorkoutCeremonyCards/Details/Stage`, `ClosingNoteSheet`) | finish; "Megnézem a mai eredményt" | fullScreenCover | stars, verdict, kcal (`store.energy(for:)`), closing note |
| Másik nap | `OtherDaySheet(choices: [OtherDayChoice], hue:, onPick: (UUID)->Void)` | "Másik nap" | sheet | pick another day of the block to do today |
| Aznapi mozgás | `NapiMozgasPage(date: String, marks: Set<String>, train: TrainClient?, cache: ServerCache?, onBack:, onPick: (String)->Void)` `Edzes/NapiMozgas/NapiMozgasPage.swift:14` | "Aznapi mozgás" | push (`EdzesFulLayer.movement`) | day's movement: minutes, burned kcal (`kcal égetés`/`kcal (becslés)`), workout count, week strip of marked days, blocks with stars, muscular load bar, cross effects ("Evett … · égetett … → ±… kcal"), heart (NapiMozgasHeart) |
| Egyedi edzés | `EdzesFulCustomLayer(onBack:onStart:)` / `EdzesFulCustomPage(workouts:onBack:onStart:onEdit:onNew:)` `EdzesFul/EdzesFulLayers.swift:41`, `EdzesFulWeekPlan.swift` | free card | push (`EdzesFulLayer.custom`) | own workouts list; start via briefing |
| Egyedi edzés szerkesztő | `BlockBuilderPage(model: BlockBuilderModel(client:source:.custom(id:)), initialMode: .napok, custom: .init(back:onSaved:onDeleted), onClose:)` `EdzesTerv/BlockBuilderPage.swift:47` | custom page edit/new | fullScreenCover | create/edit/delete own workout |
| Sportrögzítő | `SportLogSheet(tonight:lastRpe:withWhen:saved:)` (`Sport/SportSheets.swift:34`; edit variant `init(editing:update:remove:…)` `:42`) | Egyedi sport; sport slide | sheet `.large` | log a sport session |
| Sport szoba | `SportRoom()` (`Sport/SportRoom.swift`) via `.room(RoomEntry(.sport))` | sport slide "Részletek" | pushed `ShellPage.room` | week of both layers, journal, schedule (`Sport/Het`, `Sport/Naplo`, `Sport/Test`, `SportMa.swift`) |
| Mezociklusaim (lista) | `MezoHomePage(model: MezociklusokModel, plan: PlanClient, hue: Hue, canCreate: Bool, onBack:, onStarted: (String)->Void, onChanged:, onNewBlock:, onYear:)` `Edzes/Mezociklus/MezoHomePage.swift:9` | Mezociklus card | push `.vkZoomPage("mezo-all")` | all mezociklusok: running/paused/planned/closed/templates, restart/close/save, library, stats, editor, delete, undo |
| Mezociklus részletek | `MezoDetailPage(card: MezoCard, model:, plan:, hue:, onBack:, onStarted:, onDeleted:)` | MezoHomePage | push (`MezoCover.detail`) / own `navigationDestination` | detail, start, edit (`BlockBuilderPage(model:)` `MezoDetailPage.swift:75`), delete |
| Zárójelentés | `MezoReportPage(blockId: String, plan: PlanClient, hue: Hue, onBack:)` | after closing a run; MezoHomePage | push (`MezoCover.report`) | closed block report |
| Újraindít / Lezár | `MezoRestartSheet(card:model:hue:onDone:onCancel)`, `MezoCloseSheet(card:model:hue:onClosed:onCancel)` | MezoHomePage / `mezoFlow` | sheet `.large` | |
| Blokk-építő (futó) | `BlockBuilderPage(model: BlockBuilderModel(client:), initialMode: .izmok, lockedDay:, wizard:, custom:, onNewBlock:, onClose:)` | MezoHomePage editor; old Blokk tab "Szerkesztés"; Rutin wizard (`Rutin/RutinSteps.swift:78`) | fullScreenCover / push (`EdzesPage.builder`) | muscle/day editor, evaluation, "miért?" (`MuscleWhySheet`), exercise settings (`ExerciseSettingsSheet`), technique picker (`TechniquePicker`), day edit sheets (`DayEditSheets`, `DayEditSwapSheet`), plan budget (`BudgetLine`), `DayPager` |
| Új blokk | `UjBlokkFlow(model: NewBlockModel, onClose:, onCreated: (Int)->Void, onOpenSeason: (String?)->Void)` `EdzesTerv/UjBlokk/UjBlokkFlow.swift` | MezoHomePage `onNewBlock` (via `openNewBlock(prefill:)`) | push (`EdzesPage.newBlock`) | new-block wizard (UjBlokkAlapok/Jeloltek/NemFer) |
| Heti áttekintés | `WeekReviewDeck(model: WeekReviewModel, onClose:)` `EdzesTerv/WeekReviewDeck.swift` | **old face only** (+ Ma wall/review reminders via `RitmusRouter.review`) | push (`EdzesPage.review`) | weekly review proposal deck |
| Blokk terhelés | `BlockLoadPage(block: BlockPlan, hue:, age: String?, onBack)` `Edzes/EdzesBlokk.swift` | **old face only** | push | per-muscle volume of the block |
| Éves terv | `EvesTervPage(model: YearPlanModel, onClose:)` (`EdzesTerv/EvesTerv/`) | MezoHomePage `onYear`; `roomEntry.sub == "evesterv"`; old menu (only when `!RutinFeature.enabled`) | push (`navigationDestination(item: $yearPlan)`) | year map of mezociklusok |
| Rutin-varázsló | `RutinWizardCover(launch: RutinLaunch, hub: RutinHub, onDone:)` (`Rutin/RutinHub.swift:233`, `RutinSteps.swift`) | build card (when `RutinFeature.enabled`); `MezoHomePage` own `rutinLaunch` (`:82`) | fullScreenCover | goal + training + food + sleep in one |
| Kereső (gyakorlatok) | `Edzes/Kereso/*` (`FinderDetail`, `FinderRow`) | **old face only** (Keresés was a toast) | | exercise finder |
| Chat | `.chat` shell page | shell accessory | push | "Kérdezd Boopot" |

---------------------------------------------------------------------------------------------------------------

## 7. Launch flags and deep links

### 7.1 Into the tab

- Shell: `-vtab ma|naplo|edzes|test` (`@SceneStorage("vtab")`, `applyPreview` `VilagosShell.swift:197`), `-preview shell` (invented data transport, always shows the brief). `-previewScore`, `-previewLayer chat`, `-previewRoom alvas|suly|etel|sport` (+`-previewRoomSub`) also exist. `-vtab edzes -previewRoom sport` pushes the Sport room over the Edzés tab? (`previewRoom` pushes on the *current* visible tab.)
- Fixtures (`#if DEBUG`, `EdzesFulFixtures.swift`): `-edzesFul active|none|running|rest|start|plan|custom|calendar` replaces the tab with `EdzesFulFixtureTab` (model from `EdzesFulFixture.model(_:selected:)`, only calendar/pickDay/customWorkout/openMezo/buildOrStart wired; `plan` and `custom` open the custom page); `-edzesFulScroll muscles|bottom`. Fixture date strings are hard-coded 2026-12-07…13, today = Thursday (index 3).
- In-room (read from `UserDefaults` in `EdzesRoom.task`, **still valid** with `-vtab edzes`): `-previewEdzesGym YES`, `-previewEdzesRestEnd YES`, `-previewOtherDay sheet|pick`, `-previewEdzesSwap YES` (+`-previewEdzesSwapAt N`, `-previewEdzesSwapFail`), `-previewEdzesPlayer YES` (+`-previewEdzesSheet note|menu|swapBlock|edit|records|technique|pick`, `-previewEdzesStep rest|debrief`, `-previewEdzesAt N`, `-previewEdzesSkipped deload|gentle|sport`, `-previewEdzesTechnique YES`, `-previewTechniqueVideo yt|ig`), `-previewEdzesBriefing YES`, `-previewEdzesCeremony estimate|watch|none`, `-previewCeremonyState …` (`CeremonyPreview`), `-edzesTab <EdzesTab raw>` (**old face only**), `-previewEdzesState nincs|hiba|offline` (Mezociklus tab hero states — old face; `README.md:53`), `-previewScroll N` (old).
- **Dead for the tab page:** `-previewHome edzes` (and `-previewDrill mozgas`) — these belonged to `KezdolapView` (`Kezdolap/KezdolapView.swift:337`), which `ShellView` no longer references. The README rows still say `-previewHome edzes …`; use `-preview shell -vtab edzes` plus the in-room flag instead.
- Runtime deep links: `BoopDestination.room(.mozgas)` → `.tab(.edzes)` (`HiddenAreas.swift:78`); chat card name `"edzes"`; notification/Lock-Screen "back to the workout": `RitmusRouter.openWorkout()` sets `workoutAsked` and, if no workout room is on screen (`workoutRooms == 0`), `go(.room(RoomEntry(.mozgas)))`; `VilagosShell.onChange(of: router?.workoutAsked)` → `open(.tab(.edzes))`; `RestEndSignal.route` taps via `ReminderPresenter.handleTap(route:)` (`BoopApp.swift:25,30`). `RoomEntry(.mozgas, sub: "evesterv")` opens the year plan, `sub: "mezo"` the Mezociklus list (once).

### 7.2 Notes for the rebuild

`resumeAsked()` (`:1058`) must still be called from `.onChange(of: workoutFolder, initial: true)`, `.onChange(of: router?.workoutReady)`, `.onChange(of: covered)`; `covered` (`:1051`) lists the room's own presentations (`page`, `yearPlan`, `mezoFlow.cover/sheet`, `showGym`, `showRestEnd`, `showOtherDays`, `closingNotes != nil && noteOpen`). **It does not list `fulLayer`, `fulCalendar`, `fulSportLog`, `rutinLaunch`** — an existing gap; a new face that adds presentations should add them to `covered` if "back to the workout" must wait for them.

---------------------------------------------------------------------------------------------------------------

## 8. AI on the page

The Világos Edzés page itself contains **no free-text AI element** (no recommendation, no "miért?", no observation text).
Where AI/engine output lives:

| What | Type / source | Where rendered | On the Világos tab? |
|---|---|---|---|
| Engine reasoning per exercise | `PlannedExercise.rationale: String?`, `.progression: Progression?`, `.lastWeek: LastWeekSet?`, `.warning`, `.anchorKg`, `.targetRIR`, `.repMin/.repMax`, `sets: [PrescribedSet]` (kg/reps targets), `TodayWorkout.overload: OverloadSummary?`, `.comeback: ComebackState?` (server `GET /api/train/today`, `TrainClient.todayWorkout(templateSessionId:)`) | player, briefing | not on the tab page (player/briefing only) |
| Missions | `trainMissions(today?.value) -> [TrainMission]` (`Train/Missions.swift`), `store.missions` | `WorkoutBriefing` (release/keep); old hero star badge | briefing only |
| Suggested substitutes | `store.substitutes(for:) -> Substitutes?` (`PlanClient`/`SwapList`), `PlanSuggestionsTests` | `SwapSheet` in player | player only |
| Block builder evaluation / "miért?" | `WireMuscleEvaluation`, `WireCoverageFinding`, `MuscleWhySheet` (`EdzesTerv/`) | builder | deep screen |
| Week review proposal | `WeekReviewModel(client:)` → `WeekReviewDeck`; `WeekReviewEntrance` | old Blokk tab | **not reachable** in Világos face |
| Load dials band | arithmetic, not AI: `EdzesFulBuild.dial` (see 9.3) | "A heted" | yes |
| Muscle fatigue | server `sport/recovery` (engine) | "Izmok terhelése" | yes (data, not text) |
| Boop's wall / proposals | `ProposalDesk` in `NapView` (`desk`), `WallSource` | not on this tab | no |
| Chat | shell bottom accessory "Kérdezd Boopot" | all tabs | yes (shell) |

`maiCopy(brief, .mozgas)` (Nap) headline/sentence/score used by the old header are **not** used by the Világos face.
`Brief.terheles` (score + band) is not used by the Edzés tab any more (`openScore` is a no-op).

---------------------------------------------------------------------------------------------------------------

## 9. API reference — what the view consumes

### 9.1 `EdzesFulModel` (`EdzesFul/EdzesFulModel.swift`) — the full feed of the page

```swift
struct EdzesFulModel: Equatable {
    var dayTitle: String; var dateLine: String
    var week: [EdzesFulDay]            // 7, Mon-first
    var today: EdzesFulToday
    var mezo: EdzesFulMezo?            // nil → build card
    var loads: [EdzesFulLoad]          // always [Kardió, Izom]
    var muscles: [EdzesFulMuscle]      // [] or 8 groups
    var sport: EdzesFulSport
    var ageText: String?               // room passes nil today
}
```

| Type | Fields (Swift types) |
|---|---|
| `EdzesFulDay` (`Identifiable` by `date`) | `date: String` (yyyy-MM-dd), `letter: String`, `number: String`, `gym: Mark`, `sport: Mark`, `isToday: Bool`, `isSelected: Bool`, `accessibility: String`; `enum Mark { done, planned, missed, rest }` |
| `EdzesFulToday` | `kind: Kind` (`workout, potlas, done, rest, sport, none, loading, unreachable, past, future`), `label: String`, `title: String`, `line: String?`, `primary: Primary` (`start, resume, result, none`), `progress: Double?` (0…1), `canPickOtherDay: Bool`, `canTakeToday: Bool`, `badge: String? = nil`, `focus: String? = nil`, `facts: [EdzesFulFact] = []`, `movement: Bool = false`; computed `showsPoster: Bool` (`EdzesFulScenes.swift`) |
| `EdzesFulFact` | `icon: String` (SF name; **not rendered** by poster/card — only value+label are), `value: String`, `label: String` (`id` = label) |
| `EdzesFulMezo` | `title: String`, `split: String?`, `week: Int`, `weeks: Int`, `loads: [Double]` (0…1 per week), `phases: [String]`, `dateText: String` |
| `EdzesFulLoad` | `title: String`, `status: Status` (`calibrating, low, optimal, high`), `value: Int`, `low: Int`, `high: Int`, `top: Int`, `accessibility: String` |
| `EdzesFulMuscle` | `name: String`, `tokens: [String]`, `level: Double` (0…1 used up), `gymShare: Int`, `sportShare: Int` (percent, sum 100 or both 0), `accessibility: String` |
| `EdzesFulSport` | `rows: [Row]` (`id, name, when, done: Bool, detail: String?`), `done: Int`, `planned: Int` (= rows.count, SKIPPED excluded) |
| `EdzesFulActions` | `start, result, otherDay, takeToday, openMezo, buildOrStart, openSport, logSport, customWorkout, customSport, calendar: () -> Void`; `pickDay: (String) -> Void`; `openSettings, openScore, movement: () -> Void` (all default `{}`) |

Values in the feed that exist in the model but the **current view does not draw**: `EdzesFulFact.icon`, `EdzesFulSport.Row.detail`, `EdzesFulMezo.dateText` is drawn; `EdzesFulToday.label` is drawn upper-cased. A new view may use the extra fields at no cost.

### 9.2 Room-level derivations (where each value is computed) — `EdzesRoom.swift`

| Value | Location | Rule |
|---|---|---|
| `fulToday` | `:557` | `EdzesFulBuild.ymd(Date())` (Budapest) |
| `maKind: MaHeroKind` | `:~600` (`MaHeroKind.resolve(anotherDay:briefSession:briefDone:planWorkout:restDay:doneToday:)` `:1498`) | `anotherDay && !doneToday → .potlas`; brief session → `.done` if brief done or doneToday else `.today`; plan workout or anotherDay → `.done`/`.today`; `restDay → .rest`; else `.none` |
| `MaHeroPrimary.resolve(kind, running:, hasResult:)` | `:1512` | `.rest/.none → .none`; `.today/.potlas → running ? .resume : .start`; `.done → running ? .resume : hasResult ? .result : .none` |
| `fulTodayCard` | `:~606-658` | `.today/.potlas/.done` → kind `workout/potlas/done`, label "mai edzés"/"pótlás"/"megvolt", title (potlás: `workout.title`; done: `doneTitle(own)`; else `brief.day.session.title ?? workout.title`), `line` only for potlás: `maTimeLine` ("<kedd>i nap, ma pótolod"), `badge = EdzesFulBuild.badge(currentWeek:dayNumber:)`, `focus = EdzesFulBuild.focus(exercises.map(\.muscle))`, facts (not for done; time `brief.day.session.time ?? plannedTime` — nil for potlás; minutes `workout.durationEst ?? brief.day.session.minutes`; exercise count), `progress = runningProgress` (`session.progress.done/total`), `canPickOtherDay && kind != .done`, `canTakeToday = kind == .potlas && session == nil && pickedDay != nil`. `.rest` → if `sportDayLine` ("Röpi 18:00 · megvolt", from `edzesSportDayLine(brief.day.sport)`) → kind `.sport` "Ma sport van"; else `.rest` "Pihenőnap" + `maNextSessionLine` ("Következő: <type> · <weekday>") or "A mezociklusod szerint ma nincs edzés."; `.none` → sport line / `.unreachable` ("Most nem érem el", `store.problem != nil && workout == nil`) / `.loading` (`store.today == nil`) / `.none` ("Ma nincs edzés", "Nincs futó mezociklusod, ami mára edzést tervezne.") |
| `canPickOtherDay` | `:930` | `session == nil && pickedDay == nil && !trainedToday && !(workout is another day) && !otherDays.isEmpty` |
| `otherDays` | `:924` | `otherDayChoices(days: block.days, todayIndex:, done: store.weekDone)` (open training days of this week; missed first, newest first; then later) |
| `fulMezo` | `:~585` | running card of `MezociklusokModel.groups.running` (`MezoCard`: `title, split, currentWeek, weeks, loads, phases, dateText`); fallback from `store.block` (`BlockPlan`): loads synthesised `0.45 + 0.5*i/weeks`, `phases: []`, `dateText = "<endDate dateLine day>-ig"` |
| `fulSport` | `:~595` | rows from every day's `sport` lane (not SKIPPED): `name = item.label ?? item.kind.name`, `when = "<dayTitle lowercased> <time>"`, `detail` done → `"<n> perc"`, past → "kimaradt", else "tervezett, <n> perc"/"tervezett" |
| `week` | `EdzesFulBuild.week(selected:today:overview:gymDone:)` | see 4 |
| `loads` | `EdzesFulBuild.loads(sportStore.schedule.weeksLoad?.weeks ?? [], weekStart: week?.weekStart)` | see 9.3 |
| `muscles` | see 5 | |

### 9.3 `EdzesFulBuild` pure functions (`EdzesFul/EdzesFulBuilder.swift`)

```swift
static let calendar: Calendar            // gregorian, firstWeekday 2, Europe/Budapest
static func date(_ ymd: String) -> Date?          // noon
static func ymd(_ d: Date) -> String
static func weekdayIndex(_ ymd: String) -> Int?   // 0 = Monday
static func weekDates(of ymd: String) -> [String]
static func shifted(_ ymd: String, days: Int) -> String
static func dayTitle(_ selected: String, today: String) -> String
static func dateLine(_ ymd: String) -> String
static func week(selected:today:overview: SportOverview?, gymDone: Set<String>) -> [EdzesFulDay]
static func mark(_ lane: [SportLaneItem], date:today:) -> EdzesFulDay.Mark
static func otherDay(_ date:today:overview:gymDone:movementDays:) -> EdzesFulToday   // + overload without movementDays
static func badge(currentWeek: Int?, dayNumber: Int?) -> String?      // "3. hét · 2. nap" / "3. hét"
static func facts(time: String?, minutes: Int?, exercises: Int) -> [EdzesFulFact]
//   time → (clock, value, "kezdés"); minutes>0 → (timer, "\(m) perc", "kb. hossz"); exercises>0 → (list.bullet, "\(n)", "gyakorlat")
static func focus(_ muscles: [String]) -> String?   // first 4 distinct group words, "Mell, hát, váll, kar"
static func loads(_ weeks: [SportLoadWeek], weekStart: String?) -> [EdzesFulLoad]
static func dial(_ title: String, value: Int, history: [Int]) -> EdzesFulLoad
//   history = earlier weeks' loads > 0, last 4; < 3 → .calibrating (top = max(10, roundUp(value*1.35))); else mean m, low = round(0.8 m), high = round(1.3 m), status low/optimal/high, top = roundUp(max(value, high)*1.35) to tens (min 10)
//   Kardió = SportLoadWeek.sportLoad, Izom = SportLoadWeek.gymLoad
static func group(of muscle: String) -> Group?      // keyword map (Mell, Hát, Váll, Bicepsz, Tricepsz, Comb, Far, Törzs)
static func muscles(_ body: SportBodyWeek?) -> [EdzesFulMuscle]
static func muscles(recovery: WireSportRecovery) -> [EdzesFulMuscle]
static func muscle(_ g: Group, level: Double, gym: Int, sport: Int) -> EdzesFulMuscle
```

### 9.4 Underlying domain types (BoopKit `BoopCore`)

| Type | File | Key members |
|---|---|---|
| `TodayWorkout` | `Train/TrainModels.swift:362` | `templateSessionId: UUID?`, `dayLabel: String?` (weekday name), `title: String?`, `durationEst: Int?` (min), `exercises: [PlannedExercise]`, `open/completed: WorkoutInstance?`, `weekDoneDates: [String]`, `overload: OverloadSummary?`, `comeback: ComebackState?`, `isRestDay: Bool` |
| `PlannedExercise` | `:150` | `id: UUID`, `name`, `muscle` (token or legacy key), `type: ExerciseType`, `sets: [PrescribedSet]` (kind warmup/working; kg/reps targets), `warmupCount`, `workingCount`, `repMin`, `repMax`, `targetRIR: Int`, `anchorKg: Double?`, `rationale: String?`, `progression`, `lastWeek: LastWeekSet?`, `note`, `warning`, `videoURL`, `imageStartURL/EndURL`, `replacesName/replacedByName`, `planSlot`, `technique: SetTechnique?`, `challenge`, `challengeBest`, `skippedToday: SkippedTechnique?`, `catalogId`, `recordBaseline` |
| `BlockPlan` | `:465` | `id`, `title`, `shortTitle`, `status`, `startDate/endDate: String`, `weeks`, `currentWeek`, `split`, `style`, `goal: String?`, `phaseCurve: [BlockPhase]` (MEV "Alap" / MAV "Építés" / MRV "Csúcs" / Deload "Pihenőhét"), `musclePriorities`, `muscles: [MuscleVolume]` (`mev, mav, mrv, current: Int?`, `weeks: [MuscleVolumeWeek]` planned/actual sets), `days: [BlockDay]` (`id, day, type, muscle, exerciseCount, note, isCurrent`), `hasReport`, `currentPhase` |
| `SportOverview` | `Sport/SportWire.swift:169` | `weekStart/weekEnd/today: String`, `days: [SportWeekDay]` (`date`, `gym: [SportLaneItem]`, `sport: [SportLaneItem]`), `totals: SportWeekTotals` (`gymMinutes, sportMinutes, movementMinutes, gymSessions, sportSessions`), `weekCount`, `tonight: SportTonight?`, `hints: [SportHint]` |
| `SportLaneItem` | `:49` | `layer`, `sport: String?`, `label: String?`, `time: String?`, `durationMin: Int?`, `state: String` ("DONE", "SKIPPED", …), `load: Int?`, `skipId: String?`; `done`, `kind: SportKind` |
| `SportLoadWeek` | `Sport/SportScheduleWire.swift:125` | `weekStart`, `sportLoad`, `gymLoad`, `sportSessions`, `gymSessions`, `sportUnknown`, `gymUnknown` |
| `SportBodyWeek` / `SportMuscleHeat` | `Sport/SportBody.swift:37` | `weekStart`, `muscles: [SportMuscleHeat]` (`muscle`, `gymLoad: Int`, `sportLoad: Int`, `gym/sport/together: Double`), `sharedMuscles`, `shoulderAverage`, `sportUnknown` |
| `WireSportRecovery` / `WireMuscleRecovery` | `Train/WeekPlanClient.swift:79` | `muscles: [{ muscle, fatigue: Double, gymPart: Double, sportPart: Double }]` |
| `SportStore` | `Sport/SportModel.swift:9` | `overview`, `week` (merged with pending logs), `age`, `offline`, `problem`, `pending`, `lastRpe`, `schedule: SportScheduleStore` (`weeksLoad`), `journal`, `bodyWeek: SportBodyStore` (`body`), `noteLogged(_:)`, `load()` |
| `MezoCard` | `Train/Mezociklusok.swift:15` | `id, kind (.running/.paused/.planned/.closed/.template), title, dateText, split, weeks, currentWeek, loads: [Double], phases: [String], heat: [String: Double], runCount, hasReport, adherence, templateId, blockId, days: [MezoDayPeek], startDate, pausedOn, pausedWeek, endDate`; `MezociklusokModel` (`groups.running/upcoming`, `lastError`, `offline`, `load()`); `MezoHomeState` |
| `OtherDayChoice` | `Train/OtherDay.swift:33` | `id: UUID`, `weekday: String`, `title`, `muscle`, `when: .missed/.later` |
| `WorkoutSession` | `Train/WorkoutSession.swift` | the running session; `progress: (done, total)`, `ref: UUID`, `templateSessionId`, `current`, `restEndsAt`, `restTotal`, `technique` |

### 9.5 `EdzesStore` (`Edzes/EdzesStore.swift`, `@Observable final class`)

State: `today: Cached<TodayWorkout>?`, `problem: TrainFetchError?`, `loading`, `block: Cached<BlockPlan>?`, `blockProblem`, `blockLoaded`, `blockAnswered`, `pickedDay: UUID?` (never carries over midnight), `weekDone: Set<UUID>?`, `doneTodayTitle/doneTodayTemplate`, `session: WorkoutSession?`, `closingSince: Date?`, `finished: FinishedWorkout?`, `gym: GymProfile`, `gymLoaded`, `recordsLoad: RecordsLoad`, `videos: TechniqueVideoModel`, `catalog`.
Derived: `finishedToday`, `doneToday` (server completed this week, `weekDoneDates` contains today, or phone finished today), `trainedToday`, `todayIndex`, `missions`, `ageText`, `blockAgeText`, `discomforts`.
Actions: `init(client:cache:folder:saveVideo:)`, `attach(folder:)`, `load(force:)`, `pick(_:) -> String?`, `loadWeek(queued:)`, `loadBlock(force:)`, `loadRecords()`, `loadCatalog()`, `loadGym()`, `startWorkout(date:released:) -> OutboxItem?`, `update(_ session:)` (also fires `ReminderHub.restEnd?.sessionChanged` and `WorkoutLiveActions.activities.sessionChanged` — see section 11), `beginClosing()`, `endWorkout()`, `endIfFinishedOnServer()`, `isFinishedOnServer(_:)`, `energy(for:) -> WorkoutEnergy?`, `substitutes(for:)`, `markMissing/undoMissing`, `saveGym(_:)`, `setDiscomfort(_:exerciseId:)`, `swapExercise(_:for:forWholeBlock:)`, `applyVideo(_:catalogId:)`.
Cache rules: today 36 h (`maxAge`), block 8 days, offline fallback only on `.offline` (other failures are reported, never an old answer).
Free functions: `edzesSummary(_:brief:) -> EdzesSummary` (`exercises/workingSets/minutes: Int?`), `edzesBodyHeat(_:) -> [NKBodyHeat]`, `edzesTimeline(_:) -> [NKBlockWeek]`, `edzesSportDayLine(_:) -> String?`, `otherDayChoices`, `isAnotherDay`, `maNextSession(Line)`, `muscleName(_:)`, `nkKg(_:)` ("80 kg", "77,5 kg").

### 9.6 Design-kit pieces the view uses (BoopDesign `Vilagos/`)

`VK` tokens (`ink, ink2, ink3, fg, ground, hairline, track, worse, better, onHue, alvas, regen, terheles, cardRadius, gap`), `VKHue` (`terheles`, `regeneracio`, `.strong/.light/.text`), `VKHeroPanel(tone:)`, `VKGlassCard(padding:)`, `VKButton(_:style:primary:icon:height:action:)`, `VKEyebrow`, `VKSectionTitle`, `VKPageHead(_:line:)`, `VKTickBar(fraction:hue:count:)`, `VKDialRing`, `VKSceneCarousel`, `VKSceneBand`, `vkSceneFade()`, `VKSkeleton`, `VKBone`, `vkShimmer()`, `VKCalendarButton`, `VKCalendarSheet`, `vkSheetStyle`, `vkPage`, `vkPageBar`, `vkZoomPage`, `VKMuscleMark`, `edzesIcon(_:hue:size:)` (drawn glossy icons), `EdzesCardHead(icon:title:trailing:arrow:)`, art assets `kaja-edzes-dumbbell`, `kaja-edzes-barbell`, `kaja-ikon-sleep`, `kaja-ikon-ball`, `kaja-ikon-steps`.

---------------------------------------------------------------------------------------------------------------

## 10. Accessibility, motion, tests

### 10.1 Accessibility present on the tab face

- Header: "Edzés" has `.isHeader`; settings button label "Mi van a termemben"; calendar button is `VKCalendarButton` (check its own label in `VKCalendar.swift`).
- Week strip: each day one element with full Hungarian sentence incl. gym/sport status; `.isSelected`; strip capped at `.xxLarge` Dynamic Type.
- Today card: facts `.combine`; progress label "N százalék megvan"; poster eyebrow+badge `.combine`; poster art `accessibilityHidden`.
- Mezo card: one element, label + hint, trait button; week bars capped `.xxLarge`.
- Free cards: `.ignore` + label/hint/button; art hidden.
- "A heted" slides: load slide `.ignore` + `accessibility` string; `VKSceneCarousel` page elements `.contain` with label "i. / n" and dots `accessibilityHidden`; carousel folds to a vertical stack at accessibility sizes.
- Muscles: 2 columns → 1 column at `isAccessibilitySize`; rows `.ignore` with text; `VKMuscleMark` hidden.
- Reduce motion: `VKSceneCarousel` dot animation honours `accessibilityReduceMotion`; `NapiMozgasPage` reads `reduceMotion`. The face itself has few animations (`fulPick` `.smooth(0.25)` is not gated on reduce-motion).
- Buttons touch targets ≥ 44 (links `minHeight: 44`, `VKButton height: 46`, pencil button 36 in custom page is below 44).
- No VoiceOver label on the poster primary capsule beyond its text; no hint.
- Empty/loading/error: skeleton uses `VKSkeleton("Töltöm a mai edzésedet")` (label), custom layer error text + "Újra".

### 10.2 Tests covering the page (`ios/BoopTests/`, Swift Testing)

- `EdzesFulBuilderTests.swift` (13 tests: week marks, otherDay matrix, badge, facts, focus, dials, muscles grouping, recovery mapping)
- `EdzesFulScenesTests.swift` (`showsPoster` rules)
- `EdzesFulWeekPlanTests.swift` (custom workout card builder; 2)
- `EdzesMaTabTests.swift` (4: `MaHeroKind`, `MaHeroPrimary`, pages)
- `EdzesMezociklusTabTests.swift` (7, old Blokk hero state)
- `EdzesStoreTests.swift`, `EdzesStoreVideoTests.swift`, `EdzesClosingMarkerTests.swift`, `EdzesArtTests.swift`
- `NapiMozgasPageTests.swift`, `NapiMozgasStoreTests.swift`, `NapiMozgasHeartTests.swift`
- Workout: `WorkoutCeremonyTests/PageTests/DetailsTests`, `WorkoutClosingTests` (`coverClosed`, `shownPhase`, `workoutAskIsSpent`), `WorkoutAsPlannedModelTests`, `WorkoutLiveActivityTests`
- `HiddenAreasTests.swift` (`shellPlace`), BoopKit: `Tests/BoopCoreTests/` `PlanClientTests`, `MezociklusokModelTests`, `MezoLifeCycleTests`, `SportScheduleTests`, `SportTests`, `YearPlanModelTests`, `PlanFixtures`, etc.
- **There are no snapshot/UI tests of `EdzesFulView` itself.** The earlier doc mentions `EdzesFulRecoveryTests`; no such file exists in this tree (recovery mapping is covered inside `EdzesFulBuilderTests`).

---------------------------------------------------------------------------------------------------------------

## 11. Traps for a rebuild

1. **Keep `EdzesRoom` as the host.** The running workout (player/briefing/ceremony/result covers) is attached to `EdzesRoom.body`; the Edzés tab stays mounted when you switch tabs (TabView keeps it), so a running player/minimised session survives. Don't move those `.fullScreenCover`s into a new view that can be torn down.
2. **Covers are presented from the room, but pages are pushed.** `navigationDestination(item:)` requires a `NavigationStack` ancestor — the shell's per-tab stack supplies it. New pages must follow (`§9` of `boop-ios.md`: shell sheets/covers must stay free). Cover-after-page needs the 450 ms delays seen in `refreshAfterMezo`/`afterCover`/custom-start (a cover cannot rise over a cover still going down).
3. **`phase` vs `shown`.** Use `shownPhase(phase, closing:)` and `coverClosed(_:now:)` exactly as now; a late binding callback of an old cover must not change state.
4. **The running state is spread over three voices:** `store.session` (phone, persisted `workout.json`), `store.today.value.open/completed` (server), `brief.day.session.done` (brief). `maKind`/`MaHeroPrimary` merge them; don't re-derive "done/running" from just one.
5. **`doneTitle`** handles "a Tuesday done on Wednesday says its own title"; **`pickedDay`** is wiped at midnight; `store.load` passes `pickedDay ?? session?.templateSessionId` so a running other-day workout keeps its plan on re-read.
6. **Live Activity / reminders hooks:** every `store.update(session)` fires `ReminderHub.restEnd?.sessionChanged(s, now:)` and `WorkoutLiveActions.activities.sessionChanged(s, dayName:)` (`EdzesStore.swift:362-363`) — `WorkoutActivityController` (`Edzes/WorkoutActivityController.swift`, ActivityKit; `WorkoutActivityState.state(_:now:)` maps session → phases `.set/.rest/.technique/.debrief`). `RestEndSignal` (`Edzes/RestEndSignal.swift`) and `RitmusRouter.openWorkout()` bring the user back; the room appears/disappears counters (`workoutRoomAppeared/Disappeared`) decide whether a go-to is needed. Don't drop `.onAppear { router?.workoutRoomAppeared() }`.
7. **Timers:** the player owns the rest timer (`session.restEndsAt`/`restTotal`); the face has no timers of its own except the `EdzesFulToast` 2.4 s fade, the 450 ms presentation delays, and the DEBUG 900 ms scroll task. `ritmus.edzesTick` (`RitmusEnvironment.swift:231`) re-reads today + brief + week and spends stale ask.
8. **No pull-to-refresh exists.** If the new design wants one, it must call the same loads as `.task` + `store.load(force:)`.
9. **Tab-level gating by the brief** (fact 2). A rebuilt tab that bypasses `NapView` also bypasses the morning-brief problem/offline pages and `ProposalDesk`/`NapSheets`/atrendezés cover that `NapView` hosts.
10. **Data is week-bound.** `SportOverview` = one week; the strip/other-day card show "Napló mutatja"/"naptárban nézheted" outside it. `movementDays` = last 180 days. `latest` for the calendar = block end.
11. **Hungarian business copy is hard-coded in the view and builders**; strings listed in sections 2–3 are the parity checklist (never emoji, never "Mezo" in visible strings).
12. **`EdzesFulMezo` fallback** keeps the card alive from `store.block` when the mezociklus list has not arrived; `phases` is `[]` then — the week bars must tolerate `mezo.phases[safe:]` out of range and `loads.count == weeks`.
13. **Model quirks:** `ageText` is always `nil` from the room (cached "2 órája" age is currently not shown on the Világos face although `store.ageText` exists); `actions.openScore` is a no-op; `EdzesFulMuscles` ignores `SportBodyWeek.sportUnknown`; the sport slide hides `detail` and rows > 3; "FUT" capsule/progress appear only while `store.session` exists (even if the player is minimised) and `session.progress.total > 0`.
14. **`RutinFeature.enabled` (default true)** changes copy on the build card and hides "Következik"/"Éves terv" entries; it is read at render time from `UserDefaults`, not observed.
15. **DEBUG fixtures** (`EdzesFulFixtureTab`) replace the tab entirely and wire only some actions; keep or update them if `EdzesFulModel`/`EdzesFulActions` change (any new field must get a fixture value; `EdzesFulModel` has memberwise init used by fixtures).
16. **Environment dependencies of pushed layers:** `EdzesFulCustomLayer` needs `\.planClient`; `fulLayerView` re-injects `store?.videos`; `MezoHomePage` needs `RutinHub` env. A new container must keep these environment passes.
17. **Hidden areas:** `HiddenAreas.isHidden` removes Pénz/Levél/Évad/Energia/Forma/kapacitás/Emlékeztetők/Receptek; `openDestination(.room(.sport))` is not hidden. `onOpenSeason` in `UjBlokkFlow` calls `openDestination(.room(RoomEntry(.evad)))`, which `shellPlace` answers `nil` for (hidden) — it silently does nothing.

---------------------------------------------------------------------------------------------------------------

## 12. Parity checklist (one-line per element a rebuild must keep)

Hero: calendar sheet (marks) · "Edzés" + day title + date line · gym-settings sheet · 7-day strip (letter, number, gym mark ×4, sport dot ×4, today/selected, a11y sentence) · day switching → other-day card.
Today: loading skeleton · poster (workout/potlás/rest) · card (done, sport, none, unreachable, past, future) · badge · focus · facts (start, length, exercise count) · progress + "FUT" · Indítás/Folytatom/Megnézem a mai eredményt · Másik nap(ot csinálok ma) · Mégis a mai napot csinálom · Aznapi mozgás · age text.
Mezo: card (title, split, date text, week x/y, bars + phase names, deload dashed, a11y) · build card (Rutin vs template copy).
Free cards: Egyedi edzés (→ list, edit, new, start) · Egyedi sport (→ SportLogSheet).
A heted: Kardió + Izom dials (status words, band, value, learning text) · Sport (count, planned, ≤3 rows, Részletek, Rögzítés).
Muscles: 8 groups (mark, name, %, 10-pill bar split gym/sport, legend) · empty text.
Presentations kept in room: briefing · player · ceremony · result · other-day sheet · gym sheet · rest-end sheet · mezo flow (list/detail/report/restart/close/save dialog) · new block · year plan · builder · review · block load · Rutin wizard · custom workouts layer · movement layer · calendar · sport log.
Dropped by the Világos face (decide): exercise carousel, working-set count, "A mai terhelés" body page, missions badge, "Hol tartasz", Következik, area menu, week-review entrance, builder/blokk-load entrances, Rest-end entrance, Gyakorlatok/Előzmények placeholders.
