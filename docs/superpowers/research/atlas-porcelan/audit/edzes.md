# Functional audit — Edzés (training) main page

Read-only audit for the Atlas/Porcelán redesign. All paths relative to repo root; `ios/Boop/` = app target, `ios/BoopKit/Sources/` = packages. Strings are Hungarian in the app; keep them verbatim.

## 1. Host contract

**The page view is pure.** Everything it needs arrives as two values:

```swift
// ios/Boop/EdzesFul/EdzesFulView.swift:14
struct EdzesFulView: View { let model: EdzesFulModel; let actions: EdzesFulActions }
```
- `EdzesFulModel` (plain struct, `EdzesFulModel.swift:7`): `dayTitle, dateLine, week:[EdzesFulDay], today:EdzesFulToday, mezo:EdzesFulMezo?, loads:[EdzesFulLoad], muscles:[EdzesFulMuscle], sport:EdzesFulSport, ageText:String?`. (`ageText` is always passed `nil` by the room today, `EdzesRoom.swift:~582`.)
- `EdzesFulActions` (`EdzesFulModel.swift:122`): 15 closures, all default `{}`: `start, result, otherDay, takeToday, openMezo, buildOrStart, openSport, logSport, customWorkout, customSport, calendar, pickDay:(String)->Void, openSettings, openScore (unused by the view), movement`.

**Who builds them: `EdzesRoom`** (`ios/Boop/Edzes/EdzesRoom.swift:53`, `struct EdzesRoom: View`, `init(tab: EdzesTab = .ma)`). It is NOT a leaf: it owns ALL state, covers, sheets and the data loading. The Edzés tab host chain:
- `Shell/VilagosShell.swift:88` `.edzes` tab -> `edzesTab` (`:121`) = `NapView(initialRoom: .mozgas, onHome: { select(.ma) }).environment(\.roomEntry, RoomEntry(.mozgas)).environment(\.edzesVilagos, true)`.
- `Nap/NapView.swift:~69` -> `MaiView(... drill:)` -> `EdzesRoom()` for `hue == .mozgas`. NapView only reaches `.mai` when a morning brief exists (`napScreen`, `NapView.swift:284`); otherwise the tab shows the Nap empty/loading/problem page instead of Edzés (trap, section 7).
- `EdzesRoom.body` (`EdzesRoom.swift:~160`): `if vilagos { vilagosFace } else { NKAreaPage ... }` (`@Environment(\.edzesVilagos)`, key defined `EdzesFulLayers.swift:9-17`). `vilagosFace` = `EdzesFulView(model: fulModel, actions: fulActions)` (`:~506`) + `.navigationDestination(item: $fulLayer)`, `.sheet($fulCalendar)`, `.sheet($fulSportLog)`, `.task{...}`.

**Environment objects / values the room reads** (all injected once in `ios/Boop/RootView.swift:104-135`; live creation `RootView.swift:245-275`; preview creation `:182-232`):
| Type | Env access | Created |
|---|---|---|
| `TrainClient?` | `@Environment(\.trainClient)` | `TrainClient(client: session.client)` `RootView.swift:~243` (preview: `TrainClient(client: preview)` with `PreviewTransport`) |
| `PlanClient?` | `@Environment(\.planClient)` | `session.planClient` |
| `ServerCache?` | `@Environment(\.serverCache)` | `ServerCache(directory: RitmusEnvironment.directories(for: me.id).cache)` |
| `URL?` workout folder | `@Environment(\.workoutFolder)` | `RitmusEnvironment.directories(for:).outbox` |
| `RitmusEnvironment?` | `@Environment(RitmusEnvironment.self)` | `.live(client:health:userId:train:raw:)` / `.preview(client:train:)` (outbox for set/finish writes, `edzesTick`) |
| `MorningStore?` | `@Environment(MorningStore.self)` | `MorningStore(client:cache:onUnauthorized:)`; `brief` supplies today's session time/title/sport |
| `EvadStore?` | `@Environment(EvadStore.self)` | season overview (new-block gym days) |
| `SportStore?` | `@Environment(SportStore.self)` (BoopCore `Sport/SportModel.swift:9`) | `SportStore(client: SportClient(raw: session.raw), cache: cache)`; preview `SportPreview.store(cache:)` |
| `RutinHub?` | `@Environment(RutinHub.self)` | Rutin wizard hub |
| `RitmusRouter?` | `@Environment(RitmusRouter.self)` | notification/Lock-screen "back to workout" asks |
| `\.roomEntry`, `\.closeRoom`, `\.openDestination` | env values | set by shell (`roomEntry = RoomEntry(.mozgas)` in `edzesTab`) |
| `\.edzesVilagos` Bool | env value | `true` set by `VilagosShell.swift:124` |
| videos model | `.environment(store?.videos)` | from `EdzesStore.videos` |

**Room-owned state** (`EdzesRoom.swift:60-132`): `store: EdzesStore?` (created in `.task`: `EdzesStore(client: train, cache: cache, folder: workoutFolder, saveVideo: plan?.techniqueVideos.save)`, `:~337`), `fulDay: String?` (selected day; nil = today), `fulLayer: EdzesFulLayer?`, `fulMovementDay`, `movementDays:Set<String>`, `fulCalendar`, `fulSportLog`, `fulRecovery: WireSportRecovery?`, `phase: WorkoutPhase`, `page: EdzesPage?`, `yearPlan`, `mezoFlow: MezoFlowState`, `mezo: MezociklusokModel?`, `weekReview`, `builder`, `year`, `rutinLaunch`, `showGym`, `showRestEnd`, `showOtherDays`, `released:Set<UUID>`, `closingNotes`, `noteOpen`, `toast`. `@SceneStorage("edzes.tab") selected` (legacy tab, unused by the Világos face).

**To instantiate the same data sources from a new view** you need: `EdzesStore` (+ `.load(force:)`, `.loadWeek(queued:)`, `.loadBlock()`, `.loadRecords()`, `.loadCatalog()`, `.loadGym()`), the `SportStore` (`.load()`, `.schedule.load()`, `.bodyWeek.load()`), `PlanClient.sportRecovery()`, `TrainClient.movementDays(from:to:)`, `MezociklusokModel(client:cache:)` `.load()`, and the room's pure projections (`fulModel`, `fulTodayCard`, `fulMezo`, `fulSport`, `fulActions`: `EdzesRoom.swift:~560-700`). Simplest/safest redesign path: **keep `EdzesRoom` and `EdzesFulModel`/`EdzesFulActions` unchanged and replace only `EdzesFulView`'s body** (the view takes only the model + actions).

## 2. Section inventory (top to bottom)

Whole page = `ScrollViewReader{ScrollView{VStack(22)}}` on `VK.ground`, bottom padding 170 (room for Boop bar/tab bar), `.scrollIndicators(.hidden)`, no pull-to-refresh (`EdzesFulView.swift:19-67`). Inner content has 16 pt side padding, sections 30 pt apart; today+mezo+free cards 18 pt apart. Scroll anchors `.id("loads")`, `.id("muscles")`, `.id("bottom")` (DEBUG scroll helper only).

### 2.1 Hero (lit top) — `EdzesFulHero` `EdzesFulView.swift:89`
Background `VKHeroPanel(tone: .terheles)`.
- **Calendar button** `VKCalendarButton(action: actions.calendar)` (BoopDesign `VKCalendar.swift:5`).
- **Title** "Edzés" (header trait) + subtitle `"\(model.dayTitle) · \(model.dateLine)"`. Sources: `EdzesFulBuild.dayTitle(selected, today:)` ("Ma"/"Tegnap"/"Holnap"/weekday capitalised, `EdzesFulBuilder.swift:52`) and `EdzesFulBuild.dateLine` ("december 10., csütörtök", `:60`).
- **Settings button** (SF `slider.horizontal.3`, 44 pt glass circle, a11y "Mi van a termemben") -> `actions.openSettings`.
- **Week strip** `EdzesFulWeekStrip` (`:~120`): 7 buttons Mon–Sun. Per day (`EdzesFulDay`, built by `EdzesFulBuild.week(selected:today:overview:gymDone:)` `:70`): letter (H K Sze Cs P Szo V), day-of-month number, gym mark, sport dot, `isToday`, `isSelected`, spoken label.
  - Gym mark `EdzesFulDayMark`: `.done` lit disc + checkmark, `.planned` ring (filled tint if today), `.missed` dashed red ring, `.rest` small dot.
  - Sport dot colour: done = sport blue, planned = blue 45 %, missed = red 70 %, rest = clear.
  - Selected day = rounded highlight; today-not-selected = small capsule under the cell.
  - Mark rule `EdzesFulBuild.mark(lane:date:today:)` `:85`: ignore `state == "SKIPPED"`; any `done` -> done; none -> rest; else date < today ? missed : planned. Gym also `.done` if date in `gymDone` (= `workout.weekDoneDates`, `EdzesRoom.fulModel`).
  - Data: `SportOverview.days[].gym/sport` (`[SportLaneItem]`, `BoopCore/Sport/SportWire.swift:49`) from `sportStore.week`.
  - Tap -> `actions.pickDay(date)` (yyyy-MM-dd).

### 2.2 Today card (state machine) — `EdzesFulView.swift:27-43`
Exactly one of:
1. **Loading skeleton** (`today.kind == .loading`): `VKSkeleton("Töltöm a mai edzésedet")` with `VKBone`s + `.vkShimmer()`.
2. **Poster** `EdzesPosterScene` (`EdzesFulScenes.swift:8`) when `today.showsPoster` (`:194`: `kind == .rest` OR (`primary != .none` AND kind in `.workout/.potlas`)); full-bleed (`padding(.horizontal,-16)`).
3. **Card** `EdzesFulTodayCard` (`EdzesFulView.swift:~175`) when `model.mezo != nil || today.kind != .none` and not poster; tinted `edzesTint(gym.strong, .topLeading, 0.26)`.
4. Nothing when `kind == .none && mezo == nil` (the build card alone says it all).

`EdzesFulToday` fields (`EdzesFulModel.swift:35`): `kind` (`workout, potlas, done, rest, sport, none, loading, unreachable, past, future`), `label`, `title`, `line?`, `primary` (`start, resume, result, none`), `progress?` 0…1, `canPickOtherDay`, `canTakeToday`, `badge?`, `focus?`, `facts:[EdzesFulFact(icon,value,label)]`, `movement:Bool`.

Computation for **today** = `EdzesRoom.fulTodayCard` (`EdzesRoom.swift:~636-700`) from `maKind` (`MaHeroKind.resolve(...)` `:1525`) and `MaHeroPrimary.resolve(kind, running:, hasResult:)` `:1547`:
- `.today/.potlas/.done`: label "mai edzés" / "pótlás" / "megvolt"; title = brief session title or `workout.title` (potlas = the picked workout's title; done = `doneTitle(own)` `:909`, names another weekday's workout done today); `line` only for potlas = `maTimeLine` "keddi nap, ma pótolod" (`:851`); `progress = runningProgress` = `session.progress.done/total` (`:1133`); `canPickOtherDay = canPickOtherDay && kind != .done` (`:930`: no session running, no picked day, not trained today, not already another day, and `otherDays` non-empty); `canTakeToday` = potlas && no session && `store.pickedDay != nil`; `badge = EdzesFulBuild.badge(currentWeek:dayNumber:)` "3. hét · 2. nap" (`:166`; day number = index of `block.days` with `isCurrent` + 1); `focus = EdzesFulBuild.focus(workout.exercises.map(\.muscle))` ("Mell, hát, váll", max 4, `:181`); `facts = EdzesFulBuild.facts(time:minutes:exercises:)` (`:172`) = [clock `kezdés` (brief `time ?? plannedTime`; none for potlas), timer "N perc" `kb. hossz` (`workout.durationEst ?? brief minutes`), list `gyakorlat` count]; facts empty when done.
- `.rest`: if brief has sport today -> `kind .sport`, title "Ma sport van", line `edzesSportDayLine(brief.day.sport)` ("Röpi 18:00"); else `kind .rest`, title "Pihenőnap", line `maNextSessionLine` "Következő: Alsó A · szerda" (`:1568`) or "A mezociklusod szerint ma nincs edzés."
- `.none`: sport day -> "Ma sport van"; `store.problem != nil && workout == nil` -> `.unreachable` "Most nem érem el" / "A mai edzéstervedet most nem érem el. Ha visszajön a net, itt lesz."; `store.today == nil` -> `.loading` ("Betöltöm…"); else `.none` "Ma nincs edzés" / "Nincs futó mezociklusod, ami mára edzést tervezne."
- `movement` flag: set when not running and (`movementDays.contains(today)` or `store.finishedToday != nil`) (`EdzesRoom.fulModel`).

For **another selected day**: `EdzesFulBuild.otherDay(date, today:, overview:, gymDone:, movementDays:)` (`EdzesFulBuilder.swift:114/123`). Returns `kind .past/.future/.sport`, label = lowercase `dayTitle`, never offers primary/other-day/take-today. Cases: week not in overview and not gym-done -> title = dateLine, line "Ennek a napnak az edzéseit a Napló mutatja." (past) / "Ezt a napot a naptárban nézheted meg." (future); gym done -> `kind .past`, title = item label or "Edzés megvolt", line "HH:MM · N perc" or "Ezen a napon megvolt az edzés."; planned gym -> past: "Kimaradt", future: time/duration or "Tervezve"; sport-only -> `.sport`, line "Megvolt"/"Kimaradt"/time·duration/"Tervezve"; else "Pihenőnap" with "Ezen a napon nem volt edzés." / "Erre a napra nincs edzés tervezve." Past day with `movementDays` hit sets `movement = true` and rewrites the "Napló mutatja" line to "Ezen a napon mozogtál.".

**Card layout (`EdzesFulTodayCard`)**: head = glyph orb (icon by kind: `moon.zzz.fill` rest, `figure.volleyball` sport, `checkmark` done/past, else `dumbbell.fill`) + uppercased label + "FUT" capsule when `progress != nil` + (badge capsule, else `ageText`); title (`title` bold); `focus` else `line`; facts row with hairline separators (hidden if empty); progress `VKTickBar(fraction:hue:count:36)` + "N% megvan" when running; action row (section 3).
**Poster layout (`EdzesPosterScene`)**: eyebrow label + badge; 42 pt serif title (right padding 110 for art); `focus ?? line`; facts as large figures; `ProgressView` + "N % megvan"; capsule button; secondary acts; `ageText`; drawn art `kaja-edzes-dumbbell` (rest: `kaja-ikon-sleep`, recovery-green hue `.regeneracio`) tilted, behind `VKSceneBand(hue.strong, hue.light)` with `.vkSceneFade()`.

### 2.3 Mezociklus card — `EdzesFulMezoCard` `EdzesFulView.swift:~375` (when `model.mezo != nil`), else Build card
Whole card is one button -> `actions.openMezo`. Fields (`EdzesFulMezo`, `EdzesFulModel.swift:61`): `title`, `split?`, `week`, `weeks`, `loads:[Double]` (bar height 0…1 per week), `phases:[String]`, `dateText`. Head `EdzesCardHead(icon "chart.bar.fill", title "Mezociklus", trailing "N. hét / M")`; title; `split · dateText`; `EdzesFulWeekBars` (86 pt high; current week bar lit gradient with phase name label, deload week "Pihenőhét" dashed, past tinted, future track; labels "n." else). a11y label "Mezociklus: title, N. hét a M-ből. phase", hint "Megnyitja a mezociklus részleteit".
Source `EdzesRoom.fulMezo` (`:~600`): running card `mezo.groups.running` (`MezoCard`: title, split, currentWeek, weeks, loads, phases, dateText; `BoopCore/Train/Mezociklusok.swift:15`); fallback from `store.block` (`BlockPlan`) with synthetic ramp `0.45 + 0.5*w/weeks`, empty phases, `dateText = "<date>-ig"`. nil when neither (or weeks == 0).
- **Build card** `EdzesFulBuildCard` (no mezociklus): orb `calendar.badge.plus`, "MEZOCIKLUS", title and body depend on `RutinFeature.enabled` (default ON, `Rutin/RutinHub.swift:7`): "Építsd fel a Rutinod" / "Most nincs futó mezociklusod. Az edzésblokk a Rutinnal indul: cél, edzés, étel és alvás egyben." + button "Rutin építése"; else "Mezociklus építése / indítása" / "Most nincs futó mezociklusod. Építs újat az évad edzésnapjaira, vagy indíts el egyet a sablonjaid közül." + "Építés vagy indítás". Button -> `actions.buildOrStart`.

### 2.4 Free cards carousel — `EdzesFulFreeCards` `EdzesFulView.swift:~335`
`VKSceneCarousel(items:, widthFraction: 0.8, height: 210)` with two full-card buttons:
- "Egyedi edzés" (eyebrow "Szabadon", "Egy saját edzésed, a blokkon kívül.", CTA "Választok", art `kaja-edzes-barbell`, gym hue) -> `actions.customWorkout`.
- "Egyedi sport" ("Futás, röplabda, bármi, amit mozogtál.", CTA "Rögzítem", art `kaja-ikon-ball`, sport blue) -> `actions.customSport`.
Always shown (all states). a11y: label=title, hint=line.

### 2.5 "A heted" carousel — `EdzesWeekCarousel` `EdzesFulScenes.swift:98`
`VKSectionTitle("A heted")` + `VKSceneCarousel(items: loads + [sport], height: 330)`: three slides.
- **Load slides** (Kardió, Izom): `EdzesFulLoad` (`title, status(.calibrating/.low/.optimal/.high), value, low, high, top, accessibility`). Eyebrow "<title> terhelés", status word ("Tanulom"/"Alacsony"/"Optimális"/"Magas", colours ink3/ink2/gym light/worse), `VKDialRing(value:max:top, hue:.terheles, band: low...high (nil while calibrating), size 170, valueText)`, footer "Még tanulom, kell néhány hét adat" or "Optimális sáv: low–high". Cardio tint = red/orange, muscle = orange/sleep colour.
  Computation `EdzesFulBuild.loads(weeks:weekStart:)` (`:197`) + `dial(...)` (`:207`): Kardió = `SportLoadWeek.sportLoad`, Izom = `.gymLoad`, current week = the one matching `overview.weekStart` else last; history = earlier weeks with load > 0, last 4; < 3 -> calibrating (top = max(10, roundUp(value*1.35))); else band `mean*0.8 … mean*1.3` rounded, status by value, `top = roundUp(max(value, high)*1.35)` rounded up to tens. Source `sportStore.schedule.weeksLoad?.weeks` (`SportLoad`, `BoopCore/Sport/SportScheduleStore.swift:12`).
- **Sport slide**: eyebrow "Sport a héten", big `done` + "/ N alkalom" (or "alkalom" if planned == 0), first 3 rows (`EdzesFulSport.Row`: name, `when` "kedd 19:00", done check/circle), empty line "Ezen a héten nincs tervezett sport.", art `kaja-ikon-steps`, `TestActionRow(primary "Részletek" -> actions.openSport, secondary "Rögzítés" -> actions.logSport)` (`Test/TestPage.swift:269`). Source `EdzesRoom.fulSport` (`:~616`): every non-SKIPPED sport lane item of `sportStore.week.days`; `when = dayTitle.lowercased() + time`; `detail` ("N perc" / "kimaradt" / "tervezett, N perc") is in the model but NOT drawn; `done` = count of done rows, `planned` = count of all rows.

### 2.6 "Izmok terhelése" — `EdzesFulMuscles` `EdzesFulView.swift:~470`
Glass card: `EdzesCardHead("figure.strengthtraining.traditional", "Izmok terhelése", arrow:false)`, legend dots "terem" (gym orange) / "sport" (blue). Empty (`muscles.isEmpty`): "Ezen a héten még nincs terhelés. Az első edzés vagy sport után itt látod, melyik izmod mennyire terhelt." Else 8 groups in a 2-column `LazyVGrid` (1 column at accessibility type sizes): `VKMuscleMark(muscles: tokens, level: 1, first: gym, second: sport, firstShare: gym/(gym+sport), crop: true)` 46 pt, name, "NN % terhelés", `EdzesFulSegmentBar` (10 pills: `lit = round(level*10)`, gym pills first = `round(lit*gymShare)`, then sport, rest dim; max 140 pt wide), a11y "<name>: N százalékos terhelés".
Computation: `EdzesFulBuild.muscles(recovery:)` (`:292`) = per `Group` (mell, hát, váll, bicepsz, tricepsz, comb, far, törzs; `Group.tokens`, `Group.name`, keyword map `group(of:)` `:265`) the most fatigued muscle's `fatigue` as level, split from `gymPart/sportPart*1000`; ALWAYS 8 rows (rested = 0). Fallback `EdzesFulBuild.muscles(_ body: SportBodyWeek?)` (`:281`) = level = max `together` of the group's muscles, shares from `gymLoad/sportLoad`; empty array if no load at all. The room picks recovery first, else week heat (`EdzesRoom.fulModel`). `fulRecovery` comes from `PlanClient.sportRecovery()` (`WireSportRecovery`, `WeekPlanClient.swift:79`), re-read after a sport log.

### 2.7 Page background tails
`Color.clear` "bottom" anchor with two corner tints (gym orange top-left, sport blue bottom-right) — decorative only. Cards use `.edzesTint(color, at:, strength:)` (private extension, `EdzesFulView.swift:72`): radial wash behind the glass.

### 2.8 States summary
- Loading: today skeleton (store.today == nil and no sport line); mezo falls back to block; loads show calibrating zeros; muscles = 8 rested rows when recovery loaded, empty text otherwise.
- Empty: kind `.none` card hidden if no mezo, build card shows.
- Error/offline: `.unreachable` today card; failed sub-reads keep previous values (`try?`); no global error banner on the Világos face; toasts via `toast`.
- Past day: other-day card (no actions except "Aznapi mozgás" if `movement`).
- Future day: other-day card, no actions.
- Workout in progress: `primary .resume`, `progress` bar and "FUT" chip; `canPickOtherDay` false; the room's `.potlas` semantics unchanged.
- Done today: `kind .done`, primary `.result` ("Megnézem a mai eredményt") if a phone result exists else `.none`; `movement` link shown.

## 3. Controls and routes

All closures are built in `EdzesRoom.fulActions` (`EdzesRoom.swift:~705`). Presentations hang off `EdzesRoom`, not the view.

| Control (view) | Action | Destination / effect |
|---|---|---|
| Calendar button (hero) | `calendar` | `fulCalendar = true` -> `.sheet` `VKCalendarSheet(selected:, hue:.terheles, marks: fulCalendarMarks, latest: block.endDate) { picked in fulCalendar=false; fulPick(ymd) }` `.vkSheetStyle()` (`EdzesRoom.swift:~513`). Marks = `workout.weekDoneDates ∪ movementDays ∪ sport/gym done days`. |
| Settings button (hero) a11y "Mi van a termemben" | `openSettings` | `showGym = true` -> `.sheet` `GymSheet(store:hue:)` `.vkSheetStyle([.large])` (`Edzes/GymSettings.swift:86`) |
| Week-strip day (x7) | `pickDay(date)` | `fulPick`: `fulDay = date == today ? nil : date` animated `.smooth(0.25)` (`EdzesRoom.swift:~546`) |
| "Indítás" / "Folytatom" (card or poster) | `start` | `startOrResume()` (`:1075`): session running -> `phase = .playing`; rest day with no template -> toast ("Ma nincs edzőtermi edzés — ma sport van: …" / "Ma nincs mit elkezdeni — a mezociklusod szerint pihenőnap."); no workout -> toast "A mai edzéstervet nem érem el, így nem tudom elindítani."; `store.doneToday` -> toast "A mai edzés már megvolt — a szerver nem indít belőle másodikat."; else `store.load(force:)` + `phase = .briefing` |
| "Megnézem a mai eredményt" | `result` | `phase = .result` -> fullScreenCover `WorkoutCeremony(review:true)` |
| "Másik nap" (+ text link "Másik napot csinálok ma" when no primary) | `otherDay` | `showOtherDays = true` -> `.sheet` `OtherDaySheet(choices: otherDays, hue:) { id in store.pick(id) }` `.vkSheetStyle()` (`Edzes/OtherDaySheet.swift:7`); toast on failure |
| "Mégis a mai napot csinálom" | `takeToday` | `released = []; store.pick(nil)` (back to today's own day) |
| "Aznapi mozgás" (button or link) | `movement` | `fulMovementDay = fulDay ?? today; fulLayer = .movement` -> `navigationDestination` `NapiMozgasPage(date:marks:train:cache:onBack:onPick:)` (`Edzes/NapiMozgas/NapiMozgasPage.swift:7`) `.id(day)`; `onPick` changes the page's day in place |
| Mezociklus card | `openMezo` | `mezoFlow.cover = .list` -> `.mezoFlow(...)` navigationDestination `MezoHomePage` (`Edzes/Mezociklus/MezoKit.swift:163` modifier; `MezoHomePage.swift`), which pushes `MezoDetailPage`, `MezoReportPage`, sheets `MezoRestartSheet`/`MezoCloseSheet`, confirmation "Felülírod a sablont?" |
| Build card button | `buildOrStart` | `openBuild()` (`:~470`): Rutin ON -> `rutinLaunch = rutinHub.startLaunch()` -> fullScreenCover `RutinWizardCover(launch:hub:)`; else `mezoFlow.cover = .list` |
| "Egyedi edzés" card | `customWorkout` | `fulLayer = .custom` -> `EdzesFulCustomLayer` (`EdzesFulLayers.swift:38`): `EdzesFulCustomPage` (`EdzesFulWeekPlan.swift:14`: "Összeállítom" -> new, pencil -> edit, "Indítás" -> start) ; edit/new = fullScreenCover `BlockBuilderPage(model: BlockBuilderModel(client:plan, source:.custom(id:)), initialMode:.napok, custom:.init(back:onSaved:onDeleted:), onClose:)`; start = room callback: refuse if a session runs (toast "Már fut egy edzés — előbb fejezd be, utána indíthatod ezt."), else `store.pick(uuid)`, close layer, wait 450 ms, `store.load(force:)`, `phase = .briefing` |
| "Egyedi sport" card | `customSport` | `fulSportLog = true` -> `.sheet` `SportLogSheet(tonight:lastRpe:withWhen:true){payload}` `.vkSheetStyle([.large])` (`Sport/SportSheets.swift:12`); on save: `sportStore.noteLogged(payload)`, re-read `sportRecovery`, toast "<sport> · N perc rögzítve" |
| Mezo-card/sport "Rögzítés" | `logSport` | same as `customSport` (`fulSportLog`) |
| Sport slide "Részletek" | `openSport` | `openDestination(.room(RoomEntry(.sport)))` -> pushes the Sport room (`SportRoom`, which owns skip / week plan / journal / slots) |
| Carousels (free cards, A heted) | horizontal paging, dots under, `VKSceneCarousel` (`BoopDesign/Vilagos/VKScene.swift:8`); fold to a vertical stack at accessibility type sizes | — |
| Pull-to-refresh | none | The room reloads in `.task` on appear (`vilagosFace` task `:~520` and room `.task` `:~337`) |
| Swipe / long-press | none in this view | RoomSwipeBack background on the room |

**Covers started by the room that the page's primary buttons lead into** (`EdzesRoom.swift:~220-330`), all driven by `phase: WorkoutPhase {hidden, briefing, playing, ceremony, result}` (`Edzes/WorkoutClosing.swift:9`) and `shown = shownPhase(phase, closing:)`:
- `.fullScreenCover` `WorkoutBriefing(workout:missions:hue:dayLine:released:$released,running:onClose:onStart:)` (`Edzes/WorkoutBriefing.swift:19`); start -> `beginWorkout()` (`:1101`: `store.startWorkout(date:released:)` + outbox item, `phase = .playing`).
- `.fullScreenCover` `WorkoutPlayer(session:hue:photos:catalog:videos:recordsLoad:onLoadRecords:onMinimise:onFinish:onLogged:onEdited:onNote:onExerciseDone:onSkipped:onSwap:onBriefing:swap:gymSheet:)` (`Edzes/WorkoutPlayer.swift:34`). Inside (not the page): `PlayerSheet` = note, swap, exerciseMenu, editSet, pick, records (`RecordsSheet`, `Edzes/RecordsSheet.swift`), technique, gym; swap uses the shared `ExerciseFinder` (`Edzes/Kereso/ExerciseFinder.swift`, `Edzes/SwapSheet.swift:73`). In-session exercise skip = `onSkipped` -> `enqueueSkip`.
- `.fullScreenCover` `WorkoutCeremony(session:hue:energy:closedAt:review:notes:noteOpen:onDone:)` (`Edzes/WorkoutCeremony.swift:20`) after the player's finish (`openCeremony()` `:1162`, `sendFinish()`), and the review variant for `.result`.
- Other room-level presentations kept on the Világos face: `RestEndSheet` (`showRestEnd`; only the legacy area page's action opens it now), `.navigationDestination($page)` for `BlockLoadPage / BlockBuilderPage / UjBlokkFlow / WeekReviewDeck`, `.navigationDestination($yearPlan)` `EvesTervPage(model:onClose:)` `.vkZoomPage("edzes-year")`. Year plan (`openYearPlan()`) is reached only through `MezoHomePage.onYear` and `roomEntry.sub == "evesterv"`; new block through `MezoHomePage.onNewBlock` -> `openNewBlock()`.

## 4. Date handling

- Selected day = `@State fulDay: String?` in `EdzesRoom` (yyyy-MM-dd string, **nil = today**). `fulPick(date)` sets it (`nil` if `date == fulToday`) with `.smooth(duration: 0.25)`. `fulToday = EdzesFulBuild.ymd(Date())` — Budapest gregorian calendar, Monday first (`EdzesFulBuild.calendar`, `EdzesFulBuilder.swift:13`).
- Helpers (all pure, `EdzesFulBuild`): `date(_:)` (noon), `ymd(_:)`, `weekdayIndex` (0=Mon), `weekDates(of:)` Mon–Sun, `shifted(_:days:)`.
- The week strip always shows the Monday–Sunday week **containing the selected day** (`week(selected:...)`), so picking a day in another week (calendar) re-lays the strip. Lane data only exists for the overview's own week (`SportOverview.weekStart…weekEnd`); outside it only gym-done dates and `movementDays` are known and the card says so.
- Past day: other-day card, no start/resume/other-day/take-today; "Aznapi mozgás" if `movementDays` has the date. Future day: other-day card, no actions. Today: full state machine. Today's `movement` is also set by `store.finishedToday`.
- Calendar sheet: `VKCalendarSheet(selected:hue:marks:latest:onPick)`, `latest` = block end date (future up to block end is pickable); `onPick` -> `fulPick`.
- `movementDays` = `Set<String>` of last 180 days: cached under `ServerCache` key "train-movement-days" (`maxAge .infinity`) then `TrainClient.movementDays(from:to:)` (`BoopCore/Train/DayMovement.swift:201`), written back (`EdzesRoom.loadMovementDays` `:~552`).
- The Aznapi mozgás page has its own day state (`fulMovementDay`, hops in place).
- Nothing disables the week strip itself; day selection has no lock while a workout runs (only the card actions change).

## 5. Reusable building blocks

**Pure builders / view models (call, don't re-implement)**
- `enum EdzesFulBuild` (`ios/Boop/EdzesFul/EdzesFulBuilder.swift:7`) — static, no store/clock access:
  - dates: `date(_:)->Date?`, `ymd(_:)->String`, `weekdayIndex(_:)->Int?`, `weekDates(of:)->[String]`, `shifted(_:days:)->String`, `dayTitle(_ selected:today:)`, `dateLine(_:)`; constants `letters, dayNames, months, calendar`.
  - `week(selected:today:overview:gymDone:) -> [EdzesFulDay]`, `mark(_:date:today:)`.
  - `otherDay(_ date:today:overview:gymDone:) -> EdzesFulToday` and `…movementDays:)` overload.
  - `badge(currentWeek:dayNumber:)`, `facts(time:minutes:exercises:)`, `focus(_ muscles:[String])`.
  - `loads(_ weeks:[SportLoadWeek], weekStart:) -> [EdzesFulLoad]`, `dial(_:value:history:)`.
  - `enum Group {mell,hat,vall,bicepsz,tricepsz,comb,far,torzs}` (`name, focusWord, tokens`), `group(of:)`, `muscles(_ body: SportBodyWeek?)`, `muscles(recovery: WireSportRecovery)`, `muscle(_:level:gym:sport:)`.
  - extension (`EdzesFulLayers.swift:25`): `customWorkout(_ w: WireCustomWorkout) -> EdzesFulCustomWorkout`.
- Value types `EdzesFulModel/Day/Today/Fact/Mezo/Load/Muscle/Sport/Actions` (`EdzesFulModel.swift`); `EdzesFulToday.showsPoster` (`EdzesFulScenes.swift:194`).
- Decision enums in the room file: `MaHeroKind.resolve(anotherDay:briefSession:briefDone:planWorkout:restDay:doneToday:)`, `MaHeroPrimary.resolve(_:running:hasResult:)`, `maNextSession(days:todayIndex:)`, `maNextSessionLine(days:todayIndex:)` (`EdzesRoom.swift:1525-1572`; internal functions, reusable as-is), `otherDayChoices(days:todayIndex:done:)`, `isAnotherDay(_:todayIndex:)`, `shownPhase/coverClosed` (`WorkoutClosing.swift`).
- Stores: `EdzesStore` (`Edzes/EdzesStore.swift:41`, @Observable final class; `today, block, session, finished, closingSince, weekDone, pickedDay, doneToday, trainedToday, finishedToday, todayIndex, ageText, blockAgeText, missions, catalog, videos`; `load(force:)`, `loadWeek(queued:)`, `loadBlock(force:)`, `pick(_:) -> String?` (toast message on failure), `startWorkout(date:released:)`, `endWorkout()`, `beginClosing()`, `endIfFinishedOnServer()`, `loadRecords()`, `loadGym()`, `loadCatalog()`); `SportStore` (`BoopCore/Sport/SportModel.swift:9`: `week:SportOverview?`, `lastRpe`, `noteLogged(_:)`, `schedule: SportScheduleStore` (`weeksLoad`), `bodyWeek: SportBodyStore` (`.body`), `journal`); `MezociklusokModel(client:cache:)` (`BoopCore/Train/Mezociklusok.swift:179`, `.groups.running`, `.load()`, `.offline`, `.lastError`); `YearPlanModel`, `WeekReviewModel`, `BlockBuilderModel(client:source:)`.

**Reusable views** (init signatures)
- `EdzesPosterScene(today: EdzesFulToday, ageText: String? = nil, actions: EdzesFulActions)` — `EdzesFulScenes.swift:8` (poster, rest-day variant).
- `EdzesWeekCarousel(loads: [EdzesFulLoad], sport: EdzesFulSport, actions: EdzesFulActions)` — `:98`.
- `EdzesFulFreeCards(actions:)` — `EdzesFulView.swift:~335` (internal).
- `EdzesFulCustomPage(workouts:onBack:onStart:onEdit:onNew:)` — `EdzesFulWeekPlan.swift:14`; container `EdzesFulCustomLayer(onBack:onStart:)` `EdzesFulLayers.swift:38`; `EdzesFulToast(text: Binding<String?>)` `:99`.
- Private pieces to re-use/copy: `EdzesFulHero`, `EdzesFulWeekStrip`, `EdzesFulDayMark`, `EdzesFulTodayCard`, `EdzesFulMezoCard`, `EdzesFulWeekBars`, `EdzesFulBuildCard`, `EdzesFulMuscles`, `EdzesFulSegmentBar` (all `private struct`s in `EdzesFulView.swift`; change to internal to reuse). `EdzesFulGlyphOrb(icon:hue:size:)` (internal, `:~325`). `EdzesFulHue.gym / .sport` (`:5`).
- Edzés kit: `EdzesCardHead(icon:title:trailing:arrow:)` and `edzesIcon(_:hue:size:)` (`Edzes/EdzesArt.swift:27,35`), `TestActionRow(primary:onPrimary:secondary:onSecondary:)` (`Test/TestPage.swift:269`).
- BoopDesign (`ios/BoopKit/Sources/BoopDesign/Vilagos/`): `VKHeroPanel(tone:)` (`VKHero.swift:67`), `VKCalendarButton(action:)` / `VKCalendarSheet(selected:hue:marks:latest:onPick:)` (`VKCalendar.swift:5,24,41`), `VKSceneCarousel(items:widthFraction:height:fullBleed:page:)` (`VKScene.swift:8,18`), `VKSceneBand(_,_)` + `.vkSceneFade()` + `VKEyebrow(_,_)` (`VKScene.swift:68-87`), `VKMuscleMark(muscles:level:first:second:firstShare:crop:)` (`VKMuscleMark.swift:7,17`) — THE body/muscle map, `VKDialRing(value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:)` (`VKDialRing.swift:71,96`), `VKTickBar(fraction:hue:count:)` (`VKGauges.swift:14`), `VKGlassCard(padding:radius:content:)` (`VKGlass.swift:68`), `VKButton(_:primary:icon:trailing:busy:height?:action)` / `VKButton(_:style: .hue(VKHue)…)` (`VKSheet.swift:73`), `VKSectionTitle(_)` (`VKCard.swift:48`), `VKSkeleton(_:content:)`, `VKBone(_:height:radius:)`, `.vkShimmer()` (`VKSkeleton.swift`), `VKSheetFrame`, `.vkSheetStyle(_ detents)` (`VKSheet.swift:326`), `.vkPage()`, `.vkZoomPage(_)`, `.vkPageBar(onBack:)` (`VKPage.swift`, `VKTransition.swift`), `VKHue` (`VKTokens.swift:58`, `.terheles`, `.regeneracio`), `VK.*` tokens.
- Room-side reusable sheets/covers: `OtherDaySheet(choices:hue:onPick:)`, `GymSheet(store:hue:)`, `SportLogSheet(tonight:lastRpe:withWhen:saved:)`, `NapiMozgasPage(date:marks:train:cache:onBack:onPick:)`, `WorkoutBriefing/WorkoutPlayer/WorkoutCeremony` (signatures above), `BlockBuilderPage`, `MezoHomePage`, `EvesTervPage(model:onClose:)`, `UjBlokkFlow`, `RutinWizardCover(launch:hub:onDone)`, `ExerciseFinder(config: FinderConfig(...))` (`Edzes/Kereso/ExerciseFinder.swift`).

**Unused-but-defined model fields** a redesign could surface for free: `EdzesFulSport.Row.detail`, `EdzesFulToday.line` on workout days, `EdzesFulMuscle.gymShare/sportShare` numbers, `EdzesFulMezo.phases` per week, `EdzesFulModel.ageText` (always nil today).

## 6. Preview / fixture data

- App-level: `-preview shell` (any non-nil `preview` default, `RootView.swift:182`, `BoopApp.swift:58 session.debugPreview`) swaps every client for `PreviewTransport` (`ios/Boop/Connect/PreviewTransport.swift`, train replies `trainReply` `:904`, ops list `trainOps` `:885`) and `SportPreview.store(cache:)` (`Boop/Sport/SportPreview.swift`, invented week). Preview launch resets the saved workout file unless `-previewKeepWorkout YES`. NapView forces the brief in `-preview shell` (`forceBrief`) unless `-previewEmpty YES`.
- **Open the page:** `-preview shell -vtab edzes` (`VilagosShell.applyPreview` `:197`; `vtab` is also a `@SceneStorage`).
- **Pure-model fixtures (no store):** `-vtab edzes -edzesFul active|none|start|running|rest|plan|custom|calendar` -> `EdzesFulFixtureTab(variant:)` (`EdzesFulFixtures.swift:81`) wraps `EdzesFulView(model: EdzesFulFixture.model(variant, selected:), actions:)` with invented values (week 7–13 Dec 2026, mezo "Erő és tömeg" 3/6, Kardió 342 optimal, Izom 518 high, 8 muscles, sport "Röplabda/Futás"). `plan` falls through to `custom`; `custom` pushes `EdzesFulCustomPage(workouts: EdzesFulFixture.customs)`; `calendar` opens the sheet; only customWorkout/calendar/pickDay actions are wired in the fixture tab. `-edzesFulScroll muscles|bottom` scrolls (DEBUG `.task` in the view). All `#if DEBUG`.
- **Live-store preview states** (on `-preview shell -vtab edzes`): `-previewEdzesState nincs|hiba|offline` (no mezo / server error / offline; `PreviewTransport.swift:40`); `-previewOffline YES`; `-sportMoment before|recorded|done|skipped|nosport|sportonly`, `-sportState ready|empty|loading|error|offline`, `-sportSheet log|skip|...`, `-sportSaveFail YES`; `-previewOtherDay sheet|pick` (opens "Melyik napot csinálod ma?" / picks the first day, `EdzesRoom.swift:~362`); `-previewEdzesGym YES`, `-previewEdzesRestEnd YES`, `-previewEdzesSwap YES`, `-previewEdzesPlayer YES`, `-previewEdzesBriefing YES`, `-previewEdzesCeremony estimate|watch|none`, `-previewCeremonyState eros|rendben|testsuly|ures|kihagyott|visszanezes` (+ `-previewCeremonyAt/-Slow/-Step/-LateKcal`), `-edzesTab <name>` (legacy tabs), `-previewEdzesRest YES`/`-previewEdzesPlain YES` (rest day / engine off, documented in boop-ios.md), `-rutinEnabled YES|NO` (build card variant), `-previewKeepWorkout YES`.
- **Sub-page previews:** `-previewNapiMozgas <yyyy-MM-dd>`, `-previewMezo ...` (MezoPreviewRoot), `-previewEvesTerv YES`, `-previewBlokk/-previewUjBlokk YES`, `-previewEgyedi YES|uj` (custom workout editor), `-previewKereso hozzaad|kijelolve|nap|csere|ures|rejtett|hibas|adatlap|adatlap-uj|nagybetu` (finder), `-previewKit YES` (BoopDesign gallery).
- Preview limits: the preview transport has no gym-schedule or custom-workouts routes in `-preview shell` (documented in boop-ios.md 2026-12-07 note; the custom page shows its error card there; `-previewEgyedi` routes the editor).

## 7. Traps

1. **All presentations are on `EdzesRoom`, not on `EdzesFulView`.** Briefing / player / ceremony / result covers, `OtherDaySheet`, `GymSheet`, calendar, sport-log sheet, mezo flow, year plan, rutin cover, custom layer, builder pages are attached to `vilagosFace`/`body` and driven by room `@State`. A new page view must keep calling closures into `EdzesRoom` (or the room must keep hosting it) — presenting from inside a scrolling card breaks them. Boop-wide rule: sheets/covers at page level (boop-ios.md §9); the shell uses native `TabView` + per-tab `NavigationStack`, so `navigationDestination(item:)` pushes must remain inside the tab's stack (not presentations; "the shell's own sheets and covers must stay free to present").
2. **Order / timing of covers:** a cover cannot present over one that is still dismissing; code sleeps 450 ms before the next (`afterCover` in `MezoKit.swift:~175`, custom start `EdzesRoom.swift:~700`, close-sheet -> report cover). Keep these delays when moving flows.
3. **`resumeAsked()` / `covered`** (`:1051-1070`): a notification or Lock Screen "back to the workout" opens the player only when nothing of the room's own is open; it also force-closes `showGym/showRestEnd/showOtherDays`. New presentations must be added to `covered` or they can be cut off / cut a workout. `VilagosShell.swift:~70` re-selects the Edzés tab on `router.workoutAsked`; the tab stays mounted (TabView), so the player lives there.
4. **Edzés only renders when a morning brief exists** (`NapView` -> `napScreen`); otherwise the Nap empty/loading/problem screens appear on this tab. The room also needs `RitmusEnvironment`, `MorningStore`, `EvadStore` env objects (optional types) — a new host must provide the same environment or flows silently no-op (`guard let plan`, `guard let sportStore`).
5. **`edzesVilagos` env key** gates the new face; legacy `NKAreaPage` (Ma/Mezociklus/Gyakorlatok/Előzmények tabs, `EdzesTab`, `@SceneStorage("edzes.tab")`) is still in the same room file for non-shell hosts (AreaRoom/home ring). Do not delete the room's tab code unless that host is removed.
6. **`EdzesStore` is created lazily in `.task`** (`store == nil` first render) — until then `store?.today == nil` makes the card `.loading`. The first body render has no `store`; `fulModel` is recomputed every render (computed property, cheap but touches several stores — don't call it from inside heavy loops).
7. **Scene storage / state:** `@SceneStorage("vtab")` (selected tab) in the shell; room `fulDay` is `@State` (lost when the room is recreated, e.g. after tab pop; today is the default). `blockDay` is only for the legacy tab. Tab path reset: `open(.tab)` clears every stack (`VilagosShell.open`).
8. **Today is Budapest's** (`EdzesFulBuild.calendar`), while `EdzesStore.day` uses its own calendar — keep using `fulToday` for the strip/dials; a mismatch near midnight desyncs the card and the strip.
9. **Week data bounds:** lanes exist only for `overview.weekStart…weekEnd`; keep the "never call another week's day a rest day" branch in `otherDay` (`EdzesFulBuilder.swift:130`). Planned-before-today = missed is purely derived.
10. **Mezo bars:** `bar(...)` and a11y label index `phases[safe:]` with a `[safe:]` subscript; the block-fallback gives `phases = []` (labels fall back to "n."). `loads.count` must equal `weeks`.
11. **Dynamic Type:** several views cap sizes (`dynamicTypeSize(...xxLarge)` on the strip, week bars, glass buttons); the carousel folds to a vertical stack at accessibility sizes; muscle grid goes to 1 column. Carousel heights are fixed (210, 330) up to `.large` and min-heights above — keep when restyling.
12. **Art assets** are by name: `kaja-edzes-dumbbell`, `kaja-edzes-barbell`, `kaja-ikon-ball`, `kaja-ikon-sleep`, `kaja-ikon-steps` (+ `EdzesArt.name(for:)` mapping of SF symbols to drawn art). No emoji, no "Mezo" in visible strings (project rule).
13. **Gym/sport hues** are constants (`EdzesFulHue.gym = VKHue.terheles`, `.sport` = blue 0.30/0.55/0.97). Same blue/orange pair appears in the muscle legend, week strip dots, segment bars, `VKMuscleMark` — change together.
14. **No data lost if view replaced?** Functions that exist only in the view: week-strip a11y (`EdzesFulDay.accessibility`), card a11y labels/hints, the "FUT" chip, 36-tick progress, the legend, the 3-row sport-slide cap, `edzesTint` washes. Everything else is in the model/builder/room.
15. `EdzesFulActions.openScore` is wired to `{}` (unused); `ageText` always nil; `EdzesFulSport.Row.detail` unused — keep or drop deliberately.
