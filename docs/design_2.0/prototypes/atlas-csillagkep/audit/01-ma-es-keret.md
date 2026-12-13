<!-- Recon report (subagent, 2026-12-13, baseline ebdd02570). Read-only inventory; anchors are path:line at the baseline. -->

## Recon report: Ma page + app shell (iOS), read-only. Paths below are relative to `ios/Boop` unless noted.

### Affected features
CODEMAP `boop` (boop-ios.md; also dayclose, wearable, capacity). The terrain is SwiftUI only, in `ios/Boop/Ma`, `ios/Boop/Shell`, `ios/Boop/Capture` and `ios/BoopKit/Sources/BoopDesign/Vilagos` (VK* kit).

### A. Ma page (`Ma/MaPage.swift`)
Ma is a `ScrollView` holding `hero`, then `sections` in the order set by `maSections()` (`Ma/MaSections.swift:10`). Today is `isToday = pastDay == nil`.

**Hero** (`MaPage.swift:141`)
- Date title `maHeadDate(pastDay ?? Date())`, formatted like "Dec. 7., Hétfő" (`MaPage.swift:167`).
- `VKCalendarButton` at top-left opens `VKCalendarSheet` (`MaPage.swift:119`, `.vkSheetStyle()`). Picking a day calls `pick()` (`MaPage.swift:192`).
- "Vissza a mai napra" capsule, shown only when `pastDay != nil`.
- Person icon "Fiók" calls the `\.openAccount` environment closure, which presents `AccountSheet`.
- Three `MaDialScore` rings (`MaPage.swift:365`) fed by `dailyScores(brief)` (BoopCore):
  - Terhelés, Regeneráció, Alvás.
  - Each is a `VKDialRing` with percent, band (the Terhelés target band on the rim), `over`, and a caption.
  - Tapping one calls `onScore(kind)`, which pushes `ShellPage.score(kind)`, i.e. `ScoreDetailPage`. The rings are `.disabled` on a past day.
- Backdrop is `VKHeroPanel(tone: brief == nil ? .nodata : .ma)`.

**Section list.** On a past day only problem, boop, napCarousel and timeline can appear.

| # | Section | Condition | Data source and content | Taps |
|---|---|---|---|---|
| 1 | `.problem` (`problemCard`) | `problemNote != nil` (`MaPage.swift:293`) | `morning.problem`. Today: "Nem frissült — nincs net." / "Nem frissült." / "Nincs net — amint visszajön, betöltöm a napot." / "Most nem érem el Boopot." Past day: "Ezt a napot most nem érem el." when `pastFailed`. | "Újra" reloads: `pick(day)` on a past day, otherwise `morning.load(date:)` |
| 2 | `.boop` (`MaBoopScene`, `MaScenes.swift:9`) | `brief != nil` | Headline from `maiCopy(brief,.forma).headline` (fallback "Boop üzenete"). Text is the joined `brief.brief[].text` (fallback "Még gyűjtöm a mai képet."). Time from `maClock(brief.generatedAt)`. | Scene calls `onChat` and pushes `ShellPage.chat` (`BoopTabView`). Row "Boop a tegnapodról" (today only, when `dayReviews.review(for: yesterday)` exists) opens sheet `NapErtekelesSheet` `[.large]`; its "ask" button closes the sheet and opens the chat. |
| 3 | `.tanulas` | today only; `aHeted.cardOpen` or `testadatok.card != nil` | `AHetedMaScene` (`AHetedStore`) takes priority over `MaTanulasScene` (`TestadatokStore.card`: kcal old to new with strikethrough). | Open pushes `.aHeted` or `.testadatok(.het)`. "Rendben" calls `testadatok.dismissCard()`. Scale and opacity transition, opacity only under reduce-motion. |
| 4 | `.napCarousel` (`MaNapCarousel.swift:6`, "A mai napod") | `brief != nil` | `VKSceneCarousel` of height 300. Today shows kaja, sport, health. Past day shows kaja and sport only. | See below |
| 5 | `.szokasok` | today, `SzokasokFeature.enabled`, `szokasok.snapshot != nil` | `SzokasokMaCard(store: HabitStore)` | Room: `szokasokRoom` sets `navigationDestination` to `SzokasokRoom`. Wizard: `fullScreenCover` `SzokasVarazslo`. Log: `onRoom`. Also `RitmusRouter.shared.szokasokChain` can open the room. |
| 6 | Rutin | today, `RutinFeature.enabled`, `rutinState != nil` (`RutinCardState.of(season, week, saved, today)`) | `.rutinScene` (`MaRutinScene`, uses `evadStore.overview`; weight, target, `MaWeightSpark`) when state is `.active`; otherwise `.rutinCard` (`RutinMaCard`). | `.planned`/`.active` push `RutinPage` (`rutinZoom` "rutin-card" or "rutin-scene"). Other states open `fullScreenCover` `RutinWizardCover` via `rutin.startLaunch()`. |
| 7 | `.szakertok` | today and `szakertok.rowAvailable` | `SzakertokRow(store: SzakertokStore)` | (not opened) |
| 8 | `.timeline` (`MaTimeline`, `MaCards.swift:25`, "Idővonal") | `brief != nil` | `dayTimeline(brief)` into `VKTimelineItem` (time, title, detail, kind, planned, kcal and protein macros for meals, Alvás score on the sleep entry). Empty text: "Ma még nem történt semmi." | Not tappable. |

**Kaja slide** (`MaNapCarousel.swift:62`)
- Shows `brief.day.kcalSoFar` / `kcalTarget` kcal, and P/C/F bars. The `points` pill ("N pont") shows when today's `kaja.score` exists (`KajaDay`, from `food.kajaDay(on:week:false)`).
- Tap calls `onRoom(RoomEntry(.fuel))`, pushing `ShellPage.room` to `KajaRoot`.

**Sport slide** (`MaNapCarousel.swift:118`)
- Shows the session or the first sport entry, a time pill, details, a "Indítás" button (only when today and not done), a "kész" state, and "N lépés" against `stepsGoal`.
- Tap calls `onTab(.edzes)`.

**Egészség slide** (`MaNapCarousel.swift:203`)
- Shows a `VKDialRing` "normal/checked" and a headline and sub from `maHealthSummary(bodyInputs(vitals, suly.snapshot, brief, today))`.
- The gap states are loading (skeleton), unavailable, noMeasurement and learning(have).
- Tap calls `onTab(.test)`.
- It reads `SulyStore.load()` 2 s after appearing (`.task`).
- `vitals` is passed only when today.

**Loading, empty, error and offline**
- `waiting = brief == nil && (holdLoading || morning.loading || past load in flight)`. It shows `MaPlaceholderCards` and bones in the ring captions.
- No brief, not waiting, today, no problem: `emptyCard(napEmptyState(link))` with `napCopy` title, sentence and action. `.notConnected` opens `connectCover` (`connecting`); `.offline`/`.syncFailed` call `link.syncNow()`.
- Offline text is in `problemNote`.

**Past day** (`pastDay`, `pastBrief`, `pastFailed`, all `@State` inside MaPage)
- `pick(day)` calls `morning.brief(for: ymd)` and discards a stale result if the picked day changed. Picking today clears `pastDay`.
- Rings are disabled. The Kaja points pill and the Egészség slide are hidden. Tanulás, Szokások, Rutin and Szakértők are hidden. The yesterday row is hidden.
- The store's `morning.brief` is never replaced.

**Other MaPage behaviour**
- On scene-active it reloads vitals, food, testadatok, aHeted, szakertok, szokasok and `dayReviews.yesterday`.
- Bottom padding is 170 for the bars.
- The hero title carries the `.isHeader` trait.
- DEBUG: `-maScroll mid|bottom` (scrolls to ids "mid" and "bottom"), `-maCalendar YES`.
- Zoom sources (`vkZoomSource`) used on Ma: `ShellPage.score(kind)`, `"rutin-card"`, `"rutin-scene"`, `.aHeted`, `.testadatok(.het)`, `.room(fuel)`. A new skin must keep them or the zoom transitions break.

**Environment objects MaPage reads** (all optional types):
- `AHetedStore`, `MorningStore`, `VitalsStore`, `RitmusEnvironment`, `HealthLink`, `TestadatokStore`, `DayReviewStore`, `RutinHub`, `EvadStore`, `SzakertokStore`, `HabitStore`.
- Keys: `\.foodClient`, `\.openAccount`, `\.scenePhase`, `\.accessibilityReduceMotion`.
- It also creates a local `@State EtelStore`.
- The health slide additionally reads `SulyStore`.

### B. Shell
- **Chain.** `BoopApp` calls `RootView().vkAppearanceRoot()` (`BoopApp.swift:51`). `RootView.shell` switches on `session.state` (`RootView.swift:90`): `.ready` gives `ShellView(me:)`, which gives `VilagosShell()` (`ShellView.swift:137`). The ring home `KezdolapView` is unreferenced.
- **Tabs** (`VilagosShell.swift`). `VKTab` (`BoopKit/.../Vilagos/VKChrome.swift:4`): ma, naplo, edzes, test, with titles and SF symbols.
  - Selection is `@SceneStorage("vtab") tabRaw`, held by `VilagosShell` only. `select(t)` writes it.
  - Structure is a native `TabView(selection: ShellTab)`; each tab is a `Tab` holding its own `NavigationStack(path: $paths[t])` over `tabPage(t)`. A fifth `Tab("Rögzítés", value: .plus)` is a `.prominent` (iOS 27) or `.search` (iOS 26) role; selecting it calls `openCapture()` and never switches tab.
  - Tab pages: `MaPage`, `NaploPage`, `NapView(initialRoom:.mozgas)` (Edzés; DEBUG `EdzesFulFixtureTab`), `TestTab`.
- **Selected date: not shared.** Each page keeps its own state.
  - Ma: `pastDay`.
  - Napló: its own `calendarOpen` and day state (`NaploPage.swift:90,181`).
  - Test: `pastDay` (`TestPage.swift:74`).
  - Kaja: `store.date` (`KajaPage.swift:176`).
  - Edzés: `MezoHomePage.swift:179` uses a local `picked`.
  - A new skin that wants a shared date must introduce one.
- **Date components** (BoopKit `Vilagos/`):
  - `VKCalendarButton(action:)`, `VKCalendarSheet(selected:hue:marks:latest:onPick:)` (`VKCalendar.swift`).
  - `VKWeekStrip(days:[VKWeekDay], hue:, onPick:(String)->Void)` (`VKWeekStrip.swift:43`), used only in Kaja (`KajaPage.swift:550`) and `MezoHomePage.swift:179`.
  - `vkPageBar(onBack:trailing:)` (`VKPage.swift:73`) is the pushed pages' header. `VKHeroPanel` (`VKHero.swift:67`) is Ma's hero backdrop.
- **Bar collapse. There is no preference key and no custom bar.** It is the system `TabView`:
  - `.tabBarMinimizeBehavior(.onScrollDown)` folds the tabs into the active icon (`VilagosShell.swift:62`).
  - `.tabViewBottomAccessory { AskBoopAccessory }` is the "Kérdezd Boopot" row.
  - `AskBoopAccessory` (`:253`) reads `\.tabViewBottomAccessoryPlacement`: `.inline` is the folded middle field (22 pt dot, no mic); otherwise a full-width row with a 26 pt `VKBoopDot` and a decorative `mic` icon.
  - The whole accessory is one Button calling `open(.chat)`, which pushes `ShellPage.chat` (`BoopTabView`). The mic has no separate action.
  - `askBoopAccessory(shown:)` (`:242`) disables it on iOS 26.1+ while the tab has a pushed page (`paths[tab].isEmpty`).
  - Tint is `VK.ink`. `BarFloor` (`:281`) is a gradient and glow overlay on each tab page, `allowsHitTesting(false)`.
  - Any replacement bar must reproduce the scroll-driven minimize on its own, because there is nothing to hook into.
  - Pushed pages use `.vkPage()` (`VKTransition.swift:39`), which hides the nav bar and the tab bar (`toolbarVisibility(.hidden, for: .tabBar)`) and adds `VKSwipeBack`.
- **"+" capture.**
  - `ShellView.capturing` plus an `.overlay` `CapturePanel` (`Capture/CaptureSheet.swift:211`): a layer, not a sheet, over the whole shell. Its `.padding(.bottom, 92)` is tuned to the current bar.
  - Opened via `\.openCapture`, the tab's "+" (rooms use `VKFloatingPlus(raised:)`), or DEBUG `-previewOpen capture`.
  - Options, with hidden ones filtered by `HiddenAreas.isHidden`:
    - Meal chips (`foodChips`): Fotó, Szöveg, Vonalkód, Ital. Recept and Kamra are hidden.
    - Doors: Víz, Kiegészítők, Edzés indítása (area mozgás), Sport, Súly, Check-in (cover), Napló, Alvás. Kiadás and Emlékeztető are hidden.
  - `CapturePick` cases: `.cover`, `.meal`, `.penzExpense`, `.quick(QuickLog)`, `.area`, `.reminder`. `handle(pick, afterSheet:)` (`ShellView.swift:64`) routes each pick to a sheet, a cover or a router push.
  - The shell owns these presentations: meal composer sheet, `quick` sheets, `PenzCaptureSheet`, `AccountSheet`, `RitmusCover` covers (checkin, este), Emlékeztetők cover and sheet, weekly review cover. Also toast and `mealMoment`.
- **Navigation.**
  - Per-tab `NavigationStack` with `[ShellPage]` (`VilagosShell.swift:227`): `.room(RoomEntry)`, `.score`, `.chat`, `.testadatok`, `.aHeted`.
  - Pages push through callbacks (`onScore`, `onRoom`, `onChat`, `onHeti`, `onHeted`, `onTab`). Outside callers use `RitmusRouter` (`go`, `open`, `openReminders`, `takeDestination`) and `BoopDestination` (`.home`, `.nap`, `.room`, `.chat`; `Shell/BoopDestination.swift`) via `\.openDestination`.
  - `shellPlace(for:)` maps a destination to `ShellPlace`, nil if hidden.
  - Going to a tab clears every path. Pushing the same page twice in a row is ignored. Zoom transitions use `vkZoomScope(zoom)`.
- **Look switch.**
  - `VKAppearance` (`BoopKit/.../Vilagos/VKAppearance.swift`): `dark` / `light` / `system`, `@AppStorage("boop.appearance")`, default `.dark`. There is no "Eredeti" look and no `ReviewSwitch` look toggle: `ReviewSwitch` only has `holdLoading`.
  - Light or dark is chosen in `AppearanceCard` (Shell/AppearanceCard.swift, in `AccountSheet`) and applied by `.vkAppearanceRoot()`. Sheets and covers re-pin it with `.vkScheme()`.
  - Launch: `-boop.appearance light|dark|system`.
  - The minimal place for an experimental skin switch is `ShellView.swift:137`, where `VilagosShell()` is created. Branch on a new `@AppStorage` key or a DEBUG `UserDefaults` flag there, or inside `VilagosShell.tabPage` / `MaPage.body`. The `VK.*` tokens (`VKTokens.swift`) are the colour source.

### C. Preview/run
- **Full shell on fake data, no network:** `xcrun simctl launch --terminate-running-process <sim> io.mrkuhne.boop -preview shell [flags]`. This option is needed or `-previewHome` is ignored.
  - Without it, an old screen can be shot (boop-ios.md §9 Étel trap 3).
- **Where it is wired.** `BoopApp.swift:58` calls `session.debugPreview("shell")`. `RootView.swift:181-236` builds every store on `PreviewTransport` plus per-feature fixtures: `PenzPreview`, `LevelPreview`, `EvadPreviewFixtures`, `SulyPreview`, `SzokasokPreview`, `SportPreview`, `KapacitasPreview`, `PreviewVitalsReader` (`Ma/PreviewVitalsReader.swift`), and `AHetedPreview`. `AHetedPreview` is built only if `-previewAHeted` is set.
- **Debug-only root replacements** (`RootView.swift:49-80`), each keyed on a flag: `-previewTudas`, `-previewRutin`, `-previewKit YES`, `-previewNapiMozgas`, `-previewEvesTerv`, `-previewKapacitas`, `-previewKereso`, `-previewMezo`, `-previewEgyedi`, `-previewBlokk`.
- **Build.**
  - `cd ios && xcodebuild -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app build`.
  - The README only documents the `test` variant of this command; the plain `build` form is my adaptation.
  - Bundle id `io.mrkuhne.boop`. The only scheme is `Boop` (`Boop.xcodeproj/xcshareddata/xcschemes/Boop.xcscheme`). BoopKit is tested with `-scheme BoopKit-Package`.
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- **Flags for the tabs:**
  - Tab and push: `-vtab ma|naplo|edzes|test` (`VilagosShell.swift:200`), `-previewScore terheles|regeneracio|alvas`, `-previewLayer chat`, `-previewRoom alvas|suly|etel|sport` with `-previewRoomSub`, `-previewAHeted page|reward|empty|offline|card|naplo`, `-previewTestadatok page|wizard|het|macard|empty|nudge`.
  - Sheets: `-previewOpen capture|account|meal|drink|barcode|mealText|megvolt|naploDay|penzCapture|water|supplements|sport|weight|sleep|journal|checkin|checkinDone|este|esteDone|review|reminderNew`; `-previewMealMoment ot|ketto|foto`.
  - Ma: `-maScroll mid|bottom`, `-maCalendar YES`, `-holdLoading YES`, `-previewEmpty YES`, `-previewEvening`, `-previewRecovery`, `-previewLearning`, `-previewOffline`, `-previewCapacity`, `-previewMaReminders YES`, `-szokasokEnabled NO`.
  - Scroll and appearance: `-previewScroll N` (sets the `nkInitialScrollY` environment), `-boop.appearance`.
  - Edzés: `-previewEdzes*`.
  - Kaja: `-etelDay over|empty|error|deletefail|photo|pair`, `-etelTab`, `-etelSheet`.
  - Sizing: `-previewPhase`, `-previewStep`.
- **Doc/code drift to be aware of.**
  - boop-ios.md's flag table still lists `-previewTab`, `-previewOrb`, `-previewHome nap` and `-previewDrill` as working. The README row says `-previewTab` and `-previewSwitch` were removed.
  - Many of the older flags (`-previewHome`, `-previewOrb`, `-previewDrill`) belong to the unreferenced ring home. Only `-vtab`, `-previewScore`, `-previewRoom`, `-previewOpen` and the Ma flags apply to `VilagosShell`. Treat `-previewHome` as unreliable for the 4-tab shell.
  - The CODEMAP freshness gate was not run.

### D. Injected environment (the shell level, `RootView.swift:103-126`)
- `HealthLink`, `MorningStore`, `RitmusEnvironment`, `PenzStore`, `LevelStore`, `EvadStore`, `SulyStore`, `TestadatokStore`, `RutinHub`, `DayReviewStore`, `TudasStore`, `AHetedStore`, `SzakertokStore`, `HabitStore`, `LearningPauseStore`, `SportStore`, `KapacitasStore`, `VitalsStore`.
- Keys: `\.foodClient`, `\.trainClient`, `\.planClient`, `\.serverCache`, `\.workoutFolder`, `\.kapacitasClient`.
- ShellView adds `RitmusRouter` (via `.environment(router)`), `\.openAccount`, `\.openDestination`, `\.openMeal`, `\.openCapture`, `\.openPick`, `\.vkScheme` (via `vkAppearanceRoot`), and `\.nkInitialScrollY` (DEBUG).
- Also `\.setRoomOpen`, `\.roomEntry`, `\.closeRoom`, `\.edzesVilagos`, `\.nkFloatingPlus`.
- Optional-typed environment objects are nil while signed out or loading, so every page guards on them.

### E. Traps
- **Presentations must be attached at page level.** Rooms and score pages are pushed onto the tab stack and never presented, so that the shell's sheets and covers stay free (boop-ios.md §9, around L2015; `VilagosShell.swift` header). The shell sequences the "+" panel, sheets and covers: only one at a time, a pick waits for the previous one via `openCoverAfterSheet` and the `*AfterCapture` states. A new bar must call `openCapture()` and not present its own sheet.
- **`confirmationDialog` inside scroll content did not present** (§9 L2006), nor did reading `scenePhase` on `RootView` (L2016): the page reads the flag in its body.
- **`.refreshable` leaks into every sheet below it** (§9 L1976). Apply it to the page itself, before the sheet chain.
- **`.geometryGroup()` before `.blur`** on meal and recipe pages (L1962) must stay.
- **Ten `async let`s abort the app** on Xcode 26.3 (L1977).
- **A DragGesture on a card swallowed vertical scroll** (L2054). A horizontal pan must use `UIGestureRecognizerRepresentable`.
- **Sheet looks.** Sheets pin the look with `.vkScheme()` / `vkSheetStyle()`; a presentation given `nil` does not reliably follow the phone. Étel sheets need `.environment(\.nkRoomLook, ...)`.
- **Tab bar.** `.vkPage()` hides the system tab bar on pushed pages; the accessory is switched off with `shown:`. An accessory left on after a push did not come back after the pop (mezo-r36n9.367).
- **Zoom IDs.** The `vkZoomSource` ids must match the `vkZoomPage(p)` ids.
- **Scroll performance.** Ma's `.padding(.bottom, 170)` leaves room for the bars. `Task.sleep` 2 s defers `suly.load()`; launch work is kept light. The carousel is a fixed 300 pt.
- **Accessibility.** The Ma header caps Dynamic Type at `.accessibility2`, the rings and the account button at `.xxLarge`, and reduce-motion swaps scale for opacity.
- **Rules.** No emoji, no "Mezo" in visible strings, and Hungarian copy.
- **Gates for iOS changes.** `xcodebuild test` for Boop and BoopKit; `node scripts/gen-codemap.mjs` and `node scripts/lint-docs.mjs`; docs `docs/features/boop-ios.md`.

### Key files (absolute root: /Users/mrkuhne/Applications/Personal/Mezo/mezo/.claude/worktrees/awesome-cori-aff978/ios)
- `Boop/Ma/MaPage.swift`
- `Boop/Ma/MaSections.swift`
- `Boop/Ma/MaNapCarousel.swift`
- `Boop/Ma/MaScenes.swift`
- `Boop/Ma/MaCards.swift`
- `Boop/Shell/VilagosShell.swift`
- `Boop/Shell/ShellView.swift`
- `Boop/Shell/BoopDestination.swift`
- `Boop/Shell/AppearanceCard.swift`
- `Boop/RootView.swift`
- `Boop/BoopApp.swift`
- `Boop/Capture/CaptureSheet.swift`
- `BoopKit/Sources/BoopDesign/Vilagos/` (VKChrome, VKAppearance, VKCalendar, VKWeekStrip, VKPage, VKTransition, VKHero, VKSheet)

### Staleness flags
- The ShellView file header (`ShellView.swift:14`) still describes the barless ring home, while the body renders `VilagosShell`.
- The `CapturePanel` doc says "above the bottom bar and its +" yet pads a fixed 92 pt.
- The feature doc's `-previewHome` table is stale (see C).
