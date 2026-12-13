# Audit 04 — Edzés (training) main tab

Read-only functional audit for a visual rebuild. Paths are relative to `ios/Boop/` unless prefixed `BoopKit/`.
Branch state audited: `spike/atlas-menta` @ ebdd02570. Strings are Hungarian in code; keep them.

## 1. Entry

**Mount chain (what renders when the tab opens):**
`VilagosShell.tabPage(.edzes)` (`Shell/VilagosShell.swift:88-93`) -> `edzesTab` (`:119-125`) =
`NapView(initialRoom: .mozgas, onHome: { select(.ma) }).environment(\.roomEntry, RoomEntry(.mozgas)).environment(\.edzesVilagos, true)`
-> `NapView` (`Nap/NapView.swift:8-74`) -> only if `napScreen(...) == .mai` (needs `MorningStore` + a loaded `brief`, `:284-294`) -> `MaiView(... initialRoom: .mozgas, onHome:)` (`Nap/MaiView.swift:162-168`, no inner NavigationStack, sets `\.closeRoom = onHome`) -> `drill(.mozgas)` = `EdzesRoom()` (`Nap/NapView.swift:~66`) -> `EdzesRoom.body` -> `vilagosFace` (`Edzes/EdzesRoom.swift:142-146`, `:505`) -> `EdzesFulView(model: fulModel, actions: fulActions)` (`EdzesFul/EdzesFulView.swift:15`).
DEBUG: `-edzesFul <variant>` swaps the whole tab for `EdzesFulFixtureTab` (`VilagosShell.swift:88-91`).

**Root signatures**
- `EdzesRoom.init(tab: EdzesTab = .ma)` (`EdzesRoom.swift:134`) — no other params; everything is read from Environment + private `@State`.
- `EdzesFulView(model: EdzesFulModel, actions: EdzesFulActions)` (`EdzesFulView.swift:13-14`) — pure, never fetches.
- `NapView(initialRoom: Hue? = nil, initialNapTab: NapTab = .ma, onHome: (@MainActor @Sendable () -> Void)? = nil)` (`Nap/NapView.swift:10-16`).

**Environment switches**
- `\.edzesVilagos: Bool` (default false, `EdzesFul/EdzesFulLayers.swift:7-18`) — set true only at `VilagosShell.swift:124`. `EdzesRoom` reads it at `:121`; true -> `vilagosFace`, false -> old `NKAreaPage` (Ma/Mezociklus/Gyakorlatok/Előzmények tabs, still in code, no longer mounted anywhere).
- `\.roomEntry: RoomEntry?` (`Shell/BoopDestination.swift:5-10,47`): tab passes `RoomEntry(.mozgas)` with `sub == nil`. `EdzesRoom.task` only acts on `sub == "evesterv"` (opens Éves terv) / `"mezo"` (opens Mezociklus home) (`:337-339`). **Trap:** in the tab the entry is static, and `shellPlace(.room(mozgas))` maps to `.tab(.edzes)` dropping `sub` (`Shell/HiddenAreas.swift:76-78`), so those two deep entries never fire in the Világos shell.
- `\.closeRoom` is injected by `MaiView` as `onHome` (= `select(.ma)`); `vilagosFace` never reads it (only the old face's `onBack`, `:164`). A new design has no "back" on this root.

**Environment read by `EdzesRoom`** (`:76-120`, plus `NapView` `:11-25`): `\.dismiss`, `\.closeRoom`, `\.openDestination`, `\.trainClient: TrainClient?`, `\.planClient: PlanClient?`, `\.serverCache: ServerCache?`, `\.workoutFolder: URL?`, `\.roomEntry`, `\.edzesVilagos`, `\.dynamicTypeSize`; observables `RitmusEnvironment?`, `MorningStore?`, `EvadStore?`, `RutinHub?`, `RitmusRouter?`, `SportStore?`. Sub-views also read `\.openCapture`, `\.openAccount`, `\.accessibilityReduceMotion`.
**Injection points:** `RootView.swift:105-130` (`ritmus, morning, trainClient, planClient, serverCache, workoutFolder, evad, rutin, sport(SportStore) ...`; `workoutFolder` set at `:276`, `SportStore` created `:269`); `Shell/ShellView.swift:138` (`router`), `:155-157` (`openDestination = router.go`, `openCapture`); `VilagosShell.swift:123-124`.

**Can a NEW view read only `EdzesStore` directly? No, not as-is.**
- `EdzesStore` is NOT in the environment. It is `@State private var store: EdzesStore?` of `EdzesRoom`, created lazily in `.task` (`EdzesRoom.swift:342-344`: `EdzesStore(client: train, cache: cache, folder: workoutFolder, saveVideo: plan?.techniqueVideos.save)`) and re-pointed with `store?.attach(folder:)` (`:157-158` area, `.onChange(of: workoutFolder, initial: true)`).
- Also private to `EdzesRoom`: `phase: WorkoutPhase`, `released`, `closingNotes`, `noteOpen`, `finishSent`, `mezo: MezociklusokModel?`, `mezoFlow: MezoFlowState`, `weekReview`, `builder`, `year`, `fulDay`, `fulLayer`, `movementDays`, `fulRecovery`, toast, plus ALL presentations (covers/sheets/destinations, `:168-340`) and the outbox plumbing (`enqueue*`, `:1206-1255`).
- **Recommended seam:** keep `EdzesRoom` as the container (it owns state + covers + loading + router asks); replace only `EdzesFulView` (+ `EdzesFulModel`/`EdzesFulActions` as the contract). A new tab body = a view with signature `(EdzesFulModel, EdzesFulActions)` is a drop-in. If the new design needs extra data, extend `fulModel` (`:565`) and `EdzesFulActions` (`EdzesFulModel.swift:122-138`). Alternative (bigger): lift the state into a new owner and re-host the covers; that must reproduce `EdzesRoom.swift:168-340` verbatim (see §3, §8).
- What the new view must call to open things = the 15 closures of `EdzesFulActions` (table in §3); nothing needs the router directly except `openSport` (`openDestination(.room(RoomEntry(.sport)))`).

## 2. Screen inventory, top to bottom (current `EdzesFulView`, `EdzesFul/EdzesFulView.swift:15-60`)

Whole thing: `ScrollViewReader > ScrollView` (indicators hidden), `VStack(spacing: 22)`, bottom pad 170 (room for Boop bar + tab bar), `VK.ground` background. DEBUG `-edzesFulScroll muscles|bottom` scrolls to ids `loads`/`muscles`/`bottom`.

**A. Hero** (`EdzesFulHero`, `:75-107`) on `VKHeroPanel(tone: .terheles)`:
- `VKCalendarButton` -> `actions.calendar`.
- Title "Edzés" (title2 bold, header trait) + subtitle `"\(dayTitle) · \(dateLine)"` (`EdzesFulBuild.dayTitle/dateLine`, `EdzesFulBuilder.swift:60-75`: Ma/Tegnap/Holnap/weekday; "december 10., csütörtök").
- Round glass button `slider.horizontal.3`, a11y "Mi van a termemben" -> `actions.openSettings`.
- **Week strip** (`EdzesFulWeekStrip`, `:109-157`): 7 buttons Mon-Sun of the SELECTED day's week; each = letter (H K Sze Cs P Szo V), day number, gym mark (`EdzesFulDayMark`: done = lit disc+tick, planned = ring (today filled tint), missed = dashed red ring, rest = small dot), sport dot (done solid blue, planned 45 % blue, missed red, rest none), selected = filled rounded pill, today = small bar under it when not selected. Each -> `actions.pickDay(date)`. Capped at `.xxLarge` Dynamic Type. a11y label from `EdzesFulBuild.dayAccessibility` (`:~95-115`).
- NOTE: audit brief/docs mention a "Terhelés ring" in the head; the current code has none (docs stale).

**B. Today block** (`:20-46`), exactly one of, chosen by `model.today`:
1. `kind == .loading` -> `VKSkeleton("Töltöm a mai edzésedet")` with shimmer bones (while `store.today == nil` and no problem).
2. `today.showsPoster` (`EdzesFulScenes.swift:191-195` = `kind == .rest || (primary != .none && (kind == .workout || .potlas))`) -> `EdzesPosterScene` (`EdzesFulScenes.swift:7-96`): eyebrow `label` + `badge`, 42 pt serif `title`, `focus ?? line`, up to 3 `facts` (value+label), progress bar + "N % megvan" when `progress != nil`, primary capsule button (`start` "Indítás" / `resume` "Folytatom" / `result` "Megnézem a mai eredményt"), `VKButton "Másik nap"` if `canPickOtherDay`, link "Aznapi mozgás" if `movement`, link "Mégis a mai napot csinálom" if `canTakeToday`, optional `ageText`. Rest day = green hue + sleep art; workout = gym orange + dumbbell art.
3. else if `model.mezo != nil || today.kind != .none` -> `EdzesFulTodayCard` (`EdzesFulView.swift:197-327`): icon orb (rest moon / sport volleyball / done+past check / dumbbell), UPPERCASE `label`, "FUT" chip while `progress != nil`, `badge` (or `ageText`), `title`, `focus ?? line`, facts tiles (kezdés / kb. hossz / gyakorlat), `VKTickBar` progress + "N% megvan", actions row: primary button; "Másik nap" button (only with a primary); "Aznapi mozgás" (button when no primary, link under primary); link "Másik napot csinálok ma" (no primary); link "Mégis a mai napot csinálom".
4. nothing (kind `.none` and no mezo) — the Build card (C) alone says it.

Today-card content rules (`EdzesRoom.fulTodayCard`, `:611-664`; kind decided by `maKind`, `:724`, = `MaHeroKind.resolve`, `:1525-1535`):
| Situation | kind / label / title | primary | extras |
|---|---|---|---|
| plan workout, not started | `.workout` "mai edzés", brief title or `workout.title` | `.start` | badge "N. hét · M. nap" (`EdzesFulBuild.badge`, `:151`), focus words (`EdzesFulBuild.focus`, `:~170`), facts time/min/exercise count (`EdzesFulBuild.facts`) |
| workout running (`store.session != nil`) | same | `.resume` | `progress = done/total` (`runningProgress`, `:1133`), no "Másik nap" |
| another weekday picked (`store.pickedDay != nil`) | `.potlas` "pótlás", picked day's title, line "keddi nap, ma pótolod" (`maTimeLine`, `:851`) | start/resume | `canTakeToday` true when nothing running |
| done today | `.done` "megvolt", `doneTitle(own)` (`:909`; says the other weekday's title when a different day was done) | `.result` if the phone holds the finished session (`store.finishedToday`), else none; `.resume` if running | facts empty |
| rest day, sport on brief | `.sport` "ma" "Ma sport van", line = `edzesSportDayLine(brief.day.sport)` | none | `canPickOtherDay` |
| rest day | `.rest` "Pihenőnap", line = `maNextSessionLine(...)` or "A mezociklusod szerint ma nincs edzés." | none | `canPickOtherDay` |
| no plan, sport on brief | `.sport` | none | |
| no plan, `store.problem != nil && workout == nil` | `.unreachable` "Most nem érem el" (offline / server fault) | none | |
| `store.today == nil` | `.loading` | none | |
| no plan, answered | `.none` "Ma nincs edzés" | none | |
| other selected day (not today) | `.past` / `.future` / `.sport` via `EdzesFulBuild.otherDay` (`EdzesFulBuilder.swift:~118-170`): "Edzés megvolt", "Kimaradt", "Tervezve", "Pihenőnap", or "Ezt a napot a naptárban nézheted meg." for another week | none | `movement` true for past days in `movementDays` |
- `card.movement = true` for today also once a workout is done (logged or watch) and nothing runs (`fulModel`, `:572`).
- `kímélő` mode: no dedicated UI on this tab. A recovering day arrives as `brief.day.session == nil`, so the card falls to rest/none/sport rows above. `deload` shows only in the Mezociklus bars' phase name "Pihenőhét" (dashed bar).
- Offline: `store.load()` falls back to `ServerCache` (age <= 36 h) with `ageText` available (`EdzesStore.ageText`), but `fulModel` currently passes `ageText: nil` (`:577`) — the offline age is NOT shown on this face. Plan unreachable and no cache -> `.unreachable`.

**C. Mezociklus card OR Build card** (`:34-41`)
- `model.mezo != nil` -> `EdzesFulMezoCard` (`:~330-395`): head "Mezociklus" + "N. hét / M", `title`, `"split · dateText"`, week-bars (`EdzesFulWeekBars`, 86 pt, bar height = `loads[i]`, current week lit with phase name, "Pihenőhét" dashed, past tinted, future track); whole card is a button -> `actions.openMezo`. Source (`fulMezo`, `:583`): `mezo.groups.running` (`MezociklusokModel`, fields `title, split, currentWeek, weeks, loads, phases, dateText`); fallback from `store.block` (`BlockPlan`: `title, split, currentWeek, weeks, endDate`) with synthetic ramp `0.45 + 0.5*w/weeks` and no phases when the list has not arrived.
- no mezo -> `EdzesFulBuildCard`: "MEZOCIKLUS" / "Mezociklus építése / indítása" (or "Építsd fel a Rutinod" when `RutinFeature.enabled`) + button "Építés vagy indítás" ("Rutin építése") -> `actions.buildOrStart`.

**D. Free cards** `EdzesFulFreeCards` (`:~175-245`): `VKSceneCarousel` (0.8 width, 210 pt): "Egyedi edzés" (CTA "Választok") -> `customWorkout`; "Egyedi sport" (CTA "Rögzítem") -> `customSport`. Always visible.

**E. "A heted" carousel** `EdzesWeekCarousel` (`EdzesFulScenes.swift:98-188`), `VKSceneCarousel` height 330, slides: two load dials then sport.
- Dial slides (`model.loads`, built by `EdzesFulBuild.loads/dial`, `EdzesFulBuilder.swift:~190-225`): "Kardió" = week's `sportLoad`, "Izom" = `gymLoad` from `sportStore.schedule.weeksLoad.weeks` (`SportLoadWeek`); band = 0.8x-1.3x mean of previous <=4 weeks with load>0; <3 such weeks -> `.calibrating` ("Tanulom", "Még tanulom, kell néhány hét adat"); status words Alacsony/Optimális/Magas; `VKDialRing(value, max: top, band, size 170)`; "Optimális sáv: low-high".
- Sport slide (`model.sport`, `fulSport` `:595`): "Sport a héten" big `done` "/ planned alkalom", up to 3 rows (name, "kedd 19:00", done tick), empty text "Ezen a héten nincs tervezett sport.", `TestActionRow` buttons "Részletek" -> `openSport`, "Rögzítés" -> `logSport`. SKIPPED items excluded; detail strings "N perc" / "kimaradt" / "tervezett, N perc" are built but only name/when/done are drawn.

**F. "Izmok terhelése"** `EdzesFulMuscles` (`EdzesFulView.swift:~478-560`): glass card, legend terem (orange) / sport (blue); empty text "Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt."; else grid (2 cols, 1 at accessibility sizes) of 8 groups (Mell, Hát, Váll, Bicepsz, Tricepsz, Comb, Far, Törzs): `VKMuscleMark` (46 pt, tokens, gym/sport split colour), name, "NN % terhelés", 10-pill segment bar (gym first, then sport, then rested). Display only, no taps. Data: server fatigue `plan.sportRecovery()` -> `EdzesFulBuild.muscles(recovery:)` (level = most tired token), fallback week heat `muscles(sportStore.bodyWeek.body)` (level = max `together`).

**G. Floating chrome** (not in this view): tab bar + `AskBoopAccessory` + `BarFloor` from the shell (`VilagosShell.swift:63-70,203-250`); `EdzesFulToast`-style toast is `.nkToast($toast)` on the room.

**What is NOT on the Világos face but exists in code (Ma/Mezociklus/Gyakorlatok/Előzmények of the old face):** hero page 2 "A MAI TERHELÉS" body map (`maLoadPage`, `:940`), mission count chip "N küldetés" (`store.missions`, `trainMissions`), today's exercise carousel (`exercises`, `:~1016`), "Hol tartasz" arc (`edzesTimeline`), Következik card (`KovetkezikCard`, `kovetkezik` `:455`), Rutin/week-review entrance (`WeekReviewEntrance`), "Izmok ezen a héten" (`BlockLoadPage`), menu, "Pihenő vége" bell, Gyakorlatok/Előzmények placeholders (`NKNotLiveYet`), Kérdezd Boopot row. See §6 for what is lost.

## 3. Interactions (symbol to call)

`EdzesFulActions` (`EdzesFulModel.swift:122-138`) wired in `EdzesRoom.fulActions` (`:666-683`):
| Gesture (current UI) | Closure -> what runs |
|---|---|
| Today primary Indítás / Folytatom | `start` -> `startOrResume()` (`:1075`) |
| "Megnézem a mai eredményt" | `result` -> `phase = .result` |
| Másik nap(ot csinálok ma) | `otherDay` -> `showOtherDays = true` -> `OtherDaySheet` |
| Mégis a mai napot csinálom | `takeToday` -> `released = []; await store.pick(nil)` |
| Mezociklus card | `openMezo` -> `mezoFlow.cover = .list` -> `MezoHomePage` |
| Build card | `buildOrStart` -> `openBuild()` (`:469`): `RutinFeature.enabled` ? `rutinLaunch = rutinHub.startLaunch()` (full-screen `RutinWizardCover`) : `mezoFlow.cover = .list` |
| Sport slide "Részletek" | `openSport` -> `openDestination(.room(RoomEntry(.sport)))` (push of `SportRoom` on the Edzés stack) |
| Sport slide "Rögzítés" / Egyedi sport card | `logSport` / `customSport` -> `fulSportLog = true` -> `SportLogSheet` |
| Egyedi edzés card | `customWorkout` -> `fulLayer = .custom` (push `EdzesFulCustomLayer`) |
| Calendar button | `calendar` -> `fulCalendar = true` -> `VKCalendarSheet` |
| Week-strip day | `pickDay(date)` -> `fulPick` (`:540`): sets `fulDay` (nil when == today), animated `.smooth(0.25)` |
| Slider button | `openSettings` -> `showGym = true` -> `GymSheet` |
| "Aznapi mozgás" | `movement` -> `fulMovementDay = fulDay ?? today; fulLayer = .movement` (push `NapiMozgasPage`) |
| `openScore` | wired to `{}` (unused) |
`EdzesFulActions` has defaults `{}` for every closure, so a missing wire is silently a no-op.

**Start / resume / finish workout — exact path** (all private to `EdzesRoom`; `WorkoutPhase { hidden, briefing, playing, ceremony, result }`, `Edzes/WorkoutClosing.swift:9`):
1. `startOrResume()` (`:1075-1098`): session exists -> `phase = .playing` (resume). Else guards (toast strings: rest day / sport day, no plan, `store.doneToday`), then `Task { await store.load(force: true) }; phase = .briefing`.
2. Briefing cover (`:253-262`) `WorkoutBriefing(workout: TodayWorkout, missions: [TrainMission], hue, dayLine, released: Binding<Set<UUID>>, running: Bool, onClose, onStart)`. `onStart: running ? phase = .playing : beginWorkout()`.
3. `beginWorkout()` (`:1101`): `store.startWorkout(date: brief.date, released:) -> OutboxItem?` creates `WorkoutSession` + saves `workout.json`, then `ritmus.outbox.enqueue(item)` (`enqueue`, `:1251`), `phase = .playing`.
4. Player cover (`:264-308`) `WorkoutPlayer(session: Binding<WorkoutSession>, hue, photos, catalog, videos, recordsLoad, onLoadRecords, onMinimise, onFinish, onLogged, onEdited, onNote, onExerciseDone, onSkipped, onSwap, onBriefing, swap: SwapActions, gymSheet)`. Every set/edit/note/feedback/skip is `store.update(session)` (persist to disk, re-arm rest signal + Live Activity) + an `OutboxItem` via `enqueueSet/Edit/Note/Feedback/Skip` (`:1206-1250`). "Kis méretre" = `onMinimise { phase = .hidden }` (workout keeps running).
5. `onFinish: openCeremony()` (`:1162`): `store.beginClosing()` (freezes session), builds `ClosingNotes`, `phase = .ceremony`, `sendFinish()` (`:1141`, idempotent via `finishSent`, queues `.workoutFinish` with stars/verdict, `ritmus.sendNow()`).
6. Ceremony cover (`:309-316`) `WorkoutCeremony(session, hue, energy: WorkoutEnergy?, closedAt, review: false, notes: ClosingNotes?, noteOpen: Binding<Bool>, onDone)`; `onDone -> finishWorkout()` (`:1189`): `store.endWorkout()` (moves to `workout-finished.json`), `phase = .hidden`, toast "Edzés lezárva", re-read `store.load(force:)`, `loadWeek()`, `morning.load`.
7. Result cover (`:318-325`): `WorkoutCeremony(... review: true, notes: nil, onDone: { phase = .hidden })` for "Megnézem a mai eredményt".
8. Cover visibility is computed, not raw: `shown = shownPhase(phase, closing: store.closingSince != nil)` (`:1178`); dismissal goes through `closed(_:)` -> `coverClosed` (`WorkoutClosing.swift:14-18`) so a late binding set never reopens/finishes the wrong cover.

**Sheets / pages opened from the face** (all attached in `EdzesRoom.body` or `vilagosFace`):
| Symbol | Init / host |
|---|---|
| `OtherDaySheet(choices: [OtherDayChoice], hue: Hue, onPick: (UUID)->Void)` (`Edzes/OtherDaySheet.swift:8`), `.sheet(isPresented: $showOtherDays)` `:327-334`; pick -> `Task { toast = await store.pick(id) }`. Choices = `otherDayChoices(days: block.days, todayIndex:, done: store.weekDone)` (`BoopKit/.../Train/OtherDay.swift:47`) |
| `GymSheet(store: EdzesStore, hue: Hue)` (`Edzes/GymSettings.swift:86`) "Mi van a termemben" (gym equipment profile), `.sheet(isPresented: $showGym)` `:177-183`, `.vkSheetStyle([.large])` |
| `VKCalendarSheet(selected: Date, hue: VKHue, marks: Set<String>, latest: Date?, onPick: (Date)->Void)` (`BoopKit/.../Vilagos/VKCalendar.swift:24`); marks = `fulCalendarMarks` (`:557`: week done dates ∪ `movementDays` ∪ sport/gym done days), `latest` = block end date; pick -> `fulPick(EdzesFulBuild.ymd(date))` |
| `SportLogSheet(tonight: SportTonight?, lastRpe: Int, withWhen: Bool, saved: (SportSessionPayload)->Void)` (`Sport/SportSheets.swift:34`); face uses `withWhen: true`, `tonight: sportStore?.week?.tonight`; on save `sportStore.noteLogged(payload)`, refresh `fulRecovery`, toast "<sport> · N perc rögzítve" (`:515-525`). Second init `init(editing:update:remove:)` is for editing (Sport room) |
| `NapiMozgasPage(date: String, marks: Set<String>, train: TrainClient?, cache: ServerCache?, onBack, onPick: (String)->Void)` (`Edzes/NapiMozgas/NapiMozgasPage.swift:14`), pushed by `.navigationDestination(item: $fulLayer)` `:508-510`, `.id(fulMovementDay)` |
| `EdzesFulCustomLayer(onBack: ()->Void, onStart: (String)->Void)` (`EdzesFulLayers.swift:39`) -> pure `EdzesFulCustomPage(workouts:[EdzesFulCustomWorkout], onBack,onStart,onEdit,onNew)` (`EdzesFulWeekPlan.swift:14`). Start: `store.pick(uuid)` (toast + abort if a session runs), `fulLayer = nil`, wait 450 ms, `store.load(force:)`, `phase = .briefing` (`:696-709`). Edit/new: `.fullScreenCover` `BlockBuilderPage(model: BlockBuilderModel(client: plan, source: .custom(id:)), initialMode: .napok, custom: .init(back,onSaved,onDeleted), onClose)` (`EdzesFulLayers.swift:73-85`) |
| `MezoHomePage(model: MezociklusokModel, plan: PlanClient, hue, canCreate, onBack, onStarted, onChanged, onNewBlock, onYear)` pushed through `.mezoFlow($mezoFlow, model:, plan:, hue:, toast:, onNewBlock:, onYear:, onChanged:)` (`Edzes/Mezociklus/MezoKit.swift:163`, applied `EdzesRoom.swift:246-248`); `MezoFlowState{cover: MezoCover?(.list/.detail(card)/.report(id)), sheet: MezoSheet?(.restart/.close), saveRunning}` |
| New block: `openNewBlock(prefill:)` (`:416`) -> `page = .newBlock(NewBlockCover(model: NewBlockModel(client: plan, seasonGymDays:, prefill:)))` -> `UjBlokkFlow(model,onClose,onCreated,onOpenSeason)` (`:206-231`); `onCreated` re-arms `BlockBuilderModel` and sets `page = .builder` -> `BlockBuilderPage(model:, lockedDay: openWorkoutDay, onNewBlock:, onClose)` |
| Éves terv: `openYearPlan()` (`:473`) -> `yearPlan = YearPlanCover(model: YearPlanModel(client: plan, cache: cache))` -> `EvesTervPage(model:) { }` (`:241-245`); reached from `MezoHomePage.onYear` |
| Rutin: `rutinLaunch = rutinHub.startLaunch()` -> `RutinWizardCover(launch:, hub:, onDone)` fullScreenCover `:233-236` |
| Sport room: `openDestination(.room(RoomEntry(.sport)))` -> `SportRoom()` pushed on the tab stack (`VilagosShell.roomPage`, `:127-139`) |

## 4. Data sources

- **`EdzesStore`** (`Edzes/EdzesStore.swift:40`, `@MainActor @Observable`), created in `EdzesRoom.task`. Reads (`private(set)`): `today: Cached<TodayWorkout>?`, `problem: TrainFetchError?`, `loading`, `block: Cached<BlockPlan>?`, `blockProblem`, `blockLoaded`, `blockAnswered`, `pickedDay: UUID?`, `weekDone: Set<UUID>?`, `doneTodayTitle`, `doneTodayTemplate`, `session: WorkoutSession?`, `closingSince: Date?`, `finished: FinishedWorkout?`, `gym: GymProfile`, `gymLoaded`, `recordsLoad: RecordsLoad`, `videos: TechniqueVideoModel`. Computed: `finishedToday`, `doneToday`, `trainedToday`, `day` ("yyyy-MM-dd" device TZ), `todayIndex`, `missions`, `catalog`, `ageText`, `blockAgeText`, `discomforts`.
  Methods: `init(client:cache:folder:saveVideo:clock:)`, `attach(folder:)`, `load(force:) async`, `loadBlock(force:)`, `loadWeek(queued:)`, `pick(_ id: UUID?) async -> String?`, `startWorkout(date:released:) -> OutboxItem?`, `update(_ session)`, `beginClosing()`, `endWorkout()`, `endIfFinishedOnServer()`, `energy(for:) -> WorkoutEnergy?`, `swapExercise(...)`, `loadRecords()`, `loadCatalog()`, `loadGym()`, `saveGym`, `substitutes`, `markMissing/undoMissing`, `setDiscomfort`.
  Caching: `ServerCache` first-class offline: today (maxAge 36 h, key `train/today`), block (8 days, `train/block`); another weekday's plan under its own key. Server write failures never lose data (outbox).
- **Initial load order** (`EdzesRoom.task`, `:336-412`): create store -> `resumeAsked`/`spendAskWithoutWorkout` -> `store.load()` -> `endIfFinishedOnServer` -> `loadWeek()` (queues from `ritmus.outbox`) -> `loadRecords` -> `loadBlock` -> `loadCatalog` -> `loadGym` -> then models (`WeekReviewModel`, `YearPlanModel`, `MezociklusokModel`), `prepareBuilder(fresh:false)`, `loadYear`, `loadMezo`, `weekReview.load`. The Világos face adds its own `.task` (`:527-536`): `plan.sportRecovery()` -> `fulRecovery`; `loadMovementDays()` (cache key `train-movement-days`, 180 days, `train.movementDays(from:to:)`); `sportStore.load()`, `.schedule.load()`, `.bodyWeek.load()`.
- **Refresh triggers:** `ritmus.edzesTick` change (`:~316`): `store.load(force:)`, `loadWeek`, `morning.load`; after `finishWorkout`; `refreshAfterMezo()` (`:430`) after any mezociklus mutation (store+block+week review+builder+year+mezo). No pull-to-refresh on the face.
- **Sport:** `SportStore` (`BoopKit/Sources/BoopCore/Sport/SportModel.swift:~9`; from environment): `week: SportOverview?` (days with `gym`/`sport` lanes of `SportLaneItem{state,done,time,durationMin,label,kind}`, `weekStart/weekEnd`, `tonight`), `schedule.weeksLoad`, `bodyWeek.body`, `lastRpe`, `noteLogged(_:)`.
- **Selected day/week owner:** `EdzesRoom.@State fulDay: String?` (nil = today); changed ONLY by `fulPick` (week strip + calendar). The strip shows the week containing `fulDay ?? today`; there is no week-paging control (use the calendar). Another day never reloads `store`; it only swaps the today card via `EdzesFulBuild.otherDay` against `sportStore.week` (known for the current week only; other weeks -> neutral "naptárban nézheted meg" text). The pick-another-day flow (`store.pickedDay`) is a different thing: it changes which template day will START today.
- **Builders** (`EdzesFul/EdzesFulBuilder.swift`, `enum EdzesFulBuild`, pure, Monday-first, Europe/Budapest): `date/ymd/weekdayIndex/weekDates/shifted`, `dayTitle`, `dateLine`, `week(selected:today:overview:gymDone:)`, `mark`, `otherDay(...)` (two overloads), `badge`, `facts`, `focus`, `loads`, `dial`, `muscles(_ SportBodyWeek?)`, `muscles(recovery:)`, `muscle(_:level:gym:sport:)`, `group(of:)`, `enum Group`; and `customWorkout(_:)` (`EdzesFulLayers.swift:26`).

## 5. Reusable building blocks

**Output model fields** (`EdzesFul/EdzesFulModel.swift`, all `Equatable`, plain values — the safest contract for a redesign):
- `EdzesFulModel`: `dayTitle, dateLine, week:[EdzesFulDay], today: EdzesFulToday, mezo: EdzesFulMezo?, loads:[EdzesFulLoad], muscles:[EdzesFulMuscle], sport: EdzesFulSport, ageText: String?`.
- `EdzesFulDay`: `date, letter, number, gym: Mark, sport: Mark (done|planned|missed|rest), isToday, isSelected, accessibility`.
- `EdzesFulToday`: `kind (workout|potlas|done|rest|sport|none|loading|unreachable|past|future), primary (start|resume|result|none), label, title, line?, progress?, canPickOtherDay, canTakeToday, badge?, focus?, facts:[EdzesFulFact{icon,value,label}], movement`.
- `EdzesFulMezo`: `title, split?, week, weeks, loads:[Double 0..1], phases:[String], dateText`.
- `EdzesFulLoad`: `title, status (calibrating|low|optimal|high), value, low, high, top, accessibility`.
- `EdzesFulMuscle`: `name, tokens, level 0..1, gymShare, sportShare (percent), accessibility`.
- `EdzesFulSport`: `rows:[Row{id,name,when,done,detail?}], done, planned`.
- `EdzesFulCustomWorkout`: `id, name, detail, muscles` (`EdzesFulWeekPlan.swift:5`).
- Fixture builder `EdzesFulFixture.model(_:selected:)` (DEBUG, `EdzesFulFixtures.swift:12`) already produces every field with invented data.

**Embeddable as-is (view-independent):** `SportLogSheet`, `OtherDaySheet`, `GymSheet`, `VKCalendarSheet`/`VKCalendarButton`, `NapiMozgasPage`, `EdzesFulCustomPage` (pure), `EdzesFulCustomLayer` (container, needs `\.planClient`), `MezoHomePage` + `.mezoFlow(...)` modifier, `BlockBuilderPage`, `UjBlokkFlow`, `EvesTervPage`, `WorkoutBriefing`, `WorkoutPlayer`, `WorkoutCeremony`, `RecordsSheet` (player-internal), `ExerciseFinder` (only inside swap / day editor / custom builder), `SportRoom()`.
**Look-coupled (replace):** `EdzesFulView` and its private parts (`EdzesFulHero`, `EdzesFulWeekStrip`, `EdzesFulDayMark`, `EdzesFulTodayCard`, `EdzesFulMezoCard`, `EdzesFulWeekBars`, `EdzesFulBuildCard`, `EdzesFulMuscles`, `EdzesFulSegmentBar`), `EdzesPosterScene`, `EdzesWeekCarousel`, `EdzesFulFreeCards`, `EdzesFulGlyphOrb`, `EdzesFulHue` (gym = `VKHue.terheles`, sport = own blue), kit pieces `VKHeroPanel/VKGlassCard/VKSceneCarousel/VKSceneBand/VKDialRing/VKMuscleMark/VKTickBar/VKButton/VKSkeleton` (`BoopKit/Sources/BoopDesign/Vilagos/`). `EdzesFulToast` is a standalone toast view.
**Pure logic worth keeping verbatim:** `EdzesFulBuild.*`, `MaHeroKind.resolve`, `MaHeroPrimary.resolve` (`EdzesRoom.swift:1525-1557`), `otherDayChoices`, `shownPhase/coverClosed/workoutAskIsSpent` (`WorkoutClosing.swift`), `edzesSummary`, `edzesBodyHeat`, `edzesTimeline` (`EdzesStore.swift:689-748`).

## 6. Sub-pages reachable from this tab

| Page | Opened by | Mechanism |
|---|---|---|
| Briefing (Eligazítás), Player, Ceremony, Result | Start/Resume, result button, router ask | 3 `.fullScreenCover`s on `EdzesRoom` (`:253-325`) |
| Pótlás picker `OtherDaySheet` | "Másik nap" | sheet |
| Mi van a termemben `GymSheet` | slider button | sheet (large) |
| Calendar | calendar button | sheet |
| Sport log | "Rögzítés" / "Egyedi sport" | sheet (large) |
| Aznapi mozgás | link on past/done day | push (`fulLayer = .movement`) |
| Egyedi edzés list + builder | free card | push + fullScreenCover builder |
| Mezociklus home -> detail -> report, restart/close sheets, template editor `BlockBuilderPage` | Mezociklus card / Build card | push via `.mezoFlow` (`MezoCover`) |
| Új blokk flow, then `BlockBuilderPage` | Mezociklus home "új" / `onNewBlock` | push `EdzesPage` (`page`) |
| Éves terv | Mezociklus home `onYear` | push `yearPlan` |
| Rutin wizard | Build card when `RutinFeature.enabled` | fullScreenCover |
| Sport room (Ma · Hét · Napló · Test) | "Részletek" | push `.room(RoomEntry(.sport))` |
| Kérdezd Boopot | shell accessory | `open(.chat)` |
| Exercise search `ExerciseFinder` | NOT a page of the tab; only inside swap sheet (player), day editor (`DayEditSheets.swift:249,305`), Egyedi edzés builder | embedded |
| Records `RecordsSheet(name:hue:model:onAppearLoad:)` | only inside the player (`WorkoutPlayer.swift:1228`) | player sheet |

**Reachable only from the OLD face (unreachable on the new tab now — decide consciously):** weekly review `WeekReviewDeck` (`page = .review`, `:1291`), `BlockLoadPage` "Izmok ezen a héten" (`:1327`), standalone block builder entry `page = .builder` for the running block (`:1283`) (the running block is only editable via Mezociklus home/detail), "Pihenő vége" `RestEndSheet` (`:174`; no other caller), Következik card, Gyakorlatok and Előzmények tabs (both are `NKNotLiveYet` placeholders), "A mai terhelés" body map, the day's exercise carousel, missions chip. There is no whole-history/records page in the tab.

## 7. Simulator preview

Launch: `xcrun simctl launch <sim> io.mrkuhne.boop -preview shell -vtab edzes [flags]` (`ios/README.md:42-58`; `-vtab` is read in `VilagosShell.applyPreview`, `:259-262`, DEBUG only). `-previewHome …` flags in README are dead in the new shell (only `KezdolapView` reads it; `-preview shell` forces the brief, `NapView.swift:~46`, `-previewEmpty YES` shows empty Nap states instead).
- **Fixtures (no network, whole tab replaced):** `-edzesFul active|none|running|rest|start|plan|custom|calendar` (`EdzesFulFixtures.swift:5-12,86-107`); `active` = workout today (start), `running` = resume at 38 %, `rest` = rest poster, `none` = no mezo + no workout (Build card), `start` = same as none, `custom`/`plan` push the custom page, `calendar` opens the sheet. Add `-edzesFulScroll muscles|bottom`. Day 3 (Thursday) is "today" in the fixture; strip taps change selection. Fixture actions are mostly no-ops.
- **Live room with `PreviewTransport` data** (needs `-vtab edzes` so `EdzesRoom` mounts): `-previewEdzesPlayer YES` (player), `-previewEdzesBriefing YES`, `-previewEdzesCeremony estimate|watch|none`, `-previewCeremonyState …` (`WorkoutCeremony.swift:303-316`), `-previewEdzesSwap YES`/`-previewEdzesSwapAt N`, `-previewEdzesSheet note|menu|swapBlock|edit|records|technique|pick`, `-previewEdzesStep rest|debrief`, `-previewEdzesTechnique YES`, `-previewEdzesSkipped deload|gentle|sport`, `-previewEdzesGym YES` (GymSheet), `-previewEdzesRestEnd YES`, `-previewOtherDay sheet|pick`, `-previewEdzesRest` (today = rest, week done), `-previewEdzesPlain`, `-previewEdzesState nincs|hiba|offline` (no running block / 500 / no net), `-previewDaySport both|done|sportonly` (sport on the brief's day -> "Ma sport van"), `-previewRecovery` (kímélő: brief has no session), `-previewEvening`, `-previewNapiMozgas <date>`, `-previewLiveActivity set|rest|stale|technique|debrief`, `-previewTechniqueVideo yt|ig`, `-previewOffline YES`, `-holdLoading YES`. Sport: `-vtab edzes -previewRoom sport`, `-sportTab Hét|Napló|Test`, `-sportSheet log|skip|slot|event|…`. Mezociklus: `-previewMezo …` (`EdzesBlokk.swift:38`), `-previewKovetkezik`.
- Not found: a flag for "workout done today" on the Világos face except `-previewCeremonyState visszanezes` (result) and `-previewEdzesRest`; no flag for the Build card with live data other than `-previewEdzesState nincs` (check it in the face; the fixture `none` shows it for sure).

## 8. Traps

1. **Edzés needs the morning brief.** `NapView` only reaches `EdzesRoom` when `napScreen == .mai`; otherwise the tab shows the Nap loading/empty/problem page (not connected, syncing, offline...). Not signed-in-with-Health users never see Edzés (`NapView.swift:284-294`). A rebuild that bypasses `NapView` changes this behaviour.
2. **Presentations live at page level of `EdzesRoom`** (boop-ios.md §9: attach sheets/covers/dialogs at page level; `confirmationDialog` inside scroll content does not present). The workout covers must stay on a view that is not itself covered; "a late word from a cover no longer up changes nothing" (`coverClosed`, `WorkoutClosing.swift:12-18`). The shell's own sheets/covers must stay free, so rooms and sub-pages are pushed on the tab's NavigationStack, never presented (`VilagosShell.swift:5-8`).
3. **Sequencing delays:** a cover cannot rise over a page still going down — code waits 450 ms (`EdzesFulLayers`/`EdzesRoom.swift:707`, `MezoKit.swift:185`).
4. **Player cover binding:** shown only when `shown == .playing && store.session != nil`; its `session` binding setter ignores writes while `store.closingSince != nil` ("a late tap on the player sliding away", `:266-268`). Ceremony closing in ANY way ends the workout (`coverClosed(.ceremony) -> .finish`).
5. **The finish goes out when the ceremony OPENS** (`sendFinish`, `:1141`) so the server's kcal can arrive while it is read; guarded by `finishSent`; all writes go through `ritmus.outbox` (queue first, then `sendNow`). Never send twice, never write the server directly.
6. **`store.attach(folder:)`** must be re-run when `workoutFolder` arrives late (`onChange(of: workoutFolder, initial: true)`); otherwise sets are never persisted (EdzesStore comment `:94-102`).
7. **Router asks:** "back to the workout" (notification, Lock Screen card, rest-over) -> `RitmusRouter.openWorkout()` -> `workoutAsked`; shell switches to the Edzés tab (`VilagosShell.swift:71`); `EdzesRoom.resumeAsked()` opens the player only when `!covered` and a saved session exists (`:1051-1066`), and spends the ask when there is none (`spendAskWithoutWorkout`). `workoutRoomAppeared/Disappeared` must be called from `.onAppear/.onDisappear` (`:~314`). A replacement root must keep `covered` accurate or the player will open over a sheet and lose typed input.
8. **Live Activity / rest signal:** every `store.update(session)` calls `signalRestEnd()` -> `ReminderHub.restEnd?.sessionChanged` + `WorkoutLiveActions.activities.sessionChanged` (`EdzesStore.swift:~362-368`). `WorkoutLiveActions.liveStore = self` is set in `EdzesStore.init` (the Lock Screen buttons act on the store while it lives) — a second store instance would steal it. `RootView.swift:~277` ends a stale card when no `workout.json` exists.
9. **`pickedDay` never carries across midnight** (`EdzesStore.pickedOn`); running a picked day then reopening the room keeps that day (`load` asks `pickedDay ?? session.templateSessionId`).
10. **Other-day card honesty:** other weeks are never labelled "rest" (only the current week's lanes are loaded). A planned day before today counts as missed; SKIPPED lane items are ignored. Dates are Europe/Budapest in `EdzesFulBuild` but the store's `day` uses the device calendar — they can disagree around midnight when the phone is not on Budapest time.
11. **No invented numbers** (EdzesRoom header, `:~12-22`): where the server said nothing show nothing/"–"; cached answers carry their age (`ageText`, currently dropped on the Világos face — a redesign should surface it). Loading states must never read as "Nincs futó mezociklusod" (`blockAnswered`).
12. **Mezociklus data has two voices:** list (`MezociklusokModel.groups.running`) vs `store.block`; the face falls back to the block with a synthetic ramp until the list loads.
13. **`.task`/`.onChange` side effects live in `EdzesRoom`** (e.g. `onChange(of: ritmus?.edzesTick)`, `onChange(of: page)` year reload, `.environment(store?.videos)`): they must keep running whatever the new tab view looks like.
14. **Kit rules (boop-ios.md):** `.refreshable` outside sheets leaks into sheets; `geometryGroup` before blur (Étel only); never emoji, never "Mezo" in a visible string; Dynamic Type — strip and week bars cap at `.xxLarge`, muscles grid -> 1 column at accessibility sizes; VoiceOver labels already on strip days, muscle rows, Mezociklus card, dial slides.
15. **Unwired / stale:** `openScore` is `{}`; `roomEntry.sub` deep links dead in the tab (§1); `RestEndSheet` unreachable; docs (boop-ios.md, EdzesFulView header comment) still mention a Terhelés ring and a Heti terv page (cut in `mezo-r36n9.368`).
