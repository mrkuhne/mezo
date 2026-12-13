# Audit: Edzés (Training) main tab — Világos shell

Read-only audit, 2026-12-13, branch `spike/atlas-harmat`. All paths relative to the worktree root. `~N` = approximate line (checked by grep, not re-read).
Short names: BK = `ios/BoopKit/Sources`, B = `ios/Boop`.

## 0. TL;DR for the rebuild
- The light-shell Edzés tab = `NapView(initialRoom:.mozgas)` → `MaiView` → `EdzesRoom()` → (because `\.edzesVilagos == true`) `vilagosFace` = **`EdzesFulView(model: EdzesFulModel, actions: EdzesFulActions)`**. The view is pure: it draws one `EdzesFulModel` value and calls closures. **All business logic lives in `EdzesRoom` (private computed props `fulModel`, `fulActions`, covers/sheets/stores).**
- Cleanest re-skin seam: keep `EdzesRoom` + `vilagosFace` wiring, replace only `EdzesFulView` (and its private subviews) with a new view of the same `(EdzesFulModel, EdzesFulActions)` signature. Nothing in the model/actions needs to change; every function of the page is a field of those two structs (§2.2, §2.3).
- If a new view must live OUTSIDE `EdzesRoom`, `fulModel`/`fulActions`/covers (briefing, player, ceremony, mezo flow, calendar, sport log, other-day, gym sheets) are all `private` there and would have to be extracted (≈ B/Edzes/EdzesRoom.swift:505-710 + 252-335) — not recommended.
- Parity gaps already present in the light face vs the old Napkelte room (features NOT reachable today from the Edzés tab; listed in §10 so a rebuild does not "lose" what is already lost, nor assume them present).

## 1. Entry & wiring
Chain (all verified):
1. `B/Shell/VilagosShell.swift:~120` `private var edzesTab: some View { NapView(initialRoom: .mozgas, onHome: { select(.ma) }).environment(\.roomEntry, RoomEntry(.mozgas)).environment(\.edzesVilagos, true) }`. Reached from `tabPage(.edzes)` (:~85; DEBUG branch `EdzesFulFixture.asked` → `EdzesFulFixtureTab`, see §8). Tab lives in `TabView` (kept mounted once opened); each tab has its own `NavigationStack(path: [ShellPage])`; the tab toolbar is hidden (`.toolbar(.hidden, for:.navigationBar)`); `BarFloor()` overlay; Ask-Boop accessory bar shown only when the tab's path is empty (`.askBoopAccessory(shown:)`).
2. `B/Nap/NapView.swift:8` `struct NapView` params: `initialRoom: Hue? = nil`, `initialNapTab: NapTab = .ma`, `onHome: (@MainActor @Sendable () -> Void)? = nil` (here: `select(.ma)`). Body switches on `napScreen(state:hasStore:hasBrief:loading:problem:forceBrief:)` (:284). Only `.mai` (needs `morning.brief != nil`) reaches the room (:~66 `hue == .mozgas → EdzesRoom()`). Other outcomes replace the whole Edzés tab with the Health "connect/syncing/offline/loading/problem" page (:~118-). **See trap T1.**
3. `B/Nap/MaiView.swift:~157` with `initialRoom != nil && onHome != nil` the room IS the page (no stack): `drill(initialRoom, ctx).environment(\.closeRoom, onHome)`.
4. `B/Edzes/EdzesRoom.swift:53` `struct EdzesRoom: View`, `init(tab: EdzesTab = .ma)` (:~137; DEBUG `-edzesTab` overrides; `@SceneStorage("edzes.tab")` is irrelevant in the light face). `body` (:147) `if vilagos { vilagosFace } else { NKAreaPage… }`; the same modifier chain (covers/sheets/destinations/tasks) applies to both faces.
5. `vilagosFace` (:505): `EdzesFulView(model: fulModel, actions: fulActions)` + `.navigationDestination(item: $fulLayer)` + sheets `fulCalendar`, `fulSportLog` + one `.task`.

### Environment / state the room needs
| Item | Type / where defined | Injected at |
|---|---|---|
| `\.trainClient` | `TrainClient?` — B/Edzes/EdzesStore.swift:13 | B/RootView.swift:107 |
| `\.planClient` | `PlanClient?` (BK/BoopCore/Train/PlanClient.swift) | RootView.swift:108 |
| `\.serverCache` | `ServerCache?` — EdzesStore.swift:19 | RootView.swift:109 |
| `\.workoutFolder` | `URL?` (outbox folder; running-workout file) — EdzesStore.swift:27 | RootView.swift:110 |
| `RitmusEnvironment?` (`ritmus`: `.outbox`, `.sendNow()`, `.edzesTick`) | B/Ritmus | RootView.swift:105 |
| `MorningStore?` (`brief`, `load(date:)`) | B/Nap | RootView.swift:104 |
| `EvadStore?` (season overview → new block's gym days) | B/Evad | RootView.swift:113 |
| `RitmusRouter?` (`workoutReady`, `takeWorkout()`, `workoutRoomAppeared/Disappeared()`) | B/Ritmus | ShellView.swift:138 |
| `RutinHub?` | B/Rutin/RutinHub.swift | RootView.swift:116 |
| `SportStore?` | BK/BoopCore/Sport/SportModel.swift:9 | RootView.swift:123 (created :269; DEBUG `SportPreview.store` :221) |
| `\.roomEntry` (`RoomEntry?`; `.sub` "evesterv" / "mezo" deep links) | B/Shell/BoopDestination.swift:5,47 | VilagosShell.swift:123 |
| `\.edzesVilagos` Bool (default false) | B/EdzesFul/EdzesFulLayers.swift:13 | VilagosShell.swift:124 |
| `\.openDestination` (`(BoopDestination)->Void`) | BoopDestination.swift:38 | ShellView.swift:155 |
| `\.closeRoom`, `\.dismiss`, `\.dynamicTypeSize` | system/MaiView | — |
Room-owned `@State`: `store: EdzesStore?` (created in `.task`: `EdzesStore(client: train, cache: cache, folder: workoutFolder, saveVideo: plan?.techniqueVideos.save)`), `weekReview: WeekReviewModel?`, `builder: BlockBuilderModel?`, `year: YearPlanModel?`, `mezo: MezociklusokModel?`, `mezoFlow: MezoFlowState`, `page: EdzesPage?`, `yearPlan: YearPlanCover?`, `rutinLaunch`, `phase: WorkoutPhase` (.hidden/.briefing/.playing/.ceremony/.result), `closingNotes`, `noteOpen`, `finishSent`, `released: Set<UUID>`, `showGym/showRestEnd/showOtherDays`, `toast`, Világos-only: `fulDay: String?` (nil = today), `fulLayer: EdzesFulLayer?`, `fulMovementDay`, `movementDays: Set<String>`, `fulCalendar`, `fulSportLog`, `fulRecovery: WireSportRecovery?` (EdzesRoom.swift:73-120).
`.environment(store?.videos)` (TechniqueVideoModel) at :411 and on the pushed layer (:508).

## 2. Data sources
### 2.1 Stores (read by the light face)
**`EdzesStore`** (B/Edzes/EdzesStore.swift:40, `@MainActor @Observable`), `init(client: TrainClient?, cache: ServerCache?, folder: URL? = nil, saveVideo:, clock:)`:
- `today: Cached<TodayWorkout>?` (+`.age`), `problem: TrainFetchError?`, `loading`; `block: Cached<BlockPlan>?`, `blockProblem`, `blockAnswered`; `pickedDay: UUID?` (other-day pick; reset at midnight inside `load`); `weekDone: Set<UUID>?` (template days done this Mon–Sun week); `doneTodayTitle/doneTodayTemplate`; `session: WorkoutSession?` (running workout, persisted in `workout.json`), `closingSince: Date?`, `finished: FinishedWorkout?`; `gym: GymProfile`; `recordsLoad`; `videos: TechniqueVideoModel`; `catalog`; `missions: [TrainMission]`; `ageText`/`blockAgeText: String?`.
- Computed: `finishedToday: WorkoutSession?` (:170), `doneToday: Bool` (:178; server completed instance this week, weekDoneDates contains today, or phone-finished today), `trainedToday: Bool` (:191), `day: String` (yyyy-MM-dd, device calendar, :448), `todayIndex: Int?` (0=Mon, :567).
- Methods: `load(force:)` (:459; today's plan, cache fallback only on `.offline`), `pick(_ id: UUID?) async -> String?` (:509; nil = back to own; returns error sentence), `loadWeek(queued:)` (:532), `loadBlock(force:)` (:583), `loadRecords()`, `loadCatalog()`, `loadGym()`, `startWorkout(date:released:) -> OutboxItem?` (:198), `update(_:)`, `beginClosing()`, `endWorkout()`, `endIfFinishedOnServer()`, `energy(for:) -> WorkoutEnergy?`, `swapExercise`, `substitutes`, `markMissing/undoMissing`, `setDiscomfort`, `saveGym`.
- Free funcs used: `edzesSummary(_:brief:) -> EdzesSummary{exercises,workingSets,minutes}` (:709), `edzesBodyHeat(_:) -> [NKBodyHeat]` (:689), `edzesTimeline(_:) -> [NKBlockWeek]` (:728), `otherDayChoices(days:todayIndex:done:)` (BK/Train/OtherDay.swift:47), `isAnotherDay(_:todayIndex:)` (:68), `edzesSportDayLine(_ sport:[Brief.Sport]) -> String?` (BK/Sport/SportWall.swift:77), `maNextSessionLine(days:todayIndex:)` (EdzesRoom.swift:1568), `MaHeroKind.resolve` / `MaHeroPrimary.resolve` (:1525/1547).
- Loading triggers (EdzesRoom `.task` :336): create store → `resumeAsked()` → `store.load()` → `endIfFinishedOnServer()` → `loadWeek()` → `loadRecords()` → `loadBlock()` → `loadCatalog()` → `loadGym()` → (DEBUG preview switches) → create `weekReview`/`year`/`mezo` models → parallel `prepareBuilder`, `year.load`, `mezo.load` → `weekReview.load()`. Additionally `.onChange(of: ritmus?.edzesTick)` (:320) re-reads today/week/brief after a workout start/finish reached the server; `.onChange(of: workoutFolder, initial:true)` attaches the folder.
- Light-face `.task` (:527): `plan.sportRecovery()` → `fulRecovery`; `loadMovementDays()`; `sportStore.load()`, `.schedule.load()`, `.bodyWeek.load()`.

**`SportStore`** (BK/BoopCore/Sport/SportModel.swift:9): `overview: SportOverview?`, `week: SportOverview?` (overview + queued local log applied), `age`, `offline`, `problem`, `pending: [SportSessionPayload]`, `lastRpe: Int`, `ageText`, `schedule: SportScheduleStore` (`.weeksLoad?.weeks: [SportLoadWeek]`), `journal`, `bodyWeek: SportBodyStore` (`.body: SportBodyWeek?`); `load(force:)`, `noteLogged(_ payload:)`.
- `SportOverview` (BK/Sport/SportWire.swift:169): `weekStart/weekEnd/today: String(yyyy-MM-dd)`, `days:[SportWeekDay{date, gym:[SportLaneItem], sport:[SportLaneItem]}]`, `weekCount`, `tonight: SportTonight?`, `hints`. `SportLaneItem` (:49): `layer, sport?, label?, time?, durationMin?, state:String ("DONE"/"SKIPPED"/planned…), load?, skipId?`, `.done`, `.kind: SportKind`.
- `SportLoadWeek` (BK/Sport/SportScheduleWire.swift:125): `weekStart, sportLoad, gymLoad (RPE×min), sportSessions, gymSessions…`. `SportBodyWeek` (BK/Sport/SportBody.swift:37): `muscles:[SportMuscleHeat{muscle, gymLoad, sportLoad, gym, sport, together 0…1}]`.
- `WireSportRecovery{ muscles:[WireMuscleRecovery{muscle, fatigue 0…1, gymPart, sportPart}] }` (BK/Train/WeekPlanClient.swift:61-79), via `PlanClient.sportRecovery()` (:93, `/api/train/sport/recovery`).

**Other models**: `TodayWorkout` (BK/Train/TrainModels.swift:362: `templateSessionId, dayLabel("Hét"…"Vas"), title, durationEst(min), exercises:[PlannedExercise], open, completed, weekDoneDates:[String], overload, comeback, isRestDay`); `PlannedExercise` (:150: `id,name,muscle,type,sets,workingCount,repMin/Max,targetRIR,anchorKg,rationale,imageStartURL,…`); `BlockPlan` (:465: `title, shortTitle, startDate, endDate, weeks, currentWeek, split, phaseCurve:[BlockPhase], muscles:[MuscleVolume], days:[BlockDay{id,day,type,muscle,exerciseCount,isCurrent}]`); `MezociklusokModel` (BK/Train/Mezociklusok.swift:179; `.groups.running: MezoCard?` with `title, split, currentWeek, weeks, loads:[Double 0…1], phases:[String], dateText, kind(.running/.paused…)`, `.groups.upcoming`, `.offline`, `.lastError`, `load()`); `WorkoutSession` (BK/Train/WorkoutSession.swift; `.progress:(done,total)`, `.templateSessionId`, `.ref`); `WireCustomWorkout{id,name,exercises}` via `PlanClient.customWorkouts()`; `TrainClient.movementDays(from:to:) -> Set<String>` (BK/Train/DayMovement.swift:201).
- `Brief` (MorningStore.brief): `brief.date`, `brief.day.session?{title,time,plannedTime,minutes,done,exercises[{name,sets}]}`, `brief.day.sport`, `brief.day.recovery`. Used for title/time/done in the room. **The tab cannot render without a brief (T1).**

### 2.2 The pure view model — `EdzesFulModel` (B/EdzesFul/EdzesFulModel.swift:8, `Equatable`)
```swift
struct EdzesFulModel: Equatable {
  var dayTitle: String          // "Ma"/"Tegnap"/"Holnap"/"Kedd"
  var dateLine: String          // "december 10., csütörtök"
  var week: [EdzesFulDay]       // Mon..Sun of the selected day's week
  var today: EdzesFulToday      // card for the SELECTED day (not only today)
  var mezo: EdzesFulMezo?       // nil => build/start card
  var loads: [EdzesFulLoad]     // [Kardió, Izom]
  var muscles: [EdzesFulMuscle] // 8 groups or [] (nothing this week)
  var sport: EdzesFulSport
  var ageText: String?          // ALWAYS nil today (EdzesRoom.swift:~580) — cache age not surfaced
}
struct EdzesFulDay { id=date; date "yyyy-MM-dd"; letter "H/K/Sze/Cs/P/Szo/V"; number "10"; gym: Mark; sport: Mark; isToday; isSelected; accessibility: String }  // Mark: done/planned/missed/rest
struct EdzesFulToday { enum Kind {workout, potlas, done, rest, sport, none, loading, unreachable, past, future}; enum Primary {start, resume, result, none}
  kind; label ("mai edzés"/"pótlás"/"megvolt"/"ma"/day name); title; line: String?; primary; progress: Double? (0…1); canPickOtherDay; canTakeToday;
  badge: String? ("3. hét · 2. nap"); focus: String? ("Mell, hát, váll"); facts: [EdzesFulFact{icon,value,label}] (kezdés / kb. hossz "62 perc" / gyakorlat count); movement: Bool }
struct EdzesFulMezo { title; split?; week; weeks; loads:[Double 0…1]; phases:[String]; dateText }
struct EdzesFulLoad { enum Status {calibrating, low, optimal, high}; title ("Kardió"/"Izom"); status; value:Int; low; high; top:Int; accessibility }
struct EdzesFulMuscle { name; tokens:[String] (body-map tokens); level 0…1 (used-up); gymShare%; sportShare%; accessibility }
struct EdzesFulSport { rows:[Row{id,name,when,done,detail?}]; done:Int; planned:Int }
```
### 2.3 The action surface — `EdzesFulActions` (EdzesFulModel.swift:~123), all `() -> Void` unless noted
`start`, `result`, `otherDay`, `takeToday`, `openMezo`, `buildOrStart`, `openSport`, `logSport`, `customWorkout`, `customSport`, `calendar`, `pickDay: (String)->Void` (yyyy-MM-dd), `openSettings`, `openScore` (**wired to `{}` — no-op**), `movement`. Defaults are no-ops (preview-friendly). Wiring: `EdzesRoom.fulActions` (EdzesRoom.swift:666):
| Action | Effect in room |
|---|---|
| `start` | `startOrResume()` (:1075): running → `phase=.playing`; rest-day/no-plan/done/offline guards → toast; else `Task{store.load(force:true)}` + `phase=.briefing` |
| `result` | `phase = .result` (ceremony in review mode) |
| `otherDay` | `showOtherDays = true` → `OtherDaySheet` |
| `takeToday` | `released=[]; store.pick(nil)` (back to own day) |
| `openMezo` | `mezoFlow.cover = .list` → pushes `MezoHomePage` |
| `buildOrStart` | `openBuild()` (:469): Rutin on → `rutinLaunch = rutinHub.startLaunch()` (fullScreenCover wizard); else `mezoFlow.cover = .list` |
| `openSport` | `openDestination(.room(RoomEntry(.sport)))` → `SportRoom` pushed on tab stack |
| `logSport` / `customSport` | `fulSportLog = true` → `SportLogSheet` |
| `customWorkout` | `fulLayer = .custom` → `EdzesFulCustomLayer` pushed |
| `calendar` | `fulCalendar = true` → `VKCalendarSheet` |
| `pickDay(d)` | `fulPick(d)`: `fulDay = d == today ? nil : d` (animated `.smooth(0.25)`) |
| `openSettings` | `showGym = true` → `GymSheet` ("Mi van a termemben") |
| `movement` | `fulMovementDay = fulDay ?? today; fulLayer = .movement` → `NapiMozgasPage` |

## 3. Content inventory (on-screen order, `EdzesFulView` B/EdzesFul/EdzesFulView.swift:15)
Container: `ScrollViewReader{ ScrollView{ VStack(22){ Hero; VStack(30){ VStack(18){today-slot; mezo-slot; free cards}; "A heted" carousel; muscles card; sentinel } } } }`, bottom pad 170 (Boop bar + tab bar), `.background(VK.ground)`, indicators hidden. Section ids: `"loads"`, `"muscles"`, `"bottom"` (scroll anchors for DEBUG).
### 3.1 Hero (`EdzesFulHero` ~:92, `VKHeroPanel(tone:.terheles)`)
- Row: `VKCalendarButton` (44pt glass circle, label "Naptár", hint "Nap választása") → `actions.calendar`; title "Edzés" (header trait) + subtitle `"\(dayTitle) · \(dateLine)"`; trailing glass circle `slider.horizontal.3`, a11y "Mi van a termemben" → `actions.openSettings`.
- Week strip (`EdzesFulWeekStrip` ~:121): 7 buttons from `model.week`. Each: letter, day number, gym mark (`EdzesFulDayMark`: done = lit disc+tick, planned = ring (today also tinted fill), missed = dashed red ring, rest = small dot), sport dot (6pt: done=sport blue, planned=blue 45 %, missed=red 70 %, rest=clear). Selected = rounded fill+stroke; today-not-selected = small underline capsule. Tap → `actions.pickDay(day.date)`. A11y: `.accessibilityLabel(day.accessibility)` + `.isButton`/`.isSelected`. `dynamicTypeSize(...xxLarge)`.
### 3.2 Today slot — exactly one of (`EdzesFulView` :27-45):
1. `today.kind == .loading` → `VKSkeleton("Töltöm a mai edzésedet")` with bones + shimmer.
2. `today.showsPoster` (`kind == .rest || (primary != .none && kind in {.workout,.potlas})`, EdzesFulScenes.swift:~190) → **`EdzesPosterScene`** (EdzesFulScenes.swift:9; full-bleed band, drawn art `kaja-edzes-dumbbell` or, rest, `kaja-ikon-sleep` in `.regeneracio` hue): eyebrow(label)+badge; big serif title; `focus ?? line`; facts as big figures; progress bar + "N % megvan" when `progress != nil`; primary capsule button (Indítás / Folytatom / Megnézem a mai eredményt → `actions.start`/`actions.result`); `Másik nap` button if `canPickOtherDay` (→ `otherDay`); link "Aznapi mozgás" if `movement` (→ `movement`); link "Mégis a mai napot csinálom" if `canTakeToday` (→ `takeToday`); `ageText` footnote.
3. else if `model.mezo != nil || today.kind != .none` → **`EdzesFulTodayCard`** (~:193, glass card, orange corner tint): glyph orb (dumbbell / moon / volleyball / check by kind), uppercase label, "FUT" pill when `progress != nil`, badge capsule (or `ageText`), title (.title bold), `focus ?? line`, facts tiles row (value+label, hairline dividers), `VKTickBar(36)` progress + "N% megvan" (a11y "N százalék megvan"), action row: primary `VKButton` (Indítás/Folytatom/result) + `Másik nap` (if `canPickOtherDay && primary != .none`); when `primary == .none`: "Aznapi mozgás" full button if `movement`, link "Másik napot csinálok ma" if `canPickOtherDay`; link "Mégis a mai napot csinálom" if `canTakeToday`; when primary != none and `movement`: "Aznapi mozgás" link.
4. else (no mezo AND kind == .none) → nothing (the build card below says it all).
### 3.3 Mezociklus slot
- `model.mezo != nil` → `EdzesFulMezoCard` (~:380; whole-card button → `actions.openMezo`; a11y label "Mezociklus: <title>, N. hét a M-ből. <phase>", hint "Megnyitja a mezociklus részleteit"): head `EdzesCardHead("Mezociklus", trailing "N. hét / M")`, title, `"split · dateText"`, `EdzesFulWeekBars` (86pt: one bar per week, height = `loads[i]`, current week lit+glow with phase name label, deload "Pihenőhét" dashed outline, past dim fill, future track; `dynamicTypeSize ≤ xxLarge`).
- else `EdzesFulBuildCard` (~:440): "MEZOCIKLUS" eyebrow; Rutin on (`RutinFeature.enabled`, default true) → "Építsd fel a Rutinod" / "Rutin építése"; off → "Mezociklus építése / indítása" / "Építés vagy indítás"; button → `actions.buildOrStart`.
### 3.4 Free cards (`EdzesFulFreeCards` ~:336, `VKSceneCarousel(widthFraction .8, height 210)`): "Egyedi edzés" ("Egy saját edzésed, a blokkon kívül.", CTA "Választok", art `kaja-edzes-barbell`) → `customWorkout`; "Egyedi sport" ("Futás, röplabda, bármi, amit mozogtál.", CTA "Rögzítem", art `kaja-ikon-ball`, blue) → `customSport`. Each card one button; a11y label=title, hint=line.
### 3.5 "A heted" (`EdzesWeekCarousel`, EdzesFulScenes.swift:~99; `VKSectionTitle("A heted")` + `VKSceneCarousel(height 330)`): slides = one per `model.loads` (Kardió, Izom) + sport slide.
- Load slide: eyebrow "<title> terhelés", status word (Tanulom/Alacsony/Optimális/Magas), `VKDialRing(value:max: top, band: low…high (nil when calibrating), size 170, valueText)`, footer "Optimális sáv: low–high" or "Még tanulom, kell néhány hét adat". A11y label = `load.accessibility`. Kardió = week's `SportLoadWeek.sportLoad`, Izom = `.gymLoad`; band = 0.8×–1.3× mean of previous ≤4 non-zero weeks; <3 such weeks → calibrating (`EdzesFulBuild.dial`, EdzesFulBuilder.swift:~168).
- Sport slide: eyebrow "Sport a héten", big `done` + "/ planned alkalom" (or "alkalom"), first 3 rows (check/circle icon, name, `when`), empty text "Ezen a héten nincs tervezett sport.", `TestActionRow` "Részletek" → `openSport`, "Rögzítés" → `logSport`. (Row `detail` is built but NOT displayed here.)
### 3.6 "Izmok terhelése" (`EdzesFulMuscles` ~:465, glass card): head + legend dots "terem"(orange) / "sport"(blue). Empty → "Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt." Else `LazyVGrid` 2 cols (1 col at accessibility sizes) of 8 rows: `VKMuscleMark(muscles: tokens, level:1, first: gym, second: sport, firstShare: gym%, crop:true)` 46pt + name + "NN % terhelés" + `EdzesFulSegmentBar` (10 pills: gym first then sport, lit count = level×10). A11y label = `muscle.accessibility` ("Mell: 62 százalékos terhelés"). Not tappable.
- Source of `muscles`: `fulRecovery` (server fatigue now) → `EdzesFulBuild.muscles(recovery:)` (always 8 groups, rested ones at 0); fallback when recovery is nil: `muscles(sportStore.bodyWeek.body)` (week heat; [] when none). Groups/tokens: Mell, Hát, Váll, Bicepsz, Tricepsz, Comb, Far, Törzs (`EdzesFulBuild.Group`, EdzesFulBuilder.swift:~190; `group(of:)` maps server keys; unmapped muscles — calf, ham, traps, lower back — are folded in only via `contains` rules: "ham"/"calf"/"leg" → Comb; "lat"/"trap"/"row" → Hát; forearm → Bicepsz).
### 3.7 Sentinel `Color.clear` id "bottom" with two faint corner tints (gym orange TL, sport blue BR).
### 3.8 Fields of the model that the old face showed but this one does not (so a new look should decide consciously): `EdzesFulSport.Row.detail`; `EdzesFulToday.line` when `focus` exists (hidden); `ageText` (always nil).

## 4. How each model field is computed (EdzesRoom.swift)
- `fulModel` (:565): `selected = fulDay ?? today`; `week = EdzesFulBuild.week(selected, today, overview: sportStore.week, gymDone: Set(workout.weekDoneDates))`; `today = selected == today ? fulTodayCard : EdzesFulBuild.otherDay(...)`; `card.movement = true` when today & not running & (`movementDays` has today or `store.finishedToday != nil`); `mezo = fulMezo`; `loads = EdzesFulBuild.loads(sportStore.schedule.weeksLoad?.weeks, weekStart: week.weekStart)`; `muscles`; `sport = fulSport`.
- `fulMezo` (:583): `mezo.groups.running` (a paused run counts: `groups.running` holds it) → fields 1:1; else if `store.block` known and `weeks>0` → synthesised from the block (`loads = 0.45+0.5·n/weeks`, `phases=[]`, `dateText "<month> D., dayName-ig"` — derived from `dateLine(endDate)`, i.e. "december 29-ig"-ish); else nil.
- `fulSport` (:595): rows from `sportStore.week.days[].sport` excluding `SKIPPED`; `when = "<dayTitle lower> <time>"`; `detail`: done → "N perc"; past undone → "kimaradt"; else "tervezett, N perc"/"tervezett".
- `fulTodayCard` (:611) by `maKind` (`MaHeroKind`: today/potlas/done/rest/none; decision order in :1525-1535, depends on `anotherDay`, brief session, brief done, plan workout, rest day, `store.doneToday`):
  - `.today/.potlas/.done` → kind workout/potlas/done, label "mai edzés"/"pótlás"/"megvolt"; title = `brief.day.session.title ?? workout.title` (pótlás: `workout.title`; done: `doneTitle(own)` :909 names the actually done workout); `line` only for pótlás = "<keddi> nap, ma pótolod" (:851); `primary = MaHeroPrimary.resolve(kind, running:, hasResult:)` (done day → `.result` only when `store.finishedToday != nil`, never a 2nd start); `progress = runningProgress` (`session.progress.done/total`); `canPickOtherDay = canPickOtherDay && kind != .done`; `canTakeToday = kind == .potlas && no session && pickedDay != nil`; `badge = "W. hét · D. nap"` (`EdzesFulBuild.badge`, D = index of `isCurrent` block day + 1); `focus = EdzesFulBuild.focus(exercise muscles)` (≤4 words); `facts = EdzesFulBuild.facts(time: brief.session.time ?? plannedTime (not for pótlás), minutes: workout.durationEst ?? brief minutes, exercises: count)`; done → no facts.
  - `.rest` → if `sportDayLine` (from `brief.day.sport`, e.g. "Röpi 18:00") → kind `.sport`, title "Ma sport van", line, label "ma"; else kind `.rest`, "Pihenőnap", line = `maNextSessionLine` ("Következő: Alsó A · szerda") or "A mezociklusod szerint ma nincs edzés."; `canPickOtherDay` carried.
  - `.none` → sport-only → `.sport` (no other-day); `store.problem != nil && workout == nil` → `.unreachable` "Most nem érem el" / "A mai edzéstervedet most nem érem el. Ha visszajön a net, itt lesz."; `store.today == nil` → `.loading` "Betöltöm…"; else `.none` "Ma nincs edzés" / "Nincs futó mezociklusod, ami mára edzést tervezne."
- `EdzesFulBuild.otherDay` (EdzesFulBuilder.swift:~105): other-day card for a selected non-today date from the sport overview (week-bounded): done → `.past` (item label or "Edzés megvolt"), planned past → "Kimaradt", future → time · minutes or "Tervezve", sport-only → `.sport`, none → "Pihenőnap" ("Ezen a napon nem volt edzés." / "Erre a napra nincs edzés tervezve."); outside the known week → kind `.past/.future` with `title=dateLine`, line "Ennek a napnak az edzéseit a Napló mutatja." (past; replaced by "Ezen a napon mozogtál." if `movementDays` has it and sets `movement=true`) or "Ezt a napot a naptárban nézheted meg." (future). Other-day cards never have a primary action.

## 5. States
| State | What shows | Source |
|---|---|---|
| Health not connected / syncing / offline / brief loading / brief problem | The whole Edzés tab is replaced by NapView's connect/loading/retry page — no training UI | NapView.swift:~118-200, `napScreen` :284 (T1) |
| Today loading (store.today nil, no problem) | skeleton (`kind .loading`) | fulTodayCard `.none` branch |
| Today read failed, no cache | `.unreachable` card (plain, no poster) | idem |
| Offline with cached plan | normal card; `ageText` NOT shown (nil) | EdzesStore.load fallback, `fulModel` |
| No running mezociklus | `mezo=nil` → build card; today `.none` shows nothing extra | EdzesFulView :40-45 |
| Mezo list not yet arrived but block known | mezo card synthesised from block | fulMezo |
| Rest day | rest poster (green); other-day link visible if open days remain | showsPoster |
| Sport-only day | plain card "Ma sport van" + line, no buttons | fulTodayCard |
| Workout running (session != nil, any phase) | poster/card with "FUT"/progress, primary "Folytatom", no other-day | `running` :1041 |
| Finished today | kind `.done` label "megvolt", primary "Megnézem a mai eredményt" (only if phone-finished result exists), `movement` link | MaHeroPrimary |
| Picked other day (pótlás) | kind `.potlas`, label "pótlás", `canTakeToday` link | store.pickedDay |
| Selected day != today | `otherDay` card, no primary; header "Tegnap/Holnap/<nap>" | fulModel |
| Sport/recovery/mezo reads failed | each silently keeps previous/cached; `try?` swallows errors (no error UI) | task :527, loadMovementDays |
| Muscles: no data | explanatory text | EdzesFulMuscles |
| Loads: <3 past weeks | "Tanulom" status, no band | `dial` |
| Feature flags | `RutinFeature.enabled` (UserDefaults `rutinEnabled`, default ON): build-card copy + `buildOrStart` target; `!RutinFeature.enabled` gates Következik card and Éves terv door (both only in the old face) | RutinHub.swift:7 |
Toasts: `toast` via `.nkToast($toast)` on the pushed layers only (`fulLayerView(...).nkToast`) and in the room's chain ("Edzés lezárva", pick errors, "Már fut egy edzés…", sport logged "<Sport> · N perc rögzítve", "Elmentve"/"Törölve").

## 6. Date handling
- Selected day: `fulDay: String?` (yyyy-MM-dd; nil = today), `fulToday = EdzesFulBuild.ymd(Date())` in **Europe/Budapest**, Monday-first (EdzesFulBuilder.swift:~13 `calendar`). NB `EdzesStore.day` uses the device calendar (`autoupdatingCurrent`) — differs only when device TZ ≠ Budapest.
- Component: custom `EdzesFulWeekStrip` (private, 7 days Mon–Sun of the selected day's week; no horizontal paging — moving to another week only via the calendar sheet) + `VKCalendarSheet(selected:hue:.terheles, marks:, latest:, onPick:)` (BK/BoopDesign/Vilagos/VKCalendar.swift:24; month grid, Monday-first, picked lit, today ringed, dot under `marks`, days after `latest` dimmed + unpickable, "Ma" button, `.vkSheetStyle()`).
- Calendar `marks` (EdzesRoom.swift:557) = `workout.weekDoneDates ∪ movementDays ∪ sport-overview days with a done gym/sport item`; `latest = block.endDate`. `movementDays` = last 180 days from `TrainClient.movementDays(from:to:)` (cache key `"train-movement-days"`, shown instantly, refreshed in `.task`).
- Strip markers per day: gym mark + sport dot (from `sportStore.week` — only the CURRENT week's lanes exist; other weeks show rest marks except `gymDone` from `workout.weekDoneDates`). `mark()` rules: any non-SKIPPED done → done; none → rest; past undone → missed; else planned.
- Day change: header subtitle/title update; today-card becomes `otherDay` card (§4); mezo/loads/muscles/sport sections do NOT change with the day. `fulPick` animates with `.smooth(0.25)`. Selecting today clears `fulDay`. Past day with `movementDays` hit shows "Aznapi mozgás" (page for that day; inside `NapiMozgasPage` the user can hop days via its own week strip → `onPick` updates `fulMovementDay`, page re-created via `.id`).
- Midnight: no timer; `fulToday` is re-evaluated on any re-render; `store.load` resets `pickedDay` when the day rolled. UNVERIFIED: whether the view re-renders at midnight without an event.

## 7. Reachable routes (light face)
| Route | View / file | Presentation | Inputs |
|---|---|---|---|
| Briefing | `WorkoutBriefing` B/Edzes/WorkoutBriefing.swift:25 | `fullScreenCover` EdzesRoom:252 (when `shown == .briefing && workout != nil`) | `workout: TodayWorkout, missions:[TrainMission], hue, dayLine:String?, released: Binding<Set<UUID>>, running: Bool, onClose, onStart` |
| Player | `WorkoutPlayer` B/Edzes/WorkoutPlayer.swift:34 (1255 lines) | `fullScreenCover` :261 | `session: Binding<WorkoutSession>, hue, photos:[String:String], catalog, videos, recordsLoad, onLoadRecords, onMinimise, onFinish, onLogged, onEdited, onNote, onExerciseDone, onSkipped, onSwap, onBriefing, swap: SwapActions, gymSheet` |
| Ceremony (closing) | `WorkoutCeremony` B/Edzes/WorkoutCeremony.swift:22 | `fullScreenCover` :300 | `session, hue, energy: WorkoutEnergy?, closedAt, review:false, notes: ClosingNotes?, noteOpen: Binding<Bool>, onDone` |
| Result (review of today) | same `WorkoutCeremony(review:true, notes:nil)` | `fullScreenCover` :310 (when `shown == .result && store.finishedToday != nil`) | `finished.session`, `closedAt: finished.finishedAt` |
| Closing note | `ClosingNoteSheet` B/Edzes/ClosingNoteSheet.swift (inside ceremony) | sheet | `ClosingNotes` |
| Other-day picker | `OtherDaySheet` B/Edzes/OtherDaySheet.swift:7 | `.sheet` :329 `.vkSheetStyle()` | `choices:[OtherDayChoice], hue, onPick:(UUID)->Void` → `store.pick(id)` |
| Gym ("Mi van a termemben") | `GymSheet(store:hue:)` B/Edzes/GymSettings.swift:86 | `.sheet` :178 `.vkSheetStyle([.large])` | `EdzesStore` |
| Rest-end ("Pihenő vége") | `RestEndSheet` | `.sheet` :172 — **no trigger in light face** (T6) | |
| Calendar | `VKCalendarSheet` | `.sheet` :510 | §6 |
| Sport log | `SportLogSheet(tonight:lastRpe:withWhen:true, saved:)` B/Sport/SportSheets.swift:12 | `.sheet` :518 `.vkSheetStyle([.large])` | `sportStore.week?.tonight`, `sportStore.lastRpe ?? 6`; on save → `sportStore.noteLogged`, refresh `fulRecovery`, toast |
| Sport room | `SportRoom` B/Sport/SportRoom.swift:10 (tabs Ma/Hét/Napló/Test: `SportMa`, `Het/SportHet`, `Naplo/SportNaplo`, `Test/SportTest`; `SportSkipSheet` SportSheets.swift:203 = skip with reason) | pushed on tab stack via `openDestination(.room(RoomEntry(.sport)))` → `NapView(initialRoom:.sport)` | `RoomEntry(.sport)` |
| Egyedi edzés | `EdzesFulCustomLayer` (EdzesFulLayers.swift:~30) wraps pure `EdzesFulCustomPage` (EdzesFulWeekPlan.swift:~15) | `.navigationDestination(item:$fulLayer)` `.custom` | `onBack, onStart:(String)->Void` (template id; ends with `store.pick(uuid)` → briefing, guard "Már fut egy edzés…"); `plan.customWorkouts()` → `[EdzesFulCustomWorkout{id,name,detail("N gyakorlat · M sorozat"),muscles}]`; page callbacks `onStart/onEdit/onNew`; edit/new = `fullScreenCover` `BlockBuilderPage(model: BlockBuilderModel(client:plan, source:.custom(id:)), initialMode:.napok, custom:.init(back,onSaved,onDeleted), onClose)`; loading skeleton "Töltöm az edzéseidet", errors with "Újra" |
| Aznapi mozgás | `NapiMozgasPage(date:marks:train:cache:onBack:onPick:)` B/Edzes/NapiMozgas/NapiMozgasPage.swift:7 (+`NapiMozgasStore`, states loading/loaded(stale)/offline/failed; uses `NKBodyMap(.both)`) | `.navigationDestination` `.movement` | `fulMovementDay`, `movementDays` |
| Mezociklusaim | `MezoHomePage` B/Edzes/Mezociklus/MezoHomePage.swift (via `.mezoFlow` modifier, MezoKit.swift:163) | `navigationDestination(item: $mezoFlow.cover)` `.list`; then inside: `MezoDetailPage` (card), `MezoReportPage`, `BlockBuilderPage`, `MezoLibrarySheet`, `MezoStatSheet`, `MezoRestartSheet`/`MezoCloseSheet`, delete confirm, `RutinWizardCover` | `model: MezociklusokModel, plan, hue, onBack, onStarted(msg), onChanged, onNewBlock, onYear` |
| New block | `UjBlokkFlow(model: NewBlockModel…)` B/EdzesTerv/UjBlokk | `EdzesPage.newBlock` pushed; opened from MezoHome via `onNewBlock` (`openNewBlock`, :416; loads `evad` first) | `NewBlockModel(client:, seasonGymDays:, prefill:)` |
| Block builder | `BlockBuilderPage` B/EdzesTerv/BlockBuilderPage.swift (1907 lines) | `EdzesPage.builder` push (after new block created) and from MezoHome editor | `BlockBuilderModel(client:)`, `lockedDay:` (open workout day read-only) |
| Éves terv | `EvesTervPage(model:)` B/EdzesTerv/EvesTerv | `navigationDestination(item:$yearPlan)` via MezoHome `onYear`; also deep link `RoomEntry.sub == "evesterv"` | `YearPlanCover{model: YearPlanModel}` |
| Rutin wizard | `RutinWizardCover(launch:hub:)` | `fullScreenCover` :239 | `RutinLaunch` from `rutinHub.startLaunch()` |
| Records, Swap, Technique video | `RecordsSheet(name:hue:model:onAppearLoad:)` RecordsSheet.swift:7; `SwapSheet`; `ExerciseFinder` (B/Edzes/Kereso); `TechniqueSheet` | all inside the player/builder | n/a for the main tab |
| Deep link `RoomEntry.sub == "mezo"` | opens MezoHome on first `.task` (long-pause card from Ma wall) | | |
Not routes of this tab: `RoomEntry(.evad)` (new-block's "Évad" jump), `.chat`.

### Representative flow — start today's workout
1. Tap **Indítás** (poster/card button) → `actions.start` → `startOrResume()` (EdzesRoom.swift:1075). If `store.session != nil` → straight to player. Guards (toast, stop): rest day/no template ("Ma nincs mit elkezdeni — a mezociklusod szerint pihenőnap." or "Ma nincs edzőtermi edzés — ma sport van: …"), `workout == nil` ("A mai edzéstervet nem érem el, így nem tudom elindítani."), `store.doneToday` ("A mai edzés már megvolt — a szerver nem indít belőle másodikat."). Otherwise `Task{store.load(force:true)}` and `phase = .briefing`.
2. **Briefing** cover (`WorkoutBriefing`): lit head (hue `.terheles`) with `dayLine` ("17:30 · Hét · 3. hét / 8"), title, `VKTimeRange(minutes: durationEst)`, numbers (minutes/exercises/working sets), warning card (comeback/overload), **missions** carousel (engine's per-exercise steps with "why" sheet; each can be released → `released` Set owned by room, kept across reopen), line-up of exercises, Boop sentence, start button (label `startLabel`: "Indulás" / back-to-player when `running`). Close → `phase = running ? .playing : .hidden`.
3. Tap start → `onStart` → `beginWorkout()` (:1101): `store.startWorkout(date: brief.date, released:)` creates `WorkoutSession` (persisted to `workout.json`) and returns an `OutboxItem(.workoutStart)` → `enqueue` into `ritmus.outbox` (offline-safe); if no session → toast; `phase = .playing`.
4. **Player** cover (`WorkoutPlayer`): lifting screen with pads (kg/reps/RIR), rest timer (+ Live Activity/notification via `WorkoutActivityController`, `RestEndSignal`), technique sets/partials, per-exercise three questions (pump/joint/workload), note sheet, swap (`SwapSheet`, `ExerciseFinder`), records sheet, technique video, gym sheet, "kis méretre" (`onMinimise` → `phase=.hidden`, workout keeps running; the tab then shows "Folytatom"), briefing again (`onBriefing`). Each write is queued: `onLogged` → `WorkoutLiveActions.setItem` outbox; `onEdited` (set edit), `onNote`, `onExerciseDone` (feedback), `onSkipped`. Swap needs network (`store.swapExercise`).
5. Finish → `onFinish` → `openCeremony()` (:1162): `store.beginClosing()` (freezes session), builds `ClosingNotes`, `phase = .ceremony`, `sendFinish()` immediately (outbox `workoutFinish` with stars + verdict from `WorkoutResult(session)`; guarded by `finishSent`).
6. **Ceremony** cover: 2.7 s pass (orb fill, stars, verdict), step two "Részletek" (kcal from server via `store.energy(for:)`, muscles `NKBodyMap`, records), note sheet; **Kész** → `onDone` → `finishWorkout()` (:1189): `store.endWorkout()`, `phase=.hidden`, toast "Edzés lezárva", re-reads today/week/brief. Later `ritmus.edzesTick` re-reads again; the tab then shows `.done` + "Megnézem a mai eredményt" (→ `.result`, review ceremony).
Cover glue: `shown = shownPhase(phase, closing:)`, `closed(_:)`/`coverClosed` (late dismissals ignored). `resumeAsked()` reopens the player from a notification / Lock Screen card unless something is `covered` (:1051).

## 8. Embeddable / re-stylable subviews
| Name | File:line | Inputs | Notes |
|---|---|---|---|
| `EdzesFulView` | EdzesFul/EdzesFulView.swift:15 | `model, actions` | the thing being replaced |
| `EdzesPosterScene` | EdzesFulScenes.swift:9 | `today: EdzesFulToday, ageText?, actions` | self-contained; fixed art assets |
| `EdzesWeekCarousel` | EdzesFulScenes.swift:~99 | `loads:[EdzesFulLoad], sport: EdzesFulSport, actions` | uses `VKSceneCarousel`, `VKDialRing` |
| `EdzesFulFreeCards` | EdzesFulView.swift:~336 | `actions` | |
| `EdzesFulGlyphOrb` | :~322 | `icon: String, hue: VKHue, size` | `edzesIcon(symbol, hue:, size:)` B/Edzes/EdzesArt.swift:27; `EdzesCardHead(icon:title:trailing:arrow:)` :35 |
| `VKMuscleMark` | BK/BoopDesign/Vilagos/VKMuscleMark.swift:~10 | `muscles:[String] tokens, level 0…1, first/second: Color, firstShare, crop: Bool` | one-side crop of the shared body artwork, two-colour split by share |
| `NKBodyMap` | BK/BoopDesign/Napkelte/BodyMap.swift:~92 | `[NKBodyHeat(muscle:level:)], hue: Hue, views: .auto/.front/.back/.both` | whole-body map; used by NapiMozgas, Mezo detail, SportTest, ceremony, old room |
| `NKBodyMapShapes.shapes(for:)` | BodyMap.swift:~20 | token/legacy key | table token → shape slug + side; geometry `BodyGeometry.gen.swift` (MuscleMap, MIT) |
| `VKDialRing` | BK/BoopDesign/Vilagos/VKDialRing.swift:71 | `value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:` | |
| `VKCalendarButton/Sheet`, `VKSceneCarousel(items:widthFraction:height:fullBleed:page:)` (VKScene.swift:8), `VKSceneBand` (:76), `VKEyebrow` (:87), `VKHeroPanel(tone:)` (VKHero.swift:67), `VKGlassCard` (VKGlass.swift:68), `VKTickBar` (VKGauges.swift:14), `VKSkeleton` (VKSkeleton.swift:56), `VKButton` (VKSheet.swift:73), `VKSectionTitle` (VKCard.swift:48) | BoopDesign/Vilagos | | design kit pieces the current face composes |
| `EdzesWeeksArc` | B/Edzes/EdzesWeeksArc.swift:~9 | `weeks:[NKBlockWeek], hue, compact` | used by MezoHero + old Ma; NOT by the light tab (it has its own `EdzesFulWeekBars`) |
| `EdzesMuscleBars`, `muscleBands(block)` | B/Edzes/EdzesMuscleBars.swift, BK/Train/MuscleBands.swift:97 | block muscles | old Blokk tab only |
| `EdzesFulBuild.*` | EdzesFulBuilder.swift | pure funcs: `week`, `otherDay`, `loads`, `dial`, `muscles(recovery:)`, `muscles(_ SportBodyWeek?)`, `focus`, `facts`, `badge`, `dateLine`, `dayTitle`, `ymd`, `date`, `shifted`, `weekDates` | reusable by any new view (no store access) |
Body map facts: ONE body artwork only (front/back silhouettes from MuscleMap). **No male/female variant exists in drawing code.** `sex` exists only in the profile: `TDProfile.sex: String?` ("M"/"F", BK/BoopCore/Testadatok/TestadatokWire.swift:13; upsert :70), edited in B/Testadatok (`TestadatokSheets`, `TDWizard`) and read by Rutin (`RutinSteps`, `RutinModel.profileComplete`, `RutinFoodModel`). Nothing in BoopDesign reads it. A gendered body would need the store to supply `sex` (via `TestadatokStore` profile) — not wired into Edzés today (UNVERIFIED which store holds the loaded profile in the environment).

## 9. DEBUG previews / fixtures
- `-vtab edzes` (VilagosShell.swift:~197) selects the tab; `-preview shell` forces the brief (`NapView.forceBrief`; `-previewEmpty YES` for empty states).
- `-edzesFul active|none|running|rest|start|plan|custom|calendar` + `-edzesFulScroll muscles|bottom` → `EdzesFulFixtureTab` (EdzesFulFixtures.swift:~75) rendering `EdzesFulView(model: EdzesFulFixture.model(v, selected:), actions:)` with invented data (no stores); `plan`/`custom` push `EdzesFulCustomPage(workouts: EdzesFulFixture.customs)`, `calendar` opens the sheet. `EdzesFulFixture.model` builds a full `EdzesFulModel` (use as the fixture seed for a new look). Note the fixture tab bypasses `EdzesRoom` (no covers).
- Real-room previews (RootView preview mode uses `PreviewTransport`, `SportPreview.store`, preview `TrainClient`): `-previewEdzesBriefing YES`, `-previewEdzesPlayer YES`, `-previewEdzesSwap YES`, `-previewEdzesGym YES`, `-previewEdzesRestEnd YES`, `-previewOtherDay sheet|pick`, `-previewEdzesCeremony estimate|watch|none`, `-previewCeremonyState …` (+`previewCeremonyAt/Slow/Step/LateKcal`, `CeremonyPreview` B/Edzes/WorkoutCeremony.swift:308), `-previewEdzesTechnique`, `-previewKeepWorkout YES`; builder/plan: `-previewBlokkState empty|loading|error|offline|applied`, `-previewBlokkHiany`, `-previewBlokkDay/Minutes`, `-previewUjBlokk*`, `-previewYearPlan`, `-previewMezo`, `-previewRutin`. Mock server data for those: `B/EdzesTerv/PlanPreview.swift`, `B/Edzes/NapiMozgas/NapiMozgasFixtures.swift`, `FinderPreview`, `Sport/SportPreview.swift`.

## 10. Accessibility already present (keep)
- Week strip day: `accessibilityElement(.ignore)` + label from `EdzesFulBuild.dayAccessibility` ("ma, december 10., csütörtök, edzés megvolt, sport tervezve") + `.isButton`/`.isSelected` traits; `dynamicTypeSize(...xxLarge)`.
- Calendar button: label "Naptár", hint "Nap választása"; settings button label "Mi van a termemben"; "Edzés" title `.isHeader`.
- Mezo card: combined label+hint+button trait; week bars clamped `≤xxLarge`.
- Load slides: label `EdzesFulLoad.accessibility`; progress: "N százalék megvan"; poster eyebrow/facts `.combine`; muscle rows: label per `EdzesFulMuscle.accessibility`, `VKMuscleMark` hidden; `EdzesFulMuscles` grid → 1 column at `isAccessibilitySize`.
- Free cards: label=title, hint=line, `.isButton`; decorative art `accessibilityHidden`.
- Links/buttons min height 44 (`minHeight: 44` on text links, `VKButton height: 46`, glass circles 44).
- Toast `EdzesFulToast`: `.isStaticText`, auto-fades 2.4 s. `RoomSwipeBack` on the room. Reduce Motion handled in `VKSceneCarousel` and the ceremony (`accessibilityReduceMotion`); Dynamic Type clamps on graphics.
- Deep flows have own labels (briefing/player/ceremony: VoiceOver focus `@AccessibilityFocusState` in ceremony) — retain when embedding as-is.

## 11. Traps / non-obvious behaviour
- **T1 Brief gating.** The tab is a full page only with `MorningStore.brief` present AND Health link "connected" (`napScreen` → `.empty(.notConnected)` when `link == nil || !connected`, except `forceBrief`). A new Edzés look hosted elsewhere would skip this gate; if kept inside `NapView` the Edzés tab silently disappears behind the Health connect page for users without Health (mapping `NapEmptyState.from(connected:…)` → `.notConnected` UNVERIFIED but implied by the guard). Also `brief.day.session` supplies title/time/done and `brief.date` is the outbox date for every workout write.
- **T2 Logic is private to `EdzesRoom`** (1572 lines): `fulModel`, `fulActions`, all covers. The view takes values only — preserve this seam.
- **T3 `openScore` is `{}`** (EdzesRoom.swift:~681): the action exists but does nothing (the old "Terhelés ring" tap is gone). `ageText` always nil: offline/cached answers show no age in the light face (old face showed `store.ageText`/`blockAgeText`).
- **T4 Day semantics.** `today` card follows the selected day, everything below the strip (mezo, loads, muscles, sport) is week/now-level and ignores the selection. Loads use `weekStart` of the sport overview, not the selected week. Gym marks for other weeks come only from `workout.weekDoneDates` (current week) — navigating to another week via the calendar shows rest marks.
- **T5 Two clocks.** `fulToday` (Budapest TZ, `EdzesFulBuild.calendar`) vs `EdzesStore.day` (device TZ) vs `SportOverview.today` (server).
- **T6 Unreachable from the light face today** (present in code, no trigger): `RestEndSheet` ("Pihenő vége" — `showRestEnd` has only the old-face action and a DEBUG flag; the sheet modifier still exists); weekly review (`WeekReviewDeck`/`WeekReviewModel`, only via old Blokk tab `WeekReviewEntrance`); `BlockLoadPage` ("Izmok ezen a héten" detail, old Blokk tab); old Ma pieces: exercise carousel (`ExerciseCard`), Következik card (`KovetkezikCard`, `RutinFeature` off only), "Hol tartasz" arc, body-map "A mai terhelés" page (`maLoadPage`, `NKBodyMap(edzesBodyHeat)`), the area menu (Gyakorlatok / Előzmények stubs / Éves terv door), "Kérdezd meg Boopot a mai edzésről" ask row, Keresés action (soon-toast), Mezociklus tab hero/tiles (but `MezoHomePage` reached through `openMezo` covers most). Year plan (Éves terv) is still reachable through MezoHome's library "…" menu / `onYear`. Whether the owner wants any of these back in the new look is a product decision — they are NOT in the current light face, so "no function lost" is relative to `EdzesFulView`.
- **T7 Workout survives the UI.** The running session lives in `EdzesStore` (and `workout.json`), not in the player; minimising keeps it running; relaunch with a session on disk → "Folytatom" and `resumeAsked()` may auto-open the player (router ask). Any rebuilt page must keep reading `store.session` for `primary == .resume`/`progress`. `store.attach(folder:)` must keep being called when `workoutFolder` arrives late or sets are never persisted.
- **T8 Covers must hang on the room**, not inside scroll content: nothing may present while the player cover is up (boop-ios.md §9); briefing re-opens over the player. Pages are pushed (`navigationDestination`) onto the tab's stack, covers/sheets at room level — keep this when embedding.
- **T9 Rest-day/other-day semantics are tested decisions** (`MaHeroKind`, `MaHeroPrimary`, `canPickOtherDay`: nothing running, no pick, `!trainedToday`, not already another day, open days exist, plus not `.done`). Reuse via `EdzesFulModel`; do not re-derive.
- **T10 Sport rows exclude SKIPPED**, and `EdzesFulBuild.mark` treats a planned item before today as "missed". Skipping itself (reason chips, kímélő) lives in `SportRoom`/`SportSkipSheet`, not on this tab.
- **T11 `EdzesFulMezo.dateText` fallback** for a block-derived card is built by splitting `dateLine(endDate)` on "," — fragile string handling (EdzesRoom.swift:~592).
- **T12 `RutinFeature.enabled`** (default true) changes the build-card copy and the `buildOrStart` target; keep both paths.
- **T13 Custom workout start** waits 450 ms after popping the layer before presenting the briefing cover (cover can't rise over a page going back); it sets no `doneToday` guard on purpose (own workout is extra).
- **T14 Strings:** all visible copy is Hungarian, no emoji, never "Mezo" in visible strings (project rule); colours by `VKHue.terheles` (gym orange) and a local blue `EdzesFulHue.sport` (EdzesFulView.swift:5).
