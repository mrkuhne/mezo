# 01 — Shell + Ma: code-anchored audit for the "Horizont" re-skin

Branch `spike/atlas-horizont` @ `ebdd02570`. Paths relative to `ios/` unless `docs/`. Read-only audit; nothing built or run. Sibling audit (`spike/atlas-tengerszem` `00-keret.md`, `01-ma.md`) used only as a checklist; everything below was re-verified against the code here. `Rpg/`, `RpgKit/` are a separate old app: ignore.

## 0. Facts that decide how a new skin must be built

1. **No custom bottom bar exists.** The shell is the **native iOS 26 `TabView`** with `.tabBarMinimizeBehavior(.onScrollDown)` + `.tabViewBottomAccessory` (`Boop/Shell/VilagosShell.swift:62,63`). Collapse/expand ("tabs fold into the active tab icon, Ask stretches, mic + plus stay") is **the system's**; the app owns no scroll state, no offset math, no animation for it. A pixel-different bar is only possible by replacing the `TabView` (then the collapse must be hand-built; see §1.6).
2. **The "+" is a `Tab(role:)` of the TabView** (`:60`, `.prominent` on iOS 27, `.search` on 26), never selected: its selection setter calls `openCapture()` (`:31`). The capture UI is a **dimmed overlay layer + glass panel**, not a sheet (`ShellView.swift:140-148`).
3. **The mic is decorative.** `AskBoopAccessory` (`VilagosShell.swift:253-277`) is ONE button (whole row → `onAsk`); the `mic` image only appears when `placement != .inline` and has no own action. There is no voice entry on the bar; recording lives inside the chat composer.
4. **Selected day is NOT shared.** Ma keeps its own `pastDay: Date?` (`MaPage.swift:47`); Napló/Test/Edzés/Kaja each have their own. Ma does **not** use `VKWeekStrip` at all (only `VKCalendarButton` + `VKCalendarSheet`). `VKWeekStrip` is used only by Kaja (`Kaja/KajaPage.swift:550`) and Mezociklus (`Edzes/Mezociklus/MezoHomePage.swift:179`).
5. **Ma's page content is a fixed enum-driven list** (`MaSection`, `Ma/MaSections.swift`) rendered by `MaPage.section(_:)`; all derived data come from pure functions in `BoopCore` (`dailyScores`, `dayTimeline`) and a few app-side builders. State lives in environment `@Observable` stores, so a re-skin can be a new view tree over the same stores.
6. Light/dark is a single app-root modifier (`BoopApp.swift:51` `.vkAppearanceRoot()`); the old orb-ring home `KezdolapView` is still compiled but unreferenced (`ShellView.swift:136` comment).

## 1. Shell architecture

### 1.1 Chain from app start to the shell

| Layer | Where | What |
|---|---|---|
| `BoopApp` | `Boop/BoopApp.swift:46-60` | `RootView().environment(session).vkAppearanceRoot().onOpenURL{RitmusRouter.shared.openWorkout(route:)}.task{ session.bootstrap() }` (DEBUG: `-preview X` → `session.debugPreview`) |
| `RootView.body` | `Boop/RootView.swift:36-77` | DEBUG-only preview roots (`previewTudas`, `previewRutin`, `previewKit`, `previewNapiMozgas`, `previewEvesTerv`, `previewKapacitas`, `previewKereso`, `previewMezo`, `previewEgyedi`, `previewBlokk/UjBlokk`), else `shell` |
| `RootView.shell` | `:79-137` | `switch session.state`: `.loading`→`Splash` (VK.ground + `VKBoopDot(72)`), `.signedOut`→`AuthFlow`, `.offline`→`OfflineView`, `.needsOnboarding(me)`→`OnboardingFlow`, `.ready(me)`→`ShellView(me:)` (after `ReminderHub.activate`). All stores injected as environment on this Group (`:98-123`) |
| `ShellView` | `Boop/Shell/ShellView.swift:17,137` | **THE swap point: line 137 `VilagosShell()`**. Everything else in `ShellView` (overlay, sheets, covers, env closures) wraps it and can stay |
| `VilagosShell` | `Boop/Shell/VilagosShell.swift:14` | TabView + per-tab NavigationStack |

### 1.2 Environment injected (RootView `:98-123`, all optional until sign-in; `@Environment(Type.self) var x: Type?`)

`HealthLink`, `MorningStore`, `RitmusEnvironment`, `\.foodClient` (FoodClient), `\.trainClient`, `\.planClient`, `\.serverCache`, `\.workoutFolder`, `PenzStore`, `LevelStore`, `EvadStore`, `SulyStore`, `TestadatokStore`, `RutinHub`, `DayReviewStore`, `TudasStore`, `AHetedStore`, `SzakertokStore`, `HabitStore` (szokasok), `LearningPauseStore`, `SportStore`, `\.kapacitasClient`, `KapacitasStore`, `VitalsStore`.
Added by `ShellView` (`:138,154-158,173`): `RitmusRouter` (`.environment(router)`), `\.openAccount`, `\.openDestination`, `\.openMeal`, `\.openCapture`, `\.openPick`, `.vkToast`, `.mealMoment`, `.vkScheme()`. DEBUG: `\.nkInitialScrollY` (`-previewScroll`).
Added per page by VilagosShell: `\.vkZoom` (`.vkZoomScope(zoom)`, `:55`), `\.roomEntry`, `\.closeRoom`, `\.edzesVilagos`, `\.nkFloatingPlus` on rooms.

### 1.3 Tabs and per-tab instantiation (`VilagosShell.tabPage(_:)` `:81-99`)

Tab enum: `VKTab { ma, naplo, edzes, test }` (`BoopKit/.../BoopDesign/Vilagos/VKChrome.swift:4`, title `Ma/Napló/Edzés/Test`, symbol `sun.max.fill / book.closed.fill / figure.run / heart.fill`). Persisted in `@SceneStorage("vtab") tabRaw` (`:15`). `ShellTab { tab(VKTab), plus }` (`:236`) is the TabView selection type.

| Tab | View instantiated | Init params (closures all call shell-private funcs) |
|---|---|---|
| ma | `MaPage(onScore:onTab:onRoom:onChat:onHeti:onHeted:)` (`:84`) | `onScore:{open(.score($0))}` · `onTab: select` · `onRoom:{open(.room($0, over:nil))}` · `onChat:{open(.chat)}` · `onHeti:{push(.testadatok(.het))}` · `onHeted:{push(.aHeted)}` |
| naplo | `NaploPage(onTab: select, onHeted:{push(.aHeted)})` (`:87`) | |
| edzes | `edzesTab` = `NapView(initialRoom:.mozgas, onHome:{select(.ma)})` + env `\.roomEntry`, `\.edzesVilagos=true` (`:121`); DEBUG `EdzesFulFixtureTab` | |
| test | `TestTab(onSleep:{open(.room(RoomEntry(.alvas), over:.test))}, onWeight:{... .suly ...}, onTestadatok:{push(.testadatok(.page))})` (`:95`) | |

Each tab: `NavigationStack(path: path(t)) { tabPage(t).overlay(alignment:.bottom){BarFloor()}.toolbar(.hidden,for:.navigationBar).navigationDestination(for: ShellPage.self){…} }.vkZoomScope(zoom)` (`:46-55`). `paths: [VKTab: [ShellPage]]` (`:18`) is the per-tab stack; **not persisted** (only the tab is).

### 1.4 Navigation: destination enums (every case)

| Enum | File:line | Cases |
|---|---|---|
| `ShellPage: Hashable` (pushed onto a tab stack) | `VilagosShell.swift:227` | `.room(RoomEntry)` · `.score(ScoreKind)` · `.chat` · `.testadatok(TDLayerStart)` · `.aHeted` |
| `ShellPlace` (what `open(_:)` accepts) | `Shell/HiddenAreas.swift:~66` | `.tab(VKTab)` · `.room(RoomEntry, over: VKTab?)` · `.chat` · `.score(ScoreKind)` |
| `BoopDestination` (external requests via router) | `Shell/BoopDestination.swift:14` | `.home` · `.nap(NapTab)` · `.room(RoomEntry)` · `.chat`. Mapped by `shellPlace(for:)` (`HiddenAreas.swift`): `.home/.nap(.ma)`→tab ma; `.nap(.napok)`→tab naplo; `.chat`→chat; `.room(e)`: `.mozgas`→tab edzes, `.alvas/.suly`→room over Test, else room over current; **hidden areas return nil** |
| `RoomEntry` | `BoopDestination.swift:5` | `hue: Hue`, `tab: String?`, `sub: String?`. Kaja = `RoomEntry(.fuel[, sub:"list"\|"menu"])` → `KajaRoot` (`VilagosShell.swift:128`) |
| `ScoreKind` | `BoopCore/Scores/DailyScores.swift:4` | `terheles, regeneracio, alvas` |
| `TDLayerStart` | Testadatok | `.page`, `.wizard`, `.het` |
| `HiddenArea` | `HiddenAreas.swift:9` | `penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok, menu`; `hidden = all − [.menu]` (`:19`). Hidden = unreachable; keep guards in a new shell |

`shellPage(_:)` (`VilagosShell.swift:102-119`): `.room`→`roomPage` (+ `.environment(\.nkFloatingPlus,true)` and `VKFloatingPlus(raised:true){openCapture()}` overlay), `.aHeted`→`AHetedPage(store:onClose:onHeti:)`, `.testadatok`→`TestadatokRoot(start:onClose:)`, `.score`→`ScoreDetailPage(kind:onBack:onChat:)`, `.chat`→`BoopTabView(onBack: pop, onScreen: openScreen)`. Every pushed page gets `.tint(nil).vkZoomPage(p).vkPage()` (`:52`); `vkPage()` hides nav bar **and tab bar** (`VKTransition.swift:39-48`).
`openScreen(_ name:)` (`:140`) is the chat cards' closed list: `ma, naplo, edzes, test, etel, lista, menu, alvas, suly, testadatok, a_heted`.
Shell helpers (all `private`, `:157-194`): `select(_:)` sets `tabRaw`; `open(_ place:)` (tab → `paths=[:]` + select; room → select(over) + push; score/chat → push on visible tab); `push(_:on:)` (no duplicate of last); `pop()`; `route(_ d:)` = `shellPlace` + `open`.
External routing: `RitmusRouter.shared.destination` (`Ritmus/RitmusRouter.swift:~50`), consumed at `VilagosShell.swift:67-68` (`onAppear` + `onChange(of: router?.destination)` → `route`). Workout return: `onChange(router.workoutAsked)` → `open(.tab(.edzes))` (`:71`).

### 1.5 Page-level sheets and covers (all hang on `ShellView`, i.e. OUTSIDE the shell; they survive a shell swap)

| Presentation | Flag/State (ShellView) | View | Opened by |
|---|---|---|---|
| "+" panel (overlay layer, not sheet) | `@State capturing` `:22` | `CapturePanel(onPick:onClose:)` `:142` | `\.openCapture` env (`:157`), `-previewOpen capture` |
| Account sheet | `account` `:23` | `AccountSheet(me:)` `.vkSheetStyle()` `:203` (contains `TudasEntryRow`, `AppearanceCard`, `EnAccountSection`) | `\.openAccount` (`:154`) |
| Meal composer sheet | `meal: MealStart?` `:37` | `MealComposerSheet(start:look:EtelLook.kaja){saved in mealDone}` large `:174` | pick `.meal`, `\.openMeal` |
| Meal result sheet | `moment = MealMomentModel()` `:39` | `.mealMoment(moment)` modifier `:159` | after save |
| Cash expense | `penzCapture` `:44` | `PenzCaptureSheet` `:184` | pick `.penzExpense` (hidden today: `penz` hidden) |
| Quick log sheets | `quick: QuickLog?` `:47` | `quickSheet(kind)` `:100`: `WaterSheet`, `SupplementsSheet`, `SportLogSheet`, `WeightSheet`, `SleepLogSheet`, `JournalSheet`; each `onDone(String?)` → toast | pick `.quick(kind)` |
| Daily-loop covers | `router.cover: RitmusCover?` (`.checkin`/`.este`) | `fullScreenCover` → `CheckinView(env:catchUp:)` / `EsteView(env:brief:)` `:208-224` | pick `.cover`, notifications |
| Emlékeztetők page / new sheet | `router.reminders` (`.page`/`.new`) | `EmlekeztetokPage` cover `:226`, `ReminderEditSheet` sheet `:231` | **hidden area** (guarded) |
| Weekly review cover | `router.review` | `NavigationStack{WeeklyReviewFlow(window:)}` cover `:239` | **hidden (evad)** |
| Toast | `@State toast` `:60` | `.vkToast($toast, action: moment.undo...)` `:158` | quick sheets, meal |
| DEBUG sheets | `previewNaploDay`, `previewMegvolt` | `NaploDayDetail`, `WorkoutAsPlannedSheet` | `-previewOpen naploDay/megvolt` |

Sequencing machinery to keep: `handle(_ pick, afterSheet:)` (`:64`, hidden guard first), `openCoverAfterSheet()` (`:89`), `covered` (`:130`) → `router.shellCovered`, `onChange(router.cover/review/reminders)` chains (`:256-291`). Pages inside Ma own further presentations: `szokasWizard` cover, `rutinLaunch` cover, `szokasokRoom`/`rutinPage` `navigationDestination(isPresented:)` pushes (on the tab's stack), `yesterdayOpen` sheet, `calendarOpen` sheet, `connectCover`.

### 1.6 Bottom bar: exact mechanics (all native)

| Aspect | Code |
|---|---|
| Component | `TabView(selection: shellSelection)` `VilagosShell.swift:43` with `Tab(title, systemImage, value: .tab(t))` ×4 + `Tab("Rögzítés", systemImage:"plus", value:.plus, role: plusRole){Color.clear}` (`:44-60`) |
| Collapse | `.tabBarMinimizeBehavior(.onScrollDown)` `:62`. iOS minimises on scroll-down of the **tab content's primary `ScrollView`** (Ma's root `ScrollView`, `MaPage.swift:59`), re-expands on scroll-up or tap on the icon. App code has **no** state var, offset, or animation. |
| Ask entry | `.askBoopAccessory(shown:{(paths[tab] ?? []).isEmpty}){ open(.chat) }` `:63`, ext at `:242-248`: iOS 26.1+ `tabViewBottomAccessory(isEnabled:)`, else always-on. `AskBoopAccessory` `:253`: `@Environment(\.tabViewBottomAccessoryPlacement)`; expanded = full-width row `VKBoopDot(26)` + "Kérdezd Boopot" + `mic` glyph; `.inline` (bar minimised) = `VKBoopDot(22)` + text, no mic (the OS moves it into the folded row between the active-tab icon and "+"). Whole row is one `Button(action:onAsk)`; dynamic type capped `…xxLarge`. |
| Hidden while pushed | accessory disabled when the tab's stack is non-empty (`:63`, `mezo-r36n9.367`); pushed pages hide the tab bar via `vkPage()` |
| Bar backdrop | `BarFloor()` overlay at the bottom of every tab page (`:48,281`): 150-pt ground gradient + blurred green→amber ellipse (`VK.regen2/terheles2`), non-interactive |
| Tint | `.tint(VK.ink)` `:64`; pushed pages reset `.tint(nil)` |
| Bottom padding Ma needs | `MaPage.swift:73` `.padding(.bottom, 170)` |
| Restore | `@SceneStorage("vtab")` (tab only); `paths` reset on cold start; legacy `@SceneStorage("tab")` in `ShellView:21` read once by `homeDestination(restored:)` (`BoopDestination.swift:23`: naplo→`.nap(.napok)`, boop→`.chat`, terv→Évad room (hidden→nil)) then cleared |
| Hand-built alternative (if native TabView is dropped) | needs: `@State collapsed` fed by `onScrollGeometryChange(for: CGFloat.self){$0.contentOffset.y}` on each tab's root ScrollView (pattern exists at `Edzes/VKWorkoutParts.swift:573`, `Napkelte/Area.swift:285`); accessory content = `AskBoopAccessory`'s button; "+" = `openCapture()`; tab selection = `select(_:)`; hide when `paths[tab]` non-empty; pushed pages must hide it (replace `.toolbarVisibility(.hidden,for:.tabBar)` in `vkPage()`) |

### 1.7 Where a new shell plugs in (minimal)

`ShellView.swift:137`: replace `VilagosShell()` with the new shell view. Contract the new shell must honour (everything else is already above/outside it):
1. Read `@Environment(RitmusRouter.self)` and react to `router.destination` (`takeDestination()` on appear + onChange) and `router.workoutAsked` (bring up Edzés).
2. Call `@Environment(\.openCapture)` for "+"; `@Environment(\.openAccount)` for the avatar; `\.openPick`, `\.openMeal`, `\.openDestination` pass through.
3. Reuse `shellPlace(for:)`, `HiddenAreas.isHidden`, `RoomEntry` for routing; keep `ShellPage`-equivalent destinations or reuse the enum + `shellPage(_:)` body (currently `private` → lift it).
4. `MorningTriggers(store: morning)` (`VilagosShell.swift:66`) must stay in the tree (morning brief fetch trigger).
5. Keep `.vkZoomScope`/`vkZoomSource`/`vkZoomPage`/`vkPage()` or replace consistently (cards call `.vkZoomSource(ShellPage…)` with `ShellPage` ids).
Alternative lower-risk seam: keep `VilagosShell`, only restyle `MaPage` (§5).

## 2. Shared date handling

| Page | Where the day lives | Type | Write path |
|---|---|---|---|
| Ma | `@State pastDay: Date?` (`MaPage.swift:47`) + `pastBrief: Brief?`, `pastFailed` (`:48-49`); nil = today | `Date?` | `pick(_ day: Date?)` (`:192`): today→nil; else fetches `morning.brief(for: maDayString(day))` async, stale-guarded by comparing `maDayString(pastDay)` |
| Napló | `@State selected: String?` (`Naplo/NaploPage.swift:24`) | `yyyy-MM-dd` | own calendar sheet `:90` |
| Test | `@State pastDay: String?` (`Test/TestPage.swift:23`) | `yyyy-MM-dd` | sheet `:74` |
| Edzés | `fulDay: String?` (`Edzes/EdzesRoom.swift:~511`) | `yyyy-MM-dd` | sheet |
| Kaja | `KajaStore.date: String` (`Kaja/KajaPage.swift:176`) | `yyyy-MM-dd` | sheet + `VKWeekStrip` `:550` |

No shared day object: a day picked on Ma is **not** seen by other tabs; tab switch keeps each page's state (TabView keeps tabs mounted). Today's brief is `MorningStore.brief` (the store's, kept fresh by the shell); past briefs are fetched per pick via `MorningStore.brief(for:)` and never replace today's. If Horizont wants a shared day, it needs a new `@Observable` selection model + each page's `pastDay`/`selected` rewired (not in scope of current code).

### Date UI kit (BoopDesign/Vilagos)

* `VKCalendarButton(action:)` (`VKCalendar.swift:5`): 44-pt glass circle, `calendar` symbol, a11y "Naptár". Ma: `VKCalendarButton { calendarOpen = true }` (`MaPage.swift:164`).
* `VKCalendarSheet(selected: Date, hue: VKHue, marks: Set<String> = [], latest: Date? = nil, onPick: (Date)->Void)` (`:41`): month grid Monday-first (`firstWeekday = 2`, hu_HU), picked day lit in `hue` gradient, today ringed, marks = `yyyy-MM-dd` set → dot, days after `latest` locked (`disabled`), "Ma" capsule button calls `onPick(Date()); dismiss()`, month chevrons. Ma call: `VKCalendarSheet(selected: pastDay ?? Date(), hue: .terheles, latest: Date()){ picked in calendarOpen=false; pick(picked) }.vkSheetStyle()` (`MaPage.swift:119-125`). Ma passes **no marks**.
* `VKWeekStrip(days: [VKWeekDay], hue: VKHue, onPick: (String)->Void)` (`VKWeekStrip.swift:48`; `onPick` gets `yyyy-MM-dd`). `VKWeekDay(date:letter:number:isToday:isSelected:mark:dot:accessibility:)` (`:33`); `Mark { done, planned, missed, none, ring(Double 0…1) }`; `dot: Color?` second lane. **Not on Ma today** (reference build: `KajaPage.swift:~535-552`, `MezoHomePage.swift:179`). Letters: `Self.letters` ("H K Sze Cs P Szo V" family).
* Ma header date text: `maHeadDate(pastDay ?? Date())` → "Dec. 7., Hétfő" (`MaPage.swift:167,401`); `maDateLabel` `:393`; wire day `maDayString(_:)` `:406` (Gregorian, device zone).

## 3. Ma inventory (in render order)

Scroll root: `ScrollViewReader{ScrollView{VStack(spacing: VK.gap){ hero.id("top"); VStack{ placeholder?; ForEach(sections){section($0)}; emptyCard? }.padding(.horizontal,16) }.padding(.bottom,170)}}` (`MaPage.swift:57-84`), background `VK.ground`. `brief` (`:55`) = `ReviewSwitch.holdLoading ? nil : pastDay == nil ? morning?.brief : pastBrief`; `waiting` (`:54`) = `brief == nil && (holdLoading || morning.loading || (pastDay != nil && !pastFailed))`.

### 3.1 Hero (always, `hero` `MaPage.swift:141`; panel `VKHeroPanel(tone: brief == nil ? .nodata : .ma)`)

| # | Element | Data (units) | Computed in | Show when | Action → target |
|---|---|---|---|---|---|
| H1 | Calendar button (glass circle) | – | `VKCalendarButton` | always | `calendarOpen = true` → `VKCalendarSheet` (§2) |
| H2 | Date title | `Date` → "Dec. 7., Hétfő" (a11y: "Ma, …" or full date) | `maHeadDate`/`maDateLabel` `:401,393` | always | none |
| H3 | "Vissza a mai napra" glass capsule | – | inline | `pastDay != nil` | `pick(nil)` |
| H4 | Account avatar (`person.crop.circle`, 44 glass) | – | inline | always | `openAccount()` (env `\.openAccount`) → `AccountSheet` |
| H5 | **Three dial rings** Terhelés · Regeneráció · Alvás | each: `percent: Int?` (0…∞, Terhelés may exceed 100; nil = no data, never 0), `band: ClosedRange<Int>?` (target band %), `caption` ("Mai cél 40–60 %", "Becslés", "7 ó 46 p", "Nincs mai adat"), `over: Bool`, a11y sentence | `dailyScores(brief)` `BoopCore/Scores/DailyScores.swift:42` (pure; no brief → three no-data rings); view `MaDialScore(ring:size:100,waiting:)` `MaPage.swift:365` → `VKDialRing(value:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:)` (`BoopDesign/Vilagos/VKDialRing.swift:71`); mapping ext `ScoreRing.dialState/dialHue/dialBand/dialText` `:341-361` | always (3 placeholders while no brief; while `waiting` caption → `VKBone`) | `onScore(ring.kind)` → shell `open(.score(k))` → push `ScoreDetailPage` (zoom source `ShellPage.score(kind)`); **`.disabled(pastDay != nil)`** |

### 3.2 Sections (order from `maSections(...)`, `MaSections.swift:10`; `ForEach(sections, id: \.self)`)

Order produced: `problem`, `boop`, `tanulas`(today only), `napCarousel`, `szokasok`(today), `rutinScene`/`rutinCard`(today), `szakertok`(today), `timeline`. Inputs at `MaPage.swift:218-223`.

| # | Section (`MaSection`) | Visible elements → data/units | Built by | Condition | Tap → exact code → target |
|---|---|---|---|---|---|
| 0 | Skeleton `MaPlaceholderCards` | Boop-message bones + 2 card bones, shimmer | `Ma/MaCards.swift:64` | `waiting` | none (a11y "A nap betöltése folyamatban") |
| 1 | `.problem` `problemCard(note)` (`:325`) | `wifi.exclamationmark` + one sentence + "Újra" | `problemNote` `:293`: past day failed → "Ezt a napot most nem érem el."; `morning.problem` (`.offline`/else) with a brief → "Nem frissült — nincs net." / "Nem frissült."; without → "Nincs net — amint visszajön, betöltöm a napot." / "Most nem érem el Boopot." | `problemNote != nil` | "Újra": `pastDay != nil ? pick(day) : Task{await morning?.load(date: Date())}` |
| 2 | `.boop` `boopScene` (`:273`) → `MaBoopScene` (`MaScenes.swift:9`) | BOOP eyebrow + `ma HH:mm` (`maClock(brief.generatedAt)`; past day: only time) · title = `maiCopy(brief,.forma).headline` (fallback "Boop üzenete") · body = `brief.brief.map(\.text).joined(" ")` (fallback "Még gyűjtöm a mai képet."), 5 lines · "Beszéljük meg →" pill · face `VKBoopFace(64)` · optional row "Boop a tegnapodról" + preview | `maiCopy` `Nap/MaiView.swift:58`; row from `yesterdayReview` `:288` = `dayReviews.review(for: dayReviews.yesterday)` (`DayReview.preview`) | `brief != nil` (`.boop` only appended with brief); row only today + review exists | main button `onChat` → shell `open(.chat)` → push `BoopTabView`; row: `yesterdayOpen = yesterdayReview` → sheet `NapErtekelesSheet(review:eyebrow:onAsk:{yesterdayOpen=nil; onChat()})` `.vkSheetStyle([.large])` (`:112`) |
| 3 | `.tanulas` (a) A heted `AHetedMaScene(store:onOpen:)` (`AHeted/AHetedEntry.swift:32`) | "A HETED" + week range, memoir title, `VKDialRing(done/steps)`, "N gyors kérdés vár" / waiting line, streak chip, "Kezdjük/Folytatom" | `AHetedStore` (`current`, `steps(hasHeti:)`, `done(hasHeti:)`, `range`, `streak`, `cardOpen` = `!isDone && current.hasContent` `AHetedStore.swift:84`) | `isToday && (aHeted.cardOpen \|\| testadatok.card != nil)`; (a) wins | `onHeted` → `push(.aHeted)` → `AHetedPage`; zoom id `ShellPage.aHeted` |
| 3b | `.tanulas` (b) `MaTanulasScene(card:onOpen:onDismiss:)` (`MaScenes.swift:216`) | "HETI TANULÁS" + week pill (`tdWeekRange`), big signed kcal step (`tdSigned(card.stepKcal)` kcal), headline `tdCardHeadline`, base kcal `old → new` (`tdKcal`), 7 day dots (`card.usableDays` lit; H K Sz Cs P Sz V), optional suspicious line `tdSuspiciousLine`, "Megnézem"/"Rendben" | `TDWeeklyCard` = `testadatok.card` (`TestadatokStore.loadCard()`) | as above, no A heted | "Megnézem"/card: `onHeti` → `push(.testadatok(.het))`; "Rendben": `Task{await testadatok?.dismissCard()}` |
| 4 | `.napCarousel` `MaNapCarousel(brief:kajaPoints:today:vitals:onKaja:onSport:onHealth:)` (`Ma/MaNapCarousel.swift:6`) under `VKSectionTitle("A mai napod")`; `VKSceneCarousel(items:slides, height:300)` + page dots | slides: today `[kaja, sport, health]`, past day `[kaja, sport]` | – | `brief != nil` | see slides below |
| 4a | Kaja slide `MaKajaSlide` | KAJA label, optional pill "N pont" (`kaja?.score`, today only; `KajaDay.score` Int?), `brief.day.kcalSoFar` / `kcalTarget` kcal (`maThousands`), 3 macro chips + bars: protein g vs `proteinTarget`; carbs g vs `kcalTarget*0.5/4`; fat g vs `kcalTarget*0.3/9` (`MaMacroBar`, `VKMacroChip`) | `brief.day` fields (`Brief.Day` `BoopCore/Morning/Brief.swift:85`); `loadFood()` `MaPage.swift:132` → `food.kajaDay(on:Date(), week:false)` | slide always in carousel | `onKaja` = `onRoom(RoomEntry(.fuel))` → `open(.room(.fuel,over:nil))` → push `KajaRoot`; zoom id `ShellPage.room(RoomEntry(.fuel))` |
| 4b | Sport slide `MaSportSlide` | SPORT label + time pill; title: gym `session.title` else first `sport` `SportKind(wire:).name` else "Ma pihenőnap"; detail "N gyakorlat · kb. M perc" (done → `doneMinutes`); "Kész ✓" (done) or "Indítás" pill (today & item); steps `brief.day.steps` "N lépés" + `VKTickBar(steps/stepsGoal, 22 ticks)` | `brief.day.session`, `.sport`, `.steps`, `.stepsGoal` | always | `onSport` = `onTab(.edzes)` → `select(.edzes)` (tab switch; **does not start the workout**) |
| 4c | Egészség slide `MaHealthSlide` | EGÉSZSÉG label; dial `VKDialRing(value: normal, max: checked, word:"normál", valueText:"n/m", hue:.regeneracio, size:130)`; headline `bodySummaryText(summary).headline`, sub `maHealthSub(summary)`; states via private `Gap` enum: loading ("Betöltöm…" + skeleton), unavailable ("Nem látom az Egészség adataidat"), noMeasurement, learning(have) "n/7 nap — …" | `maHealthSummary(bodyInputs(vitals:suly:brief:today:), load: testLoad(vitals))` `Test/TestData.swift:100,17,93`; `VitalsStore.readings/loaded/unavailable`; `SulyStore.snapshot` (loaded 2 s after appear `.task`) | **today only** (`today` flag drops the slide on past days; `vitals` passed nil for past day) | `onHealth` = `onTab(.test)` |
| 5 | `.szokasok` `SzokasokMaCard(store:onOpenRoom:onOpenWizard:onOpenLog:now:)` (`Szokasok/SzokasokMaCard.swift:7`), `.id("szokasok")` | painted card (`maPainted`): chip "Szokások" (+ "nincs net" when `store.phase == .offline`), up to 2 active chains side by side: `SzRing(total,done)` + title + `SzStreakView`; below: "Most jön" next habit row with pill "Megvan" (non-derived → `Task{await store.tick(n.key)}`) / "Rögzítem" (derived → `onOpenLog(target)`); or perfect / waiting-for-evening panels; or empty "Építsd fel a reggeli láncod"; "Fejezd be a láncaid" banner when `store.lancaidPending && !lancaidRunning` ("Befejezem" → `store.applyLancaid(plan)`); `store.errorLine` | `HabitStore` (`chains`, `lancaidPending`, `lastTicked`, `eveningLead`, `phase`, `errorLine`); `HabitChains.active/next` | `isToday && SzokasokFeature.enabled && szokasok?.snapshot != nil` (`SzokasokFeature.enabled` default ON; `-szokasokEnabled NO` off) | card head: `onOpenRoom` = `szokasokRoom = true` → `navigationDestination(isPresented:)` pushes `SzokasokRoom(store:onOpenLog:{onRoom($0.room)}).vkPage()` (`MaPage.swift:100`); empty card: `onOpenWizard` = `szokasWizard = SzWizardLaunch.new(szokasok)` → `fullScreenCover SzokasVarazslo`; log target → `onRoom(target.room)` |
| 6a | `.rutinCard` `RutinMaCard(state:overview:tap:)` (`Rutin/RutinHub.swift:98`) `.vkZoomSource("rutin-card")` | progress ring + eyebrow ("Rutin · 2. hét / 8", "félbehagyva", "indul: …") + title + line (kcal train/rest day) | `RutinCardState.of(season:week:saved:today:)` `BoopCore/Rutin/RutinCardState.swift`; `rutinState` `MaPage.swift:212` (`evadStore.overview`, `rutin.saved`) | `isToday && RutinFeature.enabled(default ON) && rutin != nil` and state not `.active` | `.planned/.active`: `rutinZoom="rutin-card"; rutinPage=true` → pushes `RutinPage(hub:)`; else `rutinLaunch = rutin?.startLaunch()` → cover `RutinWizardCover(launch:hub:)` |
| 6b | `.rutinScene` `MaRutinScene(overview:tap:)` (`MaScenes.swift:100`) `.vkZoomSource("rutin-scene")` | painted card: chips "RUTIN" + "N. hét / M", `overview.head.title`, week road capsules, weight trend `wt.trendKg` kg + "cél X kg" + `MaWeightSpark(series,projection,target)`, 3 figures: `pillars.food.trainDayKcal` kcal edzésnapon · `pillars.sleep.needMin` "H ó M p" + bedtime · `pillars.block.gymDays.count`× edzés | `EvadOverview` (`evadStore.overview`) | `.active` state (replaces 6a) and `overview != nil` | `rutinZoom="rutin-scene"; rutinPage = true` |
| 7 | `.szakertok` `SzakertokRow(store:)` (`Szakertok/SzakertokRow.swift:7`) `.id("szakertok")` | `SzakertokMaCard(cards:errorLine:onOpenPage:onOpenToday:onTick:onCheckin:)` (forced `.colorScheme(.dark)` sky) or a plain `errorLine` | `SzakertokStore.today` (`rowAvailable` `:45`), `.load()` | `isToday && store.rowAvailable` (Ma passes `hasSzakertok`) | head → `pageOpen=true` → push `SzakertokPage`; "Most jön"/"+N további" → `todayOpen` sheet `SzakertokTodaySheet`; tick → `store.tick(did:)`; check-in → `router.open(.checkin)` |
| 8 | `.timeline` `MaTimeline(entries:brief:)` (`Ma/MaCards.swift:25`) `.id("bottom")` | `VKSectionTitle("Idővonal")` + glass card: `VKTimelineItem(time,title,detail,hue,symbol,art,planned,macros,score)` per entry; meal rows carry kcal + protein chips; sleep row carries Alvás score (`min(percent,100)`); empty: "Ma még nem történt semmi." | `dayTimeline(brief)` `BoopCore/Scores/DayTimeline.swift:18` (sleep first, then check-ins/meals/workout/sport/bedtime sorted by "HH:mm", entries without time dropped); `TimelineEntry.Kind` ext `.symbol/.art/.color` `MaCards.swift:89` | `brief != nil` | **no tap** (read-only) |
| 9 | Empty card `emptyCard(napEmptyState(link))` (`:302`) | title + sentence + optional action (from `napCopy(state)` `Nap/NapView.swift:309`) | `napEmptyState(link)` `NapView.swift:203` (`.notConnected`, `.offline`, `.syncFailed`, learning…) | `brief == nil && !waiting && pastDay == nil && problemNote == nil` | `.notConnected`: `connecting = true` → `.connectCover(link, isPresented:)`; `.offline/.syncFailed`: `Task{await link?.syncNow()}` |

Gestures: only taps. No swipe/long-press/pull-to-refresh on Ma itself (no `.refreshable`); carousels page horizontally (`VKSceneCarousel`, `scrollTargetBehavior(.viewAligned)`). Refresh triggers: `.task` loads (`:86-91,103,118`), `scenePhase == .active` reload of vitals/food/card/aHeted/szakertok/szokasok/yesterday (`:108-109`), `ritmus.mealDraftsTick` → `loadFood()` (`:111`).

Unused-but-present: `@State etel = EtelStore()` (`:43`) is only fed in `loadFood`; nothing renders it. `@Environment(DayReviewStore.self)`, `\.foodClient`, `RutinHub`, `EvadStore` are optional.

## 4. States

| State | Detection | Shown as | Preview flag |
|---|---|---|---|
| Loading (first brief) | `waiting` (`:54`): no brief and (`morning.loading` or past-day fetch in flight) | `MaPlaceholderCards` + hero rings with `waiting:true` (captions → `VKBone`), `VKHeroPanel(.nodata)`; skeleton fades via `VKMotion.reveal` (`:107`) | `-holdLoading YES` (`ReviewSwitch.holdLoading`, forces `brief=nil`) |
| Cached-first | `MorningStore.load` calls `showSaved` (ServerCache "brief") before fetch → no skeleton on warm start | brief instantly | n/a |
| Empty / not connected / syncing / learning | `brief == nil` after load, `napEmptyState(link)` | `emptyCard` | `-previewEmpty YES` (with `-preview shell`, `NapView.swift:48`) |
| Error | `morning.problem` (`.offline/.server/.limit/.noSession`) | `problemCard` above sections (brief kept if present) | `-previewOffline YES` (PreviewTransport offline); server error: not a dedicated flag |
| Offline | `problem == .offline` | "Nem frissült — nincs net." / "Nincs net — …"; Szokások "nincs net" chip (`store.phase == .offline`) | `-previewOffline YES` |
| Past day | `pastDay != nil` | rings not tappable (`.disabled`, no extra dimming in code), "Vissza a mai napra", `BOOP … time` without "ma", sections limited to problem/boop/napCarousel(kaja+sport)/timeline; no tanulás/szokások/rutin/szakértők; no yesterday row; no Kaja points | none (use calendar: `-maCalendar YES` opens sheet) |
| Past day failed | `pastFailed` | problem card "Ezt a napot most nem érem el." + "Újra" | none |
| Learning brief | `brief.state == .learning` → Regeneráció ring blank (nodata) | `maiCopy` learning copy | `-previewLearning YES` |
| Recovery (kímélő) | brief carries `day.recovery` | server copy in message; no session in Sport slide | `-previewRecovery YES` |
| Health permission / no data | `VitalsStore.unavailable` / `loaded` / calibrating (`MaHealthSlide.Gap`) | headline/sub texts, no dial | `-previewVitals none\|calibrating\|off` (`Ma/PreviewVitalsReader.swift`) |
| Health link not connected | `napEmptyState` `.notConnected` | empty card + "connect" button → `connectCover` | n/a (preview user is connected) |
| Evening / morning / phase | **Ma has no phase logic of its own.** Only (a) the server brief differs (copy, check-in slots in timeline), (b) `SzokasokMaCard` leads with evening chain via `HabitChains.active(chains, now:, eveningLead:)`, (c) `dayTimeline` shows "Esti zárás"/"Lefekvés" entries | content, not layout | `-previewEvening YES` (clock 21:10, evening brief), `-previewPhase reggel\|napkozben\|este` (README: legacy Nap wall; may not affect new Ma) |
| Light vs dark | `\.vkScheme` | tokens resolve both | `-appearance light\|dark\|system`, `-boop.appearance light` |
| Scrolled | – | – | `-maScroll mid\|bottom` (ids `"mid"` = napCarousel, `"bottom"` = timeline; `"scene"`, `"heted"`, `"rutin"`, `"szokasok"`, `"szakertok"`, `"top"` exist), `-previewScroll N` |
| Sections forced | – | – | `-previewAHeted card\|naplo\|page…`, `-previewTestadatok macard` (Heti tanulás card), `-rutinEnabled YES\|NO`, `-previewRutin`, `-szokasokEnabled`, `-szakertokPage YES`, `-szakertokToday YES` |
| Entry flags | – | – | `-preview shell` (signed-in fake user, PreviewTransport), `-vtab ma\|naplo\|edzes\|test`, `-previewScore terheles\|regeneracio\|alvas`, `-previewLayer chat`, `-previewOpen capture\|account\|water\|…` |

## 5. RE-SKIN SEAMS (most important)

### 5.1 Principle
Ma's data are NOT in a view model; they are (a) `@Observable` stores from the environment, (b) pure builders in `BoopCore`/app, (c) a handful of `@State` flags in `MaPage` that gate presentations. A new Ma (`HorizontMaPage`) can be a sibling view with the same env reads and the same builders.

### 5.2 Stores to take (read from `@Environment`, all `Optional`)

| Type | File | Key surface used by Ma |
|---|---|---|
| `MorningStore` | `BoopCore/Morning/MorningClient.swift:17` | `brief: Brief?` (today), `problem: MorningProblem?`, `loading: Bool`, `load(date:) async`, `brief(for ymd:) async throws -> Brief` (past day), `conflictKept`… |
| `VitalsStore` | `BoopCore/Vitals/VitalsStore.swift:7` | `readings[VitalKind]`, `loaded`, `unavailable`, `today`, `load(force:)`, `readings(on:)` (past-day judging exists but Ma does not use it) |
| `RitmusEnvironment` | `Ritmus/` | `mealDraftsTick`, `chatStore`, ledger (shell-level) |
| `HealthLink` | | `syncNow()`, `connected`, `sync.phase` → `napEmptyState(link)` |
| `TestadatokStore` | `BoopCore/Testadatok/TestadatokStore.swift:17` | `card: TDWeeklyCard?`, `loadCard()`, `dismissCard()` |
| `AHetedStore` | `BoopCore/AHeted/AHetedStore.swift:41` | `cardOpen`, `current`, `steps(hasHeti:)`, `done(hasHeti:)`, `range`, `streak`, `load()` |
| `DayReviewStore` | `BoopCore/Napertekeles/DayReview.swift:110` | `yesterday`, `review(for:)`, `load(_:force:)` |
| `HabitStore` | `BoopCore/Szokasok/HabitStore.swift:18` | `snapshot`, `chains`, `tick(key)`, `refresh()`, `lancaidPending/Running/Remaining`, `applyLancaid`, `lastTicked`, `phase`, `errorLine`, `eveningLead` |
| `SzakertokStore` | `BoopCore/Szakertok/SzakertokStore.swift:8` | `today`, `rowAvailable`, `load()`, `tick(did:)`, `answer(claimID:kind:)`, `decisions`, `errorLine` |
| `RutinHub` | `Rutin/RutinHub.swift:25` | `saved: RutinDraft?`, `reload()`, `startLaunch() -> RutinLaunch`, `RutinHub.today()` |
| `EvadStore` | | `overview: EvadOverview?` (season, head.week/weeks/title, weight series/projection/trendKg/targetKg, pillars), `load()` |
| `SulyStore` | | `snapshot`, `load()` (body inputs for health slide) |
| `\.foodClient` | | `kajaDay(on:week:) -> KajaDay` (`score: Int?`) |
| `RitmusRouter` | `Ritmus/RitmusRouter.swift:27` (`.shared`) | `open(.checkin/.este)`, `go(_:)`, `szokasokChain` |

### 5.3 Pure builders (reuse as-is; give view-ready data)

| Function | File:line | Returns |
|---|---|---|
| `dailyScores(_ brief: Brief?)` | `BoopCore/Scores/DailyScores.swift:42` | `[ScoreRing]` ×3 in order Terhelés, Regeneráció, Alvás: `kind, percent?, band?, caption, accessibility, fraction (capped 1), over` |
| `sleepDuration(_ min)` | same `:37` | "7 ó 46 p" |
| `dayTimeline(_ brief)` | `BoopCore/Scores/DayTimeline.swift:18` | `[TimelineEntry]` (`id, kind, time "HH:mm", title, detail, planned`); macros for meals via `brief.day.meals[Int(id.dropFirst(5))]`; sleep score via `dailyScores(brief)` `.alvas` |
| `maSections(isToday:hasBrief:hasTanulasCard:rutin:hasProblem:hasSzakertok:hasSzokasok:)` | `Ma/MaSections.swift:10` | `[MaSection]` — the page's block order and visibility rule (reuse to keep logic identical, or reorder) |
| `maiCopy(_ brief, .forma)` | `Nap/MaiView.swift:58` | `MaiCopy.headline/sentence/score…` (Boop message title) |
| `RutinCardState.of(season:week:saved:today:)` | `BoopCore/Rutin/RutinCardState.swift` | state enum |
| `maHealthSummary(bodyInputs(...), load: testLoad(vitals))` + `bodySummaryText` + `maHealthSub` | `Test/TestData.swift:17,93,100,105`; `BoopCore/Vitals/Body.swift:311` | `BodySummary?` (`normal`, `checked`), headline/sub; **`bodyInputs`/`testDay` are app-target internal funcs** |
| `napEmptyState(link)` / `napCopy(state)` | `Nap/NapView.swift:203,309` | empty-state model + words |
| `maDayString`, `maHeadDate`, `maDateLabel`, `maClock`, `maThousands` | `Ma/MaPage.swift:393-419`, `MaCards.swift:155` | formatting (internal, reusable) |
| `VitalKind.name/unit/format` | `MaCards.swift:121` | labels |
| `evadToday(_:)` | `BoopCore/Evad/EvadExperimentLogic.swift:373` | wire day for "Boop a tegnapodról" label |

### 5.4 Reusable view parts (restyle, or replace with own)
Content-bearing leaf views that take plain data and closures (safe to reuse unchanged inside a new frame): `MaDialScore(ring:size:waiting:)`, `MaBoopScene(title:text:time:today:row:onRow:onOpen:)`, `MaNapCarousel(...)` and its three private slides (`MaKajaSlide/MaSportSlide/MaHealthSlide` are `private`: lift to internal to restyle), `MaTimeline(entries:brief:)`, `MaTanulasScene`, `MaRutinScene`, `RutinMaCard`, `AHetedMaScene`, `SzokasokMaCard`, `SzakertokRow`, `MaPlaceholderCards`, `MaPaintedCard`/`maPainted(_:art:)`/`MaChip`. Kit pieces: `VKDialRing`, `VKTimelineItem`, `VKSceneCarousel`, `VKHeroPanel`, `VKSectionTitle`, `VKCard/VKGlassCard`, `VKBone/VKSkeleton/vkShimmer`, `VKMacroChip`, `VKTickBar`, `VKBoopFace/Dot`.

### 5.5 View-private actions that must be lifted (live in `MaPage`'s private `@State`, not in a model)

| Action | Current location | What a new Ma needs |
|---|---|---|
| Pick a day / back to today / fetch past brief | `pick(_:)` `MaPage.swift:192` + `pastDay/pastBrief/pastFailed` `:47-49` | copy the 17 lines or lift into a small `@Observable MaDayModel(morning:)` (also gives a shared day if wanted) |
| Calendar sheet | `calendarOpen` `:50`, sheet `:119` | own `@State` |
| Retry | `problemCard` closure `:331` | `pastDay.map(pick) ?? morning.load(date: Date())` |
| Empty-state button | `emptyCard` `:309` | `connecting` + `.connectCover(link, isPresented:)` (`Connect/`) or `link.syncNow()` |
| Food load | `loadFood()` `:132`, `kaja: KajaDay?` | `food.kajaDay(on:Date(), week:false)`; `etel` state is dead |
| Yesterday sheet | `yesterdayOpen` `:52`, sheet `:112` (`NapErtekelesSheet`) | own `@State` + reuse sheet |
| Szokások room/wizard, Rutin page/wizard | `szokasokRoom`, `szokasWizard`, `rutinLaunch`, `rutinPage`, `rutinZoom` `:34-40`, covers/destinations `:92-105`, `RitmusRouter.shared.szokasokChain` observer `:95` | **these are presentations hung on MaPage itself** (a `navigationDestination(isPresented:)` pushes onto the tab stack, `fullScreenCover`s). A new Ma view must re-declare them (or use the same `MaPage` as the host and only swap its inner views). `szokasokChain` observer is needed for chain-reminder taps |
| Lifecycle loads | `.task`s `:86-91,103,118`, scenePhase `:108` | must be re-attached in the new view (vitals, food, testadatok.loadCard, aHeted.load, szakertok.load, szokasok.refresh, rutin.reload+evad.load, dayReviews.load(yesterday)) |
| Navigation closures | passed in from `VilagosShell.tabPage` (`onScore,onTab,onRoom,onChat,onHeti,onHeted`) | keep the same six-closure init |
| `section(_:)` mapping | `MaPage.swift:225-270` | the block-to-view switch; reuse by building a new body over `sections` |
| Account | `\.openAccount` env | one line |

### 5.6 Cheapest re-skin routes
1. **Skin-in-place (lowest risk):** keep `MaPage` logic, replace only the visual leafs (`hero`, `MaDialScore`, `MaBoopScene`, slides, `MaTimeline`, `MaPaintedCard`) and tokens (`VK.*`). Zero action lifting; presentations remain.
2. **New sibling view:** `HorizontMaPage` with the same init (six closures) + same env reads + copied `.task`/presentation blocks (§5.5); swap at `VilagosShell.swift:84` (or inside new shell). Reuse `maSections` + builders for identical visibility rules.
3. **Shell swap:** only at `ShellView.swift:137` (§1.7); can be combined with 1 or 2.

## 6. Capture "+" and AI entry

### 6.1 Capture
* Open from anywhere: `@Environment(\.openCapture) private var openCapture` then `openCapture()` (`Capture/CaptureSheet.swift:44`; implemented `ShellView.swift:157` `capturing = true`). Already used by `VilagosShell` (`:31` tab setter; `:107` floating plus on rooms), `BoopTabView`, `KajaPage`.
* Open a single door directly (no panel): `@Environment(\.openPick)` then `openPick(CapturePick)` (`:54`; `ShellView.swift:173` = `handle(_, afterSheet:false)`). Meal composer straight: `\.openMeal(MealStart)`.
* Panel UI: `CapturePanel(onPick:onClose:)` (`CaptureSheet.swift:211`): `Color.black.opacity(0.45)` scrim (tap closes) + `CaptureSheet` card (radius 30, `glassEffect`) aligned bottom-trailing, `.padding(.bottom, 92)` "above the bottom bar and its +", `.isModal`, escape action. Transition: opacity+scale(0.85, anchor `.bottomTrailing`), reduce-motion → opacity; spring(0.32, 0.86) (`ShellView.swift:144-148`).
* Content (`CaptureSheet`, all `static`, reusable data): group "Étkezés" = `foodChips` (`allFoodChips`: Fotó `.meal(.photo)`, Szöveg `.meal(.text)`, Vonalkód `.meal(.barcode)`, Recept `.meal(.recipe)`, Kamra `.meal(.pantry)`, Ital `.meal(.drink)`) and group "Gyors rögzítés" = `doors` (`allDoors`: Víz `.quick(.water)`, Kiegészítők `.quick(.supplements)`, Edzés indítása `.area(.mozgas)`, Sport `.quick(.sport)`, Súly `.quick(.weight)`, Check-in `.cover(.checkin)`, Napló `.quick(.journal)`, Alvás `.quick(.sleep)`, Kiadás `.penzExpense`, Emlékeztető `.reminder`); both filtered by `HiddenAreas.isHidden(pick)` → today Kiadás and Emlékeztető are absent. Helpers `icon(_:)`, `art(_:)`, `hue(_:)`. 4-column grid of `VKGlyphDisc(icon:hue:size:50,art:)` + caption.
* `CapturePick` (`:6`): `.cover(RitmusCover) · .meal(MealStart.Entrance, text:) · .penzExpense · .quick(QuickLog) · .area(Hue) · .reminder`; `QuickLog` (`:27`): `water, supplements, sport, weight, sleep, journal`.
* Sheet types per pick: see §1.5 (`MealComposerSheet` large w/ `EtelGround` background, quick sheets `.vkSheetStyle([.large])`, covers `CheckinView/EsteView` full-screen). "+" is therefore **not** a system sheet; a Horizont "+" can simply restyle `CapturePanel`/`CaptureSheet` and keep `onPick` + `ShellView.handle`.

### 6.2 AI / chat
* From a tab page: pass the shell closure (`MaPage.onChat` → `open(.chat)` → `push(.chat)` on the visible tab's stack → `BoopTabView(onBack: pop, onScreen: openScreen)` `VilagosShell.swift:116`).
* From anywhere else (no shell access): `@Environment(\.openDestination)` then `openDestination(.chat)` (`BoopDestination.swift:38`; `ShellView.swift:155` → `router.go(.chat)` → `VilagosShell.route`). Or `RitmusRouter.shared.go(.chat)`.
* Bar entry: `AskBoopAccessory` (§1.6) → `open(.chat)`.
* Chat is a **pushed page, not a sheet/cover** (the shell's sheets and covers must stay free to present: comment `VilagosShell.swift:8`). Own back button, `vkPage()` hides bar. Chat internals out of scope: `BoopChat/BoopTabView.swift:60` (`init(onBack:onScreen:)`; env `RitmusEnvironment` for `chatStore`, `\.openCapture`; `-previewOpen chatAnswer|chatAsk|chatQueued`, `-previewLayer chat`).
* Other entries to chat: score page `onChat`, Ma boop scene, yesterday-sheet "ask", cards via `openScreen`.

## 7. Appearance (light/dark)

* Type: `VKAppearance { dark, light, system }` (`VKAppearance.swift:10`), key `boop.appearance` (`@AppStorage`), fallback **dark**, `scheme: ColorScheme?` (system → nil).
* Root: `BoopApp.swift:51` `.vkAppearanceRoot()` → sets `\.vkScheme` (resolved, never nil) and `.preferredColorScheme`; `SystemSchemeReader` polls `UIScreen.main.traitCollection` 1/s while "system" and on `didBecomeActive` (`:68-98`; root override hides the phone's trait).
* Every sheet/cover/page that is its own presentation must pin: `.vkScheme()` (`ShellView.swift:171`, `coverFallback`, `RutinHub.swift` etc.); `vkSheetStyle()` sets background `VK.ground`.
* Colours: `Color.vk(dark, light:)` dynamic `UIColor` (`:101`); all `VK.*` tokens answer both looks. A few cards force `.colorScheme(.dark)` (Szakértők card `SzakertokRow.swift:~25`).
* Switch UI: `AppearanceCard` (`Shell/AppearanceCard.swift:6`) — three tiles with `MiniPage(option:)` previews, `@AppStorage(VKAppearance.storageKey) raw`, writes `raw = option.rawValue`, `.sensoryFeedback(.selection)`; shown inside `AccountSheet` (`:23` of AccountSheet.swift) opened from Ma avatar. (There is a private `AppearanceOption` type distinct from `VKAppearance` in that file; check before reusing.) DEBUG: `-appearance light|dark|system`, `-boop.appearance light`.

## 8. Traps

1. **Native tab bar = no scroll hooks.** The collapse only works if the tab's root view is a single vertical `ScrollView`. Wrapping Ma's scroll in anything that blocks the primary scroll (e.g. `ScrollView` inside `ScrollView`, or a `List`+custom pager) kills minimisation. `.padding(.bottom,170)` is hand-tuned for bar + accessory.
2. **Accessory disappears on push** (by design, iOS 26.1+ `isEnabled:`); on iOS 26.0 it stays always (`:243-247` fallback) and was the origin of mezo-r36n9.367.
3. **`tabViewBottomAccessory` / `.prominent` role are OS-version gated** (`#available(iOS 26.1)`, `iOS 27`). A custom bar must re-implement both folded and expanded states plus Reduce Motion.
4. **Cards zoom into pages by id**: `.vkZoomSource(ShellPage.score(kind))`, `ShellPage.room(RoomEntry(.fuel))`, `ShellPage.aHeted`, `ShellPage.testadatok(.het)`, `"rutin-card"`, `"rutin-scene"`, `"szakertok-card"`. If the re-skin changes ids, the zoom silently degrades to a plain push (`vkZoomPage` without matching source).
5. **Ma pushes pages itself** (`navigationDestination(isPresented:)` for `SzokasokRoom`, `RutinPage`, `SzakertokPage` — `MaPage.swift:100,105`, `SzakertokRow.swift:~36`) *and* via shell closures. These pushes bypass `ShellPage`/`paths`, so `AskBoopAccessory`'s `shown:(paths[tab] ?? []).isEmpty` does not know a Ma-pushed page is open (accessory stays; `vkPage()` hides the tab bar only). Preserve or unify in a new shell.
6. **Score rings disabled on past days** and `ScoreDetailPage` reads `morning?.brief` (today only, `ScoreDetailPage.swift:~15`): a past-day tap would show today's data, so keep `.disabled(pastDay != nil)`.
7. **Health slide is today-only; Kaja points today-only** (`kajaPoints: pastDay == nil ? kaja?.score : nil`, vitals nil on past day).
8. **`Brief` presence ≠ "today loaded"**: `.boop`/`.napCarousel`/`.timeline` appear with any brief; the problem card can sit above a stale brief. Keep the `problem` + `brief` combination logic (`problemNote`).
9. **`ForEach(sections, id:\.self)`** needs `MaSection` Hashable-by-enum; duplicated cases would collapse (none today). `.id("mid"/"bottom"/…)` are used by `-maScroll` review flags only.
10. **Hidden areas** (`HiddenAreas.hidden`, `HiddenAreas.swift:19`): Pénz, Levél, Évad (hence weekly review), Energia (pulzus), Forma room, Kapacitás, Emlékeztetők are unreachable by design. Do not wire tiles for them; always go through `shellPlace(for:)`/`handle()` guards. `.menu` is visible (Kaja Hét/menu).
11. **Presentation ordering**: two presentations never overlap; picks from the "+" panel currently open immediately (`afterSheet:false`, owner 2026-12-07 layer change) but the `*AfterCapture` machinery is still wired for notification taps. Keep `ShellView` intact when swapping the shell.
12. **`MorningTriggers`** (in `VilagosShell.swift:66`) loads the day's brief; dropping it in a new shell means Ma never receives `morning.brief`.
13. **Env closures are `@MainActor @Sendable` defaults no-ops** (`openCapture`, `openAccount`, `openPick`, `openMeal`, `openDestination`): a view outside `ShellView`'s subtree (e.g. a preview root) silently does nothing.
14. **Mic glyph in the accessory is fake**; voice is only in the chat composer. Do not promise a one-tap voice from the bar without new code.
15. **Szokások/Rutin/Szakértők flags** (`SzokasokFeature.enabled`, `RutinFeature.enabled`) default ON; Ma mixes DEBUG-only seeding (`ReminderPreviewSeed`, `PreviewVitalsReader`) — preview launches use fixtures, not server data.
16. **Dynamic type**: `MaDialScore` and header are capped (`…xxLarge`, `…accessibility2`); `VKSceneCarousel` falls back to a vertical stack at accessibility sizes (fixed `height:300` only when `typeSize <= .large`).
17. `MaBoopScene` is `.padding(.horizontal, -16)` (full-bleed out of the 16-pt column) and `vkSceneFade()`; any new column width must account for it.
18. `-previewPhase` is documented for the legacy Nap wall; the new Ma has no clock-based phase UI (verify before relying on it for evening/morning shots; `-previewEvening YES` is the reliable one).

## 9. Ten-line seam summary

1. Shell swap point: `Boop/Shell/ShellView.swift:137` (`VilagosShell()`); sheets/covers/overlay/env closures wrap it and survive.
2. The bar is the **native TabView** (`VilagosShell.swift:43,62,63`); collapse/ask-stretch/mic/+ are OS behaviours, there is no app scroll state.
3. Routing contract: `RitmusRouter.destination` + `shellPlace(for:)` + `ShellPage` (`.room/.score/.chat/.testadatok/.aHeted`) + `RoomEntry`; hidden areas return nil.
4. "+": `@Environment(\.openCapture)`; panel `CapturePanel`/`CaptureSheet` data tables `foodChips`/`doors`; routed by `ShellView.handle(_:afterSheet:)`.
5. AI: `open(.chat)` = push `BoopTabView(onBack:onScreen:)`; from anywhere `openDestination(.chat)`.
6. Date: Ma-local `pastDay: Date?` + `pick(_:)`; `VKCalendarButton` + `VKCalendarSheet(selected:hue:marks:latest:onPick:)`; Ma has no week strip; `VKWeekStrip(days:hue:onPick:)` exists with marks `done/planned/missed/none/ring`.
7. Ma data = env stores (`MorningStore.brief/problem/loading/brief(for:)`, `VitalsStore`, `HabitStore`, `TestadatokStore.card`, `AHetedStore`, `SzakertokStore`, `RutinHub`+`EvadStore`, `DayReviewStore`) + pure builders `dailyScores`, `dayTimeline`, `maSections`, `maiCopy`, `maHealthSummary/bodyInputs`, `napEmptyState`.
8. Block order/visibility is one pure function: `maSections(...)` (`Ma/MaSections.swift:10`); `MaPage.section(_:)` maps each case to a view.
9. View-private actions to lift/copy if Ma is rebuilt as a new view: `pick(_:)`, `loadFood()`, retry/connect closures, the Szokások/Rutin/Szakértők push+cover presentations, the lifecycle `.task`s, and the six navigation closures.
10. Appearance: `VKAppearance` + `.vkAppearanceRoot()` at app root (`BoopApp.swift:51`), `.vkScheme()` on every presentation, `AppearanceCard` inside `AccountSheet`; preview with `-appearance light|dark|system` and states with `-holdLoading`, `-previewEmpty`, `-previewOffline`, `-previewVitals`, `-previewEvening`, `-maScroll`, `-maCalendar`.
