# Audit 01 — Shell, Ma tab, "+" capture, chat entry (parity contract)

Read-only audit of the current "VK" (Világos kit) app. Anchors are `path:line` relative to `ios/` unless noted. "[inferred]" = not read directly, deduced from code; "[unverified]" = could not be confirmed.
Worktree commit base: `ebdd02570`. iOS 26+, Swift 6.

---

## 1. Shell construction & injected dependencies

### 1.1 Selection chain
`BoopApp` → `RootView()` `.vkAppearanceRoot()` (`Boop/BoopApp.swift:51`) → `RootView.shell` switches on `Session.state` (`Boop/RootView.swift:90-100`): `.loading` Splash · `.signedOut` AuthFlow · `.offline` OfflineView · `.needsOnboarding` OnboardingFlow · `.ready(me)` → `ShellView(me:)` (`:99`, after `ReminderHub.activate(for:)` `:98`).
`ShellView.body` renders **only** `VilagosShell()` (`Boop/Shell/ShellView.swift:137`). The old orb-ring home `KezdolapView` is unreferenced (comment `:136`).

### 1.2 Stores created in RootView (all `@State`, injected with `.environment(...)` at `Boop/RootView.swift:103-127`)
| Type | Environment key | Created (live) | Created (`-preview`) |
|---|---|---|---|
| `HealthLink` | `.environment(link)` | `:243` | `:185` |
| `MorningStore` (brief) | `.environment(morning)` | `:245` (with ServerCache) | `:186` (**no cache**) |
| `RitmusEnvironment` (daily loop, ledger, chat store, clock) | `.environment(ritmus)` | `:246` `.live(...)` | `:190` `.preview(client:train:)` |
| `FoodClient` | `\.foodClient` | `:247` | `:191` |
| `TrainClient` | `\.trainClient` | `:241,248` | `:184` |
| `ServerCache` | `\.serverCache` | `:244` | `:193` |
| `PenzStore, LevelStore, EvadStore, SulyStore, TestadatokStore, DayReviewStore, TudasStore, SzakertokStore, HabitStore (szokasok), AHetedStore, LearningPauseStore, SportStore, VitalsStore, KapacitasClient/Store, RutinHub` | by type | `:249-275` | `:194-232` |
| `planClient` | `\.planClient` | `session.planClient` (`:104`) | same |
| `workoutFolder` | `\.workoutFolder` | `:276` | `:236` |

Preview deltas that change what Ma shows: `aHeted` is **nil** unless `-previewAHeted` given (`:217`); `HabitStore(client: nil)` primed by `SzokasokPreview.primeCache` (`:213-216`) — writes (tick) have no server [inferred]; `vitals = VitalsStore(reader: PreviewVitalsReader())` (`:222`); Rutin uses demo wizard + fixture season (`:196-203`).

### 1.3 Environment values/objects added by `ShellView` (visible to `VilagosShell` and every tab)
`ShellView.swift:138,154-158,173`: `RitmusRouter` (`.environment(router)`, singleton `RitmusRouter.shared`), `\.openAccount`, `\.openDestination` (→ `router.go`), `\.openMeal`, `\.openCapture`, `\.openPick` (→ `handle(_, afterSheet:false)`), `.vkToast`, `.mealMoment(moment)`, `.vkScheme()`. DEBUG: `\.nkInitialScrollY` from `-previewScroll` (`:328`).
Closures are defined in `Boop/Capture/CaptureSheet.swift:32-58` (`openMeal/openCapture/openPick`) and `Boop/Shell/AccountSheet.swift:5-12` (`openAccount`).

### 1.4 Background triggers (invisible, must keep alive in any new shell)
- RootView `.background` triggers: `SyncTriggers`, `ReminderTriggers`, `RitmusTriggers`, `SzokasReminderTriggers`, `WidgetTriggers`, `PenzTriggers`, `KapacitasTriggers`, `PlanCardTriggers`, `WeeklyReviewTriggers` (`RootView.swift:105-152`).
- **`MorningTriggers(store:)` hangs on `VilagosShell`** (`VilagosShell.swift:66`; impl `Boop/Nap/NapView.swift:259-276`): loads today's brief on appear, scenePhase `.active`, `ritmus.sleepTick`, `ritmus.checkInTick`, `.NSCalendarDayChanged`. **Without it Ma never gets a brief.**

### 1.5 DEBUG launch flags that matter for the main tabs
(`README.md` §"Simulator review flags", plus code)
| Flag | Effect | Anchor |
|---|---|---|
| `-preview shell` | `Session.debugPreview("shell")` → user "Dani", `.ready`; all stores on `PreviewTransport` | `BoopKit/Sources/BoopCore/Session.swift:92-98`, `BoopApp.swift:58` |
| `-vtab ma\|naplo\|edzes\|test` | select tab | `VilagosShell.swift:200` |
| `-previewScore terheles\|regeneracio\|alvas` | push score page on current tab | `:201` |
| `-previewLayer chat` | push chat | `:202` |
| `-previewAHeted page\|reward\|empty\|offline\|card\|naplo` | A heted page / entry points (also creates `aHeted` store) | `:204-208`, `RootView.swift:217` |
| `-previewTestadatok page\|wizard\|het\|macard\|empty\|nudge` | Testadatok layer / Ma card | `:210-217` |
| `-previewRoom alvas\|suly\|etel\|sport` (+`-previewRoomSub`) | push room | `:218-221` |
| `-previewOpen capture\|account\|meal\|drink\|barcode\|mealText\|megvolt\|naploDay\|penzCapture\|water\|supplements\|sport\|weight\|sleep\|journal\|checkin\|checkinDone\|este\|esteDone\|review\|reminderNew` | open that presentation from ShellView | `ShellView.swift:305-323` |
| `-previewOpen chatAnswer\|chatAsk\|chatQueued\|chatEmpty\|chatStream\|chatBroken\|chatLearn\|chatDrawer\|chatSettings\|chatCards` | chat states (use with `-previewLayer chat`) | §7 |
| `-maScroll top\|scene\|heted\|mid\|bottom\|szakertok\|szokasok\|rutin` | scroll Ma to an `.id` after 0.9 s | `MaPage.swift:76-83` |
| `-maCalendar YES` | open Ma calendar sheet | `MaPage.swift:126-129` |
| `-holdLoading YES` | Ma/Kaja/Testadatok stay in skeleton | `Boop/ReviewSwitch.swift:5-10`; Ma: `MaPage.swift:54-55` |
| `-previewVitals none\|calibrating\|off` | Health slide/vitals states | `Boop/Ma/PreviewVitalsReader.swift:10,32` |
| `-previewEvadState full\|maintain\|empty\|offline\|error` / `-evadState` | Rutin scene data | `Boop/Evad/EvadPreview.swift:12,26` |
| `-szokasokPreview empty\|complete` (default running) · `-szokasokEnabled YES\|NO` · `-rutinEnabled YES\|NO` | feature switches/fixtures | `SzokasokPreview.swift:5-9`, `SzokasokFeature.swift`, `RutinHub.swift:7-13` |
| `-szakertokPage YES` / `-szakertokToday YES` | open Szakértők page / today sheet | `SzakertokRow.swift:38-39` |
| `-previewMealMoment ot\|ketto\|foto` | meal result sheet at 1.5 s | `ShellView.swift:165` |
| `-previewScroll N` | `nkInitialScrollY` (only NK-based pages honour it [inferred]) | `ShellView.swift:328` |
| `-appearance light\|dark\|system` (stores choice) · `-boop.appearance light` (raw default) | look | `BoopApp.swift:14-15`, `VKAppearance.swift:12` |
| `-previewOffline YES`, `-previewEmpty YES`, `-previewLearning YES`, `-previewPhase`, `-previewEvening`, `-previewRecovery`, `-previewCapacity` | brief variants | README rows (mostly drive the old Nap path; effect on the VK Ma [unverified]) |
| `previewTudas / previewRutin / previewKit / previewNapiMozgas / previewEvesTerv / previewKapacitas / previewKereso / previewMezo / previewEgyedi / previewBlokk` | **replace the whole shell** by a fixture root | `RootView.swift:53-76` |

---

## 2. Bottom bar & chat accessory

All in `Boop/Shell/VilagosShell.swift`.

### 2.1 Structure
- `ZStack(alignment:.bottom)`: `VK.ground` (`:42`) + `TabView(selection: shellSelection)` (`:43`).
- `TabView` content: `ForEach(VKTab.allCases)` → `Tab(t.title, systemImage: t.symbol, value: ShellTab.tab(t))` (`:44-57`). `VKTab` = `ma, naplo, edzes, test` with symbols `sun.max.fill / book.closed.fill / figure.run / heart.fill` (`BoopKit/.../VKChrome.swift:4-13`).
- Each tab = its own `NavigationStack(path: path(t))` (`:46`, state `paths: [VKTab:[ShellPage]]` `:18`). Root content gets `.overlay(alignment:.bottom){ BarFloor() }` `:48` and `.toolbar(.hidden,for:.navigationBar)` `:49`. `.navigationDestination(for: ShellPage.self)` renders `shellPage(p).tint(nil).vkZoomPage(p).vkPage()` (`:50-52`). `.vkZoomScope(zoom)` on the stack (`:55`).
- **"+" tab**: `Tab("Rögzítés", systemImage:"plus", value: ShellTab.plus, role: plusRole){ Color.clear }` (`:60`); role `.prominent` on iOS 27, `.search` on iOS 26 (`:77-79`). Selecting it never switches: the binding's `set` calls `openCapture()` and `get` always returns the current `.tab(tab)` (`:27-34`).
- `.tabBarMinimizeBehavior(.onScrollDown)` (`:62`) — pure system behaviour.
- `.askBoopAccessory(shown: (paths[tab] ?? []).isEmpty) { open(.chat) }` (`:63`; helper `:242-248`): iOS 26.1+: `tabViewBottomAccessory(isEnabled: shown){ AskBoopAccessory }`; older: always on.
- `.tint(VK.ink)` `:64`.
- `BarFloor` (`:281-294`): 150 pt ground gradient (0 → .85 → .97) + blurred green→amber ellipse (`VK.regen2` .22 / `VK.terheles2` .18), `.ignoresSafeArea(.bottom)`, no hit testing, hidden from VoiceOver.
- Every tab page reserves room under content: Ma/Napló use `.padding(.bottom,170)` ("room for the Boop bar and the tab bar", `MaPage.swift:73`, `NaploPage.swift:55`).

### 2.2 `AskBoopAccessory` (`:253-277`)
- One `Button(action: onAsk)`; label HStack: `VKBoopDot(size: inline ? 22 : 26)` · `Text("Kérdezd Boopot")` (`.body`, `VK.ink2`, 1 line, minScale .8) · `Spacer` · **mic glyph `Image(systemName:"mic")` only when `placement != .inline`** (`VK.ink3`).
- `@Environment(\.tabViewBottomAccessoryPlacement)` decides expanded (full-width row above bar) vs `.inline` (middle of the folded bar row).
- **Tap anywhere (including the mic glyph) = `open(.chat)`** → push chat on the visible tab. The mic glyph is decorative: it does not start recording [read: no separate action]. Actual recording is the chat composer's mic (§7).
- A11y: label "Kérdezd Boopot", hint "Megnyitja a beszélgetést Booppal"; `.dynamicTypeSize(...xxLarge)`.

### 2.3 Scroll collapse / restore (states + transitions)
| State | Trigger | Result |
|---|---|---|
| Expanded: tab bar (4 tabs + separate "+" circle) with accessory row above | default; scroll up; tap the folded tab icon | system |
| Folded: one row = current tab icon · inline accessory ("Kérdezd Boopot" + dot) · "+" circle (stays) | scroll **down** on any tab's primary vertical `ScrollView` | system (`:5-8` doc comment) |
| Hidden bar + accessory disabled | a page pushed through `paths` on the visible tab (`vkPage()` sets `.toolbarVisibility(.hidden,for:.tabBar)` `VKTransition.swift:39-45`; accessory `isEnabled:false` via `shown`) | restored on pop; the `isEnabled` switch was added because an enabled accessory stayed as a lone row and did not return after pop (`:239-241`, mezo-r36n9.367) |

No app code drives collapse/restore; the only app inputs are (a) a vertical `ScrollView` being the tab root's scroll container, (b) `shown`/`isEnabled`, (c) `.toolbarVisibility(.hidden, for:.tabBar)` on pushed pages. **A custom scroll container, `List` inside a custom container, or paging scroll as the root may not fold the bar [inferred].**
**Trap [inferred]:** pages pushed with `.navigationDestination(isPresented:)` inside tab pages (Ma: Szokások room `MaPage.swift:100`, Rutin page `:105`; Szakértők page `SzakertokRow.swift:30`) are **not** in `paths`, so `shown` stays true while they are on screen — the accessory-gone fix covers only `ShellPage` pushes.

### 2.4 Floating "+" on rooms
`shellPage(.room)` adds `.environment(\.nkFloatingPlus,true)` and `.overlay(alignment:.bottom){ VKFloatingPlus(raised:true){ openCapture() } }` (`:104-107`); `VKFloatingPlus` = 58 pt glass circle bottom-right, `raised` → 78 pt bottom padding (`BoopKit/.../VKSheet.swift:300-322`). Score pages, chat, Testadatok and A heted have **no** floating plus (the tab-bar "+" is hidden there since the bar is hidden) [inferred].

### 2.5 Capture panel is an overlay, not a sheet
`ShellView.swift:140-148`: `if capturing { CapturePanel(...) }` as `.overlay` on `VilagosShell` (covers the tab bar too); transition `.opacity` (Reduce Motion) else `.opacity + .scale(0.85, anchor:.bottomTrailing)`; animation spring(.32,.86) or easeInOut .2. Panel: dim `Color.black.opacity(.45)` tap-to-close, `CaptureSheet` bottom padding 92, `.isModal`, `.escape` action (`CaptureSheet.swift:211-227`).

---

## 3. Navigation model & destinations

### 3.1 Types
- `VKTab` (4 tabs) — `VKChrome.swift`. `ShellTab` = `.tab(VKTab) | .plus` (`VilagosShell.swift:236`).
- `ShellPage: Hashable` = `.room(RoomEntry) | .score(ScoreKind) | .chat | .testadatok(TDLayerStart) | .aHeted` (`:227-233`); also the zoom id for card→page.
- `ShellPlace` = `.tab(VKTab) | .room(RoomEntry, over: VKTab?) | .chat | .score(ScoreKind)` (`Boop/Shell/HiddenAreas.swift:60-66`).
- `BoopDestination` = `.home | .nap(NapTab) | .room(RoomEntry) | .chat` (`Boop/Shell/BoopDestination.swift:14-19`); `RoomEntry{hue, tab?, sub?}` `:5-10`.
- `shellPlace(for:)` is the single router for *external* requests; hidden areas answer nil (`HiddenAreas.swift:70-83`): `.home/.nap(.ma)`→Ma tab; `.nap(.napok)`→Napló tab; `.chat`→chat; room `.mozgas`→Edzés tab; `.alvas/.suly`→`.room(e, over:.test)`; any other room → `.room(e, over:nil)`.
- Hidden: `penz, level, evad, energia(pulzus), formaRoom, kapacitas, emlekeztetok` (`HiddenAreas.swift:8-15`); `menu` is un-hidden. Hidden areas cannot be opened by a destination or a "+" pick.

### 3.2 Shell functions (`VilagosShell.swift`)
| Func | Behaviour |
|---|---|
| `select(t)` `:157` | sets `@SceneStorage("vtab")`; **does not touch paths** |
| `open(place)` `:167` | `.tab` → `paths=[:]` (closes every open page) + select; `.room(e,over)` → select(over) if set, push on `over ?? tab`; `.score` / `.chat` → push on visible tab |
| `push(p, on:)` `:181` | append to the tab's stack; same page twice in a row is ignored |
| `pop()` `:190` | removes last of the **visible** tab's stack |
| `route(d)` `:162` | `shellPlace(for:)` then `open` — used by `router.destination` (onAppear `:67`, onChange `:68`) |
| `openScreen(name)` `:140` | chat-card routing, closed list: `ma, naplo, edzes, test` (→ `.tab`, clears all stacks), `etel` (room fuel), `lista` (fuel sub `list`), `menu` (fuel sub `menu`), `alvas`, `suly` (rooms pushed on **current** tab), `testadatok` (`.page`), `a_heted`; default no-op |
| `router.workoutAsked` `:71` | → `open(.tab(.edzes))` |

### 3.3 Destination table
Flags: ShellView = `Boop/Shell/ShellView.swift`; VS = `VilagosShell.swift`.

| Destination | How presented | From where | Anchor |
|---|---|---|---|
| Score page (Terhelés/Regeneráció/Alvás) | push `ShellPage.score` (zoom from ring) | Ma rings (`onScore`); DEBUG `-previewScore` | `MaPage.swift:146`, VS:114 |
| Chat (`BoopTabView`) | push `ShellPage.chat` | accessory; Ma Boop scene; score page reading card; "Boop a tegnapodról" sheet `onAsk`; `-previewLayer chat` | VS:63,85,115,116 |
| Room Kaja/Étel (`KajaRoot`) | push `.room(fuel)` (+floating +) | Ma Kaja slide; Szokások `SzLogTarget.breakfast`; chat `etel/lista/menu` | `MaNapCarousel.swift:29`, VS:128 |
| Room Alvás / Súly (`NapView(initialRoom:)`) | push `.room` (+floating +). From Ma `onRoom` → pushed on **Ma** tab (not Test); from `route()`/Test tab → over Test | Szokások `.sleep/.weight`; Test tab `onSleep/onWeight`; chat | VS:84,95-96,133-137 |
| Room Mozgás (workout) | from `route(.room(.mozgas))` → **Edzés tab**; from Ma `onRoom(SzLogTarget.workout.room)` → pushed as a room page on **Ma** [read: `onRoom` → `open(.room(_, over:nil))`, bypasses `shellPlace`] | Szokások `onOpenLog`; "+" Edzés indítása; `workoutAsked` | VS:84,172, `SzokasokKit.swift:19-25` |
| A heted page | push `.aHeted` | Ma `AHetedMaScene` (`onHeted`); Napló row | VS:85,108 |
| Testadatok (`.het` / `.page` / `.wizard`) | push `.testadatok(start)` | Ma Heti-tanulás scene (`.het`); A heted `onHeti`; Test tab (`.page`) | VS:85,97,112 |
| Szokások room | `.navigationDestination(isPresented: $szokasokRoom)` **inside MaPage** (not in `paths`) | Ma Szokások card head; chain-reminder notification (`RitmusRouter.szokasokChain`, taken in `.onChange … initial:true`) | `MaPage.swift:95-101` |
| Habit wizard `SzokasVarazslo` | `.fullScreenCover(item:$szokasWizard)` in MaPage | Szokások card empty state / `onOpenWizard`; Szakértők „Megtartom" (own cover in sheet) | `MaPage.swift:92-94` |
| Rutin page `RutinPage` | `.navigationDestination(isPresented:$rutinPage)` in MaPage, `.vkZoomPage(rutinZoom)` | Rutin card (planned/active) or Rutin scene | `MaPage.swift:105` |
| Rutin wizard cover | `.fullScreenCover(item:$rutinLaunch)` in MaPage | Rutin card none/halfDone/ended | `MaPage.swift:104` |
| Szakértők page | `.navigationDestination(isPresented:$pageOpen)` in `SzakertokRow` | card chip | `SzakertokRow.swift:30-32` |
| Szakértők „Ma a szakértőktől" | `.sheet` in `SzakertokRow` (`vkSheetStyle([.large])`) | lead headline / „+N további ma" | `:33-37` |
| Account sheet | `.sheet(isPresented:$account)` on ShellView, `.vkSheetStyle()` | Ma avatar button (`\.openAccount`); `-previewOpen account` | ShellView:203 |
| Capture panel | overlay layer (§2.5) | "+" tab, floating plus, chat composer `openCapture` | ShellView:140 |
| Meal composer | `.sheet(item:$meal)` large, `EtelGround` background | "+" meal chips, `openMeal`, `openPick(.meal)` | ShellView:174-183 |
| Quick-log sheets (6) | `.sheet(item:$quick)` `vkSheetStyle([.large])` | "+" doors | ShellView:189, :100-116 |
| Cash expense | `.sheet` `PenzCaptureSheet` | "+" Kiadás (hidden) | ShellView:184 |
| Check-in / Este covers | `.fullScreenCover(item: router.cover)` | "+" Check-in, notifications, Szakértők „check-in", Napló `openPick(.cover)` | ShellView:208-224 |
| Emlékeztetők page / new reminder | fullScreenCover / sheet | hidden area → never opens | ShellView:226-237 |
| Weekly review | fullScreenCover (own NavigationStack) | hidden (`evad`) → never opens | ShellView:239-252 |
| Ma calendar | `.sheet($calendarOpen)` `VKCalendarSheet` in MaPage, `.vkSheetStyle()` | calendar button | `MaPage.swift:119-125` |
| „Boop a tegnapodról" | `.sheet(item:$yesterdayOpen)` `NapErtekelesSheet`, large | Boop-scene row | `MaPage.swift:112-117` |
| Health connect | `.connectCover(link, isPresented:$connecting)` fullScreenCover | empty card „Összekötöm" | `MaPage.swift:110`, `Connect/ConnectCard.swift:52` |
| Score info | `.sheet` `ScoreInfoSheet` in `ScoreDetailPage` | ⓘ round button | `ScoreDetailPage.swift:74-77` |

**Presentation sequencing (must be preserved):** ShellView serialises sheets/covers — a pick from the panel runs immediately (`handle(…, afterSheet:false)`); a router cover asked while `capturing||account` closes those and opens afterwards (`ShellView.swift:256-291`, `openCoverAfterSheet` on dismiss `:88-97`). `covered` (`:130-133`) feeds `router.shellCovered` so the workout player waits.

### 3.4 State persistence
- `@SceneStorage("vtab")` = current tab (`VS:15`). `@SceneStorage("tab")` = legacy key, read once on `onAppear` → `homeDestination(restored:)` (`naplo`→Napok tab, `boop`→chat, `terv`→hidden evad → ignored), then cleared (`ShellView.swift:21,292-296`).
- `paths` is `@State` (not persisted). Room-internal tabs have their own SceneStorage (`edzes.tab`, `etel.tab`, `sport.tab`, `suly.tab`, `penz.tab`, `level.tab`).
- All tab roots stay mounted (TabView), so per-tab `@State` (Ma `pastDay`, Napló `selected`, Test `pastDay`, Edzés `fulDay`) survives tab switches but not `open(.tab)` rebuilds? **`open(.tab)` only clears `paths`; tab roots are not rebuilt** [inferred].

---

## 4. Header / date handling per tab

**There is no shared selected day.** Each tab owns its own `@State`; the only cross-tab "now" is `BoopClock.now()` / `ritmus.clock`. Calendar sheet = `VKCalendarSheet(selected:hue:marks:latest:onPick:)` (`VKCalendar.swift:24-45`): Monday-first, hu_HU, month chevrons, „Ma" jump, `latest` dims/blocks later days, `marks` = `yyyy-MM-dd` dot set.

| Tab | Head (top→bottom) | Account button | Selected day state | Past-day support | Anchor |
|---|---|---|---|---|---|
| **Ma** | `VKHeroPanel(tone: brief==nil ? .nodata : .ma)` containing: `VKCalendarButton` (left) · date `maHeadDate` (title3 semibold, e.g. "Dec. 7., Hétfő") · [past only: „Vissza a mai napra" glass capsule] · **avatar `person.crop.circle` glass button (right, label „Fiók")** → three dial rings. **No week strip.** | yes (only tab with it) | `pastDay: Date?` (nil = today), `pastBrief`, `pastFailed` | **yes**, any past day via calendar (`latest: Date()`, no marks, hue `.terheles`); picking today → nil | `MaPage.swift:141-208` |
| **Napló** | `VKHeroPanel(.naplo)`: `VKCalendarButton` · "Napló" (title2 bold) + date line `EdzesFulBuild.dateLine` · `NaploWeekStrip` (week arrows/swipe `onWeek`) | no | `selected: String?` (yyyy-MM-dd) + `pastBrief` | yes; calendar hue `.terheles`; strip marks = days with ledger entries | `NaploPage.swift:24,170-203,90` |
| **Edzés** | `NapView(initialRoom:.mozgas)` with `edzesVilagos=true` → `EdzesFulView` head with `VKCalendarButton`; week strip | no [unverified] | `fulDay: String?` (nil = today) in `EdzesRoom` | yes | `EdzesRoom.swift:123,511,541,567`, `EdzesFul/EdzesFulView.swift:95` |
| **Test** | `VKHeroPanel(tone: state.hero.tone)`: `VKCalendarButton` · "Test" + date line · `NaploWeekStrip(hue:.regeneracio)` (marks = weigh-ins) | no | `pastDay: String?` + `pastBrief` | yes; calendar hue `.regeneracio` | `TestPage.swift:7-60,74,170-196` |
| Kaja page (pushed) | `.vkPageBar(onBack:){ VKCalendarButton }`, own `store.date` | – | `KajaStore.date` | yes (`hue:.kaja`) | `KajaPage.swift:176,511` |

Pushed pages use `VKPageHead(title,line:)` + `.vkPageBar(onBack:trailing:)` (`BoopKit/.../VKPage.swift:55-84`): 44 pt round glass back button (label „Vissza") top-left, optional trailing round button; system nav bar hidden.

---

## 5. Ma inventory (top to bottom as rendered)

Page = `MaPage` (`Boop/Ma/MaPage.swift`), root `ScrollViewReader{ ScrollView{ VStack(spacing: VK.gap=14){ hero; VStack(spacing:14){ placeholder; ForEach(sections); emptyCard } .padding(.horizontal,16) } .padding(.bottom,170) } }`, `.scrollIndicators(.hidden)`, bg `VK.ground`. Pull-to-refresh: **none** (no `.refreshable` on Ma). Refresh points: `.task`s on appear, and `scenePhase == .active` re-loads vitals, food, testadatok card, aHeted, szakertok, szokasok, yesterday's review (`:86-91,108-109`).

### 5.0 Page-level state flags
- `brief`: `ReviewSwitch.holdLoading ? nil : (pastDay == nil ? morning?.brief : pastBrief)` (`:55`).
- `waiting` = `brief == nil && (holdLoading || morning.loading || (pastDay != nil && !pastFailed))` (`:54`).
- `sections` = `maSections(isToday:hasBrief:hasTanulasCard:rutin:hasProblem:hasSzakertok:hasSzokasok:)` (`:218-223`, impl `Boop/Ma/MaSections.swift:10-23`). Order is fixed: `problem, boop, tanulas, napCarousel, szokasok, rutinCard|rutinScene, szakertok, timeline`. (`MaSection` enum case order is not the render order.)
- Animations: `.animation(nil if reduceMotion else .smooth, value: testadatok?.card)`, `VKMotion.reveal` on `waiting` (`:106-107`).

### 5.1 Hero (always rendered)
| Element | Data (+format) | Source | Computed how | Interactions | Conditional | States | Past day | AI? | DEBUG |
|---|---|---|---|---|---|---|---|---|---|
| Hero panel bg | mesh tone | `VKHeroPanel(tone: brief==nil ? .nodata : .ma)` | – | – | – | grey `.nodata` when no brief | same | no | – |
| Calendar button (top-left) | glyph `calendar`, label „Naptár" | `VKCalendarButton` | – | tap → `calendarOpen=true` sheet | always | – | opens on `pastDay ?? Date()` | no | `-maCalendar YES` |
| Date title | "Dec. 7., Hétfő" (`maHeadDate`: `MMM d., EEEE` hu_HU, each word capitalised); A11y „Ma, dec. 7., hétfő" or the past date | `pastDay ?? Date()` | `MaPage.swift:393-403` | – | always | – | shows picked day | no | – |
| „Vissza a mai napra" | capsule button | – | – | tap → `pick(nil)` | only `pastDay != nil` | – | yes | no | – |
| Avatar (top-right) | `person.crop.circle`, label „Fiók" | – | – | tap → `\.openAccount` → Account sheet | always | – | – | no | `-previewOpen account` |
| Three dial rings (Terhelés, Regeneráció, Alvás) | `VKDialRing` size 100: value % (nil = no data), name, caption (2 lines) | `dailyScores(brief)` → `[ScoreRing]` (`BoopCore/Scores/DailyScores.swift:42`) | Terhelés: `brief.terheles` score, band `targetMin…targetMax` → caption „Mai cél lo–hi %" / „Ma még nincs cél"; Regeneráció: `brief.metric(.forma).score`, caption `Becslés` if `brief.regeneracio.state == .estimate` else server caption/headline; Alvás: `brief.metric(.alvas).score`, caption `sleepDuration(day.sleep.totalMin)`; no data → „Nincs mai adat". Over 100 % (`ring.over`) → bright bar. Terhelés band lights the rim | tap → `onScore(kind)` push score page (zoom source `ShellPage.score(kind)`); hint „Megnyitja a … részleteit" | always 3 | `waiting` → caption replaced by `VKBone(62)` shimmer, A11y „…, töltöm"; no brief → `.nodata` dial state, „Nincs mai adat" | **buttons `.disabled(pastDay != nil)`** (rings still render the past brief) | no (server-computed scores) | `-holdLoading`, `-previewScore` |

### 5.2 Body, in render order
| # | Element | Data shown | Source (type.property) | Computed how | Interactions | Visible when | States | Past day | AI? | DEBUG |
|---|---|---|---|---|---|---|---|---|---|---|
| a | **Skeleton** `MaPlaceholderCards` | bones: Boop-scene shape + 2 skeleton cards | – | `VKSkeleton` waits 200 ms, shimmer | – | `waiting` (`:63`) | Reduce Motion: bones still | shown while past brief loads | no | `-holdLoading YES` |
| b | **Problem card** `problemCard` | wifi.exclamationmark + note + „Újra" | `MorningStore.problem` (`.offline/.server/.limit/.noSession`) | note: brief present → „Nem frissült — nincs net." / „Nem frissült."; no brief → „Nincs net — amint visszajön, betöltöm a napot." / „Most nem érem el Boopot."; past: `pastFailed` → „Ezt a napot most nem érem el." (`:293-299`) | „Újra" → past: `pick(day)` else `morning.load(date: Date())` | `hasProblem` | – | yes (past failure) | no | `-previewOffline YES` |
| c | **Boop scene** `MaBoopScene` (`MaScenes.swift:9-94`) | BOOP label, „ma HH:mm" / time; headline serif largeTitle (`maiCopy(brief,.forma).headline`, fallback „Boop üzenete"); body text (`brief.brief.map(\.text).joined(" ")`, ≤5 lines, fallback „Még gyűjtöm a mai képet."); „Beszéljük meg →" pill; `VKBoopFace(64)` | `Brief.brief:[Line]`, `Brief.generatedAt` (`maClock`), `Brief.metrics` | – | tap scene → `onChat` (push chat); optional row „Boop a tegnapodról" (title + `DayReview.preview` 2 lines + chevron) → `yesterdayOpen = review` sheet | `hasBrief`; row only if `pastDay==nil` && `dayReviews.review(for: dayReviews.yesterday) != nil` (`:288-291`) | full-bleed (`padding(-16)`), `.id("scene")`; A11y label „Boop üzenete: …" | time shows `time` without „ma"; no row | **YES — Boop's AI text** (daily brief) and the day review text | `-maScroll scene` |
| d | **Heti tanulás / A heted** (slot `.tanulas`) | A) `AHetedMaScene` (`AHeted/AHetedEntry.swift:32-110`): eyebrow „A heted" + range, memoir title (30 pt bold, fallback „Átnézzük a hetedet"), `VKDialRing` done/steps, „N gyors kérdés vár" or „Elolvasod két perc alatt", waiting line „3 minta · 5 dolog rólad · kb. 2 perc", streak chip, button „Kezdjük"/„Folytatom". B) `MaTanulasScene` (`MaScenes.swift:216-264`): chip „HETI TANULÁS" + week range, signed kcal step (54 pt), headline, „old → new kcal", 7 day dots H K Sz Cs P Sz V lit to `usableDays`, optional „suspicious" line, buttons „Megnézem" / „Rendben" | A: `AHetedStore` (`cardOpen`, `current`, `steps`, `done`, `streak`, `range`); B: `TestadatokStore.card: TDWeeklyCard` | A: `cardOpen = !isDone && current.hasContent`; B helpers `tdSigned, tdCardHeadline, tdKcal, tdSuspiciousLine, tdWeekRange` | A: tap → `onHeted` push `.aHeted` (zoom `ShellPage.aHeted`). B: „Megnézem"/card → `onHeti` push `.testadatok(.het)` (zoom); „Rendben" → `testadatok.dismissCard()` (hides card) | `isToday && (testadatok.card != nil || aHeted.cardOpen)`; A wins over B (`:250-258`) | transition opacity+scale .96 (opacity only on Reduce Motion) | **hidden on past days** | A: AI memoir/asks; B: model-estimated kcal explanation | `-previewAHeted card`, `-previewTestadatok macard`, `-maScroll heted` |
| e | **„A mai napod" carousel** `MaNapCarousel` (`MaNapCarousel.swift:6-35`) | `VKSectionTitle("A mai napod")` + `VKSceneCarousel(items: slides, height: 300)` with page dots; slides: today = Kaja, Sport, Egészség; past = Kaja, Sport only | `Brief.day`, `KajaDay.score`, `VitalsStore` | – | see slides | `hasBrief`, `.id("mid")` | at accessibility sizes carousel folds to a vertical stack (`VKScene.swift:25`) | slides reduced; `kajaPoints`/`vitals` = nil | no | `-maScroll mid` |
| e1 | Kaja slide `MaKajaSlide` | label „KAJA", pill „N pont" (if `KajaDay.score`), kcal eaten big (`maThousands(day.kcalSoFar)`) „/ target kcal", 3 macro chips (protein/carbs/fat g) + `MaMacroBar` | `brief.day.{kcalSoFar,kcalTarget,proteinG,proteinTarget,carbsG,fatG}`; `MaPage.kaja = food.kajaDay(on:Date(), week:false)` (`:132-137`) | bar fractions: protein/target; carbs vs `kcalTarget*0.5/4`; fat vs `kcalTarget*0.3/9` | tap → `onKaja` → `onRoom(RoomEntry(.fuel))` push Kaja room (zoom `ShellPage.room(fuel)`) | slide always | no skeleton of its own | no points | no | – |
| e2 | Sport slide `MaSportSlide` | label „SPORT", time pill; title (session title or `SportKind(wire:).name`, fallback „Ma pihenőnap"); detail „N gyakorlat · kb. M perc"; „Kész ✓" (green) if done else „Indítás" pill (today only, if item exists); steps „N lépés" + `VKTickBar` (steps/stepsGoal, 22 ticks) | `brief.day.session`, `.sport.first`, `.steps`, `.stepsGoal` | prefers gym `session` over first `sport`; minutes: done ? `doneMinutes ?? minutes` : `minutes` | tap → `onSport` → `onTab(.edzes)` (select Edzés tab) | always | – | „Indítás" hidden (`today:false`) | no | – |
| e3 | Egészség slide `MaHealthSlide` | label „EGÉSZSÉG"; `VKDialRing` normal/checked „n/m" (word „normál"); headline (`bodySummaryText.headline`) + sub (`maHealthSub`: „N mért érték, mind a szokásos sávodban" / „n / m érték a szokásos sávodban") | `VitalsStore.today/readings/loaded/unavailable`, `SulyStore.snapshot`, `MorningStore.brief`; `bodyInputs(...)` → `maHealthSummary(inputs, load: testLoad(vitals))` (`Boop/Test/TestData.swift:17,93-108`) | gap states: loading „Betöltöm…"/„Az Egészség adataidat olvasom."; unavailable „Nem látom az Egészség adataidat"; noMeasurement „Az éjszakáról még nincs mérés"; learning „Még tanulom a szokásodat" + „have/need nap — egy hét után látom, mi a szokásos." | tap → `onHealth` → `onTab(.test)`; **side effect:** `.task(id: suly != nil)` sleeps 2 s then `suly.load()` (`:251-255`) | today only | `waiting` → `VKSkeleton` bones | not present | no | `-previewVitals none\|calibrating\|off` |
| f | **Szokások card** `SzokasokMaCard` (`Szokasok/SzokasokMaCard.swift:7`) | MaChip „Szokások" (+ „nincs net" tag when `store.phase == .offline`); up to 2 chains: ring `SzRing(done/total)`, title, streak; lead chain's next habit row „Most jön" + title + anchor/source line + pill „Megvan" (tick) or „Rögzítem" (derived habit → log); or „perfect" row (celebration); or „Minden megvan, amit most tehetsz…"; `errorLine`; unfinished banner „Fejezd be a láncaid" + „Befejezem" | `HabitStore.chains / snapshot / phase / lancaidPending / lancaidRunning / lastTicked / errorLine / eveningLead` | `HabitChains.active(chains, now:, eveningFrom:)`, `HabitChains.next(in:after:)`; empty state when all chains empty: „Építsd fel a reggeli láncod · 3 pici lépés…" | head → `onOpenRoom` (Szokások room push); empty → `onOpenWizard` (cover); „Megvan" → `store.tick(key)`; „Rögzítem" → `onOpenLog(SzLogTarget)` → `onRoom(target.room)` (rooms Súly/Mozgás/Kaja/Alvás pushed on Ma); `.sensoryFeedback(.success)` when chain complete | `isToday && SzokasokFeature.enabled && szokasok.snapshot != nil` | – | hidden | rule-based (server catalog) | `-szokasokPreview empty\|complete`, `-szokasokEnabled`, `-maScroll szokasok` |
| g | **Rutin** (one of two) | card `RutinMaCard` (`Rutin/RutinHub.swift:98-170`): ring (week progress / step), eyebrow, title, line, chevron; states `.none` „Építsük fel a Rutinod", `.halfDone` „Folytasd (n / N)", `.planned` „Hamarosan indul…", `.active` (title from overview; line „edzésnapon X kcal · pihenőnapon Y kcal"), `.ended` „Jöhet a következő Rutin". OR scene `MaRutinScene` (`MaScenes.swift:100-176`) when `.active`: chips „Rutin" + „w. hét / N", serif title 34 pt, week road capsules, weight curve (trend kg, „cél x kg", `MaWeightSpark`), three figures (kcal edzésnapon, alvás time+bedtime, N× edzés a héten) | `RutinCardState.of(season:week:saved:today:)` (`BoopCore/Rutin/RutinCardState.swift`), `EvadStore.overview` (`head, pillars, weight`), `RutinHub.saved` | `maSections` picks `.rutinScene` if `.active` else `.rutinCard` | card: `.planned/.active` → `rutinPage=true` (zoom id `rutin-card`); else `rutinLaunch = rutin.startLaunch()` (wizard cover). Scene: tap → `rutinPage=true` (zoom `rutin-scene`) | `isToday && RutinFeature.enabled && rutin != nil` (`rutinState`, `:212-216`); scene additionally needs `evadStore.overview` | – | hidden | server-generated plan | `-rutinEnabled`, `-evadState`, `-maScroll rutin` |
| h | **Szakértők card** `SzakertokRow` → `SzakertokMaCard` (`Szakertok/SzakertokMaCard.swift:39`) | `MaPaintedCard` in the lead expert's mesh sky: chips „Szakértők" + expert name; lead card headline (serif 30) + label; graphic (experiment 14 day dots / prediction hit dots / council orbs); action buttons; „+N további ma"; error line | `SzakertokStore.today: SzakertokToday` (`cards`), `errorLine`, `rowAvailable`; digest `SzMaDigest(cards)` | lead = first open actionable (`tick, experimentResult, confirm, experimentOffer`) else news (`predictionResult, predictionNew, waiting, record`) | chip → Szakértők page (push); headline / „+N" → today sheet; tick → `store.tick(did:)`; check-in → `router.open(.checkin)`; forced `.environment(\.colorScheme,.dark)` | `isToday && szakertok.rowAvailable` (section) — row itself shows only `store.errorLine` text if `today == nil` | – | hidden | **AI experts** | `-szakertokPage`, `-szakertokToday` |
| i | **Idővonal** `MaTimeline` (`MaCards.swift:25-61`) | `VKSectionTitle("Idővonal")` + `VKGlassCard` of `VKTimelineItem` rows (time, title, detail, hue, icon, planned flag, meal macro chips kcal+protein, sleep score); empty „Ma még nem történt semmi." | `dayTimeline(brief)` → `[TimelineEntry]` (`BoopCore/Scores/DayTimeline.swift:18`) | sleep first, then check-ins, meals, workout, sports, bedtime sorted by `HH:mm`; entries without time dropped; sleep entry score = Alvás ring percent | non-interactive | `hasBrief`, `.id("bottom")` | – | works for past brief | no | `-maScroll bottom` |
| j | **Empty card** `emptyCard(napEmptyState(link))` | `napCopy(state)`: title, sentence, optional action | `HealthLink` sync/connection → `NapEmptyState` (`Nap/NapView.swift:203-218,309+`): notConnected „Még üres a napod / Összekötöm"; syncing „Olvasom az elmúlt 60 napot"; syncFailed/offline „Újra próbálom"; learning „Még ismerkedem a ritmusoddal"; noCalendar „Már csak a naptárad hiányzik" | action: `.notConnected` → `connecting=true` (cover); `.offline/.syncFailed` → `link.syncNow()` | `brief == nil && !waiting && pastDay == nil && problemNote == nil` | – | not for past | no | `-previewEmpty YES` |

**Not on the current VK Ma** (exist elsewhere in code; do not assume they are shown): reminders fold, capacity verdict, proposals/wall, plan card, A napod sheet, workout card, food-summary card, Pénz/Levél/Évad cards — those belong to the old `Nap/MaiView`/`Kezdolap` path (`Boop/Nap/…`), still compiled and used inside rooms. The `EtelStore` in MaPage (`:43,134`) is loaded but never read by the body [inferred — grep shows only `etel.loadDay`].

### 5.3 Score detail page (`ScoreDetailPage.swift`, pushed, Ma rings)
Pure presentation of `ScoreDetailContent(kind:brief:vitals:vitalsUnavailable:)` (`ScoreDetailContent.swift:6`), brief = `morning.brief` (today only). Elements: `VKPageHead(kind.title, "Ma · dec. 7.")`; `VKDialRing` 230 (+ `heroWord`, „Nincs mai adat"); `baseline` line; two `ScoreValueCard`s (HStack, VStack at accessibility sizes); optional `week` card; Regeneráció: `RegeneracioWarningCard` („Több jel egyszerre"), `RegeneracioSumCard` „Miből jött össze" (70 base + contributor points, `breakdown.usedSignals/possibleSignals`); `VKBoopMessageCard` reading (`onOpen: onChat`); `whyCard` „Miért nincs adat?" when ring empty; filtered `MaTimeline`; „Trendek" `VKTrendCard`s (30-day vital series + normal band; Alvás: deep sleep 7 day). Trailing ⓘ button → `ScoreInfoSheet` (static Hungarian copy per kind, `:164-196`). `.task { vitals.load() }`. Hue/tone per kind (`VKHue.terheles/.regeneracio/.alvas`).

### 5.4 Account sheet (`Shell/AccountSheet.swift`)
`VKSheetFrame(tone:.ma, eyebrow:"Fiók", title:"A fiókod")` → `TudasEntryRow` („Mit tud rólam Boop"), `AppearanceCard` (3 tiles Sötét/Világos/Rendszer szerint, `@AppStorage("boop.appearance")`, stacks at accessibility sizes, `.sensoryFeedback(.selection)`), `EnAccountSection` (initial avatar, `me.name`, `me.email`, „Kijelentkezés" → confirmationDialog „Kijelentkezel?" → `session.signOut()`).

---

## 6. "+" capture inventory

`CapturePanel` → `CaptureSheet(onPick:)` (`Boop/Capture/CaptureSheet.swift:63-228`). One glass card (radius 30), 4-column `LazyVGrid`, each tile = `VKGlyphDisc` 50 pt (3D art or SF Symbol) + name (caption semibold, 2 lines). A11y label for doors: „title · sub".

**Group „Étkezés"** (6 chips — `HiddenAreas.isHidden(.meal)` is `false`, so Recept and Kamra are visible despite stale comments, `HiddenAreas.swift:44`):
| Tile | Pick | Destination | Notes |
|---|---|---|---|
| Fotó | `.meal(.photo)` | `MealComposerSheet` (large sheet) at photo entrance | `mealStart` |
| Szöveg | `.meal(.text)` | composer, text entrance | free-text meal |
| Vonalkód | `.meal(.barcode)` | composer, scanner | |
| Recept | `.meal(.recipe)` | composer, recipe picker | |
| Kamra | `.meal(.pantry)` | composer, shelf picker | |
| Ital | `.meal(.drink)` | composer, drink mode | |
After save: `MealMomentModel` result sheet/toast + undo (`ShellView.swift:118-127,158-170`).

**Group „Gyors rögzítés"** (10 doors defined, 8 visible; sub-labels are A11y only):
| Tile (sub) | Pick | Destination | Visible |
|---|---|---|---|
| Víz (egy koppintás) | `.quick(.water)` | `WaterSheet`: 100/200/300/500/750 ml → `food.water(ml:)`; toast „Víz +N ml"; online-only | yes |
| Kiegészítők (bevettem) | `.quick(.supplements)` | `SupplementsSheet` (grouped list „N tétel") | yes |
| Edzés indítása (a mai terv szerint) | `.area(.mozgas)` | `router.go(.room(RoomEntry(.mozgas)))` → `shellPlace` → **Edzés tab**, stacks cleared | yes |
| Sport (röpi, futás, bármi) | `.quick(.sport)` | `SportLogSheet` (tonight's Watch workout prefilled, „Mikor?" row, `sportStore.noteLogged`) toast „<sport> · N perc rögzítve" | yes |
| Súly (mérés felvétele) | `.quick(.weight)` | `WeightSheet`: ruler, `VWhenRow` „Melyik nap" (Most/Tegnap/other, last 7 days) → `ritmus.captureWeight(kg:at:)` (outbox, works offline) | yes |
| Check-in (fél perc) | `.cover(.checkin)` | `fullScreenCover` `CheckinView` | yes |
| Napló (egy sor, bármikor) | `.quick(.journal)` | `JournalSheet` text + `VWhenRow` → `ritmus.captureJournal` | yes |
| Alvás (éjszaka kézzel) | `.quick(.sleep)` | `SleepLogSheet` bed/wake times + `VWhenRow` „Melyik reggel ébredtél" → `ritmus.captureSleep` (feeds `ritmus.sleepTick` → brief reload) | yes |
| Kiadás (készpénz) | `.penzExpense` | `PenzCaptureSheet` | **hidden** (penz) |
| Emlékeztető (bármire) | `.reminder` | Emlékeztetők page | **hidden** |

Entry points to the panel: "+" tab (`VS:31`), `VKFloatingPlus` on room pages (`VS:107`), chat composer `\.openCapture` (`BoopTabView.swift:69`), Kaja page (`KajaPage.swift:46`). `\.openPick(pick)` lets a page trigger a door directly (Napló uses it for check-in/este and sleep/weight logs; Test uses `.quick(.sleep/.weight)`).
Quick sheets close themselves with `onDone(toast?)` → ShellView `toast` (`ShellView.swift:100-116`).

---

## 7. Chat entry surface

- **Open:** `open(.chat)` → `push(.chat)` onto the visible tab's stack (`VS:176`); page: `BoopTabView(onBack: pop, onScreen: openScreen)` (`VS:116-117`), wrapped by `.vkZoomPage(.chat).vkPage()` (no zoom source exists for chat → plain push). Accessory disabled while it is open (`paths` non-empty).
- **Init:** `BoopTabView(onBack: (@MainActor @Sendable () -> Void)? = nil, onScreen: (String) -> Void = {_ in})` (`Boop/BoopChat/BoopTabView.swift:62-66`); `onBack == nil` → no back button (top bar `:299,316`); `onScreen` receives the server's screen names (§3.2 `openScreen`).
- **Environment it reads:** `RitmusEnvironment` (`chatStore: ChatStore2?`, `recorder`, `voiceInputAvailable`, `heardSpeech`, `online`), `RutinHub`, `EvadStore`, `LearningPauseStore` (top inset 128 vs 76 when learning paused, `:107-109`), `\.openCapture`, `scenePhase`. Store built by `RitmusEnvironment.attachChat2` (`Ritmus/RitmusEnvironment.swift:421`; live `:511`; preview `Ritmus/RitmusPreview.swift:51`).
- **On appear:** `chat?.openDaily()` (`:241-243`); on foreground `chat?.refresh()`; `.refreshable { chat.refresh() }` (`:150`).
- **Top bar:** back (if any) · „Beszélgetések" drawer (`line.3.horizontal`) · `VKBoopFace(28, thinking:)` + title/subtitle · „Új beszélgetést" (`square.and.pencil`, disabled while answering) (`:297-321`).
- **Voice/mic:** only in `ChatComposer` (`ChatComposer.swift:100-108`): `mic.fill` ↔ `stop.fill`, 35 % opacity when unavailable, disabled while transcribing/no recorder. Tap → `mic()` (`BoopTabView.swift:576-597`): start `recorder.start()` → second tap stops → `ritmus.heardSpeech(...)` → **fills `input`** (user sends manually); errors → toast (`MicCopy.line`), offline → `RitmusEnvironment.voiceOfflineHint`. Placeholder states „Hallgatlak…" / „Leírom…" / „Kérdezd Boopot…" (`ChatComposer.swift:127`). The shell accessory's mic glyph does **not** start recording.
- **Other chat chrome the entry carries:** composer „+" = attachments sheet (photo/camera/file) and the global capture (`openCapture`), answer-mode picker, suggested follow-ups, settings sheet, file/photo viewers, Rutin draft confirmation dialog, action cards that call `onScreen`.
- **DEBUG states:** `-previewLayer chat` (push) combined with `-previewOpen chatEmpty|chatAnswer|chatAsk|chatStream|chatBroken|chatLearn|chatDrawer|chatSettings|chatCards|chatQueued` (`BoopChat/ChatPreview.swift:5`, `Ritmus/RitmusPreview.swift:48-58`): `chatAnswer` = one answered question; `chatAsk` = asks at launch, answer after 8 s (waiting look; `Connect/PreviewTransport.swift:25-26`); `chatQueued` + `-previewOffline YES` = question waiting for the net; `-previewDetail chatAttach|chatFilePick|chatFileSent|chatPhotoPick|chatPhotoSent|chatPhotoView` (`BoopTabView.swift:250-275`). `-previewHome chat` belongs to the unreferenced ring home [inferred].

---

## 8. Reuse seams

### 8.1 Hostable views (init signatures, as in code)
| Ma section | View | Init (verbatim parameters) | Notes |
|---|---|---|---|
| Ma page itself | `MaPage` | `MaPage(onScore: (ScoreKind)->Void, onTab: (VKTab)->Void, onRoom: (RoomEntry)->Void, onChat: ()->Void, onHeti: ()->Void = {}, onHeted: ()->Void = {})` | owns presentations (calendar, yesterday, wizard covers, Rutin/Szokások pushes) — host it whole or copy those 6 presentation flags to the new page |
| Rings | `MaDialScore(ring: ScoreRing, size: CGFloat = 100, waiting: Bool = false)`; dial `VKDialRing(value:max:word:hue:band:state:size:endLabels:valueText:accessibilityName:over:followsTouch:)`; helpers `ScoreRing.dialState/.dialHue/.dialBand/.dialText` (`MaPage.swift:341-361`) | tap wiring done by caller |
| Boop message | `MaBoopScene(title:text:time:today:row:onRow:onOpen:)` (`row: VKBoopCardRow? = nil`) ; row model `VKBoopCardRow(title:subtitle:hint:)` | text derivation lives in `MaPage.boopScene` (`:273-285`) — copy it: `maiCopy(brief,.forma).headline`, `brief.brief.map(\.text).joined(" ")`, `maClock(brief.generatedAt)` |
| Heti tanulás | `MaTanulasScene(card: TDWeeklyCard, onOpen:, onDismiss:)`; `AHetedMaScene(store: AHetedStore, onOpen:)` (+ `@Environment(TestadatokStore.self)`) |
| Carousel | `MaNapCarousel(brief:kajaPoints:today:vitals:onKaja:onSport:onHealth:)`; slides are `private` (`MaKajaSlide/MaSportSlide/MaHealthSlide`) — to restyle, replicate their data code (above) |
| Szokások | `SzokasokMaCard(store: HabitStore, onOpenRoom:, onOpenWizard:, onOpenLog: (SzLogTarget)->Void, now:)` ; `SzokasokRoom(store:onOpenLog:)`; `SzWizardLaunch.new(store)`; `SzokasVarazslo(store:draft:onClose)` |
| Rutin | `RutinMaCard(state: RutinCardState, overview: EvadOverview?, tap:)`; `MaRutinScene(overview: EvadOverview, tap:)`; `RutinPage(hub:)`; `RutinWizardCover(launch:hub:)`; `RutinCardState.of(season:week:saved:today:)` |
| Szakértők | `SzakertokRow(store: SzakertokStore)` (self-contained: page push, today sheet, tasks); inner `SzakertokMaCard(cards:errorLine:onOpenPage:onOpenToday:onTick:onCheckin:)`, `SzMaDigest(cards)` (pure) |
| Timeline | `MaTimeline(entries: [TimelineEntry], brief: Brief?)`; `VKTimelineItem(time:title:detail:hue:symbol:art:planned:macros:score:)` |
| Skeleton | `MaPlaceholderCards()`; kit `VKSkeleton(label){…}`, `VKBone(width,height:radius:)`, `.vkShimmer()`, `VKSkeletonCard` |
| Empty / problem | `emptyCard`/`problemCard` are private to MaPage (copy; `napCopy(napEmptyState(link))` and `NapEmptyState` are free functions) |
| Card shells | `MaPaintedCard(art:artSize:glow:ground:content:)`, `MaChip(text:tint:)`, `.maPainted(hue,art:artSize:)` (`MaPaintedCard.swift`) |
| Calendar/date | `VKCalendarButton(action:)`, `VKCalendarSheet(selected:hue:marks:latest:onPick:)`, `VKWeekStrip(days:hue:onPick:)` + `VKWeekDay`, `maHeadDate/maDateLabel/maDayString/maClock/maShortDate` |
| Score page | `ScoreDetailPage(kind:onBack:onChat:)`; pure `ScoreDetailContent(kind:brief:vitals:vitalsUnavailable:)` |
| Capture | `CaptureSheet(onPick:)`, `CapturePanel(onPick:onClose:)`, `CaptureSheet.foodChips/.doors/.icon/.art/.hue` statics; environment closures `\.openCapture/\.openPick/\.openMeal` |
| Account | `AccountSheet(me:)`, `AppearanceCard()` |
| Chat | `BoopTabView(onBack:onScreen:)` |

### 8.2 Pure builders (call these, don't re-derive)
| Function / type | Module | Inputs → outputs |
|---|---|---|
| `dailyScores(_ brief: Brief?) -> [ScoreRing]` | BoopCore `Scores/DailyScores.swift:42` | brief → 3 rings (percent?, band?, caption, a11y) |
| `ScoreDetailContent.init(kind:brief:vitals:vitalsUnavailable:)` | Boop `Ma/ScoreDetailContent.swift` | whole score page model (values, week, breakdown, reading, whyNoData, timeline, trends) |
| `dayTimeline(_ brief) -> [TimelineEntry]` | BoopCore `Scores/DayTimeline.swift:18` | |
| `maSections(isToday:hasBrief:hasTanulasCard:rutin:hasProblem:hasSzakertok:hasSzokasok:) -> [MaSection]` | Boop `Ma/MaSections.swift` | the visibility/order rules — reuse as is |
| `maiCopy(_ brief, _ key) -> MaiCopy` | Boop `Nap/MaiView.swift:58` | headline/sentence/score per metric |
| `maHealthSummary(bodyInputs(vitals:suly:brief:today:), load: testLoad(vitals))`, `bodySummaryText`, `maHealthSub`, `testDay` | Boop `Test/TestData.swift`, BoopCore `Vitals/Body.swift:311` | Egészség slide |
| `RutinCardState.of(...)` | BoopCore | Rutin card state |
| `SzMaDigest(cards)` | Boop `Szakertok/SzakertokMaCard.swift:4` | Szakértők lead/experiment/record/more |
| `HabitChains.active/next`, `SzLogTarget.of(metric:)/.room` | Szokasok | |
| `napEmptyState(link)`, `napCopy(state)`, `napScreen(...)` | Boop `Nap/NapView.swift` | empty/loading/problem copy |
| `maThousands`, `maClock`, `maDayString`, `VitalKind.name/.unit/.format` | Ma | formatting |
| `shellPlace(for:)`, `HiddenAreas.isHidden(...)` | Shell | routing + hiding rules |
| Scores' `VKHue.terheles/.regeneracio/.alvas/.kaja`, `VKHeroTone` | kit | |

### 8.3 Stores — key published state and async actions
| Store (env) | Published (read) | Actions |
|---|---|---|
| `MorningStore` | `brief: Brief?`, `problem: MorningProblem?`, `loading: Bool`, `moving`, `conflictKept` | `load(date:)` (cache-first via `ServerCache` "brief", 24 h), `brief(for: "yyyy-MM-dd") async throws -> Brief` (**does not become the store's own** — this is the past-day API), `regenerate()`, `moveSession(to:)`, `undoMove()`, `keepConflict()` |
| `VitalsStore` | `readings:[VitalKind:VitalReading]`, `today`, `days`, `nights`, `vo2`, `unavailable`, `loaded` | `load(force:)`, `readings(on:)` |
| `SulyStore` | `snapshot` | `load()` |
| `TestadatokStore` | `card: TDWeeklyCard?`, `explanation`, `profile`, `season`, `offline`, `loading` | `loadCard()`, `loadExplanation()`, `dismissCard()` |
| `AHetedStore` | `cardOpen`, `current`, `reviewed`, `isDone`, `streak`, `range`, `steps(hasHeti:)`, `done(hasHeti:)` | `load(monday:force:)` |
| `DayReviewStore` | `reviews[date]`, `yesterday` | `load(date, force:)`, `review(for:)` |
| `HabitStore` | `chains`, `snapshot`, `phase`, `errorLine`, `lastTicked`, `lancaidPending/Running`, `eveningLead` | `refresh()`, `tick(key)`, `untick`, `applyLancaid`, `save(draft)` |
| `SzakertokStore` | `today`, `page`, `errorLine`, `rowAvailable`, `decisions` | `load(force:)`, `loadPage()`, `tick(did:)`, `answer(claimID:kind:)`, `measure`, `decide` |
| `EvadStore` | `overview: EvadOverview?` | `load()` |
| `RutinHub` | `saved: RutinDraft?` | `reload()`, `startLaunch()`, `modifyLaunch`, `chatLaunch`, `model` |
| `HealthLink` | `connected`, `sync.phase/totals` | `syncNow()`, `syncIfStale()` |
| `FoodClient` | – | `kajaDay(on:week:)` (Ma Kaja points), `water(ml:…)` |
| `RitmusEnvironment` | `chatStore`, `clock`, `calendar`, `day(of:)`, `today`, `mealDraftsTick`, `sleepTick`, `checkInTick`, `ledger` | `captureWeight/captureSleep/captureJournal`, `shellMealDone()` |
| `RitmusRouter.shared` | `cover`, `reminders`, `review`, `destination`, `szokasokChain`, `workoutAsked`, `shellCovered` | `open(cover)`, `go(destination)`, `openSzokasok`, `openWorkout` |

---

## 9. Kit helpers worth reusing (`BoopKit/Sources/BoopDesign/Vilagos/`)
- **Tokens** `VK.*` (all dark/light dynamic via `Color.vk(dark, light:)`): `ground, ink, ink2, ink3, fg, track, hairline, terheles(2), regen(2), alvas(2), better, worse, protein, carbs, fat, curveBase, onHue, shade(_), scrim(_), gap=14, cardRadius=24` (`VKTokens.swift`). `VKHue{strong,light,text}` presets `.terheles .regeneracio .alvas .kaja .neutral`.
- **Appearance:** `VKAppearance{dark,light,system}`, key `boop.appearance`, default dark; `.vkAppearanceRoot()` (root; polls `UIScreen` once a second while "system") and `.vkScheme()` (pin sheets/covers/pages; `\.vkScheme` env) (`VKAppearance.swift`). Every sheet must call `.vkScheme()` or `vkSheetStyle()`; forcing a scheme locally (Szakértők card) uses `.environment(\.colorScheme,.dark)`.
- **Dynamic Type:** no scaling helper. Pattern = cap with `.dynamicTypeSize(...DynamicTypeSize.xxLarge)` on chrome (accessory, round buttons, week strip) and `...accessibility2` on the Ma header; layout switch with `@Environment(\.dynamicTypeSize).isAccessibilitySize` (stack instead of HStack: `VKSceneCarousel`, `VKTimelineItem`, `AppearanceCard`, score value cards, `RegeneracioSumCard`); carousel height relaxes above `.large` (`VKScene.swift:36-39`). No `@ScaledMetric` in the kit.
- **Reduce Motion:** each component reads `\.accessibilityReduceMotion` itself (`VKPressStyle` no scale, `VKShimmer` still, `VKSceneCarousel` dots no animation, `VKZoomPage` falls back to plain push, ShellView panel fade-only, MaPage transitions).
- **Motion words** `VKMotion.press/change/reveal` (`VKPage.swift:9-16`).
- **Haptics:** only `.sensoryFeedback`: `VKPressStyle` light impact on press (`tick:` flag), `.selection` on appearance tiles/toggles/pickers, `.success` on toast and Szokások chain completion. No UIKit generators.
- **Loading:** `VKSkeleton(label){…}` (200 ms delay, `VKMotion.reveal`), `VKBone`, `.vkShimmer()`, `VKSkeletonCard` (`VKSkeleton.swift`). Rule: only for first load with nothing cached.
- **Page chrome:** `VKPageHead`, `.vkPageBar(onBack:trailing:)`, `VKRoundButton`, `.vkPage()`, `.vkZoomScope/.vkZoomSource(id,radius:)/.vkZoomPage(id)` (zoom radius clamped to half the shorter side; zoom source needs `\.vkZoom` namespace i.e. must be inside the tab's NavigationStack), `VKSwipeBack` guard.
- **Containers:** `VKCard(padding:)`, `VKGlass`, `VKGlassCard`, `VKTintCard`, `.vkTint(color,at:strength:)`, `VKHeroPanel(tone:)`, `VKSheetFrame(tone:eyebrow:title:closable:)`, `.vkSheetStyle(detents)`, `VKFloatingPlus`, `.vkToast`, `VKSectionTitle`, `VKDialRing`, `VKMacroChip`, `VKTickBar`, `VKGlossIcon/VKGlyphDisc`, `VKBoopFace/VKBoopDot`, `VKBoopMessageCard`, `VKSceneCarousel`, `.vkSceneFade()`.

---

## 10. Open questions / not verified
1. Whether `-preview shell` returns different briefs for past days (`morning.brief(for:)` goes through `PreviewTransport`) — not read.
2. Exact `.nodata`/empty look of the Test and Edzés tab headers (only Napló/Test head read; Edzés head by grep anchors only).
3. Whether the Ask-Boop accessory lingers when Ma's `navigationDestination(isPresented:)` pages (Szokások room, Rutin page, Szakértők page) are open — inferred from `shown` reading only `paths`; needs a simulator look.
4. Whether `open(.tab)` (e.g. chat card → „ma") resets tab-root `@State` (pastDay etc.) — roots are not rebuilt by code, inferred.
5. `EtelStore` in MaPage appears unused in rendering; confirm no hidden dependency (`ritmus.mealDraftsTick` → `loadFood` reloads `kaja` too).
6. Whether iOS 26 (vs 27) shows the same accessory inline placement when only the "+"-role tab exists — code supports both; behaviour on device not checked.
7. `-previewOffline/-previewEmpty/-previewLearning/-previewPhase/-previewEvening/-previewRecovery/-previewCapacity` README flags belong to the old Nap path; their effect on the VK Ma was not traced.
8. The static comment in `CaptureSheet.swift:113-114,124-126` says Recept/Kamra/Kiadás/Emlékeztető wait in hidden areas, but `HiddenAreas.isHidden(.meal)` is `false` → 6 chips show; only Kiadás and Emlékeztető are filtered. Treat the code, not the comment, as truth (re-verify on device).
