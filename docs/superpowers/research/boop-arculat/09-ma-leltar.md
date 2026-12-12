# 9. A Ma képernyő leltára — a megfelelőségi lista alapja

> Technikai melléklet a Living Atlas munkához (2026-12-12). A valódi alkalmazás Ma képernyőjének minden blokkja,
> gombja, lapozósora, ikonja és mozgása, a kód alapján felmérve (nem futtatva). Ebből készül az „előtte–utána”
> megfelelőségi lista. A hivatkozások az `ios/` mappához képest értendők.

## A leltár (angolul, kódhivatkozásokkal)

Paths are relative to the worktree's `ios/`. Kit files are in `BoopKit/Sources/BoopDesign/Vilagos/`. I did not run the app or any tests.

### A. Page composition, top to bottom

Shell host: `Boop/Shell/VilagosShell.swift:83` builds `MaPage` inside a `NavigationStack` with `.toolbar(.hidden, for: .navigationBar)` and a `BarFloor` overlay (:48, :279). `MaPage` (`Boop/Ma/MaPage.swift:9`) is a `ScrollView` > `VStack(VK.gap)` (:57-74), background `VK.ground`, bottom padding 170 (:73).

1. **Hero panel** (`MaPage.hero`, :141). It is always shown.
 - Backdrop: `VKHeroPanel(tone: .ma | .nodata)` (:158), `.nodata` while there is no brief.
 - Header row (:161):
   - `VKCalendarButton` (calendar glyph, a11y "Naptár").
   - Date text from `maHeadDate` (:401), for example "Dec. 12., Szombat".
   - Account button, the SF Symbol `person.crop.circle` in a `.glassEffect` circle, a11y "Fiók" (:179).
   - Only on a past day: a "Vissza a mai napra" capsule button (:171).
 - Three score dials: `ForEach(dailyScores(brief))` renders `MaDialScore` (:365), which uses `VKDialRing`, `VKBone` and `vkShimmer`. Each has the score name (`ring.kind.title`) and `ring.caption` under it.
   - The three kinds are Terhelés, Regeneráció and Alvás (`dialHue` :346).
   - The ring is `.nodata` when `percent == nil`; `VKBone` replaces the caption while `waiting`.
2. **Loading skeleton**: `MaPlaceholderCards` (`MaCards.swift:64`), shown while `waiting` (:63).
 - It uses `VKSkeleton`, `VKSkeletonCard`, `VKBone` and `vkShimmer`.
 - `-holdLoading YES` keeps it on screen.
3. **Sections** come from `maSections(...)` (`MaSections.swift:10`), which fixes the order. `MaPage.section` (:225) renders each case. The order is: problem, boop, tanulas, napCarousel, szokasok, rutinScene or rutinCard, szakertok, timeline.
 - **`.problem` — `problemCard`** (:325). Conditional on `problemNote != nil`: offline, a failed refresh, or a past day that cannot be reached.
   - Built from `VKCard` with the SF Symbol `wifi.exclamationmark`.
   - Text examples: "Nem frissült — nincs net.", "Most nem érem el Boopot.".
   - Button: "Újra".
 - **`.boop` — `MaBoopScene`** (`MaScenes.swift:9`), built in `MaPage.boopScene` (:273). Needs a brief. It is a full-width scene (`.padding(.horizontal, -16)`).
   - Content: `VKBoopFace(64)`, the "BOOP" caption, "ma HH:mm", the serif largeTitle headline (fallback "Boop üzenete"), the body text (max 5 lines, fallback "Még gyűjtöm a mai képet."), and a "Beszéljük meg →" capsule.
   - Background: a `VK.terheles` gradient band with a blurred circle and `vkSceneFade`.
   - Optional `VKBoopCardRow` "Boop a tegnapodról" (title, preview subtitle, chevron.right) under the scene. It shows only when yesterday's `DayReview` exists, and only on today.
 - **`.tanulas`** (today only).
   - If `aHeted.cardOpen` (the Monday card): `AHetedMaScene` (`AHeted/AHetedEntry.swift:32`). It has `VKEyebrow("A heted")`, the date range, a 30pt title (fallback "Átnézzük a hetedet"), a `VKDialRing` (steps done/total), a "N gyors kérdés vár" line (or "Elolvasod két perc alatt"), `AHetedStreakChip` and a "Kezdjük/Folytatom →" capsule.
   - Else if `testadatok.card`: `MaTanulasScene` (`MaScenes.swift:216`), "HETI TANULÁS". It shows the week range pill, a large signed kcal step, the headline, the old → new kcal, seven weekday dots H K Sz Cs P Sz V, and an optional "suspicious day" line with the `kaja-ikon-question` icon. Below it are the buttons "Megnézem" and "Rendben".
 - **`.napCarousel` — "A mai napod"** (`MaNapCarousel`, `MaNapCarousel.swift:6`). Needs a brief. It is a `VKSectionTitle` plus `VKSceneCarousel(height: 300)` with dots. Slides are `kaja`, `sport`, `health`; a past day shows only `kaja` and `sport` (:17).
   - **KAJA** (`MaKajaSlide` :62). Layout: a `kaja-meal-main` photo, a "KAJA" label, an optional "N pont" pill, a kcal figure "x / y kcal", and three macro bars. The macro bars use `VKMacroChip`, `MaMacroBar` and the `VKMacro` and `VKHue.kaja` kit types.
   - **SPORT** (`MaSportSlide` :118). It shows the dumbbell (gym session) or the `kaja-ikon-steps` art, a time pill, the title (fallback "Ma pihenőnap", serif), and a detail line such as "N gyakorlat · kb. M perc". Then either "Kész" (when done) or an "Indítás" capsule (not done, today only), and "N lépés" with `VKTickBar`.
   - **EGÉSZSÉG** (`MaHealthSlide` :203). It has a `VKDialRing` "normál" showing normal/checked, a headline plus sub-line from `bodySummaryText`, or a gap state: "Betöltöm…", "Nem látom az Egészség adataidat", "Az éjszakáról még nincs mérés", "Még tanulom a szokásodat". Loading uses `VKSkeleton`. It reads `SulyStore` 2 s after appearing.
 - **`.szokasok` — `SzokasokMaCard`** (`Szokasok/SzokasokMaCard.swift:7`). Today only, behind `SzokasokFeature.enabled` (default on, `-szokasokEnabled NO`) and a non-nil snapshot. It has three variants:
   - Filled: `MaChip("Szokások")`, an optional "nincs net" tag, up to two chains each with `SzRing` and `SzStreakView`, then a "Most jön" row with a "Megvan" or "Rögzítem" pill. Also a "perfect" cheer row and a waiting row.
   - Empty: "Építsd fel a reggeli láncod".
   - Plus the unfinished-chains row "Fejezd be a láncaid" with "Befejezem".
   - The painted look comes from the `.maPainted(...)` modifier (`MaPaintedCard.swift:50`).
 - **Rutin**, today only, behind `RutinFeature.enabled` (default on, `-rutinEnabled`) and a non-nil `RutinHub`.
   - Running (`.active`): `.rutinScene` is `MaRutinScene` (`MaScenes.swift:100`), a `MaPaintedCard` with:
     - `MaChip("Rutin")` and "N. hét / M";
     - the title in 34pt serif;
     - a week road of capsules;
     - a weight sparkline (`MaWeightSpark` :179) with the kg figure and "cél x kg";
     - three figures: "kcal edzésnapon", "alvás · bedtime" and "edzés a héten".
     - This needs `evadStore.overview`.
   - Otherwise `.rutinCard` is `RutinMaCard` (`Rutin/RutinHub.swift:91`) for the `none`, `halfDone`, `planned` and `ended` states.
     - It has a progress ring with `RTOrb` or `RTTick`, an eyebrow such as "Rutin · indul: …", a title such as "Építsük fel a Rutinod", and a line.
     - It is built on `VKGlass` plus `vkTint`.
 - **`.szakertok` — `SzakertokRow`** (`Szakertok/SzakertokRow.swift:7`, wrapping `SzakertokMaCard` in `Szakertok/SzakertokMaCard.swift:39`). Today only, and only if `szakertok.rowAvailable`. Forced `.environment(\.colorScheme, .dark)` (:21).
   - It is a `MaPaintedCard` with a `MeshGradient` sky.
   - It has `MaChip("Szakértők")`, an optional expert-name chip, a serif 30pt lead text with a label, and a mini graphic (`SzDayDots`, `SzHitDots` or `SzExpertOrb`). Then the action buttons "Igen"/"Nem", "Rögzítem a mérést" or "Döntök", and a "+N további ma" row.
 - **`.timeline` — "Idővonal"** (`MaTimeline`, `MaCards.swift:25`). Needs a brief. It is `VKSectionTitle("Idővonal")` plus `VKGlassCard(padding: 12)` containing `VKTimelineItem` rows (time, title, detail, hue colour, symbol, 3D art, planned flag, macro chips, sleep score). When empty it says "Ma még nem történt semmi.".
 - **Empty state** (:65-69): with no brief, not waiting, today and no problem, `emptyCard(napEmptyState(link))`. This is a `VKCard` with a title, a sentence and an optional capsule action. Its action either opens the connect cover (`.notConnected`) or calls `link.syncNow()` (`.offline`/`.syncFailed`).
4. **Bottom of the page**: the page itself has no quick-action row. The only chrome is the shell's "Kérdezd Boopot" accessory and the "+" tab.
 - The `BarFloor` overlay (`VilagosShell.swift:279`) is a gradient plus glow, not a control.
 - There is no daily overview, habit/routine list or "quick actions" block outside the cards above.

### B. Interaction inventory

**Primary**
- Each score dial (`MaPage.swift:146`) calls `onScore(kind)`, which pushes `ShellPage.score(kind)` onto Ma's stack (`VilagosShell.swift:114`, `ScoreDetailPage`).
- The dial is a zoom source.
- It is disabled on a past day.
- The Boop scene (`MaScenes.swift:21`, wired at `MaPage.swift:283`) opens the chat page (`open(.chat)`, `VilagosShell.swift:116`).
- The Kaja slide (`MaNapCarousel.swift:29`) calls `onKaja`, which pushes `RoomEntry(.fuel)` and opens `KajaRoot` (`VilagosShell.swift:128`).
- The Sport slide (:30) calls `onTab(.edzes)`, which switches to the Edzés tab. Its "Indítás" capsule is not a separate button; it is part of the whole slide button.
- The Egészség slide (:31) calls `onTab(.test)`.
- `RutinMaCard` and `MaRutinScene` open the Rutin page via `rutinPage = true` for `.planned`/`.active` (`MaPage.swift:231`, :260). Otherwise (`.none`/`.halfDone`/`.ended`) they open the Rutin wizard as a full-screen cover (`rutinLaunch`, :232, :104).
- The "Megvan" and "Rögzítem" pills in the Szokások card (`SzokasokMaCard.swift:130,133`) tick the habit or call `onOpenLog` (`onRoom(target.room)`).
- The "Igen"/"Nem" buttons in the Szakértők card call `store.tick`.

**Secondary**
- `VKCalendarButton` (:164) opens the calendar sheet (`VKCalendarSheet`, :119), which sets `pastDay`.
- "Vissza a mai napra" (:171).
- Account button (:179) calls `openAccount`, which presents `AccountSheet` (`ShellView.swift:203`).
- The "Boop a tegnapodról" row opens the `NapErtekelesSheet` sheet (:112).
- "Újra" on the problem card (:331).
- The empty-card action button (:309).
- The Tanulás card's "Megnézem" (`onOpen`) and "Rendben" (`testadatok.dismissCard`).
- On Monday the A heted scene's `onOpen` pushes `ShellPage.aHeted` (`VilagosShell.swift:85`).
- Otherwise `onHeti` pushes `.testadatok(.het)`.
- Szokások: the card head opens `SzokasokRoom` through `navigationDestination` (:100).
- "Építsd fel a reggeli láncod" opens the `SzokasVarazslo` full-screen cover (:92).
- "Befejezem" calls `store.applyLancaid`.
- Szakértők:
- the chip row opens `SzakertokPage` via `navigationDestination` (`SzakertokRow.swift:27`);
- the lead text, "Döntök", "Rögzítem a mérést" and "+N további ma" open `SzakertokTodaySheet`, a sheet with its own `VKSceneCarousel` (:30).

**Gestures and non-taps**
- Carousel paging: `VKSceneCarousel` uses a viewAligned scroll with dots (`VKScene.swift:45`). It folds to a stack at huge Dynamic Type.
- There is no `.refreshable`, no `contextMenu` and no long-press on Ma. Refresh happens only on `scenePhase == .active` (:108) and through the "Újra" buttons.
- There is no expander on Ma.
- Swipe back and zoom transitions come from `.vkZoomSource` and `.vkZoomPage`.

**Shell controls** (`VilagosShell.swift`)
- Bottom tab bar `TabView` (:43): Ma `sun.max.fill`, Napló `book.closed.fill`, Edzés `figure.run`, Test `heart.fill` (`VKChrome.swift:4-12`). It uses `.tabBarMinimizeBehavior(.onScrollDown)`.
- "Rögzítés" tab (`plus`, :60) never selects; it calls `openCapture`, which shows the `CapturePanel` overlay (`ShellView.swift`).
- The "Kérdezd Boopot" bottom accessory (`AskBoopAccessory` :251) opens the chat.
- It uses `VKBoopDot`.
- Its mic glyph is `Image(systemName: "mic")` inside the same single button. It is not a separate action on Ma.
- It is hidden while a page is pushed.

### C. Artwork and icons

- Scenes are code-drawn: gradients, `MeshGradient`, blurred circles and `VKBoopFace`. There are no scene bitmaps on Ma.
- 3D icons are asset catalogue names under `Boop/Assets.xcassets/Kaja/*.imageset`. The `Ikon` folder holds the `kaja-ikon-*` sets; `kaja-meal-main`, `kaja-macro-kcal` and `kaja-edzes-*` sit in `Kaja`. These are the ones Ma references:
- `kaja-meal-main`: `MaNapCarousel.swift:71`, `MaCards.swift:103`.
- `kaja-edzes-dumbbell`: `MaNapCarousel.swift:146`, `MaScenes.swift:124`, `MaCards.swift:104`.
- `kaja-ikon-steps`: `MaNapCarousel.swift:146`.
- `kaja-ikon-trend`: `MaScenes.swift:107`.
- `kaja-macro-kcal`: `MaScenes.swift:122`.
- `kaja-ikon-bed`: `MaScenes.swift:123`, `MaCards.swift:108`.
- `kaja-ikon-question`: `MaScenes.swift:245`.
- `kaja-ikon-target`: `MaScenes.swift:288`.
- `kaja-edzes-run`: `MaCards.swift:105`.
- `kaja-ikon-checkin`: `MaCards.swift:106`.
- `kaja-ikon-sleep`: `MaCards.swift:107`.
- Card-owned: `kaja-ikon-journal` (`AHeted/AHetedEntry.swift:79`); the Szokások card uses `"kaja-\(hue.art)"` (`SzokasokMaCard.swift:99`); the Szakertők art is `e.art` (`SzakertokMaCard.swift`).
- SF Symbols on Ma:
- `person.crop.circle` (`MaPage.swift:180`).
- `wifi.exclamationmark` (:328).
- `arrow.right` (`MaScenes.swift:44,238,268`).
- `chevron.right` (`MaScenes.swift:70,114`, `SzokasokMaCard.swift:66`).
- `checkmark` (`MaNapCarousel.swift:169`).
- Timeline kinds (`MaCards.swift:92-97`): `moon.fill`, `checkmark`, `fork.knife`, `dumbbell.fill`, `sportscourt.fill`, `bed.double.fill`.
- Kit-owned: `calendar` (`VKCalendarButton`).
- Shell: `mic` (`VilagosShell.swift:261`) and the tab symbols from `VKChrome`.

### D. Motion

- Skeleton to content fade: `.animation(reduceMotion ? nil : VKMotion.reveal, value: waiting)` (`MaPage.swift:107`). Reduce Motion is honoured.
- Tanulás card appear and removal: `.animation(reduceMotion ? nil : .smooth, ...)` (:106) plus a scale/opacity transition, which falls back to `.opacity` under Reduce Motion (:253, :257).
- `AHetedMaScene` glow loop: `repeatForever` easeInOut 2.4 s (`AHetedEntry.swift:88`); skipped under Reduce Motion.
- `SzokasokMaCard` celebration spring (`SzokasokMaCard.swift:159-160`) honours Reduce Motion.
- `RutinMaCard` ring fill: `withAnimation(.spring(duration: 1.1).delay(0.3))` (`RutinHub.swift:161`). **It has no Reduce Motion guard.**
- `vkShimmer` and `VKSceneCarousel` have their own handling inside the kit (`reduceMotion` env at `VKScene.swift:16`).
- Zoom transitions through `.vkZoomSource`/`.vkZoomPage`.
- The "+" panel's own animation honours Reduce Motion (`ShellView.swift`).
- `VKDialRing` internals: I did not inspect them.

### E. Rendering Ma in the simulator

Launch: `xcrun simctl launch <sim> io.mrkuhne.boop -preview shell [flags]`. Ma is the default tab, `@SceneStorage("vtab")` (`VilagosShell.swift:15`), so no extra tab flag is needed.

Flags that work on today's Ma:
- `-preview shell` signs in a preview user. `RootView.swift:181-242` builds `PreviewTransport` and the fixture stores. `PreviewTransport.swift:~1481` builds the brief, with `previewEvening`, `previewRecovery` and `previewLearning` at :1481-1484.
- `-vtab ma|naplo|edzes|test` (`VilagosShell.swift:198`) selects the tab at launch. It is not documented in `README.md`.
- `-appearance light|dark|system` (`BoopApp.swift:15`, DEBUG) stores the Kinézet choice. `-boop.appearance light` is the README form.
- `-maScroll mid|bottom|scene|szokasok|heted|rutin|szakertok` scrolls to a section id after 900 ms (`MaPage.swift:77-82`). The ids are in the code (`scene`, `mid`, `bottom`, `heted`, `rutin`, `szakertok`, `szokasok`). It is undocumented in the README.
- `-maCalendar YES` (:128) opens the calendar sheet.
- `-holdLoading YES` keeps the skeletons (`ReviewSwitch.swift:6`).
- `-previewEvening YES`, `-previewPhase reggel|napkozben|este` (`Nap/MaiMode.swift:107`) and `-previewRecovery YES` change the brief and clock.
- `-previewLearning YES` makes the brief a learning one. `-previewOffline YES` turns Ma into its offline look.
- `-previewVitals none|calibrating|off` (`Ma/PreviewVitalsReader.swift:10,32`) changes the Egészség slide.
- `-previewTerheles` and `-previewRegen` (`PreviewTransport.swift:1590,1640`) vary the score dials. I did not check which values they accept.
- Card visibility flags:
- `-previewTestadatok macard` (or the default) gives the "Heti tanulás" card. `-previewTestadatok empty` removes it.
- `-previewAHeted card` shows the Monday scene; `aHeted` is nil unless this flag is set (`RootView.swift:226`).
- `-rutinEnabled YES|NO` and `-szokasokEnabled YES|NO` switch those two features. `-szokasokPreview empty|complete` varies Szokások (the default is a running morning). `-evadState` varies the Rutin overview.
- `-szakertok <state>` (`Szakertok/SzakertokPreview.swift:23`; default `confirm`) sets the Szakértők content.
- Sheets and pushes: `-previewScore terheles|regeneracio|alvas` (`VilagosShell.swift:199`), `-previewLayer chat`, `-previewOpen capture|account`, `-szakertokPage YES`, `-szakertokToday YES`.

Fixture data:
- The brief, meals and scores are in `Boop/Connect/PreviewTransport.swift` (the brief builder around :1481).
- Health data is in `Boop/Ma/PreviewVitalsReader.swift:30-50`: 90 days, steps 6240 and activeKcal 310 today.
- Rutin and Évad fixtures are in `Boop/Evad/EvadPreview.swift`; Szokások in `Boop/Szokasok/SzokasokPreview.swift`; Szakértők in `Boop/Szakertok/SzakertokPreview.swift`; A heted in `AHetedPreview`.

DEBUG hooks for a look switcher:
- `VilagosShell.applyPreview()` (`VilagosShell.swift:196`, called from `.onAppear` at :72-74).
- `BoopApp.init` DEBUG block (`BoopApp.swift:12-33`, `-appearance` handling).
- `MaPage`'s own DEBUG tasks (:76-83, :126-129).
- `ReviewSwitch` (`Boop/ReviewSwitch.swift`), the central place for review switches.
- Release code: `.vkAppearanceRoot()` (`BoopApp.swift`) and `.vkScheme()` (`ShellView.swift`) apply the look. `VKAppearance` is in `Vilagos/VKAppearance.swift:10`, with its storage key `boop.appearance` and the Kinézet picker in `Boop/Shell/AppearanceCard.swift`.

### F. Tests

App target `BoopTests/`:
- `MaSectionsTests.swift` (pins `maSections` order).
- `MaPhasesTests`, `MaRitmusTests`, `MaDrillTests`, `MaFoodRowsTests`, `MaiCopyTests` and `MaiModeTests` (logic around the old Ma, some of it reaching into Ma's clock).
- `TestTabTests`, `DailyScores` (in `BoopKit/Tests/BoopCoreTests/DailyScoresTests.swift`), `DayTimelineTests`.
- Kit target `BoopKit/Tests/BoopDesignTests/`: `VilagosKitTests.swift`, `VKDialRingTests.swift`, `VKAppearanceTests.swift`, `VKPageTests.swift`, `VKScaleTests.swift`, `VKZoomClipTests.swift` (all touch VK tokens, rings, pages and zoom).
- I did not read their bodies, so I cannot say which assertions break if kit internals change. In `MaSectionsTests` the order is asserted against `.boop`, `.tanulas`, `.napCarousel`, `.rutinScene`/`.rutinCard`, `.timeline`.

### G. Surprises, owned-elsewhere files, hard-coded styling

Owned elsewhere:
- Rutin: `RutinMaCard` is in `Boop/Rutin/RutinHub.swift:91`.
- Szokások: `Boop/Szokasok/SzokasokMaCard.swift`.
- Szakértők: `Boop/Szakertok/SzakertokRow.swift` and `SzakertokMaCard.swift`.
- A heted: `Boop/AHeted/AHetedEntry.swift:32`.
- None of these are in `ios/Boop/Ma/`. The Ma-owned extras are `ScoreDetailPage.swift`, `ScoreDetailContent.swift`, `RegeneracioCards.swift` (score pages, pushed from the dials) and `PreviewVitalsReader.swift` (DEBUG only).

Hard-coded colours and fonts (the important part). Kit tokens are used throughout; the gaps are:
- Black overlays:
- `.black.opacity(0.22)`: `MaScenes.swift:73` ("Boop a tegnapodról" row), :249 (suspicious line), :274 ("Rendben"); `AHetedEntry.swift:50`.
- `.black.opacity(0.28)`: `MaPaintedCard.swift:43` (`MaChip`), `MaNapCarousel.swift:291` (`slideLabel`).
- `.white`: `MaNapCarousel.swift:172` ("Indítás" capsule). `.ultraThinMaterial`: :296.
- Gradient recipes duplicated: `[hue .55, hue2 .22, ground .9]` at `MaNapCarousel.swift:48`, `MaScenes.swift:108` and :286, `AHetedEntry.swift:77`. The same shape with 0.42/0.12 is at `MaPaintedCard.swift:55`. Corner radius 28 and `VK.fg.opacity(0.10)` borders repeat in `MaNapCarousel.swift:56-57`, `MaPaintedCard.swift:30-31`, `MaScenes.swift:294-295`.
- Boop scene band (`MaScenes.swift:84-88`): opacity stops 0.0/0.26/0.14/0.0 on `VK.terheles`, a 260pt circle with `VK.terheles2.opacity(0.22)`, blur 70.
- Fixed hues: the Boop scene, "Beszéljük meg" capsule and "BOOP" caption always use `VK.terheles`/`terheles2` (:26, :48). Sport uses `VK.terheles` (`MaNapCarousel.swift:145`), Egészség `VK.regen`/`VK.alvas` (:217), Kaja `VKHue.kaja.strong`/`VK.protein` (:70), Rutin `VK.regen`/`VK.regen2` (`MaScenes.swift:107-138`).
- Fixed font sizes (`.system(size:)`, not Dynamic Type styles):
- 34 serif (`MaScenes.swift:117`), 34 rounded (:153), 54 bold rounded (:230).
- 46 rounded (`MaNapCarousel.swift:88`).
- 30 bold (`AHetedEntry.swift:51`), 30 serif (`SzakertokMaCard.swift`).
- Serif and rounded designs:
- largeTitle serif (`MaScenes.swift:32`).
- title serif (`MaNapCarousel.swift:162`).
- title2/title/title3 rounded in `RegeneracioCards.swift:46,72` and `ScoreDetailPage.swift:136`.
- Tracking and sizes in the chips: `MaChip` `.tracking(1.4)` (`MaPaintedCard.swift:40`), `slideLabel` `.tracking(1.6)`, "BOOP" `.tracking(2)`. Icon sizes 36, 110, 130, 180, 190 are literals.
- `MaPage.swift` itself contains no raw colours, but the fixed values are `.glassEffect(.regular.interactive(), in: ...)` at :174 and :182 and the `VKHeroPanel` tone.
- Weekday letters `["H","K","Sz","Cs","P","Sz","V"]` are hard-coded in `MaScenes.swift:302`.
- `MaRutinScene.weeks` sets capsule heights 8/12 and a glow shadow of 8 (:138-140). `MaWeightSpark` uses literal 2.5/2 stroke widths.
- `MaPaintedCard.swift:28` and `MaNapCarousel.swift:55` put `VK.ground` behind the gradient, so a light look still gets whatever `VK.ground` resolves to.
- `SzakertokRow.swift:21` forces `.colorScheme` to `.dark`. Under a light look the Szakértők card stays dark.

Dead code and leftovers:
- `KezdolapView` (the old orb home) is unreferenced by `ShellView` (the comment at `ShellView.swift:136` says so). It still reads `-previewHome`/`-previewOrb`.
- `MaPage`'s doc comment (:5-8) mentions "Kaja, Sport, Egészségfigyelő" as separate cards. They are now slides of `MaNapCarousel`.
- `MaiView.swift` and `Nap/MaiMode.swift` hold older Ma code that is still referenced for the clock.

### Staleness flags

- `ios/README.md:59-62` and :64 (`-previewHome`, `-previewOrb`, `-previewDrill`, `-previewTab`): these flags only affect `KezdolapView`/`MaiView` (`Kezdolap/KezdolapView.swift:341`, `Nap/MaiView.swift:206`), not the Ma tab. The README line "the home has no bottom bar since 2026-11-28" no longer describes the shell: there is a native `TabView` with four tabs (`VilagosShell.swift:43`).
- `-previewScroll` (README :70) sets `nkInitialScrollY` (`ShellView.swift:328`). I found no use of it in `MaPage`; Ma uses `-maScroll` instead.
- Undocumented flags in the README: `-vtab`, `-maScroll`, `-maCalendar`, `-appearance`, `-previewScore`, `-previewLayer`, `-szokasokPreview`, `-szakertok`.
- `MaSections.swift`'s own header comment matches the order in the code (checked). `docs/features/boop-ios.md` has a 2026-12-12 dated entry; I did not read its Ma-specific sections in full, so I cannot confirm whether they agree with the current section list.
