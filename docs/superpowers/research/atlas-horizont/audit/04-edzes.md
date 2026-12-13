# Audit 04 — Edzés tab (Horizont re-skin)

Scope: the Edzés tab page and everything reachable from it. Code is `ios/Boop/**` + `ios/BoopKit/Sources/{BoopCore,BoopDesign}/**`
(paths below are relative to `ios/`). Verified against the code in this worktree; the sibling `atlas-tengerszem` 04 audit was used as a
checklist only (it agrees on all five of its "read first" facts — confirmed here, plus the corrections in §8).
Anchors: `EdzesRoom.swift` = `Boop/Edzes/EdzesRoom.swift`; `View` = `Boop/EdzesFul/EdzesFulView.swift`; `Model` = `…/EdzesFulModel.swift`;
`Build` = `…/EdzesFulBuilder.swift`; `Scenes` = `…/EdzesFulScenes.swift`.

## 0. Five facts that decide the re-skin

1. `EdzesFulView` is a **pure view over two values**: `EdzesFulModel` (plain data) + `EdzesFulActions` (closures). It never fetches
   and owns no presentations. **All state, stores, sheets, covers, pushes and the whole workout lifecycle live in `EdzesRoom`**
   (1572 lines). A new skin that renders the same `EdzesFulModel` and calls the same `EdzesFulActions` loses no feature.
2. The tab is not `EdzesFulView` directly: `VilagosShell.edzesTab` (`Shell/VilagosShell.swift:~120`) = `NapView(initialRoom: .mozgas)
   .environment(\.roomEntry, RoomEntry(.mozgas)).environment(\.edzesVilagos, true)` → `NapView` drill (`Nap/NapView.swift:~69`) →
   `EdzesRoom()` → `if vilagos { vilagosFace }` (`EdzesRoom.swift:150`) → `EdzesFulView(model: fulModel, actions: fulActions)` (`:506`).
3. `NapView` **gates** the tab on the morning brief (`napScreen(...)`, `Nap/NapView.swift:~284`): with no brief the Edzés tab is replaced by
   Nap's own loading / problem / offline / "not connected" page. Those tab-level states are NOT drawn by `EdzesFulView`.
4. **Muscle figure**: one unisex artwork (MuscleMap, MIT) — `BoopDesign/Napkelte/BodyGeometry.gen.swift` (SVG paths, `NKBodyView.front|back`),
   shape table `NKBodyMapShapes` (`BoopDesign/Napkelte/BodyMap.swift:13`). **No male/female variants exist and nothing reads sex**
   (profile `sex` "M"/"F" lives only in `Boop/Testadatok/*`, `Boop/Onboarding/ProfileStep.swift`; no body drawing reads it).
5. The Világos face shows far less than the old Napkelte `EdzesRoom` (still compiled behind `else` at `:153`). See §3.2 for what is
   re-exposable and what has no entry point.

## 1. Composition

### 1.1 Mount chain and entry type
| Item | Value |
|---|---|
| Shell tab | `VKTab.edzes` → `tabPage(.edzes)` → `edzesTab` (`VilagosShell.swift:~118-125`); DEBUG: `EdzesFulFixture.asked` (`-edzesFul …`) swaps it for `EdzesFulFixtureTab` (`EdzesFulFixtures.swift:~72`) |
| Host | `EdzesRoom` (`struct EdzesRoom: View`, `EdzesRoom.swift:53`), `init(tab: EdzesTab = .ma)` (`:133`); the `tab` only matters for the old face |
| Tab body | `EdzesFulView(let model: EdzesFulModel, let actions: EdzesFulActions)` (`View:14`) |
| Env flag | `\.edzesVilagos: Bool` (`EdzesFulLayers.swift:13`), set `true` only by `edzesTab` |
| Stack | the shell's per-tab `NavigationStack(path:)`; pushes are `navigationDestination(item:)` on `EdzesRoom`'s body; covers/sheets are on `EdzesRoom`'s `Group` |
| Chrome | `.toolbar(.hidden, for: .navigationBar)` (`:169`), `RoomSwipeBack` helper, `.nkToast($toast)` (`:171`), tab bar + Ask-Boop accessory are the shell's (`View` bottom padding 170 for them, `View:59`) |

### 1.2 Environment read by `EdzesRoom` (`EdzesRoom.swift:54-68, 85, 121-122`)
`dismiss`, `\.closeRoom`, `\.openDestination`, `\.trainClient` (`TrainClient?`), `\.planClient` (`PlanClient?`), `\.serverCache`,
`\.workoutFolder` (per-user URL; the store attaches to it, `:187`), `RitmusEnvironment` (outbox, `edzesTick`, `sendNow()`),
`MorningStore` (the `Brief`), `EvadStore`, `\.roomEntry`, `RitmusRouter` (back-to-workout asks), `RutinHub`, `SportStore`, `\.dynamicTypeSize`.
Re-injected downward: `.environment(store?.videos)` (`:411`, `TechniqueVideoModel`) — **a new container must keep this** (player, settings sheets read it).

### 1.3 Stores / models owned (all `@State` in `EdzesRoom`, created in `.task`, `:336-409`)
| State | Type | Created / loaded |
|---|---|---|
| `store` | `EdzesStore` (`Edzes/EdzesStore.swift:41`, `@Observable`) | `EdzesStore(client: train, cache:, folder: workoutFolder, saveVideo:)` `:341`; `load()`, `loadWeek(queued:)` (`:937`), `loadRecords()`, `loadBlock()`, `loadCatalog()`, `loadGym()` |
| `mezo` | `MezociklusokModel` (`.groups.running/.upcoming`) | `:400`, `load()` via `loadMezo()` |
| `weekReview` | `WeekReviewModel` | `:398`; loaded `:404` (feeds nothing visible in the Világos face) |
| `year` | `YearPlanModel` | `:399` (feeds `kovetkezik`, old face only) |
| `builder` | `BlockBuilderModel` | `prepareBuilder(fresh:)` `:480`, pre-loaded `:401` |
| `sportStore` | `SportStore` (`BoopCore/Sport/SportModel.swift:9`) — `.week: SportOverview?` (+pending phone logs), `.schedule.weeksLoad`, `.bodyWeek.body`, `.lastRpe`, `.noteLogged(_:)` | env; `vilagosFace.task` (`:527-534`): `sportStore.load()`, `.schedule.load()`, `.bodyWeek.load()` |
| `fulRecovery` | `WireSportRecovery?` | `plan.sportRecovery()` (`:528`), re-read after a sport log (`:522`) |
| `movementDays` | `Set<String>` yyyy-MM-dd, last 180 days | `loadMovementDays()` `:545` (cache key `train-movement-days`, then `train.movementDays(from:to:)`) |
| `fulDay: String?` | **selected date**, `nil` = today | `fulPick(_:)` `:540` — `withAnimation(.smooth(duration: 0.25)) { fulDay = date == fulToday ? nil : date }` |
| `fulLayer: EdzesFulLayer?` (`.custom, .movement`), `fulMovementDay`, `fulCalendar`, `fulSportLog` | presentation state | `:123-129` |

### 1.4 Dates / week strip handling
- "Today" = `EdzesFulBuild.ymd(Date())` in **Europe/Budapest**, Monday-first (`Build:13-29`; `EdzesRoom.fulToday :538`). `EdzesStore.day` has its own clock (`EdzesStore.swift:448`) — both Budapest.
- Strip = the Mon–Sun week containing the selected date (`EdzesFulBuild.week(selected:today:overview:gymDone:)`, `Build:70`). Navigating means `actions.pickDay(date)`;
  there is **no week paging** — a different week is reached only via the calendar sheet (`actions.calendar`) → `fulPick(ymd)`.
- Lane data is week-bound: `SportOverview` knows only `weekStart…weekEnd` (`Build:129`). Outside it the card says "Napló mutatja" / "naptárban nézheted" (never "rest").
- Selected ≠ today → `fulModel` swaps today's card for `EdzesFulBuild.otherDay(…)` (`EdzesRoom.swift:570`); selecting today again (`fulDay = nil`) restores the live card. Selecting a day does **not** touch the loads / muscles / mezo / sport blocks (they are week-level).

## 2. Inventory of visible elements (top to bottom, `View:18-73`)

`EdzesFulModel` = `Model:7-21`. "Computed" = `EdzesRoom.fulModel` (`:565-581`) unless noted.

| # | Element | Data (units) | Computed in | Condition | Tap / gesture → exact call | Target |
|---|---|---|---|---|---|---|
| 1 | Calendar button `VKCalendarButton` (`View:95`) | – | – | always | `actions.calendar()` = `{ fulCalendar = true }` (`:678`) | `.sheet` `VKCalendarSheet(selected: Date, hue: .terheles, marks: fulCalendarMarks, latest: block end)` (`:510`); pick → `fulPick(ymd(picked))` |
| 2 | Title "Edzés" + `"\(dayTitle) · \(dateLine)"` (`View:97-100`) | `dayTitle` Ma/Tegnap/Holnap/weekday (`Build:52`); `dateLine` "december 10., csütörtök" (`Build:60`) | `Build` | always | none | – |
| 3 | Settings button (slider icon, a11y "Mi van a termemben") (`View:102`) | – | – | always | `actions.openSettings()` = `{ showGym = true }` (`:680`) | `.sheet` `GymSheet(store:hue:)` (`:178`, `Edzes/GymSettings.swift:86`, `.vkSheetStyle([.large])`) |
| 4 | Week strip, 7 cells (`EdzesFulWeekStrip`, `View:120`) | per `EdzesFulDay`: `letter` H/K/Sze/Cs/P/Szo/V, `number` day-of-month, `gym` & `sport` `Mark` (`.done/.planned/.missed/.rest`), `isToday`, `isSelected`, `accessibility` sentence | `Build.week` `:70`; `mark()` `:85` (SKIPPED excluded; done wins; past-planned = missed); gym `.done` also if date ∈ `workout.weekDoneDates` | always (7 days of selected's week) | `actions.pickDay(day.date)` = `fulPick` (`:679`) | in place: today card swaps (animated 0.25 s) |
| 5 | Gym mark per day (`EdzesFulDayMark`, `View:172`) | done = lit disc+tick; planned = ring (today: filled centre); missed = dashed red ring; rest = small dot | – | – | (part of 4) | – |
| 6 | Sport dot per day (`View:134,161`) | done solid blue; planned 45 %; missed red 70 %; rest clear | – | – | (part of 4) | – |
| 7 | Hero background `VKHeroPanel(tone: .terheles)` (`View:116`) | – | BoopDesign | – | – | – |
| 8a | **Today: loading skeleton** (`View:27`) | – | `fulTodayCard` `.none` branch, `store?.today == nil` (`:656`) | `today.kind == .loading` | – | `VKSkeleton("Töltöm a mai edzésedet")` |
| 8b | **Poster scene** `EdzesPosterScene` (`Scenes:8`) | `label` ("mai edzés"/"pótlás"/"megvolt"/"ma"), `badge` "3. hét · 2. nap", `title`, `focus` (≤4 muscle words) or `line`, `facts[]` (start "17:30", "62 perc", exercise count), `progress` 0…1 | `fulTodayCard` `:611`; `EdzesFulBuild.badge/focus/facts` (`Build:166/181/172`) | `today.showsPoster` = `kind == .rest || (primary != .none && kind ∈ {workout, potlas})` (`Scenes:194`) | primary: `.start`/`.resume` → `actions.start()`; `.result` → `actions.result()`; "Másik nap" → `actions.otherDay()`; "Aznapi mozgás" → `actions.movement()`; "Mégis a mai napot csinálom" → `actions.takeToday()` | see §3 |
| 8c | **Today card** `EdzesFulTodayCard` (`View:199`) | same fields + "FUT" capsule when `progress != nil`, `VKTickBar(fraction, 36)` + "NN% megvan", icon by kind | same | `mezo != nil || kind != .none` and not poster/loading | same actions as 8b ("Másik nap" only if `canPickOtherDay && primary != .none`, else text link "Másik napot csinálok ma"; "Aznapi mozgás" button vs link depending on `primary`) | same |
| 8d | (nothing) | – | – | `mezo == nil && kind == .none` → build card carries the page | – | – |
| 9a | Mezociklus card (`EdzesFulMezoCard`, `View:398`) | `title`, `split`, `week`/`weeks`, `dateText`, `loads[]` (0…1 per week bar), `phases[]` ("Pihenőhét" = deload dashed bar) | `fulMezo` `:583` (`mezo.groups.running`, else fallback from `store.block` with synthetic loads 0.45…0.95 and `phases = []`) | `model.mezo != nil` | `actions.openMezo()` = `{ mezoFlow.cover = .list }` (`:672`) | push `MezoHomePage` (§3) |
| 9b | Build card (`EdzesFulBuildCard`, `View:468`) | copy switches on `RutinFeature.enabled` ("Rutin építése" vs "Építés vagy indítás") | – | `model.mezo == nil` | `actions.buildOrStart()` = `openBuild()` (`:469`): Rutin on + `rutinHub` → `rutinLaunch = rutinHub.startLaunch()` (`fullScreenCover` `RutinWizardCover`, `:239`); else `mezoFlow.cover = .list` | cover / push |
| 10 | Two free cards in `VKSceneCarousel` (`EdzesFulFreeCards`, `View:335`) | "Egyedi edzés" (art `kaja-edzes-barbell`, hue gym), "Egyedi sport" (art `kaja-ikon-ball`, hue sport blue) | static | always | `actions.customWorkout()` = `{ fulLayer = .custom }` (`:676`); `actions.customSport()` = `{ fulSportLog = true }` (`:677`) | push `EdzesFulCustomLayer`; sheet `SportLogSheet` |
| 11 | "A heted" carousel (`EdzesWeekCarousel`, `Scenes:98`) — slides: Kardió load, Izom load, Sport | `EdzesFulLoad`: `title`, `status` (.calibrating/.low/.optimal/.high), `value` (load points, unitless Int), `low`/`high` (band, = 0.8×/1.3× mean of previous ≤4 non-zero weeks), `top` (dial scale max, rounded up to 10) — `Build.loads/dial` `:197/207`; sport: `done`/`planned` counts + ≤3 rows (`name`, `when`, `done`) | `Build.loads(sportStore.schedule.weeksLoad.weeks, weekStart:)` (Kardió = `sportLoad`, Izom = `gymLoad`); `fulSport` `:595` | always (calibrating state when <3 prior weeks) | `VKDialRing(value,max,band,size:170)`; sport slide buttons: "Részletek" → `actions.openSport()` = `openDestination(.room(RoomEntry(.sport)))` (`:674`); "Rögzítés" → `actions.logSport()` = `{ fulSportLog = true }` | push Sport room; sheet `SportLogSheet` |
| 12 | "Izmok terhelése" card (`EdzesFulMuscles`, `View:499`) | 8 groups Mell/Hát/Váll/Bicepsz/Tricepsz/Comb/Far/Törzs: `level` 0…1 (fatigue now, or week heat vs week top), `gymShare`+`sportShare` (% summing 100), `tokens[]`, `accessibility` | `fulRecovery.map(Build.muscles(recovery:)) ?? Build.muscles(sportStore.bodyWeek.body)` (`:579`; `Build:281/292/300`) | always; empty `muscles` → empty-state sentence; 1 column at accessibility sizes | none (static) | – |
| 13 | Per-group mark `VKMuscleMark(muscles: tokens, level: 1, first: gym, second: sport, firstShare:, crop: true)` 46×46 (`View:534`) + `NN % terhelés` + 10-pill `EdzesFulSegmentBar(used:gymPart:)` (`View:554`) | pill `lit = round(level*10)`, gym pills first | – | – | – | – |
| 14 | Scroll anchors `.id("loads")`, `.id("muscles")`, `.id("bottom")`; DEBUG `-edzesFulScroll muscles|bottom` | – | – | DEBUG only | – | – |

Not in the model although it exists: `ageText` is always `nil` from the room (`:580`; `store.ageText` / `blockAgeText` exist but are unused — the "2 órája" age is never shown on this face); `actions.openScore` is a no-op `{}` (`:681`).

## 3. Sub-pages, covers, sheets reachable

### 3.1 From the Világos face (live triggers)
| Surface | Type / host | How opened (exact) | Reusable as-is? |
|---|---|---|---|
| Calendar | `.sheet` `VKCalendarSheet` (BoopDesign, `Vilagos/VKCalendar.swift:24`) | `fulCalendar = true`; inputs `selected: Date, hue: VKHue, marks: Set<String>, latest: Date?, onPick: (Date)->Void` | Yes (restyle optional); `VKCalendarButton` is the trigger view |
| Gym settings "Mi van a termemben" | `.sheet` `GymSheet(store: EdzesStore, hue: Hue)` (`:178`) | `showGym = true` | Yes, unchanged |
| Briefing (Eligazítás) | `.fullScreenCover` `WorkoutBriefing(workout:missions:hue:dayLine:released:running:onClose:onStart:)` (`:252`, `Edzes/WorkoutBriefing.swift:19`) | `phase = .briefing` (set by `startOrResume()`) | Yes — dark VK page, own look; self-contained |
| Player | `.fullScreenCover` `WorkoutPlayer(session: Binding<WorkoutSession>, hue, photos, catalog, videos, recordsLoad, onLoadRecords, onMinimise, onFinish, onLogged, onEdited, onNote, onExerciseDone, onSkipped, onSwap, onBriefing, swap: SwapActions, gymSheet)` (`:261`, `Edzes/WorkoutPlayer.swift:34`) | `phase = .playing` | Yes — all wiring is in the room's cover closure; reskin only restyles `WorkoutPlayer` itself (dark `VK.ground` page, `VKSetStrip`, `VKRestBar`) |
| Ceremony (finish) | `.fullScreenCover` `WorkoutCeremony(session:hue:energy:closedAt:review:false,notes:noteOpen:onDone:)` (`:300`, `Edzes/WorkoutCeremony.swift`) | `phase = .ceremony` via `openCeremony()` | Yes |
| Result (re-view) | same view, `review: true, notes: nil` (`:310`) | `actions.result()` = `{ phase = .result }` | Yes |
| Other day picker | `.sheet` `OtherDaySheet(choices: [OtherDayChoice], hue, onPick: (UUID)->Void)` (`:329`, `Edzes/OtherDaySheet.swift:7`) | `actions.otherDay()` = `{ showOtherDays = true }`; pick → `store.pick(id)` (toast on failure) | Yes |
| Mezociklus home | `navigationDestination(item: $mezoFlow.cover)` → `MezoHomePage(model:plan:hue:canCreate:onBack:onStarted:onChanged:onNewBlock:onYear)` (`Edzes/Mezociklus/MezoKit.swift:171-250`, modifier `.mezoFlow($mezoFlow, model:, plan:, hue:, toast:, onNewBlock:, onYear:){onChanged}` `:247`) | `mezoFlow.cover = .list`; detail `.detail(MezoCard)`, report `.report(blockId)` | Yes — whole flow (home, detail, restart/close sheets, template save dialog, report) is inside this modifier; reskin the modifier's pages, keep the call |
| Block builder (editor) | `BlockBuilderPage(model:)` (`EdzesTerv/BlockBuilderPage.swift:10`) pushed by `MezoHomePage`'s own `$editor` (`MezoHomePage.swift:151`); also by `EdzesRoom` `page = .builder` after a new block is created | via the Mezociklus home (edit running/template/planned) | Yes — a 3-mode page (`Izmok/Napok/Mezociklus`), `onClose`, `lockedDay`, `onNewBlock` |
| New-block flow | `navigationDestination(item: $page)` `.newBlock(NewBlockCover)` → `UjBlokkFlow(model:onClose:onCreated:onOpenSeason)` (`:211`) | `MezoHomePage.onNewBlock` → `openNewBlock()` (`:416`: awaits `evad?.load()`, builds `NewBlockModel(client:seasonGymDays:prefill:)`) | Yes |
| Year plan (Éves terv) | `navigationDestination(item: $yearPlan)` `EvesTervPage(model:)` (`:242`) | `MezoHomePage.onYear` → `openYearPlan()` (`:473`, fresh `YearPlanModel`); also `roomEntry.sub == "evesterv"` (`:337`) | Yes |
| Rutin wizard | `.fullScreenCover(item: $rutinLaunch)` `RutinWizardCover` (`:239`) | `openBuild()` with `RutinFeature.enabled` | Yes |
| Egyedi edzés | `navigationDestination(item: $fulLayer)` `.custom` → `EdzesFulCustomLayer(onBack:onStart:)` (`EdzesFulLayers.swift:38`) → renders `EdzesFulCustomPage(workouts:onBack:onStart:onEdit:onNew)` (`EdzesFulWeekPlan.swift:14`) | `fulLayer = .custom` | `EdzesFulCustomPage` is a **pure restylable view**; the layer container (loading/error `plan.customWorkouts()`, editor `fullScreenCover` `BlockBuilderPage(model: BlockBuilderModel(client:source:.custom(id:)), initialMode: .napok, custom: .init(back:onSaved:onDeleted))`, toast) should be kept |
| Egyedi edzés start | `onStart(id)` closure in `fulLayerView` (`:693-705`) | `store.pick(uuid)` → `fulLayer = nil` → 450 ms → `store.load(force:)` → `phase = .briefing`; refuses with toast if `store.session != nil` | keep verbatim |
| Aznapi mozgás | `.movement` → `NapiMozgasPage(date:marks:train:cache:onBack:onPick)` (`:688`, `Edzes/NapiMozgas/`) `.id(fulMovementDay)` | `actions.movement()` = `{ fulMovementDay = fulDay ?? fulToday; fulLayer = .movement }` | Yes (own look); day hops animate with `VKMotion.change` |
| Sport log | `.sheet` `SportLogSheet(tonight: SportTonight?, lastRpe: Int, withWhen: true){ payload in … }` (`:518`, `Sport/SportSheets.swift:12`) | `fulSportLog = true` | Yes; `saved` closure calls `sportStore?.noteLogged(payload)`, re-reads `fulRecovery`, toast "Röplabda · 90 perc rögzítve" |
| Sport room | push via `openDestination(.room(RoomEntry(.sport)))` (`SportRoom`, `Sport/SportRoom.swift`; Hét / Napló tabs `Sport/Het`, `Sport/Naplo`) | `actions.openSport()` | Yes |
| Swap / skip / records / technique / note / edit-set / pick / gym | player's own sheets (`PlayerSheet`, `Edzes/WorkoutPlayer.swift:969`): `SwapSheet` (`Edzes/SwapSheet.swift`), `RecordsSheet(name:hue:model:onAppearLoad:)` (`:1228`), technique sheet (`PlayerTechnique.swift`, `TechniqueVideo/`), `exerciseMenuSheet` (`:1080`) | inside the player only | Yes, nothing to rewire |

### 3.2 In the code but NOT reachable from the Világos face (decide whether Horizont re-exposes)
All wired in `EdzesRoom` already (so re-exposing = adding a trigger that sets the same state):
| Feature | State/trigger to set | Where the old trigger was |
|---|---|---|
| Weekly review deck `WeekReviewDeck(model: weekReview){…}` | `page = .review` (`:231`) | `WeekReviewEntrance` on Blokk tab (`:1291`); also `RitmusRouter` review asks outside this tab |
| Block load page `BlockLoadPage(block:hue:age:)` ("Izmok ezen a héten") | `page = .blockLoad` (`:199`) | Blokk tab muscles card (`:1327`) |
| Block builder on the running block directly | `page = .builder` (`:201`; lockedDay = `openWorkoutDay`) | Blokk tab `MezoHero.onEdit` (`:1283`) — now only via `MezoHomePage` |
| Rest-end signal setting `RestEndSheet(hue:userKey:onChanged:)` | `showRestEnd = true` (`:172`) | old toolbar "Pihenő vége"; **no trigger on the new face** |
| Today's exercise carousel (`ExerciseCard`: photo `imageStartURL`, muscle `SubMuscles.name`, name, done tick `isDone(e)` `:1257`) | data: `workout?.exercises` | Ma tab `exercises` (`:1018`) |
| "A mai terhelés" body map `NKBodyMap(edzesBodyHeat(workout), hue:)` + top-5 `muscleLoadRows` (`:946-997`) | data: `workout` | Ma tab hero page 2 |
| Mission badge ("N küldetés", `store.missions.count - released.count`) | data: `store.missions`, `released` | Ma hero (`:762`) — missions still shown in `WorkoutBriefing` |
| Work-set count ("éles sorozat") `edzesSummary(workout, brief:)` | `EdzesSummary{minutes, exercises, workingSets}` (`EdzesStore.swift:~700`) | `maStats` (`:871`); the new facts have time / length / exercise count only |
| "Hol tartasz" arc `EdzesWeeksArc` via `edzesTimeline(block)`, "Következik" card (`KovetkezikCard`, only `!RutinFeature.enabled`), week `DayCard` carousel of the block, `MezoTiles` | data: `block`, `year.freshPlan` | old Ma / Blokk tabs |
| Search action | was a "soon" toast | – |

## 4. States — detection and preview flags

| State | Detected by | Visible result | Preview |
|---|---|---|---|
| Brief missing / loading / problem / offline / not connected (tab-level) | `napScreen(state:hasStore:hasBrief:loading:problem:forceBrief:)` `Nap/NapView.swift:~284` | whole tab replaced by Nap's page, `EdzesRoom` not created | `-preview shell` forces a brief (`forceBrief`); `-holdLoading YES` (README:56) is for Ma/Kaja/Testadatok |
| Today loading | `store.today == nil && store.problem == nil` (`fulTodayCard` `.none`, `:656`) → `kind .loading` | skeleton (`View:27`) | slow `PreviewTransport` (400 ms) |
| Unreachable / error | `store.problem != nil && workout == nil` (`:651`) → `.unreachable` "Most nem érem el" (plain card, no primary) | card | `-previewEdzesState hiba` (500 on train ops) / `offline` (URLError) — `Connect/PreviewTransport.swift:40-45` |
| No running block | `mezo.groups.running == nil && store.block == nil` → `model.mezo == nil` → build card; `kind .none` "Ma nincs edzés" | build card only | `-previewEdzesState nincs` (empty `listMesocycles`) |
| Rest day | `maKind == .rest` (`MaHeroKind.resolve`, `EdzesRoom.swift:1525`; `workout.isRestDay`) → `.rest`, line "Következő: Alsó A · szerda" (`maNextSessionLine` `:1566`) | poster in `VKHue.regeneracio` + `kaja-ikon-sleep`; `canPickOtherDay` may show "Másik nap" | fixture `-edzesFul rest` |
| Sport day | `sportDayLine != nil` on `.rest`/`.none` (`edzesSportDayLine(brief.day.sport)`) → `kind .sport` "Ma sport van" + line "Röpi 18:00" | plain card (no poster, no primary) | fixture only (`kind .sport` not produced by `EdzesFulFixture.model`; reach via other-day cards) |
| Workout today, not started | `MaHeroKind.today` + `MaHeroPrimary.start` | poster with "Indítás" | `-edzesFul active`; real flow with `-preview shell -vtab edzes` |
| Workout running | `store.session != nil` → `running` (`:1041`), `progress = done/total` (`runningProgress` `:1133`) → primary `.resume` "Folytatom", "FUT" capsule, progress bar; `canPickOtherDay` false | poster/card | `-edzesFul running`; `-previewEdzesPlayer YES` (starts and opens the player), `-previewEdzesSwap`, `-previewEdzesStep rest|debrief`, `-previewEdzesAt N`, `-previewEdzesSheet …` (README:96-104) |
| Done today | `MaHeroKind.done` (brief done or `store.doneToday`) → `.done` label "megvolt", title `doneTitle(own)`, primary `.result` if `store.finishedToday != nil` else none; `facts = []` | card (not poster: `showsPoster` needs `kind` workout/potlas/rest) | `-previewEdzesCeremony estimate|watch|none`, `-previewCeremonyState …` |
| Potlás (another weekday's workout today) | `store.pickedDay != nil` + `isAnotherDay` → `.potlas`, `canTakeToday` ("Mégis a mai napot csinálom" → `store.pick(nil)`) | poster, label "pótlás" | `-previewOtherDay sheet|pick` (`:362`) |
| Past / future / other-week day | `fulDay != nil` → `Build.otherDay` (`Build:114-156`): `.past` ("Edzés megvolt"/"Kimaradt"/"Pihenőnap"+"Ezen a napon nem volt edzés."), `.future`, `.sport`, or outside-week "Napló mutatja" / "naptárban nézheted"; past+`movementDays` → `movement = true` → "Aznapi mozgás" | plain card, no primary, no other-day | tap a strip day |
| Offline | no dedicated visual on this face (`ageText` unused); loads fall back to cache silently | – | `-previewOffline YES` (daily-loop ops), `-previewEdzesState offline` (train ops) |
| Muscles empty | `EdzesFulMuscles` empty sentence | `muscles == []` (no `bodyWeek` heat and no recovery) | – |
| Ceremony open on relaunch | `store.endIfFinishedOnServer()` / saved `workout-closing.json` | covers restore | `-previewEdzesCeremony` |
| Fixtures | `EdzesFulFixture.model(variant)` variants `active none running rest start plan custom calendar` (`EdzesFulFixtures.swift:8-72`), `-vtab edzes -edzesFul <variant>` (+`-edzesFulScroll muscles|bottom`) | only some actions wired in `EdzesFulFixtureTab` (customWorkout, calendar, pickDay) | DEBUG |

Flags that need the tab mounted: `-preview shell -vtab edzes` (README:52; `VilagosShell.applyPreview`, `:197`). The in-room flags are read from `UserDefaults` in `EdzesRoom.task` (`:356-397`) and work once the tab is mounted. `-previewHome edzes` targets the retired `KezdolapView` (README lines list it, but the Világos shell does not read it).

## 5. RE-SKIN SEAMS (most important)

### 5.1 The minimal replacement
Replace only `EdzesFulView` (and its private subviews). **Keep `EdzesRoom` as host** and keep calling `EdzesFulView(model: fulModel, actions: fulActions)` — or, if the Horizont view has a different name, change the one call site at `EdzesRoom.swift:506` (or branch on a new env flag like `edzesVilagos`, `EdzesFulLayers.swift:13`). Everything below `vilagosFace` (`.navigationDestination`, `.sheet(VKCalendarSheet)`, `.sheet(SportLogSheet)`, `.task`) and the covers on `body` stay untouched.

### 5.2 The model: `EdzesFulModel` (`Model:7`) — view-ready properties
| Property | Type / units | Notes |
|---|---|---|
| `dayTitle`, `dateLine` | `String` | "Ma"/"Tegnap"/"Holnap"/weekday; "december 10., csütörtök" |
| `week: [EdzesFulDay]` | 7 items `{id=date "yyyy-MM-dd", letter, number, gym: Mark, sport: Mark, isToday, isSelected, accessibility}` | `Mark = .done/.planned/.missed/.rest` (`Model:25`) |
| `today: EdzesFulToday` | `kind` (`workout, potlas, done, rest, sport, none, loading, unreachable, past, future`), `primary` (`start, resume, result, none`), `label`, `title`, `line?`, `badge?`, `focus?`, `facts: [EdzesFulFact{icon,value,label}]`, `progress: Double? (0…1, nil unless a session runs)`, `canPickOtherDay`, `canTakeToday`, `movement` | `showsPoster` helper (`Scenes:194`) |
| `mezo: EdzesFulMezo?` | `title, split?, week (1-based), weeks, loads [0…1 per week], phases [String] (may be [] — index with a safe subscript; "Pihenőhét" marks deload), dateText` | `week` can exceed `phases.count` |
| `loads: [EdzesFulLoad]` | 2 items "Kardió", "Izom": `status, value (Int points), low, high, top, accessibility` | `calibrating` ⇒ low = high = 0, no band |
| `muscles: [EdzesFulMuscle]` | 8 groups or `[]`: `name, tokens[], level 0…1, gymShare %, sportShare %, accessibility` | `level` = fatigue now (server) or week heat |
| `sport: EdzesFulSport` | `rows [{id,name,when,done,detail?}], done, planned` | `detail` is built but the stock UI never shows it; stock UI shows ≤3 rows |
| `ageText: String?` | always `nil` today | wire `store?.ageText` in `fulModel` if Horizont wants to show cache age |

### 5.3 The actions: `EdzesFulActions` (`Model:121`) — every closure and what it calls
| Closure | Wired in `EdzesRoom.fulActions` (`:666-683`) |
|---|---|
| `start` | `startOrResume()` (`:1075`) — handles running → player; checks rest day / no plan / done-today toasts; else `store.load(force:)` + `phase = .briefing` |
| `result` | `phase = .result` |
| `otherDay` | `showOtherDays = true` |
| `takeToday` | `released = []; Task { _ = await store?.pick(nil) }` |
| `openMezo` | `mezoFlow.cover = .list` |
| `buildOrStart` | `openBuild()` |
| `openSport` | `openDestination(.room(RoomEntry(.sport)))` |
| `logSport` / `customSport` | `fulSportLog = true` |
| `customWorkout` | `fulLayer = .custom` |
| `calendar` | `fulCalendar = true` |
| `pickDay(String)` | `fulPick(_)` |
| `openSettings` | `showGym = true` |
| `openScore` | `{}` (unused) |
| `movement` | `fulMovementDay = fulDay ?? fulToday; fulLayer = .movement` |

All closures default to `{}` (`Model:122-136`) — a new view may call any subset; previews can instantiate `EdzesFulActions()` freely.

### 5.4 Pure builders to reuse (no store access, tested)
`EdzesFulBuild` (`Build:7`): `ymd/date/weekDates/shifted/weekdayIndex` (Budapest, Mon-first), `dayTitle`, `dateLine`, `week(selected:today:overview:gymDone:)`, `mark(_:date:today:)`, `otherDay(...)`, `badge`, `facts`, `focus`, `loads`/`dial`, `Group` (name, `tokens`, `focusWord`), `group(of:)`, `muscles(_ body:)`, `muscles(recovery:)`, `muscle(_:level:gym:sport:)`, `customWorkout(_:)` (`EdzesFulLayers.swift:25`). `MaHeroKind.resolve`, `MaHeroPrimary.resolve`, `maNextSessionLine` (`EdzesRoom.swift:1525-1572`).

### 5.5 View-private logic that needs lifting if the new skin is not a literal swap of `EdzesFulView`
These live **inside `EdzesRoom` (private)** — they are fine if you keep the host; they must be copied/lifted only if you build a second host:
`fulModel` (`:565`), `fulTodayCard` (`:611`), `fulMezo` (`:583`), `fulSport` (`:595`), `fulActions` (`:666`), `fulLayerView` (`:685`), `startOrResume` (`:1075`), `beginWorkout` (`:1101`), `openCeremony` (`:1162`), `sendFinish` (`:1141`), `finishWorkout` (`:1189`), `closed(_:)` (`:1181`), `resumeAsked` (`:1058`), `refreshAfterMezo` (`:430`), `openNewBlock/openYearPlan/openBuild`, `loadMovementDays`, `fulCalendarMarks`, enqueue helpers (`:1206-1254`, `OutboxItem.workoutWrite(...)` via `ritmus.outbox.enqueue` + `ritmus.sendNow()`). Recommended lift (if ever needed): make `fulModel`/`fulActions` an `EdzesFulViewModel` extension; not required for a skin swap.
View-private in `EdzesFulView.swift` (restyle freely, no logic worth keeping): `EdzesFulHero`, `EdzesFulWeekStrip`, `EdzesFulDayMark`, `EdzesFulTodayCard`, `EdzesFulMezoCard`, `EdzesFulWeekBars`, `EdzesFulBuildCard`, `EdzesFulMuscles`, `EdzesFulSegmentBar`, `EdzesTint` ext. Behaviour worth preserving: week strip `Button { onPick(day.date) }`, a11y `accessibilityElement(.ignore)` + `day.accessibility` + `.isSelected` trait, Dynamic Type caps (`dynamicTypeSize(...xxLarge)` on strip/bars), 1-column muscle grid at accessibility sizes, `.accessibilityLabel` per card.

### 5.6 Subviews embeddable unchanged
BoopDesign: `VKCalendarButton`, `VKCalendarSheet` (`Vilagos/VKCalendar.swift`), `VKDialRing` (`VKDialRing.swift:71`), `VKTickBar` (`VKGauges.swift:14`), `VKMuscleMark` (`Vilagos/VKMuscleMark.swift`; init `muscles:[String] tokens, level, first, second, firstShare, crop`; Canvas, clip, `.accessibilityHidden(true)`), `NKBodyMap(_ heat:[NKBodyHeat], hue:, views: .auto|.front|.back|.both)` (`Napkelte/BodyMap.swift:92`), `NKBodyMark(muscle:hue:height:)`, `VKGlassCard`, `VKSceneCarousel`, `VKSceneBand`, `VKHeroPanel`, `VKButton`, `VKSkeleton/VKBone/vkShimmer`, `VKEyebrow`, `VKSectionTitle`. App: `EdzesFulCustomPage`, `EdzesFulCustomLayer`, `EdzesFulToast`, `EdzesFulGlyphOrb`, `edzesIcon(_:hue:size:)` (`Edzes/EdzesArt.swift:27`, mapped drawn art: `Assets.xcassets/Edzes/kaja-edzes-{barbell,blocks,bolt,calendar,check,dumbbell,flame,medal,note,play,run,skip,spark,star,swap,timer,trophy}`; `Assets.xcassets/Ikon/kaja-ikon-{ball,sleep,steps,sleep-time}`) and the whole player / briefing / ceremony / mezo / builder stack (§3.1).
Hues: `EdzesFulHue.gym = VKHue.terheles`, `.sport` = blue `(0.30,0.55,0.97)/(0.62,0.78,1.0)` (`View:5-8`); rest uses `VKHue.regeneracio`.

### 5.7 Muscle figure assets
Single artwork, vector, generated: `BoopKit/Sources/BoopDesign/Napkelte/BodyGeometry.gen.swift` (front + back shape slugs, e.g. `abs`, `adductors`, `upper-chest`, `front-deltoid`, `biceps`, `quadriceps` …), parsed once into `Path`s by `NKBodyPaths` (cache, `BodyMap.swift:181`; `viewBox` is measured). Token→shape table `NKBodyMapShapes.tokenShapes` (`:14`): tokens such as `chest-upper|mid|lower`, `back-wide|mid|lower`, `traps`, `shoulder-front|side|rear`, `biceps-*`, `triceps-*`, `quad`, `glute`, `core`. Unmapped tokens are dropped (stay dark). No PNG/asset-catalog body images. No sex variant: a male/female Horizont figure would be new artwork + a read of `TDProfile.sex` (`Boop/Testadatok/TestadatokSheets.swift:77,131`, values "M"/"F") — nothing exists to hook into.

## 6. Start / pause / finish workout flow (for motion design)

There is **no pause**. States are: not started → briefing → playing (⇄ minimised) → ceremony → hidden (finished); inside the player a *rest* countdown between sets. `phase` (`@State WorkoutPhase`, `Edzes/WorkoutClosing.swift:9`: `hidden, briefing, playing, ceremony, result`) is what was asked; **`shown = shownPhase(phase, closing: store?.closingSince != nil)`** (`EdzesRoom.swift:1178`) is what is on screen — covers bind to `shown`, never to `phase`.

| Moment | Entry point | State change | Visuals now |
|---|---|---|---|
| **Start** (tab) | poster/card primary → `actions.start()` → `startOrResume()` `:1075` | `store.session != nil` → `phase = .playing`; else guards (rest day / no plan / `store.doneToday` → toast `toast = …`) then `Task { await store.load(force: true) }` + `phase = .briefing` | `.fullScreenCover` briefing (`:252`) |
| Briefing close | `onClose` → `phase = running ? .playing : .hidden` | – | – |
| **Begin** | briefing `onStart` → `running ? phase = .playing : beginWorkout()` (`:1101`) | `store.startWorkout(date:released:)` (`EdzesStore.swift:198`) builds `WorkoutSession(today.withReleasedMissions(released), startedAt: clock())`, saves `workout.json`, returns `OutboxItem.workoutStart` → `enqueue(item)` (outbox flush); `phase = .playing` | `.fullScreenCover` player (`:261`) |
| Player steps | `WorkoutSession.step`: `.set`, `.rest(seconds)`, `.debrief(exercise:)`, `.techniqueRest`, `.leg`, `.partials`, `.finish` (`BoopCore/Train/WorkoutSession.swift:81,320`) | per set: `logSet()` → `session.log(kg:reps:rir:)` (rest 90 s default, `restSeconds` `:253`; `restEndsAt`, `restTotal`), `onLogged` → `enqueueSet` | lifting / rest (`VKRestBar`) / debrief (3 questions) screens; header "N perc · done / total szett", `VKSetStrip` |
| Rest controls | `session.skipRest()` (`:647`), `session.addRest(30)` (`:650`) | clears / extends `restEndsAt` | rest screen buttons |
| **Minimise** ("pause" in practice) | header `VKCloseButton(chevron.down)` → `onMinimise` → `phase = .hidden` | session **keeps running** in `store.session` (persisted, rest timer is wall-clock `restEndsAt`); tab card shows "FUT" + `progress` + "Folytatom" (`start` → back into player); Live Activity / rest-end notification keep it alive (`WorkoutActivityController`, `ReminderHub.restEnd`; both fed by every `store.update`) | cover slides down |
| Back from lock screen/notification | `router.workoutReady` → `resumeAsked()` (`:1058`) | opens player unless something covers the room (`covered` `:1051`) | – |
| Re-view plan mid-workout | player "…" menu → "Eligazítás" → `onBriefing` → `phase = .briefing` (`running: true`) | – | briefing over player |
| Skip exercise | player menu → `session.skip(id)` + `onSkipped` → `enqueueSkip`; swap → `onSwap` → `store.swapExercise(_:for:forWholeBlock:)` (needs network) | – | sheets |
| **Finish** (3 routes) | all-sets-done `session.step == .finish` → "Lezárom az edzést" (`allDone`, `WorkoutPlayer.swift:~120`), debrief "Mentés · edzés vége", or menu "Befejezem az edzést" → `onFinish()` → `openCeremony()` (`:1162`) | `store.beginClosing()` (`closingSince`, persisted), `closingNotes = ClosingNotes(...)`, `phase = .ceremony`, **`sendFinish()` immediately** (`workoutFinish` outbox item carrying `stars` + `verdict` from `WorkoutResult(session)`; idempotent via `finishSent`) | `.fullScreenCover` `WorkoutCeremony` (2.7 s pass: orb rises/fills, stars, verdict, cards; tap skips; Reduce Motion paints the finished page) |
| Close ceremony | `onDone` → `finishWorkout()` (`:1189`) (or any dismissal: `coverClosed(.ceremony, now:)` → `.finish`) | `closingNotes = nil`, `sendFinish()`, `store.endWorkout()` (stores `FinishedWorkout`, deletes `workout.json`), `phase = .hidden`, `toast = "Edzés lezárva"`; then `store.load(force: true)`, `loadWeek()`, `morning.load(date:)`; later `ritmus.edzesTick` re-reads again (`:320`) | back on the tab: card flips to "megvolt" + "Megnézem a mai eredményt" |
| Result re-view | `actions.result()` → `phase = .result` | `shown == .result && store.finishedToday != nil` | same `WorkoutCeremony(review: true)` |

For motion on the tab itself, observable inputs: `today.kind`, `today.primary` (`start → resume → result`), `today.progress` (nil → 0…1 → nil), `week[i].gym` (`planned → done`), `loads`, `muscles`. Tab-level animation hooks that already exist: `fulPick` wraps the day change in `.smooth(duration: 0.25)`; `NapiMozgasPage` day hop `VKMotion.change`. Delays that exist and must be respected when chaining covers/pages: 450 ms (`afterCover`, custom-start, `MezoKit` close→report), 900 ms DEBUG scroll task, 2.4 s `EdzesFulToast` fade.

## 7. Traps

1. **Do not move the workout covers off `EdzesRoom`.** The player/briefing/ceremony covers, `phase`, `store.session`, `closingNotes`, and outbox wiring are on `EdzesRoom.body`; the Edzés tab stays mounted (TabView keeps it) so a minimised session survives tab switches. A new host that can be torn down loses a running workout.
2. **`phase` vs `shown`** — always bind covers to `shown`; route late cover callbacks through `coverClosed(_:now:)`; during closing nothing may reopen the player.
3. **Three voices for "running / done":** `store.session` (phone), `store.today.value.open/.completed` (server), `brief.day.session.done` (brief). `maKind` + `MaHeroPrimary.resolve` merge them; never derive done/running from one. `doneTitle` handles "Tuesday done on Wednesday"; `pickedDay` is wiped at midnight.
4. **Cover-after-page needs delays** (450 ms) — a cover cannot rise over a page/cover still going down (`afterCover`, custom-start, report). Pages are pushed with `navigationDestination(item:)`; sheets/covers stay free for the shell (boop-ios §9).
5. **Navigation destinations are on `EdzesRoom`'s body and keyed to `NavigationStack` of the shell**: do not wrap `EdzesFulView` in another `NavigationStack`.
6. **`EdzesFulFixtureTab` replaces the whole tab in DEBUG** and uses `EdzesFulModel`'s memberwise init and partial `EdzesFulActions`: any new model field needs a default or a fixture value, else DEBUG fixtures stop compiling. `EdzesFulToday` has defaulted `badge/focus/facts/movement`; `EdzesFulModel` has none.
7. **Tab-level states belong to `NapView`** (fact 3). A skin that bypasses `NapView` loses brief-loading/problem/offline pages, proposal desk and nap sheets.
8. **Week-bound data**: `SportOverview` is a single week, `movementDays` 180 days, calendar `latest` = block end. Past/future outside the loaded week must keep the "Napló mutatja"/"naptárban nézheted" lines, never "Pihenőnap".
9. **Muscle `level` semantics differ by source** (server fatigue now vs week heat vs top) but the field is the same 0…1; `gymShare + sportShare` is 100 or 0/0. `VKMuscleMark` always takes `level: 1` here and encodes the split by `firstShare`.
10. **`EdzesFulMezo.phases` may be empty** (fallback from `store.block`) and `loads.count` should equal `weeks`; use safe indexing (`mezo.phases[safe:]`). The fallback bars are synthetic (0.45…0.95), not real load.
11. **`RutinFeature.enabled`** (UserDefaults, read at render, not observed) changes build-card copy and hides Következik / Éves terv entries.
12. **No pull-to-refresh** exists; if added, call `store.load(force: true)`, `loadWeek()`, `sportStore.load()`, `plan.sportRecovery()` as in `.task`/`edzesTick`.
13. **Hungarian copy is hard-coded** in views and builders; never emoji, never "Mezo" in visible strings. a11y: `dynamicTypeSize(...xxLarge)` on the strip/bars/hero buttons, accessibility-size layouts (1-column grid), per-day sentences, `accessibilityHidden` on decorative art.
14. **`onOpenSeason` in `UjBlokkFlow`** calls `openDestination(.room(RoomEntry(.evad)))`, which the shell answers nil for hidden areas (silent no-op). `SportRoom` is not hidden.
15. **Timers/Live Activity hooks**: every `store.update(session)` fires `ReminderHub.restEnd?.sessionChanged` and `WorkoutLiveActions.activities.sessionChanged`; keep `.onAppear { router?.workoutRoomAppeared() }` / `.onDisappear` (`:189-190`).
16. **Dead/unused** model bits: `ageText` always nil, `openScore` no-op, `EdzesFulSport.Row.detail` not shown, `EdzesFulMuscles` ignores `SportBodyWeek.sportUnknown`, `EdzesFulFact.icon` not drawn by the stock view.
17. **Corrections to the sibling audit**: none material found; one nuance — the Világos "Mezociklus" card reaches the builder through `MezoHomePage`'s own editor cover (`MezoHomePage.swift:151`) *and* `EdzesRoom.page = .builder` after new-block creation (`:222`); `-previewHome edzes` no longer routes the Világos shell (use `-preview shell -vtab edzes`).

## 8. Parity checklist (what Horizont must keep reachable)
Calendar sheet with marks · title + day/date · "Mi van a termemben" (GymSheet) · 7-day strip (letter, number, gym mark ×4, sport dot ×4, today/selected, a11y sentence) · day switching incl. other-day cards · loading / poster (workout, potlás, rest) / card (done, sport, none, unreachable, past, future) · badge · focus · facts · progress + "FUT" · Indítás / Folytatom / Megnézem a mai eredményt · Másik nap(ot csinálok ma) · Mégis a mai napot csinálom · Aznapi mozgás · Mezociklus card (week bars, phases) → MezoHomePage (detail, restart, close, template, report, new block, year) · build card / Rutin wizard · Egyedi edzés (list, start, edit/new builder, delete) · Egyedi sport + sport log sheet · "A heted": Kardió + Izom dials with optimal band / calibrating, sport slide with Részletek (→ Sport room) and Rögzítés · Izmok terhelése (8 groups, body mark, %, gym/sport split, empty state) · full player / briefing / ceremony / result stack untouched. Optional re-exposure decisions: weekly review deck, block load page, rest-end sheet, today's exercise list, working-set count, mission count, "Hol tartasz", cache age.
