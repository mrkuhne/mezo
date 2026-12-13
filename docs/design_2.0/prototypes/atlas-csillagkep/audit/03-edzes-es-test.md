<!-- Recon report (subagent, 2026-12-13, baseline ebdd02570). Read-only inventory; anchors are path:line at the baseline. -->

## Recon report: Edzés and Test tabs (functional inventory)

Paths below are relative to `ios/Boop/` unless they start with `ios/BoopKit/`. The worktree root is `/Users/mrkuhne/Applications/Personal/Mezo/mezo/.claude/worktrees/awesome-cori-aff978`.

**Wiring.** `Shell/VilagosShell.swift:85-100` (`tabPage`) builds the four tabs.
- **Edzés tab** is `edzesTab` (`VilagosShell.swift:127`): `NapView(initialRoom: .mozgas)` with `.environment(\.roomEntry, RoomEntry(.mozgas))` and `.environment(\.edzesVilagos, true)`. `EdzesRoom` then renders `vilagosFace` (`Edzes/EdzesRoom.swift:505`) = `EdzesFulView(model: fulModel, actions: fulActions)`. The room keeps all its covers, sheets and state.
- **Test tab** is `TestTab(onSleep:onWeight:onTestadatok:)` (`Test/TestPage.swift:7`).
- **Back-stack.** Pushes go through `ShellPage` (`.room`, `.score`, `.chat`, `.testadatok(TDLayerStart)`, `.aHeted`), with a per-tab path array.

## 1. EDZÉS

**C. Date and environment**
- The selected day is the room's `@State fulDay: String?` (`EdzesRoom.swift:120`). nil means today; `fulToday` = `EdzesFulBuild.ymd(Date())` (Budapest). `fulPick(date)` sets it.
- Past days use `EdzesFulBuild.otherDay(...)`. Today uses `fulTodayCard` (line 611), which runs the room's `maKind` decision (line 724).
- `EdzesFulView(model: EdzesFulModel, actions: EdzesFulActions)` is a pure view that never fetches. Model and actions are built at `EdzesRoom.swift:565` (`fulModel`) and `:666` (`fulActions`).
- The room's environment: `\.trainClient`, `\.planClient`, `\.serverCache`, `\.workoutFolder`, `\.openDestination`, `\.roomEntry`, `\.closeRoom`, `RitmusEnvironment`, `MorningStore`, `EvadStore`, `RutinHub`, `RitmusRouter`, `SportStore`.
- The room's own state: `store: EdzesStore` (created in `.task`, `EdzesStore.swift`), `mezo: MezociklusokModel`, `weekReview`, `builder: BlockBuilderModel`, `year: YearPlanModel`.
- A new parent must feed `EdzesFulView` with `EdzesFulModel` and `EdzesFulActions` (all closures default to `{}`). It must also keep `EdzesRoom`'s covers and sheets, because they hang off the room.

**A. Sections in on-screen order** (`EdzesFul/EdzesFulView.swift:14`)

1. **Hero** (`EdzesFulHero`, `VKHeroPanel(.terheles)`).
   - `VKCalendarButton` → `actions.calendar` → `.sheet(fulCalendar)` with `VKCalendarSheet(selected:hue:marks:latest:)`. The marks are `fulCalendarMarks` = week done dates ∪ `movementDays` ∪ sport and gym done days. `latest` is the block end date.
   - Title "Edzés", with `dayTitle · dateLine` under it ("Ma/Tegnap/Kedd" + date).
   - A `slider.horizontal.3` button (label "Mi van a termemben") → `openSettings` → `showGym` → `.sheet GymSheet(store:hue:)` (`Edzes/GymSettings.swift:86`).
   - Week strip (`EdzesFulWeekStrip`): 7 Monday-first days (`EdzesFulDay`: letter, number, gym mark, sport mark, isToday, isSelected, accessibility). Gym mark is done / planned / missed / rest; sport is a dot. Tap → `pickDay(date)`.
2. **Today** (`EdzesFulToday`: kind, label, title, line, primary, progress, canPickOtherDay, canTakeToday, badge, focus, facts, movement).
   - `kind` is loading, unreachable, none, rest, sport, workout, potlas, done, past or future.
   - Shown as `EdzesPosterScene` (`EdzesFulScenes.swift:9`) when `showsPoster` is true (rest, or primary != none with workout/potlas). Art is `kaja-edzes-dumbbell`, or `kaja-ikon-sleep` on rest days.
   - Otherwise `EdzesFulTodayCard`; loading shows `VKSkeleton`. If `mezo == nil` and `kind == .none`, no card is shown (the build card stands in).
   - Fields: label, badge ("N. hét · M. nap"), title, focus (muscle words) or line, 3 facts (start time, kb. hossz in minutes, exercise count) from `EdzesFulBuild.facts`, running progress (0-1, "FUT" tag) and `ageText`.
   - Primary button:
     - Indítás/Folytatom → `startOrResume()` (line 1075) → phase `.briefing`, or `.playing` if running.
     - "Megnézem a mai eredményt" → `phase = .result`.
   - Secondary actions:
     - "Másik nap" → `showOtherDays` → `.sheet OtherDaySheet(choices:hue:)`. It picks a block day via `store.pick(id)`.
     - "Aznapi mozgás" → `fulLayer = .movement` → pushed `NapiMozgasPage(date:marks:train:cache:onBack:onPick:)` (`Edzes/NapiMozgas/`). It is shown only when `movement` is true (a logged or watch workout exists that day).
     - "Mégis a mai napot csinálom" → `store.pick(nil)`.
   - States:
     - Rest day: "Pihenőnap" plus the next-session line.
     - Sport day: "Ma sport van" plus `edzesSportDayLine` from the brief.
     - Unreachable: "Most nem érem el".
     - Loading, or nothing planned.
     - Past/future days come from `EdzesFulBuild.otherDay`: past, missed, future, sport or rest.
3. **Mezociklus card** (`EdzesFulMezoCard`).
   - Shows title, split, date text, "N. hét / M" and per-week load bars with phases; the current week is lit and a "Pihenőhét" bar is dashed.
   - Tap → `openMezo` → `mezoFlow.cover = .list` → pushed `MezoHomePage`. From there: `MezoDetailPage`, `MezoReportPage`, `MezoRestartSheet`, `MezoCloseSheet`, `MezoLibrarySheet`, `MezoStatSheet`, delete confirm, and a "save to template" dialog. All of it is presented by `.mezoFlow(...)` (`Edzes/Mezociklus/MezoKit.swift:163`).
   - Data comes from `mezo.groups.running`, falling back to `store.block`.
   - With no mezociklus: `EdzesFulBuildCard`. With `RutinFeature.enabled` it says "Rutin építése" and → `openBuild()` → `rutinLaunch` → `fullScreenCover RutinWizardCover`. Otherwise → `mezoFlow.cover = .list`.
4. **Free cards carousel** (`EdzesFulFreeCards`, `VKSceneCarousel`).
   - "Egyedi edzés" (`kaja-edzes-barbell`) → `fulLayer = .custom` → pushed `EdzesFulCustomLayer` (`EdzesFulLayers.swift`) → `EdzesFulCustomPage`.
   - The custom page loads `plan.customWorkouts()` and has error and offline states.
   - Its "Új" and "edit" actions open `fullScreenCover BlockBuilderPage(model:…source: .custom(id:))`. Its "Indítás" action runs `store.pick(uuid)`, then `phase = .briefing`, and shows a toast if a workout is already running.
   - "Egyedi sport" (`kaja-ikon-ball`) → `fulSportLog` → `.sheet SportLogSheet(tonight:lastRpe:withWhen:true){payload}` (`Sport/SportSheets.swift:12`).
5. **"A heted" carousel** (`EdzesWeekCarousel`, `EdzesFulScenes.swift`). Slides are 2 `EdzesFulLoad` dials plus a sport slide. All three slides are static. Only the sport slide has controls (see below).
   - Load slides (Kardió, Izom): `VKDialRing` with value, optimal band low–high and top. Status is Tanulom / Alacsony / Optimális / Magas.
   - Sport slide: `kaja-ikon-steps`, done/planned count, up to 3 rows (name, when, tick), and `TestActionRow("Részletek"→openSport, "Rögzítés"→logSport)`.
   - `openSport` → `openDestination(.room(RoomEntry(.sport)))` → pushed `SportRoom`. `logSport` → `SportLogSheet`.
   - Source: `EdzesFulBuild.loads(sportStore.schedule.weeksLoad.weeks, weekStart:)`.
6. **"Izmok terhelése"** (`EdzesFulMuscles`).
   - A 2-column grid (1 column at accessibility sizes) of 8 groups: Mell, Hát, Váll, Bicepsz, Tricepsz, Comb, Far, Törzs (`EdzesFulBuild.Group`, line 227).
   - Each group shows a `VKMuscleMark` crop (46pt, gym orange / sport blue split), name, "N % terhelés", and a 10-pill `EdzesFulSegmentBar`.
   - The group rows are not tappable. There is an empty-state line. The legend dots are "terem" and "sport".
   - Data: `fulRecovery` = `plan.sportRecovery()` (`WireSportRecovery`, fatigue now) via `EdzesFulBuild.muscles(recovery:)`. If that fails it falls back to `sportStore.bodyWeek.body` via `muscles(_ body:)`. A sport log re-reads recovery.

**Other states.**
- `EdzesFulModel.ageText` is always nil from the room.
- Pull-to-refresh: none.
- Offline: handled per card ("unreachable", custom page problem text).
- Toasts: `nkToast($toast)`.
- A rest-over notification brings the player up via `router.workoutAsked`.

**B. Reachable flows from the Edzés tab**

| Flow | View | Entry / presentation |
|---|---|---|
| Briefing | `WorkoutBriefing` (`Edzes/WorkoutBriefing.swift:19`) | fullScreenCover, `phase == .briefing` |
| Player | `WorkoutPlayer` (`:34`) | fullScreenCover, `phase == .playing` |
| Ceremony | `WorkoutCeremony` (`:20`), `ClosingNoteSheet` | fullScreenCover; result review uses `review: true` |
| Player internals | `SwapSheet` (`:26`), `ExerciseFinder` (swap/add), `RecordsSheet` (`Edzes/RecordsSheet.swift:7`), `PlayerTechnique`, TechniqueVideo, gym sheet | inside the player |
| Rest-end settings | `RestEndSheet` | `showRestEnd` sheet |
| Gym equipment | `GymSheet` | sheet from the hero button |
| Other day | `OtherDaySheet` | sheet |
| Movement page | `NapiMozgasPage` | pushed (`fulLayer .movement`) |
| Custom workouts | `EdzesFulCustomLayer`, `BlockBuilderPage` | pushed + cover |
| Block builder | `BlockBuilderPage` (`EdzesTerv/BlockBuilderPage.swift:10`) | `page = .builder` push |
| New block | `UjBlokkFlow` (`EdzesTerv/UjBlokk/UjBlokkFlow.swift:11`) | `page = .newBlock` push |
| Week review | `WeekReviewDeck` | `page = .review` push |
| Year plan | `EvesTervPage` | `yearPlan` push |
| Block load | `BlockLoadPage` (`Edzes/EdzesBlokk.swift:27`) | `page = .blockLoad` push |
| Mezociklus pages/sheets | see section 3 above | `.mezoFlow` |
| Rutin wizard | `RutinWizardCover` (`Rutin/RutinHub.swift:72`) | fullScreenCover |
| Sport room | `SportRoom` (`Sport/SportRoom.swift:10`) | pushed room |
| Sport log | `SportLogSheet` | sheet |

- SportRoom has segments Ma / Hét / Napló / Test.
  - Sheets: `SportLogSheet`, `SportSkipSheet`, `SportSlotSheet`, `SportEventSheet`, and `SportNaploSheet` (edit/why).
  - The sport "Test" tab renders `NKBodyMap` (`ios/BoopKit/Sources/BoopDesign/Napkelte/BodyMap.swift`).
- **Reachable only through other code paths:** `EdzesTab.gyakorlatok` and `elozmenyek` are "not live yet" placeholders (`EdzesRoom.swift:1383-1396`), and the Vilagos face never shows them.
- Records show only inside the player (`WorkoutPlayer.swift:1228`) and the ceremony. There is no exercise catalogue page; `ExerciseFinder` is used in swap and in the builder's add/replace flows.
- The old non-Vilagos `ma/blokk` tabs are reachable only with `edzesVilagos=false`.

**D. Non-visual pieces**
- `EdzesFulBuild` (`EdzesFul/EdzesFulBuilder.swift:7`): `week`, `otherDay`, `badge`, `facts`, `focus`, `loads`/`dial`, `muscles`, `dayTitle`, `dateLine`, `ymd`/`date`/`shifted`/`weekDates`.
- Plain value types: `EdzesFulModel`, `EdzesFulDay`, `EdzesFulToday`, `EdzesFulFact`, `EdzesFulMezo`, `EdzesFulLoad`, `EdzesFulMuscle`, `EdzesFulSport` (`EdzesFul/EdzesFulModel.swift`).
- `ios/BoopKit/Sources/BoopCore/Train/`:
  - `PlanClient`, `TrainClient`, `WeekPlanClient`
  - `BlockBuilderModel`, `BlockDraft`, `NewBlockModel`, `Mezociklusok`, `YearPlanModel`
  - `WorkoutSession`, `RecordsSheetModel`, `SwapList`, `OtherDay`, `DayMovement`, `MuscleBands`, `SubMuscles`
  - `GymProfile`, `FinderItem`
- `ios/BoopKit/Sources/BoopCore/Sport/`: `SportScheduleStore`, `SportBodyStore`, `SportJournalStore`, `SportBody*`. `SportStore` has `.week`, `.schedule.weeksLoad`, `.bodyWeek`, `.journal`, `.lastRpe`, `noteLogged`.
- App-side: `EdzesStore` (`Edzes/EdzesStore.swift`: today, block, session, finishedToday, records, catalog, gym, pick(), swapExercise).

**E. Assets and DEBUG**
- The asset catalog folders are `Assets.xcassets/Edzes` (`kaja-edzes-*`: barbell, dumbbell, blocks, bolt, calendar, check, flame, medal, note, play, run, skip, spark, star, swap, timer, trophy) and `Assets.xcassets/Ikon` (`kaja-ikon-*`: sleep, weight, target, ball, steps, load, recovery, body-fat, hrv, heart-rate, etc.).
- Used by Edzés: `kaja-edzes-dumbbell`, `kaja-edzes-barbell`, `kaja-ikon-sleep`, `kaja-ikon-ball`, `kaja-ikon-steps`. There is a separate `Kaja` catalog.
- Exercise photos load remotely (`NKRemoteBanner(BoopConfig.mediaURL(imageStartURL))`). The body figure is vector: `NKBodyMap` / `VKMuscleMark` / `NKBodyPaths` from `BodyGeometry.gen.swift`. It has only `NKBodyView.front` and `.back` (`BodyGeometry.gen.swift:10`) — no male/female variants.
- Profile sex lives in `TDProfile.sex` ("M"/"F") (Testadatok wizard/sheet). It is not used for the figures.
- Hues: `EdzesFulHue.gym` = `VKHue.terheles` and `.sport` = custom blue (`EdzesFulView.swift:5`).
- DEBUG flags:
  - Shell: `-vtab ma|naplo|edzes|test` and `-previewRoom alvas|suly|etel|sport`.
  - `-edzesFul active|none|running|rest|start|plan|custom|calendar` (fixture tab `EdzesFulFixtureTab`, `EdzesFulFixtures.swift`; invented data), with `-edzesFulScroll muscles|bottom`.
  - Room: `-previewEdzesGym`, `-previewEdzesRestEnd`, `-previewOtherDay sheet|pick`, `-previewEdzesSwap`, `-previewEdzesPlayer`, `-previewEdzesBriefing`, `-previewEdzesCeremony estimate|watch|none`, `-previewCeremonyState`, `-edzesTab`, `-previewMezo ...`, `-previewKereso ...`.
  - Sport: `-sportTab Hét|Napló|Test`, `-sportSheet log|skip|slot|slotNew|event|eventNew|edit|why`.
- Tests: `ios/BoopTests/EdzesFulBuilderTests`, `EdzesFulScenesTests`, `EdzesFulWeekPlanTests`.

## 2. TEST (`Test/`)

**C. Data and environment**
- `TestTab` (`Test/TestPage.swift:7`) reads `TestadatokStore?`, `VitalsStore?`, `SulyStore?`, `RitmusEnvironment`, `MorningStore`, `HealthLink`, `RutinHub`, `\.openPick`, `scenePhase`.
- Selected date: `@State pastDay: String?` (nil = today) plus `pastBrief`. `pick(date)` is set from the calendar or the strip, and fetches `morning.brief(for:)`. Today or later returns to the live page.
- `state` = `testState(bodyInputs(vitals:suly:brief:today:past:), load: testLoad(vitals), brief:today:sulyProblem:sulyAge:)` (`Test/TestData.swift`).
- Reads happen on appear and on foreground return; `weightTick` forces a Súly reload.
- Initialiser: `TestPage(state:onCalendar:dateLine:week:onPickDay:onWeek:onSleep:onSleepLog:onWeight:onWeightLog:onConnect:testadatok:showNudge:onTestadatok:onWizard:onNudgeStart:onNudgeLater:)` (`TestPage.swift:124`). `week` is `[NaploWeekDay]` from `TestWeek.days(today:selected:weighIns:)`.

**A. Sections in on-screen order**

1. **Hero** (`VKHeroPanel(tone: state.hero.tone)`).
   - `VKCalendarButton` → sheet `VKCalendarSheet(…hue:.regeneracio, latest: Date())`.
   - "Test" plus `dateLine`.
   - `NaploWeekStrip(days:onPick:onWeek:hue:markWords:)`: weigh-in marks from `suly.snapshot.logs`, and week prev/next via `NaploWeek.shift`.
2. **`TestSceneCarousel`** (`Test/TestScenes.swift`): three full-bleed tiles, 450pt high, each with a `vkZoomSource`. The tile art is in the Ikon asset folder.
   - **Alvás** (`kaja-ikon-sleep`).
     - Content: "tegnap éjjel" big "7 ó 12 p", times "23:10 – 06:22", status, "N pont", and `TestNightBars` for 14 nights with the usual-range band and gaps as dotted stubs.
     - Taps: tile and "Részletek" → `onSleep` → pushes `.room(RoomEntry(.alvas))` → `AlvasRoom` (`Nap/AlvasRoom.swift`). "Rögzítés" → `openPick(.quick(.sleep))`.
     - AlvasRoom: segments Ma / Hét / Előzmények, a `ScoreInfoSheet`, and the `DetailSheet` family (`Nap/SleepSheet`, `PulseSheet`, `DetailSheet.swift`).
   - **Súly** (`kaja-ikon-weight`).
     - Content: goal line ("Cél: 78 kg · fogyás"), trend kg, pace with arrow and verdict colour, "Ma mérve: x kg" plus delta to the trend, "Még x kg a célig" or "Elérted a célt", and an offline note.
     - Taps: tile and "Részletek" → pushes `.room(RoomEntry(.suly))` → `SulyRoom` (`Suly/SulyRoom.swift`). "Mérés" → `openPick(.quick(.weight))`.
     - SulyRoom: segments Ma / Test / Napló, a `VKDialRing` pace score, an info sheet, and "plus" → quick weight. The Test segment (`SulyTabs.swift:166`) shows testzsír %, izomtömeg kg, BMI, and the Feelfit note.
   - **Testadatok és célok** (`kaja-ikon-target`).
     - Content: "Napi alap kcal", a goal pill (`TDGoalSummary`), a source line ("Tanult alap · mai keret"), and a `TDSpark` of the `appliedBaseKcal` history.
     - The footnote: "Még nincs célod · alvásigény · N adat hiányzik".
     - Taps: tile → `onTestadatok` → pushes `.testadatok(.page)` → `TestadatokRoot` → `TestadatokPage`. The bottom button reads "Megnyitom" or, with missing data, "Kitöltöm lépésről lépésre" → `wizard` fullScreenCover (`RutinWizardCover` when Rutin is on, else `TDWizard`).
     - States: loading shows a bone; no data shows an intro line.
     - TestadatokPage (`Testadatok/TestadatokPage.swift:85`) holds goal, learned, body, sleep and kaja cards, a `TDSheet` editor, "Mérés rögzítése", "Átveszem" (body fat from Health), and a link to `HetiTanulasPage` (pushed).
3. **Egészségfigyelő summary card**.
   - Contents: headline, sentence, `VKDialRing` "normál" n/checked, red chips for off values, and a "Kapcsold össze" button.
   - The button → `connecting` → `.connectCover(link)`.
   - States: loading skeleton; no Health permission; learning; "no fresh measurement".
4. **Nudge card** `TDNudgeCard` ("Beállítom" → wizard, or later); once per user (`TDNudge.key`).
5. **Metric carousels** (`TestGroupCarousel` of `VKTrendCard`). Cards are NOT tappable (no navigation); each shows icon, title ("· 30 nap" / "· 90 nap"), value, unit, status, sparkline `series: [Double?]`, usual `band` and hue. A group with nothing measured shows one empty line.
   - Testösszetétel: Testzsír %, Izomtömeg kg.
   - Szív és légzés: Nyugalmi pulzus /perc, HRV ms, Légzésszám /perc, Véroxigén %.
   - Erőnlét és hőmérséklet: Csuklóhőmérséklet °C (± against a median), VO₂max ml/kg/perc.
   - Status texts (`TestStatus`): Normál tartomány, A szokásosnál jobb, Magasabb/Alacsonyabb a szokásosnál, Még tanulom · n/need nap, "N napja mérve", Nincs mérés.

**B. Flows.** Alvás room and its detail sheets, Súly room, quick sleep and weight entry (`openPick(.quick(...))`, a global capture sheet), the Testadatok page, wizard and Heti tanulás, `VKCalendarSheet`, and the Health connect cover.
- **Not found in this tab:** "Forma", circumference measurements, and a body-map page. The body map exists only in the Sport room's Test tab (`SportTest`) and as muscle marks.

**D. Pure pieces**
- `ios/BoopKit/Sources/BoopCore/Vitals/Body.swift` and `Vitals.swift`: `SleepReading`, `VitalReading`, `SparseReading`, `WeightReading`, `BodySummary`, `bodySummaryText`, `VitalKind`/`SparseKind`.
- `VitalsStore` (`readings(on:)`, `nights`, `vo2`, `today`, `loaded`, `unavailable`), `SulyStore` (`snapshot`, `score`, `head`, `bmi`, `ageText`, `load`), `TestadatokStore`/`TestadatokLogic`.
- App-side pure: `TestState`/`TestState.preview`, `bodyInputs`, `testState`, `sulyAsOf`, `testBodyScene` (`TestScenesModel.swift`), and `TestWeek`.
- Previews: `-previewTest default|off|empty|nohealth`, `-testDay yyyy-MM-dd`, `-testCalendar YES`, `-testScroll sleep|weight|comp|heart|other`, `-previewTestadatok page|wizard|het|macard|empty|nudge`, `-tdStep N`, `-tdOpen page`, `-previewVitals none`, `-previewRoom alvas|suly`, `-sulyTab Test|Napló`, `-previewRoomTab`.
- Tests: `ios/BoopTests/TestTabTests`.

## Traps and staleness
- **`ios/Rpg`, `RpgKit`, `RpgLive` and `RpgTests` exist beside `Boop`** and contain copies of `Edzes`, `EdzesTerv`, etc. (`Rpg/Edzes/EdzesRoom.swift`). I did not audit it, but it is a separate target. Edit only `ios/Boop` and `ios/BoopKit`.
- Several Vilagos views are called from places other than the tab body:
  - Both the Edzés tab and `RoomEntry(.mozgas)` rooms use `EdzesRoom`. The Vilagos face is chosen by the `edzesVilagos` environment flag. A non-flagged use gets the old `NKAreaPage` (reskin both, or only flagged).
  - The Test scenes' zoom ids (`vkZoomSource(ShellPage…)`) pair with the pushed pages' `.vkZoomPage`.
  - `TestActionRow` is defined in `TestPage.swift` but is also used by the Edzés sport slide.
- The iOS tab bar and its bottom accessory are system-provided and not part of the pages. The tab content needs ~170pt bottom padding.
- **Staleness in `docs/features/boop-ios.md`:**
  - The S4 entry (line 175) lists `EdzesFulLayer` as `.start/.plan/.custom`, "Heti terv", `EdzesFulPlanLayer`, `EdzesFulStartPage`, `EdzesFulGymTimesSheet`, `EdzesFulCustomEditor` and `EdzesFulCatalogPicker`. The code has only `.custom` and `.movement`, and the Heti terv page was cut in `mezo-r36n9.368`. Custom edit now goes through `BlockBuilderPage(source: .custom)`.
  - The docs say the Test tab has `TestWeightCard`; the code uses `TestSceneCarousel` tiles (`.342`).
  - Docs mention a "Forma room" which is not in `Boop/`.
  - The Rutin-on text about Edzés Indítás/Lezárás being removed is partly reflected only in the build card strings.
- Edzés "Gyakorlatok" and "Előzmények" (exercise catalogue, history) have no live page, despite the CLAUDE-level mention of a catalogue. Don't plan on them as sub-pages.
- `Todo/gate:` regenerate `docs/CODEMAP.md` (`node scripts/gen-codemap.mjs`) if files are added or moved.
