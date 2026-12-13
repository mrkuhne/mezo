# Function-parity audit A — app SHELL + the Ma page

Worktree: `/Users/mrkuhne/Applications/Personal/Mezo/mezo/.claude/worktrees/laughing-maxwell-fd613c` (branch `spike/atlas-para`, read-only audit, current code).
All paths below are relative to `ios/` unless they start with `docs/`. Anchors are `path:line` in THIS worktree.
The yesterday head-start (`origin/spike/boop-atlas-ma:.../15-fooldalak-funkcio-osszefoglalo.md` §0/§1) was checked against the code: its Ma block table is correct; additions/corrections are listed in §Staleness at the end.

Legend: "store" = `@Observable` class injected with `.environment(x)` in `Boop/RootView.swift`; "brief" = `Brief` (BoopCore/Morning/Brief.swift), the server's morning brief for one day.

---------------------------------------------------------------------------------------------------

# PART 1 — THE SHELL

## 1.1 Boot chain (what wraps the shell)

| Layer | File:line | What it does |
|---|---|---|
| `BoopApp` | `Boop/BoopApp.swift:5-60` | `Lagy.registerFonts()`, `ReminderPresenter.install()`, `KeyboardDismiss.install()` (tap outside text closes keyboard, every screen). Root: `RootView().environment(session).vkAppearanceRoot().onOpenURL{RitmusRouter.shared.openWorkout(route:)}`. `.task`: (DEBUG: `debugNotify`, `WorkoutActivityController.debugPreview`, and `-preview X` -> `session.debugPreview(X)`; return) else `session.bootstrap()`. |
| `vkAppearanceRoot()` | `BoopKit/.../Vilagos/VKAppearance.swift:43,55-66` | Reads `@AppStorage("boop.appearance")` (dark default / light / system), sets `\.vkScheme` env + `.preferredColorScheme`, animates 0.25 s on change. "Rendszer szerint" polls `UIScreen.main.traitCollection.userInterfaceStyle` once a second + on `didBecomeActive` (`SystemSchemeReader`, :69-100). |
| `RootView` | `Boop/RootView.swift:7-` | Switch on `session.state` (`Session.State`): `.loading` -> `Splash` (VK.ground + `VKBoopDot(72)`, :362), `.signedOut` -> `AuthFlow()`, `.offline` -> `OfflineView` (title „Nem érem el a szervert.", body, `VKButton("Újra próbálom")` -> `session.retry()`), `.needsOnboarding(me)` -> `OnboardingFlow`, `.ready(me)` -> `ReminderHub.activate(for:)` then `ShellView(me:)`. Cross-fade `.animation(.easeInOut 0.3, value: session.state)`. |
| `ShellView` | `Boop/Shell/ShellView.swift:17` | Hosts `VilagosShell()` + every page-level presentation (see 1.7). |
| `VilagosShell` | `Boop/Shell/VilagosShell.swift:14` | The four-tab native `TabView`. |

`RootView` also keeps invisible "trigger" views as `.background` (not UI, but they keep data fresh): `SyncTriggers` (HealthKit sync on foreground, calendar change), `ReminderTriggers`, `RitmusTriggers` (outbox flush + reminder re-plan), `SzokasReminderTriggers`, `WidgetTriggers`, `PenzTriggers`, `KapacitasTriggers`, `PlanCardTriggers` (chat plan cards -> habit/evad store refresh), `WeeklyReviewTriggers` (only when Évad not hidden). `MorningTriggers(store: morning)` is a `.background` of `VilagosShell` (`VilagosShell.swift:66`, defined `Boop/Nap/NapView.swift:259`): loads `morning.load(date: Date())` on appear, on `ritmus.sleepTick`, on `ritmus.checkInTick`, on scenePhase `.active`, and on `NSCalendarDayChanged`.

## 1.2 Environment objects / stores injected in RootView (`Boop/RootView.swift:92-118`)

Optional values are injected with `.environment(x)` (x is an `Optional<T>` @State) and read in views as `@Environment(T.self) private var x: T?`.

| Injected | Type | Built (live) at |
|---|---|---|
| `link` | `HealthLink` | `HealthLink(client: session.client, userId:)` RootView `updateLink` |
| `morning` | `MorningStore` | `MorningStore(client:, cache: liveCache, onUnauthorized: signOut)` |
| `ritmus` | `RitmusEnvironment` | `.live(client:health:userId:train:raw:)` |
| `\.foodClient` | `FoodClient?` | |
| `\.trainClient` | `TrainClient?` | |
| `\.planClient` | `PlanClient?` | `session.planClient` |
| `\.serverCache` | `ServerCache?` | per-user cache dir |
| `\.workoutFolder` | `URL?` | outbox dir |
| `penz`, `level`, `evad`, `suly`, `testadatok`, `rutin`, `dayReviews`, `tudas`, `aHeted`, `szakertok`, `szokasok`, `learningPause`, `sport` | `PenzStore`, `LevelStore`, `EvadStore`, `SulyStore`, `TestadatokStore`, `RutinHub`, `DayReviewStore`, `TudasStore`, `AHetedStore`, `SzakertokStore`, `HabitStore`, `LearningPauseStore`, `SportStore` | `updateLink` |
| `\.kapacitasClient`, `kapacitasStore` | `KapacitasClient`, `KapacitasStore` | |
| `vitals` | `VitalsStore` | `VitalsStore(reader: HealthKitReader())` (preview: `PreviewVitalsReader()`) |

ShellView adds: `.environment(router)` (`RitmusRouter.shared`, `@Observable` singleton `Boop/Ritmus/RitmusRouter.swift:24`), and closures via env keys `\.openAccount` (`Shell/AccountSheet.swift:6`), `\.openDestination` (`Shell/BoopDestination.swift:34`), `\.openMeal`, `\.openCapture`, `\.openPick` (`Capture/CaptureSheet.swift:32-58`), `\.setRoomOpen` (ShellView.swift:6, legacy). VilagosShell adds `\.roomEntry`, `\.closeRoom`, `\.edzesVilagos`, `\.nkFloatingPlus` for pushed rooms.
`session` (`Session`) is `.environment(session)` from BoopApp.

Preview wiring (DEBUG, `-preview <x>` present): `RootView.swift:~198-250` builds everything from `PreviewTransport` + fixture clients instead; `vitals = VitalsStore(reader: PreviewVitalsReader())`; `aHeted` only exists in preview when `-previewAHeted` is set (else nil, so the A heted card never shows in preview unless asked).

## 1.3 Tabs, per-tab stacks, the "+" tab

`VilagosShell.swift:14-75`
- State: `@SceneStorage("vtab") tabRaw` (`VKTab.rawValue`, restored by iOS scene restore; default `.ma`) :15; `@State paths: [VKTab: [ShellPage]]` :18 (one `NavigationStack` path per tab, NOT persisted); `@Namespace zoom` :19.
- `VKTab` (`BoopKit/.../Vilagos/VKChrome.swift:4-13`): `ma` "Ma" `sun.max.fill`; `naplo` "Napló" `book.closed.fill`; `edzes` "Edzés" `figure.run`; `test` "Test" `heart.fill`.
- `TabView(selection: shellSelection)`: `ForEach(VKTab.allCases) { Tab(t.title, systemImage: t.symbol, value: ShellTab.tab(t)) { NavigationStack(path: path(t)) { tabPage(t).overlay(alignment:.bottom){BarFloor()}.toolbar(.hidden,for:.navigationBar).navigationDestination(for: ShellPage.self){…} }.vkZoomScope(zoom) } }` :43-57.
- The "+" is a fifth `Tab("Rögzítés", systemImage:"plus", value: ShellTab.plus, role: plusRole) { Color.clear }` :60; `plusRole` = `.prominent` on iOS 27+, `.search` on iOS 26 (:77-79). The selection binding (:27-34): setting `.plus` calls `openCapture()` (env closure) and never changes the selected tab (`get` always returns `.tab(tab)`); setting `.tab(t)` -> `select(t)` = `tabRaw = t.rawValue`.
- Re-tapping the selected tab does nothing special (no pop-to-root, no scroll-to-top); the system handles tab-bar behaviour.
- `ShellTab` :236 = `.tab(VKTab)` / `.plus`.
- Tabs once visited stay mounted (TabView keeps them) -> `MaPage` state (`pastDay`, scroll position, sheets) survives tab switches. Each tab owns its own selected-day state (Ma `pastDay` @State; Test `pastDay` @State `Test/TestPage.swift:23`; Napló/Edzés/Kaja their own) — the selected day is NOT shared between tabs.
- Tab content:
  - `.ma` -> `MaPage(onScore:{open(.score($0))}, onTab: select, onRoom:{open(.room($0, over:nil))}, onChat:{open(.chat)}, onHeti:{push(.testadatok(.het))}, onHeted:{push(.aHeted)})` :84-85
  - `.naplo` -> `NaploPage(onTab: select, onHeted:{push(.aHeted)})` :87
  - `.edzes` -> `NapView(initialRoom:.mozgas, onHome:{select(.ma)})` with env `roomEntry=RoomEntry(.mozgas)`, `edzesVilagos=true` (DEBUG fixtures: `EdzesFulFixture.asked`) :88-95,121-125
  - `.test` -> `TestTab(onSleep:{open(.room(RoomEntry(.alvas), over:.test))}, onWeight:{open(.room(RoomEntry(.suly), over:.test))}, onTestadatok:{push(.testadatok(.page))})` :94-97

## 1.4 Navigation: `ShellPage`, `ShellPlace`, `BoopDestination`, routing

- `enum ShellPage: Hashable` (VilagosShell.swift:227): `.room(RoomEntry)`, `.score(ScoreKind)`, `.chat`, `.testadatok(TDLayerStart)` (`.page|.wizard|.het`), `.aHeted`. Also used as the zoom id of its source card.
- `enum ShellPlace` (`Shell/HiddenAreas.swift:60`): `.tab(VKTab)`, `.room(RoomEntry, over: VKTab?)`, `.chat`, `.score(ScoreKind)`.
- `enum BoopDestination` (`Shell/BoopDestination.swift:14`): `.home`, `.nap(NapTab)`, `.room(RoomEntry)`, `.chat`. `RoomEntry(hue, tab:, sub:)` :5.
- `shellPlace(for:)` (HiddenAreas.swift:70-83) — THE routing function for outside requests: hidden area -> nil (nothing opens); `.home`/`.nap(.ma)` -> `.tab(.ma)`; `.nap(.napok)` -> `.tab(.naplo)`; `.chat` -> `.chat`; `.room(e)`: hue `.mozgas` -> `.tab(.edzes)`; `.alvas`/`.suly` -> `.room(e, over: .test)`; else `.room(e, over: nil)`.
- `open(_ place)` (VilagosShell.swift:167-178): `.tab(t)` -> `paths = [:]` (closes EVERY tab's pushed pages) then `select(t)`; `.room(e, over)` -> `select(over)` if any, `push(.room(e), on: over ?? tab)`; `.score(k)` -> push on visible tab; `.chat` -> push(.chat).
- `push(_:on:)` :181-187: appends to the (given or visible) tab's stack; same page twice in a row is NOT stacked. `pop()` :190-194 removes last of the visible tab's stack.
- Entry points into the shell routing: `RitmusRouter.go(_:)` sets `destination`; `VilagosShell` consumes on `.onAppear` and `.onChange(of: router?.destination)` -> `route(d)` -> `shellPlace(for:)` -> `open` (:67-68,162-165). `\.openDestination = { router.go($0) }` (ShellView.swift:155) lets any page send a destination. Old `@SceneStorage("tab")` key is read once on launch by `homeDestination(restored:)` (`BoopDestination.swift:23`): "naplo" -> Napló tab, "boop" -> chat, "terv" -> Évad room (hidden -> nothing).
- `router.workoutAsked` (rest-over notification / Lock Screen card) -> `open(.tab(.edzes))` (:71).
- `openScreen(name)` (:140-155) — the closed list a chat action card may point at: `ma|naplo|edzes|test` -> `open(.tab(...))`; `etel` -> push `.room(RoomEntry(.fuel))`; `lista` -> `.fuel sub:"list"`; `menu` -> `.fuel sub:"menu"`; `alvas` -> room `.alvas`; `suly` -> room `.suly`; `testadatok` -> `.testadatok(.page)`; `a_heted` -> `.aHeted`; default ignored. NOTE: this one calls `push(.room…)` directly, bypassing `shellPlace` (so `alvas`/`suly` push on the CURRENT tab, not `.test`).
- `shellPage(_:)` :102-119 (what a pushed ShellPage renders):
  - `.room(entry)` -> `roomPage(entry)` + `.environment(\.nkFloatingPlus,true)` + overlay `VKFloatingPlus(raised:true){ openCapture() }` (a 58 pt glass "+" bottom-right, label „Rögzítés", `BoopKit/.../VKSheet.swift:300`). `entry.hue == .fuel` -> `KajaRoot(onClose: pop, start: KajaRoot.Week(rawValue: entry.sub))`; else `NapView(initialRoom: entry.hue, onHome: pop)` with `roomEntry`, `closeRoom=pop`.
  - `.aHeted` -> `AHetedPage(store:, onClose: pop, onHeti:{push(.testadatok(.het))})` (only if the env `AHetedStore` exists)
  - `.testadatok(start)` -> `TestadatokRoot(start:, onClose: pop)`
  - `.score(kind)` -> `ScoreDetailPage(kind:, onBack: pop, onChat:{open(.chat)})`
  - `.chat` -> `BoopTabView(onBack: pop, onScreen: openScreen)`
  - every destination is wrapped `.tint(nil).vkZoomPage(p).vkPage()` (:52) — tab bar's ink tint (`.tint(VK.ink)` on the TabView :64) is cleared on pages.
- NON-`ShellPage` pushes: pages inside the Ma tab use `navigationDestination(isPresented:)` on the same Ma NavigationStack and so are NOT in `paths` — `SzokasokRoom` (MaPage:100), `RutinPage` (MaPage:105), `SzakertokPage` (SzakertokRow:27). Consequence: `askBoopAccessory(shown: (paths[tab] ?? []).isEmpty)` stays true while these are open (see Traps §1.12).

## 1.5 The tab bar fold (native Liquid Glass bar), the ask accessory, BarFloor

APIs (all iOS 26 SDK; deployment target `IPHONEOS_DEPLOYMENT_TARGET = 26.0`, `BoopKit/Package.swift:7 .iOS(.v26)`; dev sim is iOS 27.2):
- `TabView(selection:){ Tab(...) }` (value-based `Tab` API), `.tabBarMinimizeBehavior(.onScrollDown)` (VilagosShell.swift:62) — NO availability check. The system finds each tab's scroll view; no page has a scroll hook. Folded bar = one row: selected tab's icon · accessory · "+" circle. Scroll up or tap the icon expands it.
- `.tabViewBottomAccessory` (iOS 26) / `tabViewBottomAccessory(isEnabled:)` (iOS 26.1) in a private `askBoopAccessory(shown:onAsk:)` extension (:242-248): `#available(iOS 26.1,*)` -> `tabViewBottomAccessory(isEnabled: shown){AskBoopAccessory}` else the unconditional variant (cannot be disabled on 26.0). `shown = (paths[tab] ?? []).isEmpty` :63 — accessory off whenever the visible tab has a pushed ShellPage (pushed pages hide the tab bar via `vkPage()` `.toolbarVisibility(.hidden, for:.tabBar)` and a lone accessory row would otherwise float over the chat composer; mezo-r36n9.367).
- `AskBoopAccessory` (:253-277): ONE `Button(action: onAsk)` (onAsk = `open(.chat)` -> push chat on the visible tab). Content: `VKBoopDot(size: placement == .inline ? 22 : 26)` · `Text("Kérdezd Boopot")` (`.body`, `VK.ink2`, 1 line, minScale 0.8) · Spacer · `Image(systemName:"mic")` ONLY when `placement != .inline` (the mic is a decoration inside the same button — it is NOT a separate mic button; tapping it opens the chat, no voice recording from here). Reads `\.tabViewBottomAccessoryPlacement` (`.inline` when the bar is folded). A11y: element ignores children; label „Kérdezd Boopot", hint „Megnyitja a beszélgetést Booppal", trait button; `.dynamicTypeSize(...xxLarge)`.
- `BarFloor` (:281-294): overlay inside EVERY tab's NavigationStack content (`.overlay(alignment:.bottom){BarFloor()}` :48): `LinearGradient(VK.ground 0 -> 0.85 -> 0.97, top to y 0.6)` 150 pt tall + a blurred (radius 40) 90 pt ellipse gradient `VK.regen2 0.22` -> `VK.terheles2 0.18` offset y 50, `.ignoresSafeArea(edges:.bottom)`, `allowsHitTesting(false)`, a11y hidden. Page content therefore fades into the ground under the bar.
- `VK.ground.ignoresSafeArea()` behind the TabView in a bottom-aligned ZStack :41-42. `.tint(VK.ink)` on the TabView :64.
- Ma reserves `padding(.bottom, 170)` for bar + accessory (MaPage:73).
- Pushed pages (`vkPage()` VKTransition.swift:39): hide the nav bar (`.toolbar(.hidden,for:.navigationBar)`) and the TAB BAR (`.toolbarVisibility(.hidden,for:.tabBar)`), and re-enable UIKit swipe-back with `VKSwipeBack` (background UIViewControllerRepresentable; its probe sets `interactivePopGestureRecognizer.delegate = VKSwipeBackGuard`, enabled only when `nav.viewControllers.count > 1 && nav.transitionCoordinator == nil`, never simultaneous with other recognisers). Rooms get the `VKFloatingPlus` instead of the bar's "+".

## 1.6 Zoom transition + page chrome helpers (`BoopKit/.../Vilagos/VKTransition.swift`, `VKPage.swift`)

- `.vkZoomScope(ns)` (:25) sets env `\.vkZoom = ns` for a NavigationStack (applied to each tab's stack, VilagosShell:55).
- `.vkZoomSource(id, radius: VK.cardRadius=24)` (:30,51-68): card -> `matchedTransitionSource(id:in:)` with a `RoundedRectangle` clip whose radius is clamped to half the measured shorter side (`VKZoomClip.radius`, avoids the diamond bug .373/.375). No-op without a namespace.
- `.vkZoomPage(id)` (:35,78-93): `navigationTransition(.zoom(sourceID:id, in: ns))`; falls back to plain push when `accessibilityReduceMotion` is on or no namespace/source.
- `.vkPage()` (:39): see 1.5.
- Ids used from Ma: `ShellPage.score(kind)` (rings), `ShellPage.room(RoomEntry(.fuel))` (Kaja slide — zoom only matches if the pushed entry equals exactly `RoomEntry(.fuel)` with nil tab/sub), `ShellPage.aHeted`, `ShellPage.testadatok(.het)`, `"rutin-card"`, `"rutin-scene"`, `"szakertok-card"` (strings, pages from isPresented destinations).
- `VKPageHead(title, line:)`, `.vkPageBar(onBack:){trailing}` (back button `VKRoundButton("chevron.left", label:"Vissza")` pinned top-left, optional trailing button), `VKRoundButton(symbol,label:action:)` (44 pt glass circle), `VKPressStyle`, `VKMotion.{press,change,reveal}` (VKPage.swift). Ma itself does NOT use `vkPageBar`/`VKPageHead` (it is a tab root; its header is custom).

## 1.7 Page-level presentations hung on `ShellView` (boop-ios.md §9: presentations live here, never on pushed pages)

State and triggers `Boop/Shell/ShellView.swift`:
- **The "+" capture PANEL** (`capturing`, :22,140-148): an `.overlay` layer, NOT a sheet (owner 2026-12-07). Transition `.opacity.combined(with:.scale(0.85, anchor:.bottomTrailing))`, reduce-motion -> `.opacity`; spring(0.32, 0.86) / easeInOut 0.2. Opened by the "+" tab, `VKFloatingPlus`, `\.openCapture`. `CapturePanel` (`Capture/CaptureSheet.swift:211-228`): 45 % black scrim (tap = close, a11y „Bezárom"), the card bottom-trailing, `padding(.bottom, 92)`, a11y modal + escape action.
- Pick handling `handle(_:afterSheet:)` :64-86: `HiddenAreas.isHidden(pick)` -> ignored. From the panel `afterSheet:false` (the panel closes first: `capturing=false`): `.cover` -> `router.open(cover)`; `.meal` -> `meal = pick.mealStart`; `.penzExpense` -> `penzCapture=true`; `.quick(k)` -> `quick = k`; `.area(hue)` -> `router.go(.room(RoomEntry(hue)))`; `.reminder` -> `router.openReminders()`. `afterSheet:true` queues into `…AfterCapture` vars opened by `openCoverAfterSheet()` (onDismiss of account sheet / covers).
- Sheets / covers on ShellView (all `.vkScheme()`-pinned): meal composer `.sheet(item:$meal)` (`MealComposerSheet(start:, look: EtelLook.kaja)`, large, corner 34, drag indicator, `EtelGround` background) with `MealMomentModel` result presenter (`.mealMoment(moment)`) and toast; `.sheet(isPresented:$penzCapture)` `PenzCaptureSheet`; `.sheet(item:$quick)` `quickSheet(kind).vkSheetStyle([.large])`; `.sheet($account)` `AccountSheet(me:).vkSheetStyle()`; `.fullScreenCover(item: router.cover)` -> `CheckinView(env:catchUp:)` / `EsteView(env:brief:)` (or `coverFallback` with a „Bezárom" chevron); `.fullScreenCover` Emlékeztetők page (hidden area -> suppressed); `.sheet` new-reminder; `.fullScreenCover` weekly review (Évad hidden -> suppressed); DEBUG-only sheets `previewNaploDay`, `previewMegvolt`.
- Two presentations never overlap: `.onChange(of: router.cover/review/reminders)` (:256-291) close the panel/account and defer the new one.
- `covered` (:130) = any of capturing/account/meal/penz/quick/cover/reminders/review -> `router.shellCovered` (workout player waits for it).
- Toast: `.vkToast($toast, action: moment.undo.action(for: toast)) { moment.undo.undo() }` (undo for a meal). `moment.onToast/onClear/onRefresh` wired in `.onAppear` :160-163. `scenePhase == .background` -> `moment.undo.commitAllNow()` :170.
- Meal save from the shell: `ShellView.mealDone(_:current:meal:moment:ritmus:)` :121 (-> `ritmus.shellMealDone()` re-reads the Étel day).

## 1.8 The "+" capture panel — contents and each flow (`Capture/CaptureSheet.swift`, `Capture/QuickSheets.swift`, `Capture/WhenRow.swift`)

Layout: card radius 30, `VK.ground 0.55` + `.glassEffect(.regular)` + gradient rim, shadow; two groups of 4-column icon grids; each tile = `VKGlyphDisc(50)` + name (caption.semibold, 2 lines). A11y label = `"<title> · <sub>"` for doors, title for meal chips.

Group "Étkezés" (all 6 shown; `HiddenAreas.isHidden(.meal)` = false): Fotó (`.meal(.photo)`), Szöveg (`.text`), Vonalkód (`.barcode`), Recept (`.recipe`), Kamra (`.pantry`), Ital (`.drink`) — all open `MealComposerSheet` at that entrance (`CaptureSheet.swift:118-122`; recipes/pantry are back since .288.8).
Group "Gyors rögzítés" (visible = `allDoors` minus hidden; Kiadás and Emlékeztető are hidden): 
| Door (sub) | Pick | What happens | Saved through |
|---|---|---|---|
| Víz (egy koppintás) | `.quick(.water)` | `WaterSheet` amounts -> `onDone("Víz +N ml")` | `food.water(ml:date:clientRef:capturedAt:)` (`QuickSheets.swift:117-124`) |
| Kiegészítők (bevettem) | `.quick(.supplements)` | `SupplementsSheet`: a row per supplement group, tap toggles | `store.load(food:now:extras:false)` + `store.toggle(group)` (:328-370) |
| Edzés indítása (a mai terv szerint) | `.area(.mozgas)` | `router.go(.room(RoomEntry(.mozgas)))` -> `shellPlace` -> **Edzés tab** (paths cleared) | navigation only |
| Sport (röpi, futás, bármi) | `.quick(.sport)` | `SportLogSheet(tonight: sportStore.week?.tonight, lastRpe:, withWhen:true)`; toast „<sport> · N perc rögzítve" | `sportStore?.noteLogged(payload)` (ShellView:105-111); loads `sportStore.load()` |
| Súly (mérés felvétele) | `.quick(.weight)` | `WeightSheet` + „Mikor?" row | `ritmus.captureWeight(kg:at:)` -> toast „Súly X kg rögzítve" (:166-174) |
| Check-in (fél perc) | `.cover(.checkin)` | `router.open(.checkin)` -> full-screen `CheckinView` | daily-loop ledger/outbox (not in scope) |
| Napló (egy sor, bármikor) | `.quick(.journal)` | `JournalSheet` (text, „Mentem") | `ritmus.captureJournal(text:at:)` -> „Naplóba írva" (:311-318) |
| Alvás (éjszaka kézzel) | `.quick(.sleep)` | `SleepLogSheet` (bed/wake time boxes, hours, quality) | `ritmus.captureSleep(SleepLogPayload)` -> „Alvás Xó rögzítve"; `ritmus.sleepTick` makes `MorningTriggers` reload the brief |
| (hidden) Kiadás / Emlékeztető | `.penzExpense` / `.reminder` | suppressed by `HiddenAreas` | — |
Quick sheets with a „Mikor?" row (Súly, Alvás, Napló, Sport, Ital) use `WhenRow`/`VWhenRow` (`WhenRow.swift`): chips Most/Tegnap/Más, range = today and the previous 6 days (`whenEarliest`), `whenResolved`, `whenToast`. DEBUG `-previewWhen tegnap` preselects yesterday. Every quick sheet closes itself with `onDone(String?)`; ShellView sets `quick = nil` and shows the toast text.
Tile glyph/hue: `CaptureSheet.icon/art/hue` :144-206.

## 1.9 Account sheet (opened from Ma's header avatar via `\.openAccount`)

`Shell/AccountSheet.swift:15-31`: `VKSheetFrame(tone:.ma, eyebrow:"Fiók", title:"A fiókod")` containing `TudasEntryRow()` („Mit tud rólam Boop", `Tudas/TudasPage.swift:37`, only if `TudasStore` exists), `AppearanceCard()` (Kinézet: three tiles Sötét / Világos / Rendszer szerint writing `@AppStorage("boop.appearance")`, selection haptic, `Shell/AppearanceCard.swift`), `EnAccountSection` (avatar initial, name, email, `VKButton("Kijelentkezés")` -> confirmationDialog „Kijelentkezel?" -> `session.signOut()`). Presented `.sheet($account){…vkSheetStyle()}` (detents medium+large).

## 1.10 Hidden areas (`Shell/HiddenAreas.swift:8-57`)

`HiddenArea`: penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok, menu. `HiddenAreas.hidden = all minus [.menu]` (weekly menu is back since .417). Guards: `shellPlace(for:)` (nil), `handle(pick)` in ShellView, Emlékeztetők page/sheet covers, weekly-review cover, `WeeklyReviewTriggers` (replaced by a task that cancels the Sunday notification when Évad hidden), widget reminders cleared (`widgetReminders`). `HiddenAreas.area(of: hue)` maps hue -> area: penz, level, evad, pulzus->energia, forma. Un-hide = remove from `hidden`. NOTE: closures that call `open(.room(…))` directly (`MaPage.onRoom`, `openScreen`) do NOT pass through `shellPlace`, so they are not guarded — today they only ever pass `.fuel`/`.mozgas`/`.suly`/`.alvas`.

## 1.11 DEBUG preview machinery (shell + Ma-relevant) — exact CLI forms

Command form (README `ios/README.md:42`): `xcrun simctl launch <sim-udid> io.mrkuhne.boop -preview shell [flags…]` — flags are `-key value` pairs read from `UserDefaults.standard` (NSArgumentDomain). Bundle id: `io.mrkuhne.boop`.

Build / test commands quoted from `ios/README.md:25-40`:
```
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath ../build/kit
cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app
```
The README has NO plain "build + install on simulator" command (only `xcodebuild test`). The `boop` skill (`.claude/skills/boop/SKILL.md:93-96`) says: create your own sim `xcrun simctl create "Boop · <issue>" "iPhone 17 Pro Max"` -> `xcrun simctl boot <udid>` -> `xcrun simctl install/launch <udid> …`. Inferred (NOT written anywhere in the repo, unverified): `cd ios && xcodebuild build -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,id=<udid>' -skipPackagePluginValidation -derivedDataPath build/app` then `xcrun simctl install <udid> build/app/Build/Products/Debug-iphonesimulator/Boop.app` then `xcrun simctl launch <udid> io.mrkuhne.boop -preview shell -vtab ma`. Phone install: `ios/scripts/install-on-phone.sh` (needs team id in `~/.config/boop/team`; not for simulator). Currently booted sims on this Mac (from `simctl list`): "Boop · Atlas Ma" 2711D6BF-7424-4B59-A512-262FBB18528B, "Atlas · Atrium", "Atlas · Fényasztal" (other sessions' devices — create your own).

Flags that act on the NEW shell/Ma (each verified by grep to be read by current code):
| Flag | Read at | Effect |
|---|---|---|
| `-preview shell` | `BoopApp.swift:57` -> `Session.debugPreview` (`BoopCore/Session.swift:92`) | signs in "Dani" (onboarded) -> `.ready`; `RootView.updateLink` swaps every client for `PreviewTransport`/fixtures. `-preview onboarding` -> `.needsOnboarding`. |
| `-vtab ma\|naplo\|edzes\|test` | VilagosShell.swift:200 | selects tab on appear (note @SceneStorage may also restore) |
| `-previewScore terheles\|regeneracio\|alvas` | :201 | pushes that score page |
| `-previewLayer chat` | :202 | pushes the chat |
| `-previewAHeted page\|reward\|empty\|offline` / `card` / `naplo` | :204-208, RootView:~227 | page = Ma + pushed A heted; `card` shows the Ma entry card; `naplo` selects Napló; the store only exists in preview when this flag is set |
| `-previewTestadatok page\|wizard\|het\|macard\|empty\|nudge` (+`-tdOpen page`) | :210-217, PreviewTransport:1662 | Testadatok layer over Test; `macard` selects Ma (Heti tanulás card); `empty` = new user |
| `-previewRoom alvas\|suly\|etel\|sport` (+`-previewRoomSub`) | :218-221 | pushes that room on current tab |
| `-previewOpen capture\|account\|meal\|drink\|barcode\|mealText\|penzCapture\|water\|supplements\|sport\|weight\|sleep\|journal\|checkin\|checkinDone\|este\|esteDone\|review\|reminderNew\|megvolt\|naploDay` | ShellView.swift:305-322 | opens that layer at launch |
| `-previewMealMoment ot\|ketto\|foto` | ShellView:165 | meal result sheet after 1.5 s |
| `-previewCatchup YES` | ShellView:336 | check-in as yesterday's missed dél |
| `-previewScroll N` | ShellView:328 (`\.nkInitialScrollY`) | NK pages open scrolled (check whether Ma honours it: it does NOT read `nkInitialScrollY`; Ma uses `-maScroll`) |
| `-maScroll top\|scene\|heted\|mid\|szakertok\|szokasok\|rutin\|bottom` (any `.id()` in Ma: `top`,`scene`,`heted`,`mid`,`szakertok`,`szokasok`,`rutin`,`bottom`) | MaPage:78-82 | after 0.9 s `proxy.scrollTo(id, anchor:.top)` |
| `-maCalendar YES` | MaPage:128 | opens the calendar sheet |
| `-holdLoading YES` | `Boop/ReviewSwitch.swift:6` | Ma `brief` forced nil + `waiting` true: skeleton forever |
| `-previewVitals none\|calibrating\|off` | `Ma/PreviewVitalsReader.swift` | Health slide: none = unavailable, calibrating = 4 days, off = today's resting HR +9 (default: 90 days, all in range) |
| `-previewLearning YES` | PreviewTransport:1484 | brief state "learning" (Forma score null, 9 nights) |
| `-previewEvening YES` | :1481 | evening brief (meals logged, session done, 9 200 steps, check-ins done) |
| `-previewRecovery YES` | :1482,210 | kímélő (illness) day 2: Forma 42, no session |
| `-previewRegen full\|nopulse\|estimate\|warning\|nodata\|kimelo\|absent` | :1590 | Regeneráció block + Forma metric variants (`estimate` -> Ma caption „Becslés") |
| `-previewTerheles over\|nodata\|learning\|absent` | :1640 | Terhelés block (default 34 % in band 20-40; `over` 112 % band 45-75; `absent` = older server) |
| `-previewDaySport both\|done\|sportonly` | :1500 | volleyball 19:00 90 min on the day (sport slide / timeline) |
| `-previewCapacity …` | :1552 | capacity block in the brief (NOT rendered by Ma) |
| `-previewOffline YES` | PreviewTransport:35,66 | ritmus/testadatok ops throw offline (the brief itself does not) |
| `-szokasokEnabled YES\|NO`, `-rutinEnabled YES\|NO` | `Szokasok/SzokasokFeature.swift`, `Rutin/RutinHub.swift:7` | feature switches (both default ON) |
| `-szakertokPage YES`, `-szakertokToday YES` | SzakertokRow:37-38 | open the Szakértők page / today's sheet at launch |
| `-previewMaReminders YES`, `-reminders …` | ReminderPreviewSeed | seeds reminders (area is hidden, so no Ma effect today) |
| `-appearance light\|dark\|system` | BoopApp.swift:15 | stores the Kinézet choice before the first view; persists like a real pick |
| `-previewKit YES`, `-previewTudas`, `-previewRutin`, `-previewNapiMozgas`, `-previewEvesTerv`, `-previewKapacitas`, `-previewKereso`, `-previewMezo`, `-previewEgyedi`, `-previewBlokk` | RootView.swift:44-76 | stand-alone fixture roots that REPLACE the shell |
| `-previewKeepWorkout YES` | Session.swift:94, RootView | stable user id / keep the running-workout file |
STALE in README (read only by the retired barless home / Nap files, not by the new shell): `-previewHome`, `-previewOrb`, `-previewDrill`, `-previewEmpty`, `-previewWhy`, `-previewSheet`; `-previewPhase` is only read by `Nap/MaiMode.swift` and `Ritmus/RitmusPreview.swift` (ritmus clock; Ma's own page does not use a phase). `-vtab`, `-previewScore`, `-previewLayer`, `-maScroll`, `-maCalendar` are NOT in the README table at all.

Preview data fixtures: `Boop/Connect/PreviewTransport.swift` (1 788 lines). `getBoopBrief`/`regenerateBoopBrief` -> `morningBrief(date: queryDate(request))` (:809): a brief for ANY requested date with the same content (so a past day in preview looks the same as today, only date-stamped). Default fixture: Forma 74 „Elég jó reggel", Alvás 78 „7ó 12p"/„mély 1ó 28p", Terhelés 34 % (band 20-40, personal), steps 3 240, session „Vállak és hát" 17:30 60 min, three meals, three check-ins. Vitals: 90 invented days (`PreviewVitalsReader`). Szakértők/Tudás/Szokások/A heted/Testadatok have their own preview fixtures (`SzakertokPreview`, `TudasPreview`, `SzokasokPreview`, `AHetedPreview`, `PreviewTransport` testadatok extension :1655+).

## 1.12 Shell traps / things a redesign must keep (from reading the code)

1. Page-level presentations must stay on `ShellView`/`VilagosShell` (never on a pushed page): the shell's sheets/covers need to be free to present.
2. `open(.tab(_))` clears `paths = [:]` for ALL tabs; any new tab-switch call from a redesigned Ma (`onTab`) therefore also closes pushed pages on other tabs.
3. Accessory visibility is tied to `paths[tab].isEmpty`. `navigationDestination(isPresented:)` pushes from Ma (Szokások room, Rutin page, Szakértők page) are outside `paths` -> the „Kérdezd Boopot" accessory stays enabled while those pages are on top (possible lone accessory row; not verified at runtime).
4. The plus tab: selecting it must never change `tabRaw` (get always returns the current tab).
5. `\.vkZoom` namespace is per NavigationStack; zoom ids must equal between `vkZoomSource` and `vkZoomPage`.
6. Ma has no pull-to-refresh, no long-press/context menus, no swipe actions, no custom haptics (only `SzokasokMaCard` `.sensoryFeedback(.success)`, and `VKPressStyle` ticks elsewhere). Refresh = lifecycle (appear, foreground, midnight, sleep/check-in ticks).

---------------------------------------------------------------------------------------------------

# PART 2 — THE MA PAGE (`Boop/Ma/*`)

## 2.1 Public init, callbacks, how fed

`Boop/Ma/MaPage.swift:9-17`
```swift
struct MaPage: View {
    let onScore: (ScoreKind) -> Void      // ring tap  -> shell: open(.score(k))  (push ShellPage.score on the Ma stack)
    let onTab: (VKTab) -> Void            // Sport slide -> onTab(.edzes); Health slide -> onTab(.test)  (shell passes `select`: plain tab switch, does NOT clear paths)
    let onRoom: (RoomEntry) -> Void       // Kaja slide -> RoomEntry(.fuel); Szokások „Rögzítem" -> SzLogTarget.room (.suly/.mozgas/.fuel/.alvas)  (shell: open(.room($0, over:nil)) = push on the Ma stack)
    let onChat: () -> Void                // Boop message, yesterday sheet „Kérdezem Boopot róla"  (shell: open(.chat) = push ShellPage.chat)
    var onHeti: () -> Void = {}           // Heti tanulás card  (shell: push(.testadatok(.het)))
    var onHeted: () -> Void = {}          // A heted card  (shell: push(.aHeted))
```
Call site `VilagosShell.swift:84-85` (quoted in 1.3).

`@Environment` the page reads (all optional unless noted): `AHetedStore`, `MorningStore`, `VitalsStore`, `\.foodClient`, `\.openAccount` (closure, non-optional), `\.scenePhase`, `\.accessibilityReduceMotion`, `RitmusEnvironment`, `HealthLink`, `TestadatokStore`, `DayReviewStore`, `RutinHub`, `EvadStore`, `SzakertokStore`, `HabitStore` (`szokasok`); plus `RitmusRouter.shared` (static, for `szokasokChain`). Children read more: `MaHealthSlide` -> `SulyStore`, `MorningStore`; `SzakertokRow` -> `RitmusRouter` (env), `HabitStore`; `AHetedMaScene` -> `TestadatokStore`.
Page-local `@State`: `szokasokRoom`, `szokasWizard`, `rutinLaunch`, `rutinPage`, `rutinZoom`, `connecting`, `etel = EtelStore()` (loaded in `loadFood()` but never displayed — dead state), `kaja: KajaDay?`, `pastDay: Date?`, `pastBrief: Brief?`, `pastFailed`, `calendarOpen`, `yesterdayOpen: DayReview?`.

## 2.2 Page skeleton and section order

`MaPage.body` (:57-130): `ScrollViewReader{ ScrollView{ VStack(spacing: VK.gap=14){ hero.id("top"); VStack(spacing:14){ [MaPlaceholderCards if waiting]; ForEach(sections){section}; [emptyCard if no brief…] }.padding(.horizontal,16) }.padding(.bottom,170) }.scrollIndicators(.hidden) }.background(VK.ground)`. Animations: `.smooth` on `testadatok?.card`, `VKMotion.reveal` on `waiting` (skeleton -> brief), both off with Reduce Motion.

`maSections(isToday:hasBrief:hasTanulasCard:rutin:hasProblem:hasSzakertok:hasSzokasok:)` (`Ma/MaSections.swift:10-23`) — pure function, the single source of block order (owner 2026-12-11, .400):
1. `.problem` — if `problemNote != nil` (any day)
2. `.boop` — if `brief != nil`
3. `.tanulas` — if today AND (`testadatok.card != nil` OR `aHeted.cardOpen`)
4. `.napCarousel` — if `brief != nil`
5. `.szokasok` — if today AND `SzokasokFeature.enabled && szokasok?.snapshot != nil`
6. `.rutinScene` (Rutin `.active`) or `.rutinCard` (any other state) — if today AND `rutinState != nil`
7. `.szakertok` — if today AND `szakertok?.rowAvailable` (`today.available && !cards.isEmpty`, SzakertokStore.swift:45)
8. `.timeline` — if `brief != nil`
(The `MaSection` enum lists them in another declaration order; the function is authoritative.) Blocks 3, 5, 6, 7 do not wait for the brief. A past day shows only: problem (failed), boop, napCarousel, timeline.
Scroll ids (for `-maScroll`): `top` hero, `scene` boop, `heted` A heted card, `mid` napCarousel, `szakertok`, `szokasok`, `rutin` (rutin scene), `bottom` timeline.

## 2.3 HERO — header + three rings (`MaPage.swift:141-190`)

Background `VKHeroPanel(tone: brief == nil ? .nodata : .ma)` (3x3 mesh gradient, bottom corners 40, `padding(.top,-400)` so it reaches under the status bar; `BoopKit/.../VKHero.swift:67`). `padding(.horizontal,16).padding(.bottom,26)`.

Header row (`.dynamicTypeSize(...accessibility2)`):
| Element | Data / what it does |
|---|---|
| `VKCalendarButton{ calendarOpen = true }` (44 pt glass circle, `calendar` symbol; a11y „Naptár", hint „Nap választása"; `VKCalendar.swift:5`) | opens the calendar sheet (2.9) |
| Date text `maHeadDate(pastDay ?? Date())` = `maDateLabel` with every word capitalised, e.g. „Dec. 13., Vasárnap" (`MMM d., EEEE`, hu_HU; MaPage:393-403); `.title3.semibold`, header trait; a11y label `"Ma, <maDateLabel>"` today else `<maDateLabel>` | the selected day (no „Ma" label, no greeting — owner .346) |
| `Button("Vissza a mai napra"){ pick(nil) }` (glass capsule, only when `pastDay != nil`) | back to live day |
| `person.crop.circle` 44 pt glass button, a11y „Fiók" | `openAccount()` -> account sheet (1.9) |

Three rings: `HStack(alignment:.top, spacing:4){ ForEach(dailyScores(brief)) { ring in Button{ onScore(ring.kind) } label:{ MaDialScore(ring:ring, waiting:waiting) }.buttonStyle(.plain).vkZoomSource(ShellPage.score(ring.kind)).accessibilityHint("Megnyitja a <title> részleteit").disabled(pastDay != nil) } }`.
- Always the order Terhelés · Regeneráció · Alvás. On a past day the buttons are DISABLED (rings still render the past brief's values).
- `dailyScores(brief)` (`BoopCore/Scores/DailyScores.swift:42`) -> `ScoreRing{kind, percent: Int?, band: ClosedRange<Int>?, caption, accessibility}`; `percent == nil` = no data (never 0), `over` = percent > 100, `fraction` capped at 1.
  - **Terhelés** (`terhelesRing`): needs `brief.terheles` with `state != .nodata` and a `score`. percent = `terheles.score` (may exceed 100). If `targetMin/targetMax` valid: band lo…hi, caption „Mai cél lo–hi %", a11y „Terhelés: N százalék, a célsávban|a cél alatt|a cél felett, mai cél lo–hi százalék" (from `terheles.state` `.under/.over/else`). No target: caption „Ma még nincs cél". No data: caption „Nincs mai adat", a11y „Terhelés: ma még nincs adat".
  - **Regeneráció** (`regeneracioRing`): percent = `brief.metric(.forma).score`; caption = „Becslés" if `brief.regeneracio?.state == .estimate`, else `metric.caption` (non-empty) else `metric.headline`; a11y „Regeneráció: N százalék. <caption>".
  - **Alvás** (`alvasRing`): percent = `brief.metric(.alvas).score`; caption = `sleepDuration(day.sleep.totalMin)` („7 ó 12 p"; `m >= 60 ? "\(m/60) ó \(m%60) p" : "\(m) p"`) or ""; a11y „Alvás: N százalék, <caption>".
- `MaDialScore` (MaPage:365-390): `VKDialRing(value: percent, word:nil, hue: ring.dialHue, band: ring.dialBand, state: percent==nil ? .nodata : .normal, size:100, endLabels:false, valueText:"\(percent)", accessibilityName: title, over:)` + title (`subheadline.semibold`, 1 line, minScale 0.7) + caption (`.caption`, 2 lines) — while `waiting` a `VKBone(62,10)` shimmer replaces the caption and the a11y label is „<title>, töltöm". `.dynamicTypeSize(...xxLarge)`; a11y element ignoring children, label = `ring.accessibility`.
- `dialBand` clamps 0…100. The Terhelés band lights the dial rim; `over` draws a bright marker past the arc end.

## 2.4 BOOP MESSAGE scene (`.boop`) — the AI element

`MaPage.boopScene(brief)` (:273-285) -> `MaBoopScene(title:text:time:today:row:onRow:onOpen:)` (`Ma/MaScenes.swift:9-94`), `.padding(.horizontal,-16)` (full-bleed), `.id("scene")`.
- **Title**: `maiCopy(brief, .forma).headline` (`Nap/MaiView.swift:58`: `brief.metric(.forma).headline`; empty -> „Ma még nincs elég adatom" when learning, else „Még nincs adat" — so it is never empty; the „Boop üzenete" fallback in MaPage:280 is unreachable). Serif `.largeTitle.semibold`.
- **Text**: `brief.brief.map(\.text).joined(separator:" ")` (the server's brief lines; `Brief.Line{text, link}` — `link` sleep/heart/day is ignored on Ma); empty -> „Még gyűjtöm a mai képet." `.title3`, 5 lines max.
- **Time**: `maClock(brief.generatedAt)` „HH:mm"; „ma HH:mm" when `today`, else „HH:mm". Label „BOOP" (`VK.terheles2`), `VKBoopFace(64)`.
- Button 1 (the whole scene + a decorative „Beszéljük meg ->" capsule, a11y hidden): `onOpen = onChat` -> chat pushed. A11y: label „Boop üzenete: <title>. <text>", hint „Megnyitja a beszélgetést Booppal", button trait.
- Button 2 (only if yesterday's review exists): row `VKBoopCardRow(title:"Boop a tegnapodról", subtitle: review.preview, hint:"Megnyitja Boop rövid értékelését a tegnapi napról")` -> `yesterdayOpen = yesterdayReview` -> `.sheet(item:$yesterdayOpen)` `NapErtekelesSheet(review:eyebrow: NaploDate.label(review.date, today: evadToday(BoopClock.now()), calendar:.current), onAsk:{ yesterdayOpen=nil; onChat() }).vkSheetStyle([.large])` (`Napertekeles/NapErtekelesViews.swift:9`: chips `review.chips`; part „A napod" (if no `next`) or „Ami jól ment" = `review.good`; optional „Ma erre figyelj" = `review.next`; `VKButton("Kérdezem Boopot róla")`).
- `yesterdayReview` (:288): only when `pastDay == nil` and `dayReviews.review(for: dayReviews.yesterday)` exists. `DayReviewStore.load(yesterday)` runs `.task(id: dayReviews?.yesterday)` and (force) on foreground (MaPage:108-109,118); a `DayReview` is built only from a scored day with prose (`BoopCore/Napertekeles/DayReview.swift`); `preview` = first sentence of `good`. Cache 30 days, re-ask pause 10 min.
- Background: terheles-hue gradient band + blurred circle, `vkSceneFade()` (soft top/bottom mask).
- Brief fields the model carries but Ma does NOT render at all: `observations` (pattern cards with confirm/reject), `capacity`, `conflict`, `energy` (curve/dip hour), `tonightTip`, `nextMealTip`, `intention`, `day.calendar`, `hrToday`, weekly arrays, `recovery` (kímélő), `Metric.sentence`, `trendUp`, `nightsKnown`, `regeneracio.warning`. `MorningStore` still has `regenerate()`, `moveSession(to:)`, `undoMove()`, `decide(observation:true:)`, `keepConflict()` — none is called from Ma today. No proposals/„miért?" on Ma (`Morning/Proposals.swift`, `Wall.swift` exist but are unreferenced by Ma).

## 2.5 A heted / Heti tanulás slot (`.tanulas`)

Condition: today && (`testadatok.card != nil` || `aHeted.cardOpen`). `section(.tanulas)` (:250-258): if `aHeted.cardOpen` -> `AHetedMaScene` (wins); else if `testadatok.card` -> `MaTanulasScene`. Both `.transition(.opacity + .scale(0.96))` (opacity only with Reduce Motion).

**A heted** (`AHeted/AHetedEntry.swift:32`; `AHetedStore.cardOpen = !isDone && (current?.hasContent ?? false)`, `BoopCore/AHeted/AHetedStore.swift:84`): `Button(onOpen = onHeted)` -> `push(.aHeted)`; `.vkZoomSource(ShellPage.aHeted)`, `.id("heted")`. Data: eyebrow `VKEyebrow("A heted")` + `store.range` pill; title `week.memoir?.title ?? "Átnézzük a hetedet"`; `VKDialRing` done/steps (`store.steps(hasHeti:)`, `store.done(hasHeti:)`, `ahHasHeti`) only if steps > 0; line `week.asks.isEmpty ? "Elolvasod két perc alatt" : "N gyors kérdés vár"`; `ahWaitingLine(week)` = „N minta · N dolog rólad · kb. M perc" (M = max(1, ceil(asks×15/60))); `AHetedStreakChip(weeks: store.streak)` when streak > 0; capsule „Kezdjük" / „Folytatom" (done > 0). Painted alvas→terheles gradient, `kaja-ikon-journal` art with a 2.4 s repeating tilt unless Reduce Motion. `.task{ if ahHetiCard(store, testadatok) == nil { await testadatok?.loadExplanation() } }`. Hint „Megnyitja a heted". Loaded by `.task(id: aHeted != nil){ await aHeted?.load() }` + foreground.

**Heti tanulás** (`Ma/MaScenes.swift:216-297`, model `TDWeeklyCard`): label „HETI TANULÁS" + `tdWeekRange(card.weekStart)` pill; big signed number `tdSigned(card.stepKcal)` + „kcal"; `tdCardHeadline(card)` sentence; old → new base `tdKcal(appliedBaseKcal - stepKcal)` struck through → `tdKcal(appliedBaseKcal) kcal`; seven day dots H K Sz Cs P Sz V lit for the first `usableDays` (a11y „N jó nap a hétből"); optional `tdSuspiciousLine(card)` with `kaja-ikon-question` art. Buttons: card body + „Megnézem ->" -> `onHeti` (`push(.testadatok(.het))`, zoom id `ShellPage.testadatok(.het)`); „Rendben" (hint „Elrejti a kártyát") -> `Task{ await testadatok?.dismissCard() }` (server-side dismiss, `TestadatokStore.dismissCard` :336). Data: `TestadatokStore.card` via `.task(id: testadatok != nil){ await testadatok?.loadCard() }` (cache-first `[TDWeeklyCard]` "card").

## 2.6 „A MAI NAPOD" carousel (`.napCarousel`, `Ma/MaNapCarousel.swift`)

`MaNapCarousel(brief:, kajaPoints: today ? kaja?.score : nil, today: pastDay==nil, vitals: today ? vitals : nil, onKaja:{onRoom(RoomEntry(.fuel))}, onSport:{onTab(.edzes)}, onHealth:{onTab(.test)})`, `.id("mid")`. Title `VKSectionTitle("A mai napod")` (also on a past day). `VKSceneCarousel(items: slides, height: 300)` (`BoopDesign/Vilagos/VKScene.swift:8`): horizontal paging `ScrollView` (`scrollTargetBehavior(.viewAligned)`, `scrollPosition(id:)`), page width = (screen-32)×0.88 so the next card peeks, dots under (current = 18 pt capsule `VK.ink`, others 6 pt, a11y hidden), per-page a11y label „i. / n"; fixed height 300 up to Dynamic Type `.large`, grows beyond; at accessibility sizes it folds into a vertical stack with no dots. `slides = today ? [kaja, sport, health] : [kaja, sport]`.
Shared frame `MaSlideShell`: radius 28, gradient hue→hue2→ground, 1 pt rim, content bottom-leading padding 20, art bleeds off the top right. `slideLabel(text)` = caps chip; `slidePill(text)` = ultraThin-material pill.

**Slide 1 Kaja** (`MaKajaSlide`) — whole slide is a Button `onKaja` -> `onRoom(RoomEntry(.fuel))` -> shell pushes the Kaja room (`KajaRoot`) on the Ma stack; `vkZoomSource(ShellPage.room(RoomEntry(.fuel)))`. Data: label „KAJA" + pill „N pont" when `kaja?.score != nil` (`KajaDay.score` from `food.kajaDay(on: Date(), week:false)`; today only; nil on a past day or a failed read); big `maThousands(day.kcalSoFar)` + „/ `maThousands(kcalTarget)` kcal"; three macro columns `VKMacroChip` + `MaMacroBar`: protein = `day.proteinG`/`day.proteinTarget`; carbs = `day.carbsG`/(`kcalTarget`×0.5/4) and fat = `day.fatG`/(`kcalTarget`×0.3/9) — hard-coded 50 % / 30 % kcal shares, not server targets. Art `kaja-meal-main` 180 pt rotated 10°. A11y: „Kaja: X a Y kilokalóriából. Fehérje … gramm, szénhidrát … gramm, zsír … gramm[. N pont]", hint „Megnyitja a Kaja oldalt".
**Slide 2 Sport** (`MaSportSlide`) — Button `onSport` -> `onTab(.edzes)`. `item`: if `day.session` -> {title, detail „N gyakorlat · kb. M perc" (M = done ? doneMinutes ?? minutes : minutes), time `session.time ?? plannedTime`, done, gym:true}; else the FIRST of `day.sport` -> {`SportKind(wire:).name`, „M perc", time, done, gym:false}; else nil. Shows: label „SPORT" + time pill; title (serif) or „Ma pihenőnap"; detail; `item.done` -> `Label("Kész", checkmark)` in `VK.better`; else if item exists AND `today` -> white „Indítás" capsule (a LABEL only — the whole slide is the button and opens the Edzés TAB, it does not start the workout); steps: „<maThousands(steps)> lépés" + `VKTickBar(fraction: steps/max(stepsGoal,1), count:22)` when `day.steps != nil`. Art `kaja-edzes-dumbbell` (gym) or `kaja-ikon-steps`. A11y „Sport. <title, time, detail, kész>. N lépés a G-ből", hint „Megnyitja az Edzés fület".
**Slide 3 Egészség (Egészségfigyelő)** (`MaHealthSlide`, today only) — Button `onHealth` -> `onTab(.test)`. Inputs: `vitals.today` (else `testDay(Date())`), `bodyInputs(vitals:, suly: suly?.snapshot, brief: morning?.brief, today:)` (`Test/TestData.swift:17`: vitals readings for the day, sleep reading from `VitalsStore.nights` + the server's last night, sparse readings body fat / lean mass (Súly snapshot) / VO2max, weight reading), `maHealthSummary(inputs, load: testLoad(vitals))` (nil unless `vitals.loaded && !vitals.unavailable`), `bodySummaryText(summary).headline` (`BoopCore/Vitals/Body.swift:311`: all normal -> „Minden a megszokott tartományban"; else „<item> <irány>, … és még N a szokásosnál"), `maHealthSub(summary)` (all normal -> „N mért érték, mind a szokásos sávodban"; else „N / M érték a szokásos sávodban"). `VKDialRing(value: summary.normal, max: max(summary.checked,1), word:"normál", hue:.regeneracio, size:130, valueText:"normal/checked", accessibilityName:"Egészségfigyelő")`. Label „EGÉSZSÉG".
 Gap states when there is no summary (`gap`, :259-268): `.loading` (store not loaded) „Betöltöm…" / „Az Egészség adataidat olvasom." (a `VKSkeleton` while waiting); `.unavailable` „Nem látom az Egészség adataidat" / „Ha az óra és az Egészség app adatot ad, itt látod."; `.noMeasurement` (a watched kind has a normal band but no value) „Az éjszakáról még nincs mérés" / „Ha az óra szinkronizált, itt látod, a szokásos tartományban vagy-e."; `.learning(have:)` „Még tanulom a szokásodat" / „N/`vitalsDaysNeeded` nap — egy hét után látom, mi a szokásos." A11y „Egészségfigyelő: <headline>. <sub>", hint „Megnyitja a Test fület". `.task(id: suly != nil)` waits 2 s then `suly?.load()` (so body-fat/lean values count; never at launch itself).
VitalsStore: `.task(id: vitals != nil){ await vitals?.load() }` + foreground; 10-minute throttle; 90 days of `dayTotals` + 31 nights. `VitalKind.name/unit/format` extensions (`Ma/MaCards.swift:121-152`): resting HR „Nyugalmi pulzus" /perc, HRV ms, respiration „Légzésszám" /perc, SpO2 „Oxigén" %, wrist temp „Csukló-hőmérséklet" °C, steps „Lépés", active kcal „Aktív energia" — not shown on Ma (used by Test and score pages).

## 2.7 Szokások card (`.szokasok`, `Szokasok/SzokasokMaCard.swift`) — today only, behind `SzokasokFeature.enabled`

Appears when `szokasok.snapshot != nil`. `SzokasokMaCard(store:, onOpenRoom:{szokasokRoom = true}, onOpenWizard:{szokasWizard = SzWizardLaunch.new(szokasok)}, onOpenLog:{onRoom($0.room)})`, `.id("szokasok")`.
- Data: `store.chains.filter(\.isActive)` (first 2 shown: `SzRing(total, done)`, chain title, `SzStreakView(streak, compact)`); lead chain = `HabitChains.active(chains, now:, eveningFrom: store.eveningLead)` (morning vs evening by clock); „nincs net" chip when `store.phase == .offline`; `store.errorLine`; `store.lastTicked`.
- Buttons: card head (chip „Szokások", chevron) -> `szokasokRoom = true` -> `navigationDestination(isPresented:$szokasokRoom){ SzokasokRoom(store:, onOpenLog:{onRoom($0.room)}).vkPage() }` (pushed on the Ma stack, NOT in `paths`). Next-habit row (`HabitChains.next(in:after:)`): non-derived habit -> pill „Megvan" -> `Task{ await store.tick(n.key) }`; derived habit with a log target (`SzLogTarget.of(metric:)`: weight_logged_today `.weight`, training_done_today `.workout`, breakfast_protein `.breakfast`, sleep_wake_window `.sleep`) -> pill „Rögzítem" -> `onOpenLog(target)` -> `onRoom(target.room)` (rooms `.suly`, `.mozgas`, `.fuel`, `.alvas`; pushed with `open(.room(e, over:nil))` on the Ma stack — NOT switched to the Edzés/Test tab). Chain complete -> celebration row („Tökéletes reggel/este", success haptic `.sensoryFeedback(.success)`); only evening-decided habits left -> „Minden megvan, amit most tehetsz".
- Empty (all chains empty): card „Építsd fel a reggeli láncod / 3 pici lépés, egymásra fűzve. Kb. 3 perc." -> `onOpenWizard` -> `.fullScreenCover(item:$szokasWizard){ SzokasVarazslo(store:, draft:) }`.
- Unfinished Rutin chain plan: `store.lancaidPending && !lancaidRunning` -> row „Fejezd be a láncaid" + „Befejezem" -> `store.applyLancaid(plan)`.
- Chain-reminder tap: `RitmusRouter.openSzokasok(chainKey)` sets `szokasokChain` + `go(.nap(.ma))`; MaPage `.onChange(of: RitmusRouter.shared.szokasokChain, initial:true)` clears it and sets `szokasokRoom = true` (MaPage:95-99).
- Loads: `.task(id: szokasok != nil){ if SzokasokFeature.enabled { await szokasok?.refresh() } }` + foreground.

## 2.8 Rutin, Szakértők, problem card, empty card

**Rutin** (today only, `RutinFeature.enabled`, `rutin != nil`; state `RutinCardState.of(season: evad.overview?.season, week: overview.head.week, saved: rutin.saved, today: RutinHub.today())`; `.task(id: rutin != nil){ if RutinFeature.enabled { rutin?.reload(); await evadStore?.load() } }`):
- `.active(week,weeks)` -> `MaRutinScene(overview:, tap:{ rutinZoom="rutin-scene"; rutinPage=true })` (`Ma/MaScenes.swift:100`; `MaPaintedCard` green, `kaja-ikon-trend` art): chips „RUTIN" + „<h.week>. hét / <h.weeks>"; title `h.title` (serif 34); week road (done weeks `VK.regen`, this week taller glowing `regen2`, rest track; a11y „N. hét a M-ből"); weight block only if series+projection > 1 point: `trendKg` big „kg", „cél X kg", `MaWeightSpark(series, projection dashed, target line)`; three figures: `pillars.food.trainDayKcal` „kcal edzésnapon" (`maThousands`), `pillars.sleep.needMin` as „H ó M p" + „alvás · <bedtime>", `pillars.block.gymDays.count` „×" „edzés a héten"; hint „Megnyitja a Rutint". Tap pushes `RutinPage(hub:).vkZoomPage("rutin-scene").vkPage()` via `navigationDestination(isPresented:$rutinPage)`.
- any other state -> `RutinMaCard(state:overview:tap:)` (`Rutin/RutinHub.swift:98`; ring progress = week/weeks, step/`RutinStep.count` or full; zoom id `"rutin-card"`). Eyebrow / title / line: `.none` „Rutin" / „Építsük fel a Rutinod" / „Kb. 10 perc, és mindent beállítok: kalóriát, edzést, menüt, alvást."; `.halfDone(step)` „Rutin · félbehagyva" / „Folytasd (s / N)" / „Ott folytatod, ahol abbahagytad."; `.planned(start)` „Rutin · indul: <day>" / „Hamarosan indul a Rutinod" / season+block title; `.ended` „Rutin · véget ért" / „Jöhet a következő Rutin" / „Az előzőből kitöltöm az újat, csak át kell nézned.". Tap: `.planned/.active` -> `rutinPage = true`; else `rutinLaunch = rutin?.startLaunch()` -> `.fullScreenCover(item:$rutinLaunch){ RutinWizardCover(launch:, hub:) }` (wizard saves via `RTModel`/`RutinClient`, then `evad.load(force:true)`).

**Szakértők** (today only; `szakertok.rowAvailable`): `SzakertokRow(store:).id("szakertok")` (`Szakertok/SzakertokRow.swift:7`) -> `SzakertokMaCard` (`Szakertok/SzakertokMaCard.swift:39`): `MaPaintedCard` in the leading expert's mesh sky; head button (chips „SZAKÉRTŐK" [+ expert name], chevron) -> `pageOpen` -> `SzakertokPage` pushed (zoom `"szakertok-card"`); lead card (`SzMaDigest`: first open card by priority tick > experimentResult > confirm > experimentOffer, else news predictionResult > predictionNew > waiting > record) as big serif label/text from `SzakertokMaCard.copy(_:allAnswered:)` -> `todayOpen` sheet; mini graphic (running experiment's day dots „<title> · N. nap a M-ből", else prediction record dots „Jóslatok: x/y bejött", else the seven-expert orb row); action buttons by kind: tick unanswered -> „Igen"/„Nem" -> `store.tick(did:)`; tick answered „Rögzítem a mérést"; experimentResult „Döntök"; confirm „Válaszolok"; experimentOffer „Megnézem a próbát" (these open the sheet); waiting-not-ready „Reggeli kérdés kitöltése" -> `router.open(.checkin)`; „+N további ma" -> sheet. `SzakertokTodaySheet` (`.vkSheetStyle([.large])`): „Ma a szakértőktől" + „Kész", full-bleed `VKSceneCarousel` of `SzCardView` with answer/tick/measure/decide; „Megtartom" opens `SzokasVarazslo` pre-filled (`HabitDraft.kept`). Writes: `SzakertokStore.answer/tick/measure/decide`. `.task{ await store.load() }`. If `today == nil` but `store.errorLine` -> a footnote line. `.environment(\.colorScheme,.dark)` forces the card's sky night in the light look.

**Problem card** (`.problem`, `problemCard`, MaPage:325): `VKCard` with `wifi.exclamationmark` icon, `problemNote`, `Button("Újra")`. `problemNote` (:293): past day -> `pastFailed ? "Ezt a napot most nem érem el." : nil`; today needs `morning.problem` (`.offline/.server/.limit/.noSession`; only offline vs rest is distinguished): with a brief on screen „Nem frissült — nincs net." / „Nem frissült."; without a brief „Nincs net — amint visszajön, betöltöm a napot." / „Most nem érem el Boopot.". „Újra" -> `pick(pastDay)` for a past day, else `Task{ await morning?.load(date: Date()) }`.
**Empty card** (`emptyCard(napEmptyState(link))`, MaPage:65-69,302): shown when `brief == nil && !waiting && pastDay == nil && problemNote == nil`. `napEmptyState(link)` (`Nap/NapView.swift:203`) -> `NapEmptyState.from(connected:syncProgress:nights:calendarRows:online:syncFailed:)` (`BoopCore/NapEmptyState.swift`): offline > notConnected > syncing(progress) > syncFailed > learning(nights < 14) > noCalendar (0 calendar rows) > ready. Copy `napCopy(state)` (`Nap/NapView.swift:309`): „Még üres a napod" („Kösd össze az Egészséget és a naptárat…") + „Összekötöm"; „Olvasom az elmúlt 60 napot"; „Nem sikerült frissíteni" + „Újra próbálom"; „Még ismerkedem a ritmusoddal"; „Már csak a naptárad hiányzik"; „Most nem érem el az adataidat" + „Újra próbálom"; „Holnap reggel jön az első üzenetem". Action wiring: `.notConnected` -> `connecting = true` -> `.connectCover(link, isPresented:)` (full-screen `ConnectFlow`); `.offline/.syncFailed` -> `Task{ await link?.syncNow() }`; other states: no action.

## 2.9 IDŐVONAL (`.timeline`) and the calendar / date handling

`MaTimeline(entries: dayTimeline(brief), brief: brief).id("bottom")` (`Ma/MaCards.swift:25-61`): `VKSectionTitle("Idővonal")` + `VKGlassCard` with `VKTimelineItem` rows (`BoopDesign/Vilagos/VKTimeline.swift`; rows have NO tap action). Empty: „Ma még nem történt semmi." (same wording on past days).
`dayTimeline(brief)` (`BoopCore/Scores/DayTimeline.swift:18`): `TimelineEntry{id, kind, time "HH:mm", title, detail, planned}`; sleep first (time = bedtime ?? wakeup; title „Alvás", detail „7 ó 12 p · ébredés 06:40"), then everything with a non-empty time sorted by (time, original index): check-ins („Reggeli/Déli/Délutáni check-in", „Esti zárás"; detail `summary ?? "Kész"` or „Még hátravan", `planned = !done`), meals (`m.title`, „N kcal · M g fehérje", `planned = !logged`), the gym session (needs `time ?? plannedTime`; „N perc · M gyakorlat · megvolt"), each sport (name, „N perc · megvolt"), bedtime (`day.bedtimeTarget`, „Lefekvés" / „Ma este ekkorra ágyban", planned). Kind -> symbol/art/colour: `MaCards.swift:89-119` (sleep/bedtime violet, checkin green, meal amber, workout/sport orange). Extras: meal rows carry kcal + protein `VKMacroChip`s read from `brief.day.meals[i]` (id `meal-<i>`); the sleep row carries the Alvás score `min(percent,100)`.

Selected day:
- `@State pastDay: Date?` (nil = today), `pastBrief: Brief?`, `pastFailed: Bool` (MaPage:47-49). NOT shared with other tabs, NOT persisted; survives tab switches (the tab stays mounted); reset by `pick(nil)` / „Vissza a mai napra" / picking today in the calendar. There is NO week strip on Ma (`VKWeekStrip` is used only by `Kaja/KajaPage.swift` and `Edzes/Mezociklus/MezoHomePage.swift`; its marks `done/planned/missed/none/ring(0…1)` + optional dot colour are not relevant to Ma); the calendar is Ma's only day navigation.
- `brief` (computed, :55) = `ReviewSwitch.holdLoading ? nil : (pastDay == nil ? morning?.brief : pastBrief)`; `waiting` (:54) = `brief == nil && (holdLoading || morning?.loading ?? false || (pastDay != nil && !pastFailed))`.
- `pick(day)` (:192-208): today (or nil) -> `pastDay = nil` (the store's live brief is untouched); a past date -> `pastDay = day; pastBrief = nil; pastFailed = false`, then `Task{ pastBrief = try await morning.brief(for: maDayString(day)) }` — `MorningStore.brief(for:)` fetches WITHOUT touching `store.brief`; a late answer for a day no longer selected is dropped (compares `maDayString(pastDay)`); error -> `pastFailed = true`. No cache for past briefs on this path (the store's cache covers only the live day) so an offline past day shows the problem card „Ezt a napot most nem érem el." + „Újra". Past briefs are not refreshed on foreground.
- Calendar sheet: `.sheet(isPresented:$calendarOpen){ VKCalendarSheet(selected: pastDay ?? Date(), hue: .terheles, latest: Date()){ picked in calendarOpen=false; pick(picked) }.vkSheetStyle() }` (:119-125). `VKCalendarSheet` (`BoopDesign/Vilagos/VKCalendar.swift:24`): month grid Monday-first (letters H K Sze Cs P Szo V), header chevrons „Előző/Következő hónap" + title „y. LLLL" (hu), picked day lit with a hue-gradient disc, today ringed, days after `latest` dimmed and disabled (the future is not pickable), optional `marks: Set<"yyyy-MM-dd">` dots under days (Ma passes none -> no dots), per-day a11y „MMMM d., EEEE[, van bejegyzés]" + selected trait, bottom „Ma" capsule (`onPick(Date()); dismiss()`); every pick dismisses; `.dynamicTypeSize(...accessibility1)`.
- Past-day differences (all keyed on `pastDay != nil`): rings disabled (still show that day's numbers); Boop scene time without „ma", no yesterday row; only Kaja + Sport slides, Kaja points hidden, `today:false` (no „Indítás"); steps still from that brief; A heted/Heti tanulás, Szokások, Rutin, Szakértők hidden; timeline from the past brief; „Vissza a mai napra" capsule; calendar `selected` = that day.
- Live-day refresh is outside Ma: `MorningTriggers` (1.1) reloads on appear / foreground / `NSCalendarDayChanged` / sleep+check-in ticks. Ma's header calls `Date()` at render time: a page left open past midnight shows the old date until it redraws.
- Helpers: `maDayString` (Gregorian, device zone, `yyyy-MM-dd`), `maClock`, `maDateLabel`, `maHeadDate` (MaPage:393-419), `maShortDate` (ScoreDetailPage:156).

## 2.10 Loading / empty / error / offline / stale (Ma)

| State | Trigger | Rendering |
|---|---|---|
| First load | `waiting` | hero rings with `VKBone` captions; `MaPlaceholderCards` (`MaCards.swift:64`: `VKSkeleton("A nap betöltése folyamatban")` Boop-message bones + two `VKSkeletonCard`s); `VKMotion.reveal` fade into content; `-holdLoading YES` freezes it. Hero tone `.nodata` while brief nil. |
| Cached brief | `MorningStore.showSaved` (cache "brief", maxAge 24 h, only if `restored.date == day`) | content instantly, fresh data replaces it |
| Refresh failed, brief on screen | `morning.problem != nil` | content stays + problem card „Nem frissült — nincs net." / „Nem frissült." + „Újra" |
| No brief, fetch failed | `morning.problem`, brief nil | problem card only; rings no-data; hero tone nodata |
| No brief, no problem, not loading | `napEmptyState(link)` | empty card (2.8) |
| Past day loading / failed | `pastDay != nil` | skeleton until `pastFailed`, then problem card with „Újra" |
| Health slide gaps | 2.6 | per-gap headline/sub, skeleton while loading |
| Learning brief (< 14 nights) | `brief.state == .learning` | Forma score null -> Regeneráció ring no data; Boop headline falls back to „Ma még nincs elég adatom" |
| Kímélő (recovery) | server text only (e.g. Forma headline „Ma csak pihenj", score 42, no session -> „Ma pihenőnap") | NO dedicated Ma UI: `brief.day.recovery` and the `kimelo` contributor surface only on the Regeneráció score page |
| Szokások offline | `store.phase == .offline` | „nincs net" chip |
| Terhelés block absent (older server) | `brief.terheles == nil` | ring no data |
Refresh sources: `MorningTriggers`; Ma `.task`s on appear and `onChange(scenePhase == .active)` re-run vitals / `loadFood()` / `testadatok.loadCard` / `aHeted.load` / `szakertok.load` / `szokasok.refresh` / `dayReviews.load(yesterday, force:true)`; `ritmus.mealDraftsTick` -> `loadFood()`. No pull-to-refresh anywhere on Ma.

## 2.11 Score detail pages (entered from the rings; scope-adjacent)

`ScoreDetailPage(kind:onBack:onChat:)` (`Ma/ScoreDetailPage.swift:8`), pushed as `ShellPage.score(kind)`; reads `morning?.brief` (always today's brief, even if Ma shows a past day — rings are disabled there) and `vitals`: `VKPageHead(kind.title, line:"Ma · <maShortDate(Date())>")`, 230 pt `VKDialRing` in a `VKHeroPanel`, `c.baseline` line, `ScoreValueCard`s, Terhelés week card, Regeneráció `RegeneracioWarningCard` / `RegeneracioSumCard` (70 + Σ points; `Ma/RegeneracioCards.swift`), Boop reading `VKBoopMessageCard(... onOpen: onChat)`, „Miért nincs adat?" card, the score's slice of `MaTimeline`, „Trendek" `VKTrendCard`s; `VKRoundButton("info.circle", „Mit jelent ez a pontszám?")` -> `ScoreInfoSheet(kind:)`; back button `onBack`. Content: `ScoreDetailContent(kind:brief:vitals:vitalsUnavailable:)` (`Ma/ScoreDetailContent.swift`). Preview: `-previewScore terheles|regeneracio|alvas`.

## 2.12 Existing AI-related content on Ma (summary)

1. Boop's daily message (title = Forma headline, body = joined `brief.brief` lines, generated time) -> chat.
2. „Boop a tegnapodról" row + sheet (server `getDayEvaluation` prose via `DayReviewStore`), „Kérdezem Boopot róla" -> chat.
3. A heted card (weekly review entry; AI memoir title, patterns/candidates counts; `AHetedStore`).
4. Heti tanulás card (learned calorie base step, `TestadatokStore.card`, „suspicious day" line).
5. Szakértők card (AI experts' daily cards, experiments, predictions, opinions; answer/decide flows).
6. The „Kérdezd Boopot" accessory (shell) and chat entry `onChat`.
7. NOT on Ma today: observations/pattern confirm-reject, proposals/„miért?", energy curve, conflict/move-session, capacity, tonight tip, next-meal tip, regenerate-brief.

## 2.13 Edit / capture flows reachable from Ma (entry -> steps -> write)

| Flow | Entry on Ma | Steps | Store call |
|---|---|---|---|
| Tick a habit | Szokások next-row „Megvan" | tap | `HabitStore.tick(key)` (outbox-backed) |
| Log from a derived habit | „Rögzítem" | opens room on the Ma stack | the room's own capture |
| Create habit chain | empty Szokások card / „Befejezem" | `SzokasVarazslo` full-screen | `HabitStore` drafts/save/`applyLancaid` |
| Rutin wizard | Rutin card (none/halfDone/ended) | `RutinWizardCover` full-screen | `RTModel` -> `RutinClient`; `evad.load(force:)` |
| Expert answers | Szakértők buttons / today sheet | Igen/Nem, answer, measure, decide | `SzakertokStore.tick/answer/measure/decide`; „Megtartom" -> habit wizard |
| Dismiss weekly card | „Rendben" | tap | `TestadatokStore.dismissCard()` |
| Connect Health | empty card „Összekötöm" | `ConnectFlow` full-screen | `HealthLink` |
| Retry | „Újra próbálom" / „Újra" | tap | `link.syncNow()`, `morning.load(date:)`, `pick(day)` |
| Any "+" capture | shell | 1.8 | per door |
| Account / sign-out / appearance | avatar | 1.9 | `session.signOut()`, `@AppStorage("boop.appearance")` |
Ma writes nothing else directly.

## 2.14 Staleness / discrepancies found

- `docs/features/boop-ios.md:152` (2026-12-08 folding-bar entry) says „Rooms, score pages and the chat still lie over the whole TabView as ZStack layers, covering the bar" — superseded by mezo-r36n9.358 (per-tab `NavigationStack` + `ShellPage`; `vkPage()` hides the bar); the file header `VilagosShell.swift:5-10` is current.
- `ios/README.md` flag table: `-previewHome`, `-previewOrb`, `-previewDrill`, `-previewEmpty`, `-previewWhy`, `-previewSheet` are dead for the four-tab shell (read only by retired Nap/Kezdolap code). `-vtab`, `-previewScore`, `-previewLayer`, `-maScroll`, `-maCalendar` are missing from it. README has no plain simulator build/install recipe.
- `ShellView.swift:136` comment says the orb-ring home (`KezdolapView`) "stays in the code, unreferenced" — true. `CLAUDE.md` calls the "+" a "sheet"; in code it is an overlay panel (`CapturePanel`).
- `MaSection` enum declaration order differs from the real order produced by `maSections`.
- `MaPage.etel` (`EtelStore`) is loaded but never displayed (dead). The `„Boop üzenete"` fallback title is unreachable.
- Head-start doc (branch `spike/boop-atlas-ma`, `15-…` §0/§1) matches the code. It omits: the yesterday sheet's contents; the Szokások unfinished-chain row; the Szakértők action list; Health-slide gap states; past-day rules; exact problem/empty-card conditions; Kaja macro-bar targets (carbs 50 % / fat 30 % of kcal target); that the Sport „Indítás" is only a label; that „+" is a layer not a sheet; that the mic in the accessory is decoration inside one button.

## 2.15 Could not verify

- Runtime behaviour (no simulator launched — strictly read-only): zoom transitions, accessory-stays-on-isPresented-pages (1.12 #3), exact look of the folded bar.
- The exact xcodebuild *build* + simulator install commands (only `xcodebuild test` is documented; build/install form above is inferred).
- Contents of `VKTimelineItem`, `VKDialRing` internals, `HabitStore.snapshot`/`HabitChains` rules, `SzakertokStore` card model beyond what is quoted, `AHetedStore.current.hasContent`, `RitmusEnvironment` — read only at the call-site level.
- Whether `-previewScroll` has any effect on Ma (it sets `\.nkInitialScrollY`, consumed only by Napkelte `Frames/Area` pages; Ma uses `-maScroll`).
- Whether the preview brief honours past dates beyond stamping the date (it returns the same content for any date).
