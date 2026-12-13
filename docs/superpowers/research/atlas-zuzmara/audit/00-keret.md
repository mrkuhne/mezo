> Baseline inventory reused read-only from the sibling experiment branch `spike/atlas-tengerszem` (same baseline commit `ebdd02570`, written 2026-12-13). Paths/lines are valid for this branch too. Zúzmara-specific parity mapping lives in `../03-funkcioterkep.md`.

# 00 — The app frame (shell) of Boop: code-anchored map

Scope: `ios/Boop` (app) + `ios/BoopKit/Sources/BoopDesign` (kit). Read-only audit on `main` @ `ebdd02570` (branch `spike/atlas-tengerszem`). Paths are relative to `ios/` unless they start with `docs/`. Nothing was built or run.
Ignore `ios/Rpg`, `ios/RpgKit` (a separate old app; has its own copies of `PreviewTransport`, `HealthLink`, `MorningStore` — not part of Boop).

## 0. Five facts that change how a new shell must be built

1. **There is no custom tab bar.** The shell is a **native iOS 26 `TabView`** with `.tabBarMinimizeBehavior(.onScrollDown)` and `.tabViewBottomAccessory` (`Boop/Shell/VilagosShell.swift:43,62,63`). The "bar folds into the tab icon, the Ask field is in the middle, mic and + stay" behaviour is the **system's**, not hand-built (doc: `docs/features/boop-ios.md:152`). The old custom `VKBottomChrome` was deleted in `mezo-r36n9.288.18`. The spike branch `origin/spike/boop-atlas-ma` also uses the same native bar (see §11) — it has no custom collapsing bar either.
2. **The "+" is not a sheet.** It is a dimmed overlay layer + glass panel owned by `ShellView` (`@State capturing`, `Boop/Shell/ShellView.swift:140-148`), opened through `@Environment(\.openCapture)`. Everything it picks is routed through one function `ShellView.handle(_:afterSheet:)` (`:64`).
3. **Selected day is NOT shared.** Each page keeps its own day (`Ma: pastDay: Date?`, `Napló: selected: String?`, `Test: pastDay: String?`, `Edzés: fulDay: String?`, `Kaja: KajaStore.date: String`). There are also **three different week-strip implementations**; `VKWeekStrip` itself is used only by Kaja and the Mezociklus page.
4. **Kaja ("Étel") is not a tab.** It is a pushed page (`ShellPage.room(RoomEntry(.fuel))` → `KajaRoot`) reached from a Ma card / chat card; the "+" panel also has food doors.
5. **A global look switch already exists on the spike branch** (`VKLook.current` global + `.id(look)` root rebuild + `Color.vk(…atlasDark:atlasLight:)` token overloads, `origin/spike/boop-atlas-ma:ios/BoopKit/Sources/BoopDesign/Atlasz/ATLook.swift`). It is the proven way to re-tint the ~300 files that read `VK.*` tokens (§7). On `main` there is none.

---

## 1. App start → RootView → shell

**`Boop/BoopApp.swift`** (`@main struct BoopApp: App`)
- `:7` `@State private var session = Session()` (`BoopCore.Session`, `@MainActor @Observable`, `BoopKit/Sources/BoopCore/Session.swift:24`). `:8` `@UIApplicationDelegateAdaptor(BoopAppDelegate.self)`.
- `init()` `:9-34`: `Lagy.registerFonts()`, `ReminderPresenter.install()`, `KeyboardDismiss.install()`; DEBUG only: `-appearance light|dark|system` copied into `VKAppearance.storageKey` (`:15`), `-previewColdTap`, `-previewWarmTap`.
- `body` `:35-45`: `WindowGroup { root }` (DEBUG: `-previewTechnique <state>` shows `TechniquePreviewRoot` instead).
- `root` `:47-62`: `RootView().environment(session).vkAppearanceRoot().onOpenURL{…}.task{ DEBUG: -preview <name> → session.debugPreview(p); return; else await session.bootstrap() }`.

**`Boop/RootView.swift`** (`struct RootView: View`, 491 lines)
- Holds every store as `@State private var x: T?` (`:8-45`) and injects them in `shell` (`:90-153`). It is rebuilt on `onChange(of: session.state, initial: true) { updateLink(state) }` (`:127`, body of `updateLink` `:156-…`): per signed-in user it creates the stores (live: `:42-81`; preview: `:182-40…`), on sign-out it nils them all (`:172`).
- `body` (`:47-88`): DEBUG ladder of `UserDefaults` flags (`previewTudas, previewRutin, previewKit→KitGallery(), previewNapiMozgas, previewEvesTerv, previewKapacitas, previewKereso, previewMezo, previewEgyedi, previewBlokk/previewUjBlokk`) — each shows a standalone fixture root; otherwise `shell`.
- `shell` switch on `session.state` (`Session.State { loading, signedOut, offline, needsOnboarding(Me), ready(Me) }`, `Session.swift:26`): `.loading→Splash()`, `.signedOut→AuthFlow()`, `.offline→OfflineView()`, `.needsOnboarding(me)→OnboardingFlow(me:)`, `.ready(me)→ShellView(me: me)` (after `ReminderHub.activate(for: me.id)`, `:98`). Cross-fade `.animation(.easeInOut(duration: 0.3), value: session.state)`.
- **Nothing decides "which shell/look"** — `RootView.shell` always mounts `ShellView`, and `ShellView.body` always mounts `VilagosShell()` (`Shell/ShellView.swift:137`; the old ring home `Kezdolap/KezdolapView` is "in the code, unreferenced", `:136`). The only look-level switch is light/dark (§7).

**Environment injected at the root** (`RootView.swift:103-126`; `@Observable` stores via `.environment(store)` read as `@Environment(T.self) private var x: T?` — note the **Optional**; key-path ones read `@Environment(\.key)`):

| Injected | Type | Created | Page reads |
|---|---|---|---|
| `Session` | `BoopCore.Session` | `BoopApp:7` | `@Environment(Session.self)` |
| `link` | `HealthLink` | `RootView.updateLink` | `@Environment(HealthLink.self) … HealthLink?` |
| `morning` | `MorningStore` (BoopCore, brief of the day) | updateLink | `@Environment(MorningStore.self) … ?` |
| `ritmus` | `RitmusEnvironment` (daily loop: ledger, outbox, calendar/clock, `chatStore`, `recorder`) | `.live(...)` / `.preview(...)` | `@Environment(RitmusEnvironment.self) … ?` |
| `\.foodClient` / `\.trainClient` / `\.planClient` / `\.serverCache` / `\.workoutFolder` | `FoodClient?` `TrainClient?` `PlanClient?` `ServerCache?` `URL?` | updateLink | `@Environment(\.foodClient)` etc. |
| `penz` `level` `evad` `suly` `testadatok` `rutin` `dayReviews` `tudas` `aHeted` `szakertok` `szokasok` `learningPause` `sport` `vitals` `kapacitasStore` | `PenzStore LevelStore EvadStore SulyStore TestadatokStore RutinHub DayReviewStore TudasStore AHetedStore SzakertokStore HabitStore LearningPauseStore SportStore VitalsStore KapacitasStore` | updateLink | `@Environment(T.self)` optional |
| `\.kapacitasClient` | `KapacitasClient?` | updateLink | key path |

Injected deeper by **`ShellView`** (`Shell/ShellView.swift:138-173`): `RitmusRouter.shared` as `.environment(router)` (`@Observable` singleton, `Ritmus/RitmusRouter.swift:27`), and closures `\.openAccount`, `\.openDestination`, `\.openMeal`, `\.openCapture`, `\.openPick` (all `@MainActor @Sendable` function values, defined in `Shell/AccountSheet.swift:6`, `Shell/BoopDestination.swift:34`, `Capture/CaptureSheet.swift:33-58`), plus `\.nkInitialScrollY` (DEBUG `-previewScroll`, `:328`), `.vkScheme()` (`:171`). Background workers live in invisible `.background { … Triggers }` views at RootView (`:128-152`) — **`scenePhase` must not be read on RootView itself** (stopped every presentation; docs §9).
Also: `vkAppearanceRoot()` is applied in `BoopApp.root` (`:51`), sets `\.vkScheme` and `preferredColorScheme`.

Rebuild implication: a new shell must be mounted at `ShellView.body` (replace `VilagosShell()`; keep all of `ShellView`'s modifiers: covers/sheets/toast/router) and keep the same environment; stores are optional-injected and may be nil before sign-in.

---

## 2. The tab bar today

**System `TabView`**, not custom. `Boop/Shell/VilagosShell.swift:14` `struct VilagosShell: View`.
- Selection: `@SceneStorage("vtab") private var tabRaw = VKTab.ma.rawValue` (`:15`); `VKTab` = `enum VKTab: String, CaseIterable, Sendable, Identifiable { case ma, naplo, edzes, test }` with `title` ("Ma","Napló","Edzés","Test") and SF `symbol` (`sun.max.fill, book.closed.fill, figure.run, heart.fill`) at `BoopKit/Sources/BoopDesign/Vilagos/VKChrome.swift:4-13` (the file is just that enum; `VKChrome` no longer has chrome).
- The `TabView` selection is `ShellTab` (`enum ShellTab: Hashable { case tab(VKTab), plus }`, `:236`) through `shellSelection: Binding<ShellTab>` (`:27`): setting `.plus` calls `openCapture()` and never changes the tab.
- Tabs (`:43-61`): `ForEach(VKTab.allCases) { t in Tab(t.title, systemImage: t.symbol, value: ShellTab.tab(t)) { NavigationStack(path: path(t)) { tabPage(t).overlay(alignment:.bottom){BarFloor()}.toolbar(.hidden, for:.navigationBar).navigationDestination(for: ShellPage.self){ p in shellPage(p).tint(nil).vkZoomPage(p).vkPage() } }.vkZoomScope(zoom) } }` then `Tab("Rögzítés", systemImage:"plus", value: ShellTab.plus, role: plusRole) { Color.clear }` (`role: .prominent` on iOS 27, `.search` on iOS 26, `:77`). Modifiers: `.tabBarMinimizeBehavior(.onScrollDown)` (`:62`), `.askBoopAccessory(shown: (paths[tab] ?? []).isEmpty) { open(.chat) }` (`:63`), `.tint(VK.ink)` (`:64`).
- **No chat/plus is a "5th tab" in the content sense**: order = Ma · Napló · Edzés · Test · (+, prominent, never selected). The chat is a **pushed page**, not a tab.
- One `NavigationStack` **per tab**: `@State private var paths: [VKTab: [ShellPage]] = [:]` (`:18`); `@Namespace private var zoom` shared (`:19`).
- Path element: `enum ShellPage: Hashable { case room(RoomEntry), score(ScoreKind), chat, testadatok(TDLayerStart), aHeted }` (`:227-233`).
- TabView keeps visited tabs alive (state of a tab survives switching); `open(.tab(t))` clears **all** paths (`:170`).

**Tab roots** (`tabPage`, `:81-99`):

| Tab | View | init |
|---|---|---|
| Ma | `MaPage` (`Ma/MaPage.swift:9`) | `MaPage(onScore: (ScoreKind)->Void, onTab: (VKTab)->Void, onRoom: (RoomEntry)->Void, onChat: ()->Void, onHeti: ()->Void = {}, onHeted: ()->Void = {})` |
| Napló | `NaploPage` (`Naplo/NaploPage.swift:10`) | `NaploPage(onTab: (VKTab)->Void, onHeted: ()->Void = {})` |
| Edzés | `NapView(initialRoom: .mozgas, onHome: { select(.ma) })` with `.environment(\.roomEntry, RoomEntry(.mozgas)).environment(\.edzesVilagos, true)` (`:121-125`; `Nap/NapView.swift:8` → `EdzesRoom` → `EdzesFulView(model:actions:)` at `Edzes/EdzesRoom.swift:506`). DEBUG `-edzesFul …` swaps in `EdzesFulFixtureTab` |
| Test | `TestTab` (`Test/TestPage.swift:7`) | `TestTab(onSleep: ()->Void, onWeight: ()->Void, onTestadatok: ()->Void = {})` |

**Pushed pages** (`shellPage`, `:102-119`):

| `ShellPage` | View opened |
|---|---|
| `.room(entry)` | `roomPage(entry)` + `.environment(\.nkFloatingPlus, true)` + `.overlay(alignment:.bottom){ VKFloatingPlus(raised:true){ openCapture() } }`; `entry.hue == .fuel` → `KajaRoot(onClose: pop, start: entry.sub.flatMap(KajaRoot.Week.init(rawValue:)))`; otherwise `NapView(initialRoom: entry.hue, onHome: pop)` with `\.roomEntry`, `\.closeRoom` |
| `.aHeted` | `AHetedPage(store:onClose:onHeti:)` (only if `AHetedStore` present) |
| `.testadatok(start)` | `TestadatokRoot(start: TDLayerStart{page,het,wizard}, onClose: pop)` |
| `.score(kind)` | `ScoreDetailPage(kind: ScoreKind{terheles,regeneracio,alvas}, onBack: pop, onChat: { open(.chat) })` |
| `.chat` | `BoopTabView(onBack: pop, onScreen: openScreen)` |

**`BoopDestination` routing** (`Shell/BoopDestination.swift`): `enum BoopDestination: Equatable { case home, nap(NapTab), room(RoomEntry), chat }`; `struct RoomEntry: Hashable { hue: Hue; tab: String?; sub: String? ; init(_ hue: Hue, tab:, sub:) }`; `NapTab: String { ma="Ma", napok="Napok" }` (`Nap/NapRoom.swift:6`). Anyone calls `@Environment(\.openDestination)` → `router.go(d)` → `RitmusRouter.destination` → `VilagosShell` (`onAppear`/`onChange(of: router?.destination)`, `:67-68`) → **`shellPlace(for:)`** (`Shell/HiddenAreas.swift:70`) → `ShellPlace { tab(VKTab), room(RoomEntry, over: VKTab?), chat, score(ScoreKind) }` → `open(place)` (`:167`). Mapping: `.home/.nap(.ma)→.tab(.ma)`; `.nap(.napok)→.tab(.naplo)`; `.chat→.chat`; `.room(e)`: hue `.mozgas→.tab(.edzes)`, `.alvas/.suly→.room(e, over:.test)`, else `.room(e, over:nil)`; a hidden hue → `nil` (nothing opens). Hidden hues (`HiddenAreas.hidden`, `:15`): all of `penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok` (`menu` un-hidden).
`Hue` cases: `forma, alvas, mozgas, fuel, pulzus, penz, level, suly, evad, sport …` (`BoopDesign/Napkelte/Tokens.swift:71`).
Legacy: `homeDestination(restored:)` (`BoopDestination.swift:23`) maps the old `@SceneStorage("tab")` key once on launch (`ShellView.swift:21,294`).
Other callers: `VilagosShell.openScreen(_ name:)` (`:140`) handles the server's closed list for chat cards: `ma|naplo|edzes|test|etel|lista|menu|alvas|suly|testadatok|a_heted`. Notification/workout: `router.workoutAsked → open(.tab(.edzes))` (`:71`).
DEBUG: `-vtab ma|naplo|edzes|test`, `-previewScore terheles|regeneracio|alvas`, `-previewLayer chat`, `-previewAHeted`, `-previewTestadatok`, `-previewRoom alvas|suly|etel|sport` (+`-previewRoomSub`) in `applyPreview()` (`:198-222`).

`Edzés` has a nested `@SceneStorage("edzes.tab")` (`Edzes/EdzesRoom.swift:70`) — beware key collisions when adding new `@SceneStorage` names.

---

## 3. The global "+" (quick capture)

- **Where:** system "Rögzítés" prominent tab (right of the bar; stays when the bar folds) → `openCapture()`; on pushed room pages `VKFloatingPlus(raised: true)` (`BoopKit/…/Vilagos/VKSheet.swift:300`, 58 pt glass circle bottom-right, `padding(.bottom, raised ? 78 : 18)`); Kaja's `KajaSubPageChrome(onPlus:)` calls `openCapture` too.
- **What it opens:** `CapturePanel(onPick:onClose:)` (`Capture/CaptureSheet.swift:211`) as `.overlay` of `VilagosShell` inside `ShellView` (`:140`): `Color.black.opacity(0.45)` scrim (tap closes) + `CaptureSheet(onPick:)` padded `.bottom, 92`, `.accessibilityAddTraits(.isModal)`, `.accessibilityAction(.escape, onClose)`. Transition `.opacity.combined(with:.scale(0.85, anchor:.bottomTrailing))`; Reduce Motion → `.opacity`; animation `.spring(response:0.32,dampingFraction:0.86)` (`:144-148`).
- **`CaptureSheet`** (`:63`, `init(onPick: (CapturePick)->Void)`): one glass card (radius 30, `glassEffect(.regular)`), two groups, 4-column `LazyVGrid` of `VKGlyphDisc` 50 pt + caption label.
  - Group "Étkezés" (`foodChips`, filtered by `HiddenAreas`): Fotó `.meal(.photo,text:"")`, Szöveg `.meal(.text)`, Vonalkód `.meal(.barcode)`, Recept `.meal(.recipe)`, Kamra `.meal(.pantry)`, Ital `.meal(.drink)`.
  - Group "Gyors rögzítés" (`doors`): Víz `.quick(.water)`, Kiegészítők `.quick(.supplements)`, Edzés indítása `.area(.mozgas)`, Sport `.quick(.sport)`, Súly `.quick(.weight)`, Check-in `.cover(.checkin)`, Napló `.quick(.journal)`, Alvás `.quick(.sleep)`; hidden today: Kiadás `.penzExpense`, Emlékeztető `.reminder`.
  - `enum CapturePick: Equatable { cover(RitmusCover), meal(MealStart.Entrance, text:String), penzExpense, quick(QuickLog), area(Hue), reminder }`; `enum QuickLog: String { water, supplements, sport, weight, sleep, journal }` (`:6-30`).
- **How each door presents** — `ShellView.handle(_ pick:, afterSheet: false)` (`:64-86`) (the `afterSheet:true` branch exists but the live panel always calls false; kept for the account sheet / covers):
  - `.cover(c)` → `router.open(c)` → `.fullScreenCover(item: router.cover)` (`:208`): `.checkin → CheckinView(env:catchUp:){router.close()}`, `.este → EsteView(env:brief:){…}`.
  - `.meal` → `@State meal: MealStart?` → `.sheet(item: $meal)` `MealComposerSheet(start:look: EtelLook.kaja){saved in …}`, detents `[.large]`, `presentationBackground{ EtelGround() }`, `presentationCornerRadius(34)`.
  - `.penzExpense` → `.sheet(isPresented:$penzCapture)` `PenzCaptureSheet`.
  - `.quick(kind)` → `.sheet(item:$quick) { quickSheet(kind).vkSheetStyle([.large]) }`: `WaterSheet(onDone:)`, `SupplementsSheet`, `SportLogSheet(tonight:lastRpe:withWhen:){payload in…}`, `WeightSheet`, `SleepLogSheet`, `JournalSheet` (`Capture/QuickSheets.swift`, each `onDone: (String?) -> Void` with the toast text).
  - `.area(hue)` → `router.go(.room(RoomEntry(hue)))` (→ Edzés tab for `.mozgas`).
  - `.reminder` → `router.openReminders()` → `.fullScreenCover` `EmlekeztetokPage`.
- Other global presenters at ShellView: account `.sheet(isPresented:$account){ AccountSheet(me:).vkSheetStyle() }` (`:203`); weekly review `.fullScreenCover` w/ own `NavigationStack`; toast `.vkToast($toast, action:…)`; meal reward `.mealMoment(moment)`.
- `covered` (`:130`) feeds `router.shellCovered`: the workout player waits while any shell sheet/cover is up.
- Pages can open a single door directly: `@Environment(\.openPick)(CapturePick)` (e.g. `Test/TestPage.swift:49`), `\.openMeal(MealStart)`.
- Tests: `BoopTests/CaptureSheetTests.swift`, `QuickSheetsWhenTests.swift`, `HiddenAreasTests.swift`.

---

## 4. AI / chat entry

- **Reach today:** (a) `AskBoopAccessory` — the `tabViewBottomAccessory` row "Kérdezd Boopot" (`Shell/VilagosShell.swift:253-277`; `VKBoopDot`, `Image(systemName:"mic")` hidden when `tabViewBottomAccessoryPlacement == .inline`; tapping **anywhere** incl. the mic icon calls `open(.chat)` — it is not a real text field and not a mic recorder); enabled only while the visible tab's path is empty (`tabViewBottomAccessory(isEnabled:)` iOS 26.1+, `:242-248`); (b) `onChat` closures: Ma's Boop scene (`MaBoopScene…onOpen: onChat`), `ScoreDetailPage(onChat:)`, `NapErtekelesSheet(onAsk:)`; (c) `\.openDestination(.chat)` from "Kérdezd meg Boopot" rows (`NKAskRow`, e.g. `Edzes/EdzesRoom.swift:720,1297,1390,1399`), (d) chat cards → `openScreen`.
- **Root view:** `BoopTabView` (`BoopChat/BoopTabView.swift:62`): `init(onBack: (@MainActor @Sendable () -> Void)? = nil, onScreen: (String) -> Void = { _ in })`; reads `ritmus?.chatStore` (`ChatStore2`, `Ritmus/RitmusEnvironment.swift:78`); there is **no pre-fill / seed-question parameter** — a new "ask field" can only open the chat (or you would add a param / call `chat.ask(_:photos:file:online:)`, `BoopTabView.swift:509-527`, which is `ritmus.chatStore.ask(...)`).
- **Mic/voice:** inside the chat composer only (`ChatComposer` `recording`/`transcribing`, mic button `ChatComposer.swift:98-109`, placeholder "Kérdezd Boopot…" `:127`). `BoopTabView.mic()` (`:576-596`): `ritmus.recorder.start()/stop()` → `ritmus.heardSpeech(capture, speechDenied:)` → `.text(t)` fills `input` (he sends it manually). Availability: `ritmus.voiceInputAvailable(ritmus.recorder)`.
- `BoopTabView` pulls drawer/settings/photos/files as its own sheets (page-level). Back = `onBack`; it is pushed with `.vkPage()`.
- Presented as a **pushed page** on the current tab's `NavigationStack` (`push(.chat)`, "never as presentations": `VilagosShell.swift:6-9`), `ShellPage.chat`.

---

## 5. Food ("Kaja" / "Étel")

- Not a tab, not a Ma room. It is `ShellPage.room(RoomEntry(.fuel[, sub: "menu"|"list"]))` → `KajaRoot(onClose:start:)` (`Kaja/KajaPage.swift:10`; `enum Week: String { menu, list }`; internal `enum Sub { score, search, goals }`).
- Entry points: Ma's `MaNapCarousel(… onKaja: { onRoom(RoomEntry(.fuel)) } …)` (`Ma/MaPage.swift` `.napCarousel` section), chat cards (`openScreen "etel"|"lista"|"menu"`), `\.openDestination(.room(RoomEntry(.fuel)))`. `KajaRoot` self-feeds from `@Environment(\.foodClient)`, `\.serverCache`, `RitmusEnvironment`, `EvadStore`; its own `KajaStore` (day, cached) and `@State calendarOpen`.
- Capture: "+" food chips → `MealComposerSheet`; the old `Etel/EtelRoom` (Napkelte "Étel room") is still compiled but the shell routes `.fuel` to Kaja.
- Day: `KajaStore.date: String` (`Kaja/KajaViewModel.swift:183`); week strip with `VKWeekStrip` + `.ring(score/100)` marks (`Kaja/KajaPage.swift:536-550`), calendar `VKCalendarSheet(selected:hue:.kaja,latest:)` (`:176`).

---

## 6. Date handling

**No shared selected day.** Each tab owns it, resets with the view (tab views stay alive in `TabView`, so a picked day survives a tab switch but not an app relaunch):

| Page | State | Type | Default | Past-day behaviour |
|---|---|---|---|---|
| Ma | `@State pastDay: Date?` (+`pastBrief: Brief?`, `pastFailed`) `MaPage.swift:47-49` | `Date?` | nil = today (store's brief) | `morning.brief(for: ymd)` fetched on its own; rings `.disabled(pastDay != nil)`; sections via `maSections(isToday:…)` drop live-only cards; "Vissza a mai napra" capsule. Header: `VKCalendarButton` (top-left) + title date + `person.crop.circle` account button (top-right) — **there is no week strip on Ma** |
| Napló | `@State selected: String?` (`yyyy-MM-dd`) `NaploPage.swift:24` | `String?` | nil = `env.today` | `pick(_:)` clears `pastBrief`, loads `dayReviews.load(d)`; `NaploCatchUpModel` offers catch-up covers; hero has week strip (`NaploWeekStrip`, own view in `Naplo/NaploRows.swift:69`) + calendar |
| Edzés | `@State fulDay: String?` `EdzesRoom.swift:123` | `String?` | nil = `fulToday` | `EdzesFulView` own strip with `gym` disc mark + `sport` dot (`EdzesFul/EdzesFulView.swift:160-196`) + `VKCalendarSheet(…hue:.terheles, marks:, latest:)` (`EdzesRoom.swift:511`) |
| Test | `@State pastDay: String?` `TestPage.swift:23` | `String?` | nil | judged from already-read data + `morning.brief(for:)`; strip `TestWeek.days(today:selected:weighIns:)` (reuses `NaploWeekDay`) |
| Kaja | `KajaStore.date` | `String` | today | week strip `VKWeekStrip` |

Helpers: `BoopClock.now()`, `RitmusEnvironment.today`/`clock()`/`calendar`/`day(of:)`, `NaploDays.week(containing:)`/`days(from:to:)`/`range(endingOn:)`, `NaploWeek.shift(_:weeks:today:)` (never past today), `maDayString`, `testDay`, `EdzesFulBuild.dateLine`. All strings are `yyyy-MM-dd`. A new shell that wants a shared day must introduce its own store and push it into each page (the pages' `@State` are private; they would need an init param or an `@Environment` read).

**`VKWeekStrip`** (`BoopKit/…/Vilagos/VKWeekStrip.swift`) public API:
```swift
public struct VKWeekDay: Identifiable, Equatable, Sendable {
  public enum Mark: Equatable, Sendable { case done, planned, missed, none, ring(Double) }
  public var id: String { date }          // yyyy-MM-dd
  public var date, letter, number: String; public var isToday, isSelected: Bool
  public var mark: Mark; public var dot: Color?; public var accessibility: String
  public init(date:letter:number:isToday:isSelected:mark:dot: Color? = nil, accessibility:)
}
public struct VKWeekStrip: View { public init(days: [VKWeekDay], hue: VKHue, onPick: @escaping (String) -> Void) }
public struct VKWeekDayMark: View { public init(mark: VKWeekDay.Mark, isToday: Bool, hue: VKHue) }  // 30 pt
```
Look: 7 buttons in `HStack(spacing:4)`; letter `.caption.weight(.semibold)`, number `.subheadline.weight(.semibold).monospacedDigit()`, mark 30 pt, 6 pt dot lane; selected = rounded-rect (18) `VK.fg.opacity(0.12)` + 1 pt `0.18` stroke; today (unselected) underline capsule 14×3 in `hue.light`; `.dynamicTypeSize(...xxLarge)`. Marks: `.done` lit gradient disc + check; `.planned` ring (today: stronger + fill); `.missed` dashed `VK.worse` ring; `.none` 8 pt quiet dot; `.ring(f)` progress ring 3 pt.
Per-page meaning: Kaja → `.ring(score/100)` or `.none`; Mezociklus (`Edzes/Mezociklus/MezoHomePage.swift:179`) → plan states; Edzés → own `EdzesFulDayMark` (gym done/planned/missed/rest) + sport dot (done=hue, planned=45 %, missed=worse); Napló / Test → `NaploWeekDay.hasEntry` gold check disc else faint ring (`NaploRows.swift:128`): Napló = check-in / close / journal line exists (`NaploWeek.hasEntry`), Test = a weigh-in that day; Ma → no strip.

**`VKCalendarButton` / `VKCalendarSheet`** (`VKCalendar.swift`):
```swift
public struct VKCalendarButton: View { public init(action: @escaping () -> Void) }   // 44 pt glass circle, "calendar" symbol, label "Naptár"
public struct VKCalendarSheet: View {
  public init(selected: Date, hue: VKHue, marks: Set<String> = [], latest: Date? = nil, onPick: @escaping (Date) -> Void)
}
```
Monday-first Gregorian/hu_HU; header with month chevrons; 7-col `LazyVGrid`; picked = hue gradient disc, today = ring; dot under days in `marks` (`yyyy-MM-dd`); days after `latest` locked/disabled; "Ma" capsule jumps to `Date()`; picking dismisses (`@Environment(\.dismiss)`). Always presented as `.sheet { VKCalendarSheet… .vkSheetStyle() }` by the page (Ma `:119`, Napló `:87`, Test `:73`, Kaja `:176`, Edzés `:511`). Marks passed: Napló = last-90-day days with entries; Edzés = workout days; Ma/Test/Kaja none.

---

## 7. Look / appearance system

**Light/dark:** `enum VKAppearance: String { dark, light, system }` (`Vilagos/VKAppearance.swift:10`), `storageKey = "boop.appearance"` (`:12`), default `.dark`. Stored through `@AppStorage(VKAppearance.storageKey)`. Chosen on `AppearanceCard` (`Shell/AppearanceCard.swift:6`, three mini-page tiles in the Fiók sheet = `AccountSheet`, opened by Ma's `person.crop.circle` button via `\.openAccount`). DEBUG launch `-appearance light|dark|system` writes it at `BoopApp.init:15`. `vkAppearanceRoot()` (`VKAppearance.swift:44`) → `VKAppearanceRoot` sets `\.vkScheme` (`@Entry var vkScheme: ColorScheme = .dark`) + `.preferredColorScheme`; "system" is read by a 1 s poll `SystemSchemeReader` because the root override hides the phone's trait. Every sheet/cover repeats `.vkScheme()` (or `.vkSheetStyle()`) — a presentation given `nil` does not follow the phone.

**Token resolution:** static `let`s on `enum VK` (`Vilagos/VKTokens.swift:5`), almost all built with `Color.vk(_ dark: Color, light: Color)` (`VKAppearance.swift:103`) = `Color(uiColor: UIColor { t in … t.userInterfaceStyle == .light ? light : dark })` — **dynamic by UIKit trait, not by SwiftUI environment**. A handful are fixed `Color(red:…)` (the three score hues, macros, `better/worse`, `onHue`).

Core values:
- Ground `VK.ground` dark `#202125` / light `#F0F0F5`; `VK.ink` white / `#17181C`; `ink2` white 64 % / `#4A4B52`; `ink3` white 36 % / `#666770`; `fg` white / `#17181C`; `track` white 8 % / black 7 %; `hairline` white 8 % / black 8 %; `onHue` `#202125` fixed.
- Hues (strong, light-end): `terheles #FA8521`, `terheles2 #FFC74D`/`#FFB03D`; `regen #21B880`, `regen2 #8CE6A8`/`#4FD399`; `alvas #6E5CF2`, `alvas2 #B39EFF`/`#9485FF`; `better #21A86B`; `worse #ED5C45`; macros `protein #F26185`, `carbs #FAB833`, `fat #669EFA`; `curveBase` `#9EBDC7`@85 % / `#6B8591`@85 %.
- `VKHue(strong:light:textOnLight:)` presets `.terheles .regeneracio .alvas .kaja .neutral` (`:58-77`; `.text` = AA text colour).
- Functions: `VK.shade(_:)`, `VK.scrim(_:)`. Spacing/radius: `VK.gap = 14`, `VK.cardRadius = 24`; page padding 16; hero panel bottom corners 40 (`VKHeroPanel`); sheet radius 34 (`vkSheetStyle`); capture panel 30; week-strip selected pill 18; skeleton bone radius `height<=34 ? h/2 : 12`.
- Type: **system Dynamic Type styles only** in the kit (SF): titles `.title.weight(.bold)` (sheet), `.title2.weight(.bold)` (`VKPageHead`), `.title3.weight(.semibold/.bold)` (section/date), `.headline`, `.body`, `.subheadline(.semibold)` (card head), `.footnote`, `.caption(.weight(.bold)).tracking(1.6)` (eyebrow), numbers `.system(.largeTitle, design:.rounded).weight(.semibold).monospacedDigit()` (`VKNumber`). Bundled fonts `Outfit.ttf`, `Manrope.ttf` (`BoopDesign/Resources`, registered via `Lagy.registerFonts()` using `Bundle.module`, `Lagy.swift:27-40`) are used by older Lágy/Étel code (`.custom(...)` in `Etel/*`), not by the Világos kit.
- Cards: `VKCard(padding:18)` → `VKCardBackground(radius:)` → `VKGlass` → `VKPillow(radius:dark:)` with paints `VKPillowPaint.light/dark` (`VKGlass.swift:18-60`: gradient top→bottom `#343...` etc., rim, glint, shadows). Hero lighting `VKHeroTone` (`ma, terheles, regeneracio, alvas, nodata, naplo, kaja`) mesh 3×3 (`VKHero.swift:30-61`).

**Existing look switching on `main`:** none. `grep` for `VKLook`/`atlasz` in `ios/**/*.swift` on main → nothing. `ReviewSwitch` is only `holdLoading` (`Boop/ReviewSwitch.swift`). The only other "look" environment is `nkRoomLook`/`EtelLook` (a per-room Napkelte colour world for Étel; `Napkelte/Glass.swift:36`, `VKMacro.swift:51`) — not a global switch.

**Could VK tokens be overridden globally at runtime?** Yes, and it has been prototyped on `origin/spike/boop-atlas-ma` (do not check out; read with `git show`):
- `ATLook.swift:14,66` `public enum VKLook: String { eredeti, atlasz, atlaszRajz, grafit }` + `nonisolated(unsafe) public static var current: VKLook`, storage key `"boop.look"`, `VKLook.parse(_:)`.
- `VKTokens.swift` diff: every token became `Color.vk(dark, light:, atlasDark:, atlasLight:)` (`ATLook.swift:157-170`), whose `UIColor { t in … VKLook.current.atlas ? (light ? atlasLight : atlasDark) : (…) }` provider reads the global at resolve time; formerly fixed tokens use `Color.vk(fixed:atlasDark:atlasLight:)`.
- `VKAppearance.swift` diff: `VKAppearanceRoot` reads `@AppStorage(VKLook.storageKey)`, sets `VKLook.current = look`, `.environment(\.vkLook, look)` and **`.id(look)`** — the whole tree is rebuilt when the look changes so every kit part repaints.
- Shape-level changes (card surface, dial, hero) read `VKLook.current` inside the kit parts.
What it would take on `main`: (1) add the global + the `Color.vk` overload with a per-look pair for every token (≈25 tokens in `VKTokens.swift`; fixed ones need converting); (2) rebuild at the root with `.id(look)` (cost: all view state resets — fine for a launch-flag/setting switch); (3) make the shape-level kit parts (`VKPillow` paint, `VKHeroPanel`, `VKDialRing`, `VKGlossIcon`) read the look; (4) the ~357 literal `Color(red:)/.white/.black` uses in `Boop/` (and `// keep-white` markers) will **not** re-tint — they are the long tail. Alternative that avoids the global (not in the codebase, a suggestion only, unverified): a custom `UITraitDefinition` bridged to a SwiftUI environment key so the `UIColor` provider reads the look from `t` instead of a global. Counts: `VK.ground/ink/ink2/ink3/fg` referenced in ~315 files, 2388 `VK.` token uses.

---

## 8. Page scaffold kit (`BoopDesign/Vilagos`)

There is **no single "page scaffold" view**: each page builds `ScrollView { VStack(spacing: VK.gap) { hero; cards… }.padding(.bottom, 170) }.scrollIndicators(.hidden).background(VK.ground.ignoresSafeArea())` itself (Ma `:58-85`, Napló `:37-64`; `padding(.bottom, 170)` clears the floating bar; Kaja `120`). The hero is `.background { VKHeroPanel(tone:) }` (extends 400 pt up under the status bar, `padding(.top,-400)`). Hence **no collapsing header, no scroll-linked chrome in the shell**: the bar folding is the system's, detected automatically on every tab's scroll view. Pull-to-refresh: **none on Ma / Napló / Edzés / Test** (they refresh on `scenePhase == .active` and in `.task`); only Kaja, chat, Szokások, Tudás, Súly use `.refreshable`. Docs trap: `.refreshable` leaks into every sheet below it (apply to the page view before the `.sheet` chain).

- **`VKPage.swift`**: `enum VKMotion { press = .snappy(0.22), change = .smooth(0.3), reveal = .smooth(0.35) }`; `VKPressStyle(tick: Bool = true)` (scale .96 + opacity .82, light impact haptic via `.sensoryFeedback`; Reduce Motion: no scale); `VKRoundButton(_ symbol:, label:, action:)` (44 pt glass circle); `VKPageHead(_ title:, line:)` (`.title2.bold`, `padding(.horizontal,56)`, min height 44); `View.vkPageBar(onBack:trailing:)` (overlay top, back chevron left, `trailing()` right; padding h16 t6). Pattern: pushed page = `ScrollView { VKPageHead… }.vkPageBar(onBack:){ trailing }` and `.vkPage()` on the destination.
- **`VKChrome.swift`**: only `VKTab`.
- **`VKTransition.swift`**: `View.vkZoomScope(_ ns: Namespace.ID)` (on the stack), `vkZoomSource<ID: Hashable>(_ id:, radius: = VK.cardRadius)` (on a card; `matchedTransitionSource`, radius clamped by `VKZoomClip.radius`, bug history .373/.375), `vkZoomPage(_ id)` (`navigationTransition(.zoom(sourceID:in:))`; Reduce Motion → plain push), `vkPage()` (hides navigation bar **and tab bar** `.toolbarVisibility(.hidden, for: .tabBar)`, installs `VKSwipeBack` so the edge-swipe pop works with the hidden bar, guarded to never pop the root). Zoom ids are `ShellPage` values (Ma cards use `.vkZoomSource(ShellPage.score(kind))`, `ShellPage.aHeted`, `ShellPage.testadatok(.het)`, `"rutin-card"`).
- **`VKSheet.swift`**: `VKSheetFrame(tone: VKHeroTone = .ma, eyebrow: String? = nil, title:, closable: Bool = true) { content }` (lit head + title + glass close top-right; the `Account`, `ReminderEdit`… sheets use it); `VKCloseButton(symbol:label:action:)`; `VKButton(_ title, style: .primary|.secondary|.destructive|.hue(VKHue), icon:, trailing:, busy:, action:)`; `.vkHug()`; `VKChip(_ title, on:, action:)`; `VKTile(icon:hue:title:sub:action:)`; `VKGlyphDisc(icon:hue:size:art:)`; `VKArt.forSymbol`; `VKToast` / `.vkToast($text)` / `.vkToast($text, action:, onAction:)` (glass capsule from top, 2.2 s, `.sensoryFeedback(.success)`); `VKFloatingPlus(raised:action:)`; **`View.vkSheetStyle(_ detents: Set<PresentationDetent> = [.medium,.large])`** = detents + `presentationBackground(VK.ground)` + `presentationCornerRadius(34)` + drag indicator + `.vkScheme()`.
- **`VKScene.swift`**: `VKSceneCarousel(items:widthFraction:0.88,height:,fullBleed:false){page}` (folds to a VStack at accessibility sizes, dots under it), `.vkSceneFade()`, `VKSceneBand(a,b)`, `VKEyebrow(text,color)`.
- **`VKHero.swift`**: `VKHeroTone`, `VKHeroPanel(tone:)`.
- **`VKCard.swift`**: `VKCard(padding: 18){}`, `VKCardBackground(radius:)`, `VKCardHead(icon:title:trailing:arrow:)`, `VKSectionTitle`, `VKStatus`, `VKNumber`.
- **`VKGlass.swift`**: `VKGlass(radius:)`, `VKPillow`, `VKPillowPaint`, `VKGlassCard(padding:radius:){}`, `.vkTint(_ color, at:, strength:…)`, `VKGlossIcon(symbol:hue:size:art:)` (looks up `UIImage(named: "kaja-<art>")` in the **app** asset catalog, falls back to gloss over SF symbol), `VKTickColumn`, `VKMiniScore`.
- **`VKSkeleton.swift`**: `VKBone(_ width: CGFloat? = nil, height: = 14, radius:)`, `VKSkeleton(_ label){bones}` (waits 200 ms, fades in with `VKMotion.reveal`; a11y label), `VKSkeletonCard(padding:){}` (real card glass + shimmer), `.vkShimmer()` (1.9 s `TimelineView(.animation)` light; Reduce Motion: stands still), `VKSkeletonList(_ label, heights:)`. Convention: skeleton only for a **first load with nothing cached**; cached content is never covered. `ReviewSwitch.holdLoading` (`-holdLoading YES`) freezes Ma / Kaja / Testadatok in the skeleton. Ma uses `MaPlaceholderCards()`, Napló `NaploPlaceholderCards()`.
- **Others in the kit**: `VKDialRing` (score dial), `VKRing/VKScoreRing`, `VKChart`, `VKGauges`, `VKTimeline(Item)`, `VKMacro…`, `VKInputs`, `VKBoop` (`VKBoopDot(size:)` orb, `VKBoopCardRow`), `VKFlow`, `VKRitmus`, `VKScale`, `VKMuscleMark`, `VKArea(VKTintCard…)`.
- **Haptics / motion:** `sensoryFeedback` on press and toast; `AppearanceCard` `.selection`. Reduce Motion: read `@Environment(\.accessibilityReduceMotion)` per view (capture panel, zoom, shimmer, page card transitions); there is no global helper. **Dynamic Type:** system styles; chrome buttons clamp `.dynamicTypeSize(...DynamicTypeSize.xxLarge)` (calendar/week/round buttons/accessory), headers clamp `...accessibility2` (Ma header) / `accessibility1` (calendar); `typeSize.isAccessibilitySize` flips HStack→VStack (`AnyLayout`) and folds carousels.

---

## 9. Preview mode and launch flags

- All flags are plain `UserDefaults.standard` reads; `xcrun simctl launch <sim> io.mrkuhne.boop -key value` puts `-key value` into the argument domain, so `UserDefaults.standard.string(forKey: "key")` / `.bool(forKey:)` see it. There is no helper wrapper except `ReviewSwitch.holdLoading` (`Boop/ReviewSwitch.swift`). Everything is `#if DEBUG`. Docs rule (`docs/features/boop-ios.md` §9): "DEBUG review hooks must not persist — read from the launch arguments only" (do not write the value back to defaults, except deliberate `-appearance`).
- **`-preview shell`**: `BoopApp.root .task { session.debugPreview("shell") }` (`BoopCore/Session.swift:92`) sets `state = .ready(Me(id: UUID() | fixed with -previewKeepWorkout, name:"Dani", …, onboarded:true, timezone:"Europe/Budapest"))`; `RootView.updateLink` sees `preview != nil` and wires **every store to fixtures**: `makeClient(tokens: MemoryTokenStore("preview"), transport: PreviewTransport(), photos:)`, `RitmusEnvironment.preview(client:train:)`, `FoodClient`, `ServerCache(directory:)`, `PenzPreview.client`, `LevelPreview.client`, `EvadPreviewFixtures.client`, `SulyPreview.store`, `SportPreview.store`, `RawJSONClient(transport: PreviewTransport(), baseURL: "https://preview.invalid")` for Testadatok/DayReview/Tudás/Szakértők/LearningPause, `KapacitasPreview.raw`, `PreviewVitalsReader()`, `HabitStore(client:nil…)`, `RutinHub` on a temp folder. `-preview onboarding` → `.needsOnboarding`.
- **`PreviewTransport`** (`Boop/Connect/PreviewTransport.swift:9`, `struct PreviewTransport: ClientTransport`, `#if DEBUG`): `send(_:body:baseURL:operationID:)` answers by `operationID` with invented JSON after a 400 ms sleep; hooks: `-previewOffline YES` (throws `URLError(.notConnectedToInternet)` for the daily-loop/Testadatok/Tudás/Szakértők ops; also `RitmusPreview.swift:52` `env.online = false`, mic keeps recording for later, Pénz/Évad/Kapacitás previews offline), `-previewEdzesState`, `-previewOpen chatAnswer|chatAsk|chatQueued`, `-previewCapacityLabelled`, `-receptState`, … (the whole README flag table, `ios/README.md:50-…`). Brief fixtures: Ma/Edzés `-previewEvening`, `-previewPhase reggel|napkozben|este`, `-previewEmpty YES`, `-previewRecovery`, `-previewLearning`.
- **Flags that drive the new shell** (all read in `VilagosShell.applyPreview` `:198-222` / `ShellView.onAppear` `:297-323`): `-vtab ma|naplo|edzes|test`, `-previewScore`, `-previewLayer chat`, `-previewAHeted`, `-previewTestadatok`, `-previewRoom alvas|suly|etel|sport` (+`-previewRoomSub`), `-previewOpen capture|account|meal|drink|barcode|mealText|megvolt|naploDay|penzCapture|water|supplements|sport|weight|sleep|journal|checkin|checkinDone|este|esteDone|review|reminderNew|chatAnswer|chatAsk|chatQueued`, `-previewMealMoment ot|ketto|foto`, per-page: `-maScroll mid|bottom`, `-maCalendar YES`, `-naploScroll manual|auto`, `-naploDay yyyy-MM-dd`, `-naploCalendar YES`, `-testDay yyyy-MM-dd`, `-testCalendar YES`, `-edzesFul active|none|running|rest|start|plan|…`, `-previewHome …`. **Stale trap:** `-previewHome` (README table) is read only in `Kezdolap/KezdolapView.swift:341` (the unreferenced ring home) — in the Világos shell use `-vtab` + `-previewRoom` instead; `-previewTab` / `-previewOrb` / `-previewDrill` likewise belong to the ring home.
- **`-previewScroll 900`**: `ShellView.swift:328` → `.environment(\.nkInitialScrollY, CGFloat?)` read by the Napkelte frames/areas (`Napkelte/Frames.swift:143,383`, `Area.swift:246`) — **the Világos pages (Ma/Napló/Test) do not read it**; they have their own `-maScroll`/`-naploScroll`.
- **`-holdLoading YES`**: `ReviewSwitch.holdLoading` (Ma `MaPage.swift:54-55`, Kaja, Testadatok). **`-previewOffline YES`**: see above.
- **A new `-look <name>` flag** following convention: read it in `BoopApp.init()` next to `-appearance` (`BoopApp.swift:13-17`) — `if let look = UserDefaults.standard.string(forKey: "look").flatMap(VKLook.parse) { UserDefaults.standard.set(look.rawValue, forKey: VKLook.storageKey) }` — exactly what the spike did (`origin/spike/boop-atlas-ma:ios/Boop/BoopApp.swift:18-20`), or, for a launch-arg-only look, read it in `RootView.body`'s DEBUG ladder or in `ShellView.body` (`if UserDefaults.standard.string(forKey: "look") == "tengerszem" { NewShell() } else { VilagosShell() }`). `-key value` form: `xcrun simctl launch … -look tengerszem`.

---

## 10. Build / run / tests / resources

From `ios/README.md:25-42` (Xcode 27; bundle `io.mrkuhne.boop`; app target `Boop`, tests `BoopTests`, widget `BoopWidgets`):
```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
# kit package tests
cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath ../build/kit
# app tests
cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app
# build for the simulator (same flags, `build` instead of `test`); install + launch with flags
xcrun simctl install <sim> ios/build/app/Build/Products/Debug-iphonesimulator/Boop.app   # standard Xcode layout, not verified here
xcrun simctl launch <sim> io.mrkuhne.boop -preview shell -vtab ma -appearance dark
```
(The session may also expose an MCP `mcp__Claude_Code_iOS_Simulator__build/control` pair; use `attach` first.) iOS target `.iOS(.v26)` (`BoopKit/Package.swift:7`), Swift tools 6.2; `.tabViewBottomAccessory(isEnabled:)` needs 26.1, `role: .prominent` 27.

Tests covering the frame: `BoopTests/BoopDestinationTests.swift`, `HiddenAreasTests.swift`, `CaptureSheetTests.swift`, `QuickSheetsWhenTests.swift`, `MaSectionsTests.swift`, `MaDrillTests.swift`, `NaploPageTests.swift`, `NaploMarksTests.swift`, `TestTabTests.swift`, `EdzesMaTabTests.swift`, `EdzesFulBuilderTests.swift`, `BoopChatTests.swift`, `MealMoment*Tests.swift`; kit: `BoopKit/Tests/BoopDesignTests/{VKAppearanceTests, VKPageTests, VilagosKitTests, VKZoomClipTests, VKDialRingTests, VKScaleTests, DesignKitTests}.swift`. There is **no test for `VilagosShell` itself** (no `VilagosShellTests`).

File-system-synchronized groups: `Boop.xcodeproj/project.pbxproj:57,…` `PBXFileSystemSynchronizedRootGroup path = Boop` (and `BoopTests`) → a new `.swift` under `ios/Boop/**` (or `ios/BoopTests/**`) is picked up with **no project edit**. `BoopDesign` is a SwiftPM target (`Package.swift`: `.target(name: "BoopDesign", resources: [.process("Resources")])`; no explicit `sources:`) → any new `.swift` under `ios/BoopKit/Sources/BoopDesign/**` compiles with no manifest edit (the spike added `Atlasz/`, `Grafit/` folders this way).
Resources: kit — drop files under `BoopDesign/Resources/` (processed): asset catalogs `Glyphs.xcassets`, `Photos.xcassets`, fonts `Outfit.ttf`/`Manrope.ttf`; load with `Image("name", bundle: .module)` (e.g. `Glyph.swift:11`) and `Bundle.module.url(forResource:…)` (`Lagy.swift:38`); the spike put HEIC art in `Resources/Atlasz/*.heic`, `Resources/Grafit/*.heic`. App — `ios/Boop/Assets.xcassets` (`AppIcon`, `Edzes/`, `Ikon/`, `Kaja/`) and per-area catalogs (`Etel/EtelArt.xcassets`); `VKGlossIcon`/`VKArt` look names up in the **app** bundle via `UIImage(named: "kaja-…")`. Fonts for the app: register through `CTFontManagerRegisterFontsForURL(.process)` like `Lagy.registerFonts()` (no `UIAppFonts` in the plist for these). Caveat: a catalog inside the kit is **not** found by `Image("x")` without `bundle: .module`.

---

## 11. Old spike `origin/spike/boop-atlas-ma` — what it actually did

Head `cfbaa625e` ("Atlas Graphite…", `mezo-r36n9.415/.419`). Searches `Kérdezd Atlastól`, `onScrollGeometryChange` in shell files: **nothing** — there is **no custom collapsing bottom bar** on that branch.
- `ios/Boop/Shell/VilagosShell.swift` (spike) still builds a native `TabView` with `.tabBarMinimizeBehavior(.onScrollDown)` (`:59`) and `.askBoopAccessory(shown: !grafit && (paths[tab] ?? []).isEmpty) { open(.chat) }`; the accessory text was renamed `"Kérdezd Atlast"`. The folding / "tabs collapse into the active icon / mic and + stay" is exactly the same system behaviour as `main`.
- In the Graphite look (`VKLook.grafit`) it made the bar five items: `Ma · Napló · [Atlas: centre Tab(value: ShellTab.atlas) { Color.clear } → open(.chat)] · Edzés · Test` (new `ShellTab.atlas` case; selection binding maps `.atlas → open(.chat)`), the system accessory disabled, and the "+" **replaced by a floating `GRPlusButton`** overlaid `.overlay(alignment: .bottomTrailing)` in each tab's page (`padding .trailing 18, .bottom 10`), because the bar had no room for the prominent "+" tab. Tab tint `GR.forest` / `AT.onTonal`; symbols per selected state via `VKTab.grafitSymbol(selected:)`; `BarFloor` unchanged except the amber glow hidden for grafit; labels via `Tab(value:){…} label: { Label{Text} icon:{Image(systemName:) .environment(\.symbolVariants,.none)} }`.
- `Shell/LookSwitcher.swift` (DEBUG): floating `Menu` with `@AppStorage(VKLook.storageKey)`, `VKAppearance.storageKey`, `MaLayout.storageKey` pickers; `-lookSwitch NO` hides it. Look flag: `BoopApp.swift:18-20` `-look eredeti|a|b`.
- Re-tint mechanism: see §7.
- Consequence: if the new design needs bar behaviour the system `TabView` cannot do (5 items with centre action, custom field that stretches, custom icons/shape), it has to be **hand-built**: hide the system bar (`.toolbarVisibility(.hidden, for: .tabBar)`, the same call `vkPage()` makes), keep a custom `selection`, one `NavigationStack` per tab (keep `paths`), overlay your bar in `ZStack(alignment:.bottom)`; scroll detection per tab then needs `onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top }` (already used in the kit: `Napkelte/Frames.swift:181`, `Area.swift:285`, `CeremonyKit.swift:86`, `Edzes/VKWorkoutParts.swift:573`, `BoopChat/BoopTabView.swift:128`) or `onScrollPhaseChange` (`BoopTabView.swift:140`, `Szokasok/SzokasVarazslo.swift:152`) fed upward through a preference/Environment closure — no tab page currently publishes its scroll offset, and none sets `.scrollPosition`.

---

## 12. Traps recorded in the docs (`docs/features/boop-ios.md` §9 and milestone entries)

- **Presentations at page level**: sheets/covers/dialogs hang on a page and the page reads the flag; **never read `scenePhase` on `RootView`** (stopped every presentation — use invisible `…Triggers` views); `ShellView` is the shell's presentation host. Rooms/score pages/chat are pushed onto the tab stack, never presented, "so the shell's own sheets and covers stay free to present" (`VilagosShell.swift:6-9`; line 62 doc). `fullScreenCover` only for flows that take over the screen; a cover that hosts pages needs its own `NavigationStack`; **`navigationDestination` outside a stack silently does nothing**.
- **Bottom accessory (`mezo-r36n9.367`)**: an accessory left enabled while a page is pushed survives the hidden tab bar as a lone row and the bar does not return after pop → disable with `tabViewBottomAccessory(isEnabled:)` (26.1+) while `paths[tab]` is non-empty; the shell is already wired that way.
- **Tab bar + pushed pages**: `.vkPage()` hides nav bar + tab bar and re-arms the interactive pop (`VKSwipeBack`; it must never pop the root, a root pop freezes the stack). The `TabView` tint (`VK.ink`) leaks into pages → `shellPage(p).tint(nil)`.
- **TabView keeps tabs alive** (the old `visited` set is gone): tab state persists; `open(.tab)` clears paths; the player lives on the Edzés tab, so "back to the workout" selects it (`:71`).
- **`@SceneStorage`**: shell key `"vtab"`; legacy `"tab"` read once and cleared; room tabs `"edzes.tab"`, `"etel.tab"`, `"sport.tab"`. DEBUG hooks must not write persistent defaults (a persisted hook survives later launches and cannot be reset via `simctl spawn defaults delete`).
- **Safe area**: `VK.ground.ignoresSafeArea()` under the TabView (`VilagosShell.swift:42`) and on each page's background; `VKHeroPanel` reaches 400 pt above the top (`padding(.top,-400)`); `BarFloor` is `ignoresSafeArea(edges:.bottom)` and `allowsHitTesting(false)`; page bottom padding 170 (Ma/Napló) / 120 (Kaja, Napi mozgás, Edzés heti terv — "clear of the Kérdezd Boopot bar") — a different bar height needs those retuned (grep `padding(.bottom, 170)` / `120`).
- **Corner / top buttons & taps (`mezo-r36n9.230`, reserves `Napkelte/{Area,Drill,Frames,Glass,FloatingPlus,NKSectionCard}.swift`, `docs/superpowers/plans/2026-11-30-boop-etel-szin.md:93`)**: the top-button work lives in the Napkelte frames; in the Világos kit the pattern is `VKRoundButton` 44 pt with `contentShape(Circle())` + `glassEffect(.regular.interactive())`, `.buttonStyle(.plain)`. Hit-testing traps recorded: a `LivingOrb` inside a tap target swallows the tap (`allowsHitTesting(false)` on the orb); a filled `NKRemoteBanner` swallowed taps on buttons above it; `VKToast` glass is a background that "takes no touches" (the action button needs `allowsHitTesting(false)` on the glass); **`.geometryGroup()` before `.blur`** on pages with a drawer — removing it moves tap areas 62 pt off (`mezo-r36n9.245`).
- **Scroll performance**: the kit has no list virtualisation convention (pages are `ScrollView + VStack`, not `LazyVStack`); shimmer is one shared `TimelineView(.animation)` clock; hero panel is a 3×3 `MeshGradient`; docs call for Instruments only on list/chart-heavy screens. `.refreshable` must not wrap sheets (leaks into their ScrollViews).
- **Light-mode traps** (§9 / `.288.27`): `EnvironmentValues()` in tests defaults to light — resolve tokens against an explicit trait; literal `.white` that must stay white is marked `// keep-white`; ink on a saturated hue fill is `VK.onHue`; a view with a fixed look must not use the dynamic tokens; a `VK`-built colour derived from another dynamic token must resolve with the same traits (`Color.vk` does `.resolvedColor(with: t)`).
- **Other**: Swift 6.2 aborts on 10 `async let`s (use unstructured `Task`s); a drawer presented as its own sheet does not inherit `nkRoomLook`; `.refreshable`/sheet environment; "Evad is hidden → its Sunday notification is disarmed" (RootView `:147-151`); never add emoji or the word "Mezo" in visible strings (CLAUDE.md); Hungarian copy; Dynamic Type at the largest sizes + VoiceOver labels on every new control are part of the done-checklist.

---

## Appendix — quick signature index

```swift
// Boop/Shell
struct ShellView: View { let me: Me }                         // ShellView.swift:17
struct VilagosShell: View {}                                   // VilagosShell.swift:14
enum ShellPage: Hashable { case room(RoomEntry), score(ScoreKind), chat, testadatok(TDLayerStart), aHeted }
enum ShellTab: Hashable { case tab(VKTab), plus }
enum ShellPlace: Equatable { case tab(VKTab), room(RoomEntry, over: VKTab?), chat, score(ScoreKind) }
func shellPlace(for d: BoopDestination) -> ShellPlace?        // HiddenAreas.swift:70
enum BoopDestination: Equatable { case home, nap(NapTab), room(RoomEntry), chat }
struct RoomEntry: Hashable { let hue: Hue; var tab: String?; var sub: String? }
// environment closures (all @MainActor @Sendable): \.openCapture ()->Void, \.openPick (CapturePick)->Void,
//   \.openMeal (MealStart)->Void, \.openAccount ()->Void, \.openDestination (BoopDestination)->Void, \.setRoomOpen (Bool)->Void
// environment values: \.roomEntry: RoomEntry?, \.closeRoom, \.edzesVilagos: Bool, \.nkFloatingPlus: Bool, \.vkZoom: Namespace.ID?, \.vkScheme: ColorScheme
@MainActor @Observable final class RitmusRouter { static let shared; var cover: RitmusCover?; var reminders: ReminderRoute?; var destination: BoopDestination?; var review: Bool; var shellCovered: Bool; func go(_:), open(_:), close(), openReminders(), openNewReminder(), openReview(), openWorkout(), takeDestination() -> BoopDestination? }
```
