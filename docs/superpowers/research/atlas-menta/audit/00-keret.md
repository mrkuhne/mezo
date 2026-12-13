# 00 — The shared frame of Boop (audit for a new shell)

Read-only audit, worktree `vigilant-goldstine-323209`, 2026-12-13. Paths are relative to `ios/` unless they start with `docs/`.
Short names: `VS` = `Boop/Shell/VilagosShell.swift`, `SV` = `Boop/Shell/ShellView.swift`, `RV` = `Boop/RootView.swift`,
`VKD` = `BoopKit/Sources/BoopDesign/Vilagos/`. Hungarian words are the product's: Ma = today, Napló = journal, Edzés = training,
Test = body, Kaja = food, Fiók = account, Kinézet = look.

## 0. Headline findings

1. The whole frame is two files: `SV` (all presentations + environment actions) and `VS` (tabs + navigation). Everything else reaches them
   through **environment closures** (`openCapture`, `openAccount`, `openPick`, `openMeal`, `openDestination`) and the **singleton router**
   `RitmusRouter.shared`. A new shell keeps these contracts and swaps what draws the chrome.
2. Pages draw **their own header inside their scroll content** (calendar button, date, avatar) and the shell hides the system navigation bar
   (`VS:50`, `VKD/VKTransition.swift:42`). A new header is therefore either an overlay above `NavigationStack` or an edit of each of the 5 main pages.
3. The look is `VK.*` dynamic colours (dark+light in one token, `VKD/VKAppearance.swift:103`). A new look can add a parallel token enum and
   keep `VK` untouched; old pages keep resolving `VK` under the same `ColorScheme` (§2.7).
4. Fonts: Outfit and Manrope are bundled and registered but **almost unused**; the live app is system SF (Dynamic Type styles). Icons in the
   Világos layer are **SF Symbols** (plus the `kaja-*` 3D picture assets), not the custom `Glyph` family (§2.6).
5. `-previewHome` is **dead** in the current shell (only read by the unreferenced `Kezdolap/KezdolapView.swift:341`, which nothing instantiates).
   README still lists it. Use `-vtab`, `-previewRoom`, `-previewLayer`, `-previewScore`, `-previewOpen` (§1.3).
6. Voice: the chat can **not** be opened in listening mode today; `recording` is private `@State` in `BoopTabView` (§5.3).
7. Shell presentation order matters (sheet/cover choreography in `SV:64-95, 256-290`). Never present sheets from inside the tab tree (§9).

## 1. App start and environment wiring

### 1.1 `BoopApp` (`Boop/BoopApp.swift`)
- `@State session = Session()` (`:7`, BoopCore, `@Observable`), `@UIApplicationDelegateAdaptor(BoopAppDelegate.self)` (`:8`).
- `init()` (`:9-32`): `Lagy.registerFonts()` (`:10`), `ReminderPresenter.install()`, `KeyboardDismiss.install()` (tap outside text closes keyboard
  app-wide). DEBUG only: `-appearance light|dark|system` is copied into `UserDefaults[boop.appearance]` (`:15-17`); `-previewColdTap checkin|este|workout`
  and `-previewWarmTap YES` (`:19-30`).
- Scene body (`:34-44`): DEBUG `-previewTechnique <state>` shows `TechniquePreviewRoot` instead of `root`; otherwise `root`.
- `root` (`:47-61`): `RootView().environment(session).vkAppearanceRoot()` + `.onOpenURL { RitmusRouter.shared.openWorkout(route:) }` +
  `.task` which (DEBUG) runs `debugNotify()` (`-previewNotify checkin|este`), `WorkoutActivityController.debugPreview()` (`-previewLiveActivity`), then
  `-preview <name>` → `session.debugPreview(name); return` (no bootstrap), else `session.bootstrap()`.

### 1.2 `RootView` (`RV`)
Owns 25 optional `@State` stores/clients (`:9-45`), created in `updateLink(_:)` (`:156-273`) when `Session.state` has a user and **cleared on sign-out**
(`:168-174`). Types: `HealthLink`, `MorningStore`, `RitmusEnvironment`, `FoodClient`, `TrainClient`, `ServerCache`, `PenzStore`, `LevelStore`, `EvadStore`,
`SulyStore`, `TestadatokStore`, `RutinHub`, `DayReviewStore`, `TudasStore`, `AHetedStore`, `SzakertokStore`, `HabitStore`, `LearningPauseStore`,
`SportStore`, `VitalsStore`, `KapacitasClient`, `KapacitasStore`, plus `workoutFolder: URL?`, `session.planClient`.
Injection in `shell` (`:90-153`): `.environment(link/morning/ritmus/penz/level/evad/suly/testadatok/rutin/dayReviews/tudas/aHeted/szakertok/szokasok/
learningPause/sport/kapacitasStore/vitals)` (type-keyed, optional values) and keyed ones `\.foodClient`, `\.trainClient`, `\.planClient`, `\.serverCache`,
`\.workoutFolder`, `\.kapacitasClient`. `Session` and the user's look (`\.vkScheme`) come from `BoopApp`. A new shell **must stay under this `Group`**
so every page finds its stores; stores are `Optional` in the environment (a page must tolerate nil while signed out).
Background trigger views (invisible, `:128-152`): `SyncTriggers`, `ReminderTriggers`, `RitmusTriggers`, `SzokasReminderTriggers`, `WidgetTriggers`,
`PenzTriggers`, `KapacitasTriggers`, `PlanCardTriggers`, `WeeklyReviewTriggers`. Do not move them into the shell.

State switch (`:92-100`): `.loading → Splash()`, `.signedOut → AuthFlow()`, `.offline → OfflineView()`, `.needsOnboarding(me) → OnboardingFlow(me:)`,
`.ready(me) → ReminderHub.activate(for: me.id); ShellView(me: me)` (called before the Ma tree because `BedtimeReminder` reads the store at creation, `:98`).
`Session.State` is at `BoopKit/Sources/BoopCore/Session.swift:26`; `Me` = `id, name, email, onboarded, timezone` (`:7-20`).

### 1.3 `-preview shell` (offline run on invented data)
- Switch: `UserDefaults["preview"]` (`-preview shell|onboarding`). `BoopApp.swift:57` → `Session.debugPreview(_:)` (`BoopCore/Session.swift:92-98`)
  makes `Me(id: random UUID, name: "Dani", email: "dani@pelda.hu", onboarded: name=="shell", timezone: "Europe/Budapest")` and sets `.ready` (`shell`)
  or `.needsOnboarding`. `-previewKeepWorkout YES` fixes the user id (`…000233`) and keeps a running workout file.
- `RV:182-239` builds every store on a `PreviewTransport` (`Boop/Connect/PreviewTransport.swift:9`, `ClientTransport` that answers each contract op locally):
  `makeClient(tokens: MemoryTokenStore("preview"), transport: PreviewTransport(), …)`; `RitmusEnvironment.preview(client:train:)`
  (`Boop/Ritmus/RitmusPreview.swift:12`, scratch dir `Caches/boop-preview-ritmus`, wiped each launch); store-specific fixtures: `PenzPreview`,
  `LevelPreview`, `EvadPreviewFixtures`, `SulyPreview`, `SportPreview`, `SzokasokPreview`, `KapacitasPreview`, `AHetedPreview`, `PreviewVitalsReader`. `RawJSONClient`
  stores use `https://preview.invalid`. No network is touched; HealthKit is replaced by `PreviewVitalsReader`.
- A review launch deletes `workout.json` (`:233-235`) unless `-previewKeepWorkout YES`.

### 1.4 DEBUG launch arguments that matter to a shell (read where)
All are read with `UserDefaults.standard` (launch arguments `-key value` land in the argument domain). DEBUG builds only.

| Argument | Effect | Read at |
|---|---|---|
| `-preview shell` / `onboarding` | local user, `PreviewTransport` | `BoopApp.swift:57`, `RV:182` |
| `-vtab ma\|naplo\|edzes\|test` | selects the tab at launch (`@SceneStorage("vtab")`, `VS:15`) | `VS:200` |
| `-previewScore terheles\|regeneracio\|alvas` | pushes a score page | `VS:201` |
| `-previewLayer chat` | pushes the chat on the current tab | `VS:202` |
| `-previewRoom alvas\|suly\|etel\|sport` (+ `-previewRoomSub`) | pushes that room (`etel` = Kaja) | `VS:221-224` |
| `-previewAHeted page\|reward\|empty\|offline\|card\|naplo` | A heted page over Ma; creates the store (`RV:218`) | `VS:204-208` |
| `-previewTestadatok page\|wizard\|het\|macard\|empty\|nudge` (+`-tdOpen page`) | Testadatok layer over Test | `VS:210-218` |
| `-previewOpen capture\|account\|meal\|drink\|barcode\|mealText\|penzCapture\|megvolt\|naploDay\|water\|supplements\|sport\|weight\|sleep\|journal\|checkin\|checkinDone\|este\|esteDone\|reminderNew\|review` | opens that sheet/cover at launch | `SV:305-327` |
| `-previewOpen chatAnswer\|chatAsk\|chatStream\|chatBroken\|chatQueued\|chatEmpty\|chatDrawer\|chatSettings` (+`-previewDetail chat…`) | chat states; **only visible after the chat is pushed** (`-previewLayer chat`) | `Ritmus/RitmusPreview.swift:48-53`, `BoopChat/BoopTabView.swift:250,261` |
| `-previewScroll N` | initial scroll offset of pages that read `nkInitialScrollY` | `SV:328` |
| `-previewMealMoment ot\|ketto\|foto` | meal result sheet 1.5 s after launch | `SV:162-166` |
| `-reminders page\|edit\|edit-linked\|denied`, `-previewMaReminders YES` | seeded reminders | `SV:293-297` (`ReminderPreviewSeed`) |
| `-previewCatchup YES` | check-in as yesterday's missed dél | `SV:344` |
| `-previewPhase reggel\|napkozben\|este`, `-previewEvening YES` | clock reads 08:10 / 13:40 / 21:10 | `Nap/MaiMode.swift:103-113` (`BoopClock`) |
| `-previewRecovery YES`, `-previewEmpty YES`, `-previewEdzesState`, `-previewOffline YES`, `-previewWhen tegnap`, `-holdLoading YES` | brief/server states, offline, quick-sheet day, skeletons | `PreviewTransport.swift:210,40`, `Nap/NapView.swift:48`, `Ritmus/RitmusPreview.swift:52`, `Capture/QuickSheets.swift:15`, `ReviewSwitch.swift:8` |
| `-boop.appearance dark\|light\|system` | the user's look (works as the real `@AppStorage` key) | `VKD/VKAppearance.swift:12,53` |
| `-appearance light\|dark\|system` | persists the same choice (copies to the key) | `BoopApp.swift:15-17` |
| `-edzesTab`, `-etelTab`, other area flags | room tabs/states | `Edzes/EdzesRoom.swift:135`, `Etel/EtelRoom.swift:1077` |
| Stand-alone roots that **replace** the shell: `-previewTudas`, `-previewRutin`, `-previewKit` (kit gallery), `-previewNapiMozgas`, `-previewEvesTerv`, `-previewKapacitas`, `-previewKereso`, `-previewMezo`, `-previewEgyedi`, `-previewBlokk`, `-previewUjBlokk`, `-previewTechnique` | | `RV:51-81`, `BoopApp.swift:36` |
| **Dead**: `-previewHome`, `-previewOrb`, `-previewDrill`, `-previewTab` | only `Kezdolap/KezdolapView.swift:341` reads `previewHome`; `KezdolapView(` is never instantiated | — |

Not-persisted trap: `-previewOpen` etc. are re-read on **every** `onAppear` of `ShellView` (`SV:292`); `-appearance` persists across launches by design.
`README` hint `-previewHome edzes` no longer works; use `-vtab edzes`. `docs/features/boop-ios.md` §9 (l. 2000s): hooks must read launch args only, never write defaults.

## 2. Look / appearance system (`BoopKit/Sources/BoopDesign/`)

### 2.1 Layers in the package
`Vilagos/` = **current** look (`VK*`, 27 files). `Napkelte/` = previous look (`NK*`: painted sky, orbs, glass), still used inside room pages and the
Edzés/Étel/Pénz/Évad pages. `Lagy.swift`/`Components.swift` = oldest paper look (tokens, `Font.outfit/.manrope`). `Menta/` exists but is **empty** (untracked
scaffold, also `Boop/Menta/`). NK tokens are themselves dark+light aware: `NK.ground = Color.vk(0x0D1218, light: VK.ground)` (`Napkelte/Tokens.swift:16`),
`NK.deepGround` mixes per-look (`:18-30`).

### 2.2 `VK` tokens (`VKD/VKTokens.swift`)
Every name (Color unless noted; values dark / light):
`ground` (#202125 / #F0F0F5, `:8`), `ink`, `ink2`, `ink3` (`:10-12`), `fg` (contrast ink: white / ink, `:15`), `track`, `hairline` (`:16-17`),
`terheles`, `terheles2`, `regen`, `regen2`, `alvas`, `alvas2` (score hues, strong/light end; `*2` are dynamic, `:20-25`), `better`, `worse` (`:28-29`),
`protein`, `carbs`, `fat` (`:32-34`), `curveBase` (`:37`), `onHue` (ink on saturated fills, same in both looks, `:43`), funcs `shade(_:)` (drop shadow,
`:45`), `scrim(_:)` (`:49`), `gap = 14`, `cardRadius = 24` (`:53-54`). `VKHue` (`:58-77`): `.terheles .regeneracio .alvas .kaja .neutral`, fields
`strong`, `light`, `text` (AA text colour). `VKHeroTone` (`VKD/VKHero.swift:4`): `ma terheles regeneracio alvas nodata naplo kaja` → `VKHeroPanel(tone:)`
(top lit panel, 3×3 mesh with light-mode pastel variant). `VKMotion` (`VKPage.swift:9`): `press`, `change`, `reveal`. `VKTab` (`VKChrome.swift:4`): `ma naplo edzes test`
with `title` and **SF Symbol** `symbol` (`sun.max.fill`, `book.closed.fill`, `figure.run`, `heart.fill`). There is **no token for font**: pages use semantic
SwiftUI styles (`.title2.weight(.bold)`, `.subheadline`, `.footnote`, `.caption`) and clamp with `.dynamicTypeSize(...DynamicTypeSize.xxLarge|.accessibility2)`.

### 2.3 Light/dark (`VKD/VKAppearance.swift`)
- `enum VKAppearance { dark, light, system }`, `storageKey = "boop.appearance"` (`:10-12`), `fallback = .dark` (`:14`), labels Sötét/Világos/Rendszer szerint.
- `Color.vk(_ dark:, light:)` (`:103`) builds a `UIColor` dynamic provider resolved against the view's **own traits**, so any `VK`/`NK` token flips with
  `preferredColorScheme`.
- `vkAppearanceRoot()` (`:44, :52-63`): reads `@AppStorage`, applies `.preferredColorScheme(choice.scheme ?? system)` and sets `\.vkScheme` (`@Entry`, `:36`). For
  "Rendszer szerint" it polls `UIScreen.main.traitCollection` once a second and on `didBecomeActive` (`SystemSchemeReader`, `:68-98`), because the root override hides the
  phone's trait from views.
- `vkScheme()` (`:41`) = `.preferredColorScheme(env vkScheme)`; **every sheet/cover content needs it** (a presentation given nil does not follow the phone). `SV:171`, `SV:355`,
  `vkSheetStyle` (`VKSheet.swift:326`) apply it.

### 2.4 Page-level helpers
- `vkPage()` (`VKTransition.swift:39-48`): `.toolbar(.hidden, for: .navigationBar)`, `.toolbarVisibility(.hidden, for: .tabBar)`, plus `VKSwipeBack` (a zero-size
  `UIViewController` probe that re-arms `interactivePopGestureRecognizer` with `VKSwipeBackGuard` so the root can never start a pop, `:98-127`).
- `VKPageHead(title, line:)` + `.vkPageBar(onBack:trailing:)` (`VKPage.swift:55-83`): pushed page title scrolls, round glass `VKRoundButton` (44 pt, `chevron.left`) pinned.
- `vkSheetStyle(detents)` (`VKSheet.swift:326`): `presentationDetents`, `presentationBackground(VK.ground)`, `presentationCornerRadius(34)`, drag indicator, `vkScheme()`.
  `VKSheetFrame(tone:eyebrow:title:)` (`:10`) is the standard sheet body with a glass close.
- `vkToast($text, action:onAction:)` (`VKSheet.swift:250-296`): glass capsule from the top, 2.2 s (6 s with action), success haptic. Hung once at `SV:158`.
- `VKSkeleton("label") { bones }` (`VKSkeleton.swift:56`): waits 200 ms before showing; `VKBone`, `VKSkeletonCard`, `VKSkeletonList`, `.vkShimmer()` (`:88`); only for a first
  load with nothing cached. `-holdLoading YES` forces it.
- `VKFloatingPlus(raised:action:)` (`VKSheet.swift:300-322`): 58 pt glass circle bottom-right (`padding.bottom` 78 raised / 18); used only on pushed **room** pages
  (`VS:106-107` with `\.nkFloatingPlus = true`), because the tab bar (and its own "+") is hidden there.
- `VKBoopDot(size:)` (`VKBoop.swift:4`): amber radial orb (`VK.terheles` family) = Boop's face in the accessory and message cards; `VKBoopFace(size:thinking:)`
  (`VKBoopFace.swift:6`) is the animated one in the chat header.
- Cards: `VKCard`, `VKGlassCard`, `VKTintCard`, `VKGlossIcon`/`VKGlyphDisc`, `VKButton(primary:)`, `VKChip`, `VKTile`, `VKRing/VKScoreRing/VKDialRing`, `VKWeekBars`, … (`VKD/*`).

### 2.5 Card → page zoom (`VKD/VKTransition.swift`)
Wiring: stack gets `.vkZoomScope(ns)` (`VS:55`, `@Namespace zoom` at `VS:19`, written to `\.vkZoom`); a card says `.vkZoomSource(ShellPage.score(kind))`
(e.g. `Ma/MaPage.swift:150`; radius is clamped to half the short side by `VKZoomClip.radius`, `:72-76`, because `matchedTransitionSource` accepts only a
`RoundedRectangle` and a larger radius rendered a diamond); the destination gets `.vkZoomPage(p)` with the **same id** (`VS:52`, `navigationTransition(.zoom(sourceID:in:))`,
off under Reduce Motion). Ids are `ShellPage` values (`VS:227`). Without a visible source the system falls back to a plain push. The namespace is per `NavigationStack`
(each tab owns one; the same `@Namespace` is reused for all five).

### 2.6 Fonts and icons
- Bundled: `BoopDesign/Resources/Outfit.ttf` (family `Outfit`, display/numbers) and `Manrope.ttf` (family `Manrope`, body), variable fonts, registered at process
  start by `Lagy.registerFonts()` (`Lagy.swift:34-42`, `CTFontManagerRegisterFontsForURL(.process)`, called `BoopApp.swift:10`); **not** declared in `UIAppFonts`
  (`Boop-Info.plist` has none). Accessors `Font.outfit(_:_:)`, `Font.manrope(_:_:)` (`Lagy.swift:52-57`); their only code user is the legacy `Components.swift:33`.
  `nkFont(size,weight,design:)` (`Napkelte/Tokens.swift:183`, `NKScaledFont`) is system font with Dynamic Type scaling.
  **A new look that wants a custom face can reuse this registration route** (add a `.ttf` to `Resources/`, extend the `for name in […]` list).
- Glyph system (`BoopDesign/Glyph.swift`): `Glyph(name, pal, size)` → `Image("g-<name>-<pal>", bundle: .module)`; the catalog (21 names) is only for a test.
  Assets: `Resources/Glyphs.xcassets` holds 56 vector imagesets `g-<name>-<pal>` (`preserves-vector-representation`): back-cream, ball-sun, bell-cream, bolt-{ink,peach,sun},
  book-sage, bowl-{cream,sage,sun}, camera-ink, chart-deep, chat-{cream,ink,sky}, check-{deep,ink,sage}, clock-{ink,peach,sky}, drop-sky, dumbbell-{berry,ink}, fish-peach,
  flame-{deep,peach}, heart-{berry,cream,peach}, honey-sun, leaf-sage, link-deep, medal-sun, moon-{cream,ink,sky}, pen-sun, person-{peach,sage}, plate-deep, plus-ink,
  repeat-{deep,peach}, scale-{ink,sage}, search-ink, shoe-{cream,peach}, spark-{cream,deep,sage}, star-{ink,sun}, sun-{ink,sun}.
  `NKGlyph(name, color, size)` (`Napkelte/Glass.swift:67`): names in `outlined` (check-ink, clock-ink, camera-ink, book-sage, mic, offline, e-penz, e-level, body-cream, cup-cream,
  cycle-ink, evad-ink, most-ink, het-ink, terv-ink, kiserlet-ink, napok-ink, atnezes-ink, ball-sun) are **drawn in a `Canvas`** (`:77-…`); every other name loads the
  template image `g-<name>` from the package bundle and tints it (`:232`).
- **SF Symbols are used heavily in the Világos layer** (tab icons, `VKRoundButton`, toast check, capture doors, week-day tick, accessory mic). The comment "no SF Symbols
  besides chevrons" in `Shell/AppearanceCard.swift:15` is stale.
- Picture icons: `VKGlossIcon` shows the drawn 3D asset `kaja-<art>` from the **app** asset catalog when it exists (`UIImage(named:)`, `VKGlass.swift:112`), else a
  glossy stand-in over an SF Symbol. Mapping `VKArt.forSymbol` (`VKSheet.swift:222-245`, symbol → art name). Catalog: `Boop/Assets.xcassets/{Kaja (35), Ikon (43), Edzes (17), AppIcon}`.
  Also `Photos.xcassets` (`p-hegy`, `p-konyha`, in the package, `Napkelte/Etel.swift:10-12`).

### 2.7 A new look beside the old one
- Old pages only read `VK.*`/`NK.*`/`Color.vk`. They stay correct as long as (a) `ColorScheme` resolves as today (`vkAppearanceRoot` untouched, `vkScheme()` on
  every presentation) and (b) the pushed page keeps `.vkPage()` (hides bar, own back button, swipe-back). So: **do not rename or change `VK` values**.
- Add a sibling token enum (for example `AT` in `BoopDesign/Atlas/`, same `Color.vk(dark, light:)` helper, which is `public`) and a sibling modifier set; new shell/pages use `AT`,
  pushed old pages keep `VK`. If the two grounds differ, the transition shows a seam at push: pushed old pages paint their own ground (`VK.ground.ignoresSafeArea()` at
  `VS:42`, NK pages paint `NKGround`), so the new shell should set its ground only behind its own pages.
- A look switch does not exist today (only dark/light/system). If one is wanted: add a second `@AppStorage` key next to `VKAppearance.storageKey`, read it at the shell
  root (`ShellView.body` / `VilagosShell.body`), leave `VKAppearance` alone.
- Package resources: `BoopDesign` target is `resources: [.process("Resources")]` (`BoopKit/Package.swift:35`), bundle id `Bundle.module`; images must be referenced with
  `Image("name", bundle: .module)`, and loaded from the package only inside BoopDesign (or with `bundle: .module` exposed through a public helper).

## 3. Dates and week strips

### 3.1 Conventions
- Day key everywhere on the wire: **String `yyyy-MM-dd`**, local calendar. `RitmusEnvironment` (`Boop/Ritmus/RitmusEnvironment.swift`): `calendar` = Gregorian, `locale en_US_POSIX`,
  `timeZone` = device zone (`:114-118`), `clock: @Sendable () -> Date` injected (`:25`), `day(of:) -> String` (`:527`), `today` (`:533`), `dayDate(_:)` = **noon** of that day (`:536`).
- `BoopClock.now()` (`Boop/Nap/MaiMode.swift:103`): `Date()`; DEBUG `-previewEvening`/`-previewPhase` move today's clock to 21:10 / 08:10 / 13:40. Pages use it for "now";
  some still use `Date()` directly (Ma `MaPage.swift:120`, Test, Kaja, Edzés), so those ignore `-previewPhase`.
- Time zone is **not uniform**: `RitmusEnvironment` and `maDayString` (`Ma/MaPage.swift:406`, `.current`) use the device zone; `EdzesFulBuild.calendar` (`EdzesFul/EdzesFulBuilder.swift:14-18`)
  is **Europe/Budapest**, Monday-first; `VKCalendarSheet.cal` (`VKCalendar.swift:30`) is Gregorian, Monday-first, `hu_HU`, device zone; `testDay` (`Test/TestData.swift:63`) uses `.current`.
  `Me.timezone` is carried but not used to build the calendars. Noon anchoring avoids DST/midnight drift (`EdzesFulBuild.date`, `dayDate`, `testNoon`).
- Week = Monday…Sunday, letters `H K Sze Cs P Szo V` (duplicated in `NaploWeek.letters`, `EdzesFulBuild.letters`, `KajaPage.swift:524`, `VKCalendarSheet`).

### 3.2 Kit pieces
- `VKWeekStrip(days: [VKWeekDay], hue: VKHue, onPick: (String) -> Void)` (`VKWeekStrip.swift:43`): `VKWeekDay.date` is a `yyyy-MM-dd` String (`:20`), `isToday`, `isSelected`, `mark`
  (`done|planned|missed|none|ring(Double)`), optional second-lane `dot`; the selected day is a glass pill, today an underline. Stateless: the page decides everything.
- `VKCalendarButton(action:)` (`VKCalendar.swift:5`, 44 pt glass circle, SF `calendar`) + `VKCalendarSheet(selected: Date, hue:, marks: Set<String>, latest: Date?, onPick: (Date) -> Void)`
  (`:24-46`): the sheet speaks `Date`; its helpers `ymd/spoken` are `static` and file-private.

### 3.3 Who owns the selected day (no sharing between tabs)
| Page | Holder (file:line) | Type / format | Changed by | Today means |
|---|---|---|---|---|
| Ma | `Ma/MaPage.swift:47` `@State pastDay` | `Date?` (noon-less picked date) | `pick(_ day: Date?)` `:192`, from `VKCalendarSheet` `:120`; "Vissza a mai napra" | `nil` (today picked → nil, `:194`); past brief via `morning.brief(for: maDayString(day))` `:200` |
| Napló | `Naplo/NaploPage.swift:23` `@State selected` | `String?` `yyyy-MM-dd`; `day(env) = selected ?? env.today` `:131` | `pick(_ day: String)` `:135` from `NaploWeekStrip` (`onPick`, `onWeek` ±weeks via `NaploWeek.shift`, `:193-195`) and the sheet `:90` | `nil` |
| Edzés | `Edzes/EdzesRoom.swift:123` `@State fulDay` | `String?` | `fulPick(_:)` `:540` from `EdzesFulWeekStrip` (`EdzesFul/EdzesFulView.swift:112`) and sheet `:511` | `nil` (`date == fulToday ? nil`) |
| Test | `Test/TestPage.swift:23` `@State pastDay` | `String?` | `pick(_ date: Date?)` `:96` from the sheet `:74` and `NaploWeekStrip` (`:193`, `onPickDay`) | `nil` (`>= today` → nil, `:99`) |
| Kaja | `Kaja/KajaViewModel.swift:183` `KVModel.date` + `KajaStore.date` (`Kaja/KajaPage.swift:18`) | `String` always set | `select(_:)` `:244` (`store.select(date:)`) from `VKWeekStrip` (`:550`) and sheet `:176` | the store's date equals today; `isToday` field |
Pages do **not** share a date: each keeps `@State` (lost on tab recreation, but `TabView` keeps visited tabs alive). Two strip implementations coexist: `VKWeekStrip` (Kaja, Mezo home
`Edzes/Mezociklus/MezoHomePage.swift:179`), and page-local `NaploWeekStrip` (`Naplo/NaploRows.swift:68`, Napló + Test) and `EdzesFulWeekStrip`. A new global date header must either
(a) be a facade that calls each page's pick function (the pages expose none today; they own it privately), or (b) introduce one shared `selectedDay: String?` and adapt the five pages to read/write it.

## 4. Global capture "+" (`Boop/Capture/`)
- Files: `CaptureSheet.swift` (types, env keys, `CaptureSheet`, `CapturePanel`), `QuickSheets.swift` (water, weight, sleep, journal, supplements + `QuickFoot`), `WhenRow.swift`
  (`WhenRow`/`VWhenRow` binding the kit's `VKWhenRow`/`NKWhenRow` to BoopCore `WhenChoice`: Most / Ma / Tegnap, with picker limited to today and the previous 6 days; DEBUG
  `-previewWhen tegnap`, `QuickSheets.swift:15`).
- `CapturePick` (`CaptureSheet.swift:6`): `.cover(RitmusCover)`, `.meal(MealStart.Entrance, text:)`, `.penzExpense`, `.quick(QuickLog)`, `.area(Hue)`, `.reminder`.
  `QuickLog` (`:27`): `water, supplements, sport, weight, sleep, journal`.
- Doors, visible in the panel (`allFoodChips`, `allDoors`, filtered by `HiddenAreas`; `CaptureSheet.swift:114-141`):
  Étkezés group (all six shown, `.meal` is never hidden, `HiddenAreas.swift:38`): Fotó (`.photo`), Szöveg (`.text`), Vonalkód (`.barcode`), Recept (`.recipe`), Kamra (`.pantry`), Ital (`.drink`);
  `CaptureSheetTests` pin the counts.
  Gyors rögzítés: Víz (`.quick(.water)`), Kiegészítők, Edzés indítása (`.area(.mozgas)` → `router.go(.room(RoomEntry(.mozgas)))` → Edzés tab), Sport, Súly, Check-in (`.cover(.checkin)`), Napló
  (`.quick(.journal)`), Alvás, and (hidden today) Kiadás (`.penzExpense`), Emlékeztető (`.reminder`).
- Presentation: `CapturePanel` is a **layer, not a sheet** (owner 2026-12-07): `SV:140-148` overlays it when `capturing`; dimmed ground closes it (`onClose`), the panel rises from the
  bottom-right (`padding(.bottom, 92)` — sized for the current bar, `CaptureSheet.swift`, `CapturePanel`), transition `scale(0.85, anchor: .bottomTrailing)`; VoiceOver: modal + escape action.
  Reduce Motion → opacity only (`SV:143-145`). A new bar changes where the panel should anchor.
- A pick runs through `SV:handle(_:afterSheet:)` (`:64-87`): hidden → no-op; from the panel (`afterSheet: false` since the panel is not a sheet) it opens at once:
  `.cover → router.open(cover)`, `.meal → meal = pick.mealStart` (the `MealComposerSheet`, `SV:174-183`, detents `.large`, ground `EtelGround`), `.penzExpense → penzCapture`,
  `.quick → quick = kind` (`SV:189`, `quickSheet(_:)` `:100-117`, `.vkSheetStyle([.large])`), `.area → router.go(.room(RoomEntry(hue)))`, `.reminder → router.openReminders()`.
  `afterSheet: true` stores the pick and `openCoverAfterSheet()` (`:89-98`) runs it on a sheet's `onDismiss`; only `AccountSheet` and the Emlékeztetők cover still use that path.
  Quick sheets present a toast through `done(String?)` (`:101`).
- Environment actions (all hung at `SV:154-157, 173`; defaults are no-ops so a page outside the shell does nothing):
  | Key | Type | Declared | What it does | Used by |
  |---|---|---|---|---|
  | `\.openCapture` | `() -> Void` | `Capture/CaptureSheet.swift:42` | `capturing = true` → panel | `VS:24,107`, `BoopTabView.swift:69`, `Kaja/KajaPage.swift:46` |
  | `\.openPick` | `(CapturePick) -> Void` | `:52` | `handle($0, afterSheet: false)` | Test, Napló, Súly, Testadatok pages |
  | `\.openMeal` | `(MealStart) -> Void` | `:33` | `meal = $0` | `Nap/MaiView.swift:138`, `Nap/MaPhases.swift:192` |
  | `\.openAccount` | `() -> Void` | `Shell/AccountSheet.swift:6` | `account = true` | `Ma/MaPage.swift:23,179` (avatar), NapView |
  | `\.openDestination` | `(BoopDestination) -> Void` | `Shell/BoopDestination.swift:34` | `router.go($0)` | Edzés/Étel/Sport/Súly/Pénz/Alvás rooms, `MaiView` |
  | `\.setRoomOpen`, `\.roomEntry`, `\.closeRoom` | misc | `SV:6-12`, `BoopDestination.swift:46`, NapView | room plumbing | rooms |
- `HiddenAreas` (`Shell/HiddenAreas.swift`): `HiddenArea` cases `penz, level, evad, energia, formaRoom, kapacitas, emlekeztetok, menu`; `hidden = all − {menu}` (`HiddenAreas.swift:15`). Guards: `isHidden(_ hue)`,
  `isHidden(_ BoopDestination)`, `isHidden(_ CapturePick)`, `widgetReminders`. `shellPlace(for:)` (`:62-80`) returns nil for a hidden destination. Any new door/tab link must go through it.

## 5. Atlas / Boop AI entry (`Boop/BoopChat/`)
### 5.1 How the chat opens
Today: the bottom accessory `AskBoopAccessory` (`VS:253`, label "Kérdezd Boopot", amber `VKBoopDot`, mic icon shown only when `tabViewBottomAccessoryPlacement != .inline`) calls
`open(.chat)` → `push(.chat)` on the **visible tab's** stack (`VS:167-179,181`). `ShellPage.chat` renders `BoopTabView(onBack: pop, onScreen: openScreen)` (`VS:116-117`) with `.vkPage()`
(tab bar hidden). Other entries: `Ma` (`onChat`), `ScoreDetailPage(onChat:)` (`VS:111`), `BoopDestination.chat` via `shellPlace → .chat` (`HiddenAreas.swift:68`, restored old `boop` key),
`openScreen` has no "chat". The accessory is **disabled while a page is pushed** (`askBoopAccessory(shown:)`, `VS:242-249`) — otherwise it stays as a lone row.

### 5.2 `BoopTabView(onBack:onScreen:)` (`BoopTabView.swift:60-…`)
- Needs from the environment: `RitmusEnvironment` (`chatStore: ChatStore2?`, `online`, `recorder`; `RitmusEnvironment.swift:78,45,27`), `\.openCapture`, `RutinHub`, `EvadStore`,
  `LearningPauseStore`, `scenePhase`. All provided by `RootView`; it also reads `\.accessibilityReduceMotion`.
- It is a **full page with its own chrome**: own top bar (`topBar`, `:297-320`: back chevron, drawer button "Beszélgetések", `VKBoopFace` + title/subtitle, "Új beszélgetés"), a fade under it, a
  scrolling transcript, the **composer pinned at the bottom** (`:176-186`, `.keepsKeyboard()`, bottom padding 8/20), plus `ChatDrawer` (leading overlay, z 3) and its own sheets/covers
  (`.sheet attachOpen/fileViewer/settings`, `.fullScreenCover cameraOpen/viewer/rutinLaunch`, `confirmationDialog`, `:205-239`). Presentations inside the chat are page-level on purpose.
- Composer (`ChatComposer.swift:24-110`): text field, "+" (attach sheet: Fotó, Galéria, Étel rögzítése → `openCapture`), answer-mode menu (`ChatModeMenu`), **mic button** (`mic.fill` /
  `stop.fill`; hint "Mondd el"; placeholder "Hallgatlak…" / "Leírom…" / "Kérdezd Boopot…"), send.
- It assumes the tab bar is hidden and the keyboard owns the bottom; if a new shell keeps a bar visible in the chat, composer padding (`composerRoom`, `:281`) must be revisited.

### 5.3 Voice / mic
`mic()` (`BoopTabView.swift:576-597`): first tap `recorder.start()` (async; throws `VoiceJournalError.microphoneDenied` → `MicCopy.line(for:)` toast) and sets private
`@State recording = true`; second tap `recorder.stop()` → `VoiceCapture` → `ritmus.heardSpeech(capture, speechDenied:)` → `.text` fills `input` (not sent), `.problem` toasts. Availability:
`ritmus.voiceInputAvailable(recorder)` (`RitmusEnvironment.swift:760`: on-device Hungarian recognition **or** online + server transcription); else toast `RitmusEnvironment.voiceOfflineHint`.
Recorder: `VoiceJournal` (`RitmusEnvironment.swift:514`; `PreviewNoteRecorder` in preview, `RitmusPreview.swift:47`), protocol `VoiceNoteRecorder` (`:813`).
**Opening directly in listening mode: not supported.** There is no parameter or router flag; `mic()` and `recording` are private. To add it: a `startListening: Bool` init parameter on
`BoopTabView` (or a router flag taken once) and `.task { mic() }` after `chat?.openDaily()` — a small edit inside `BoopChat/BoopTabView.swift`, with `ShellPage.chat` carrying a flag (it is a
`Hashable` enum, so `case chat(listening: Bool)` or a second case; `ShellPage` values are also zoom ids). Microphone and speech permission prompts come from the recorder on first `start()`.

### 5.4 Cards that open screens, offline
- Cards (`ChatActionCard.swift`, `ChatPlanCards`, `ChatDailyCards`, `ChatDetailSheet`) call `onOpen(name)` = `onScreen` (`BoopTabView.swift:398`). Closed list handled in `VS:140-155`:
  `ma, naplo, edzes, test` (tab; clears all paths via `open(.tab)`), `etel` (Kaja room push), `lista`/`menu` (Kaja room with sub), `alvas`, `suly` (rooms), `testadatok` (Testadatok page),
  `a_heted` (A heted); unknown names are ignored. The action wire enum is `ChatAction.swift:50` (`open_screen`). **A new shell must keep this switch** (tab mapping may change; rooms push onto the current stack).
- Offline: `ChatStore2.ask(_:photos:file:online:)` (`BoopCore/Chat/ChatStore2.swift:183`): online → stream; offline text questions become outbox `chatQuestion` items with the bubble's id
  (state `.queued`, `hasQueued` → `OfflineChip` "Nincs net · a kérdésed elküldöm, amint lesz", `BoopTabView.swift:103,177`); photo/file questions never wait (toast, they stay in the field). Preview:
  `-previewOpen chatQueued -previewOffline YES`. The outbox is part of `RitmusEnvironment`; the shell needs nothing extra.
### 5.5 What a new shell must provide for the chat
(1) A way to push/present `BoopTabView(onBack:onScreen:)` inside the same environment tree; (2) `onScreen` routing as above; (3) bottom space: the page draws its own composer and wants the bar hidden
(as `vkPage()` does); (4) keep `\.openCapture` working; (5) optionally a mic-entry flag (§5.3); (6) do not host the chat in a sheet — it presents its own sheets/covers.

## 6. `RitmusRouter` (`Boop/Ritmus/RitmusRouter.swift`) — `@MainActor @Observable`, `static let shared`
Injected by `SV:136` as `.environment(router)` (the same singleton, so code outside the tree — `BoopAppDelegate`, `onOpenURL`, `ReminderPresenter` — reaches it).
| Member | Meaning | Shell obligation |
|---|---|---|
| `cover: RitmusCover?` (`.checkin`/`.este`, `:6`), `open(_:)`, `close()` | daily-loop full-screen covers | present `fullScreenCover` at page level (`SV:208-224`); `close()` on dismiss; defer when `capturing/account` (`SV:256-266`) or a review is up |
| `reminders: ReminderRoute?` (`.page`/`.new`), `openReminders()`, `openNewReminder()` | Emlékeztetők page (cover) / new-reminder sheet | `SV:226-238`, hidden guard `.emlekeztetok` |
| `destination: BoopDestination?`, `go(_:)`, `takeDestination()` | "go somewhere": `home, nap(NapTab), room(RoomEntry), chat` | consume once on appear and on change (`VS:67-68`), route through `shellPlace(for:)`; take clears it |
| `szokasokChain: String?`, `openSzokasok(_:)` | chain-reminder tap → Ma opens Szokások (`go(.nap(.ma))`) | Ma page takes it; the shell must land on the Ma tab |
| `review: Bool`, `openReview()`, `reviewDoneTick` | Sunday review cover | `SV:239-253,268-283` (own `NavigationStack`, `WeeklyReviewClosed` fallback) |
| `workoutAsked` (private set), `openWorkout()`, `openWorkout(route:)`, `takeWorkout()`, `workoutRoomAppeared/Disappeared()` | "back to the workout" from rest-over notification / Lock Screen card | the Edzés tab must be selected (`VS:71`) and its room takes it; `openWorkout` pushes `.room(.mozgas)` only when no workout room is mounted |
| `shellCovered: Bool`, `workoutReady` (`workoutAsked && !shellCovered`) | the player waits while a shell sheet/cover is up | `SV:130-134,148`: keep computing `covered` over every presentation you own |
| `takePending()` | cover asked before the shell existed | used by the notification path |
Routing function `shellPlace(for:)` (`HiddenAreas.swift:62`): `.home`/`.nap(.ma)` → Ma tab; `.nap(.napok)` → Napló tab; `.chat` → chat; `.room(e)`: `.mozgas` → Edzés tab, `.alvas`/`.suly` → room
over **Test**, other rooms over the current tab; hidden → nil. `homeDestination(restored:)` (`BoopDestination.swift:23`) maps the old `@SceneStorage("tab")` (`naplo`, `boop`, `terv`).
Tests that pin it: `BoopTests/BoopDestinationTests.swift`, `HiddenAreasTests.swift`.

## 7. Account / settings
- The Fiók sheet: `AccountSheet(me:)` (`Shell/AccountSheet.swift:16`) presented at `SV:203-206` (`.sheet(isPresented: $account, onDismiss: openCoverAfterSheet)`, `vkSheetStyle()`), opened by `\.openAccount`
  (the Ma title-row avatar `Ma/MaPage.swift:179`; the only live caller on a main tab). Content (`VKSheetFrame`): `TudasEntryRow()` ("Mit tud rólam Boop"), `AppearanceCard()`, `EnAccountSection(me:asking:)`
  (avatar initial, `me.name`, `me.email`, "Kijelentkezés" → confirmationDialog "Kijelentkezel?" → `session.signOut()`).
- `AppearanceCard` (`Shell/AppearanceCard.swift:6`): three tiles (`MiniPage`) for `VKAppearance.allCases`, `@AppStorage(VKAppearance.storageKey)`; stacks vertically at accessibility type sizes; haptic
  `.selection`. This is the **only** appearance switch (no "look" selector).
- Profile data is **not** in the account sheet. Name/email/timezone: `Me` (`Session.swift:7`). Sex, height, birth date: server body profile `TDProfile {sex, heightCm, birthDate, bodyFatPct, activityLevel,
  stepsPerDay, tdeeBootstrap}` (`BoopCore/Testadatok/TestadatokWire.swift:11`), edited through `TestadatokStore` (`RV:211`) / `Testadatok/TestadatokPage.swift` (`TestadatokRoot`, pushed as
  `ShellPage.testadatok`), first collected in onboarding `Onboarding/ProfileStep.swift` (sex, height ruler 50-260, birth `DatePicker`). Display name is `me.name` (first letter = avatar).

## 8. Build, run, record
### 8.1 Commands (`ios/README.md` "Build and test", l. 22-38; Simulator name used there: `iPhone 17 Pro Max`)
```bash
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
# tests (README): app and kit
cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath build/app
cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -skipPackagePluginValidation -derivedDataPath ../build/kit
```
The README gives no explicit "build only" line; the same invocation with `build` instead of `test` (inferred, not run) writes the app to
`ios/build/app/Build/Products/Debug-iphonesimulator/Boop.app` (standard layout, to be confirmed on the first build). Shared scheme: `Boop.xcodeproj/xcshareddata/xcschemes/Boop.xcscheme`.
Bundle id **`io.mrkuhne.boop`** (`project.pbxproj:240`), tests `io.mrkuhne.boop.tests`, widgets `io.mrkuhne.boop.widgets`; deployment target iOS 26.0 (`:238`), package platforms `.iOS(.v26)`
(`BoopKit/Package.swift:7`). Never commit a team id (README "Signing"); the Simulator needs none, a device install uses `ios/scripts/install-on-phone.sh`. Generated API: the `BoopAPI` plugin needs
`-skipPackagePluginValidation`.
```bash
UDID=$(xcrun simctl list devices booted -j | …)            # or: xcrun simctl boot "iPhone 17 Pro Max"
xcrun simctl install $UDID ios/build/app/Build/Products/Debug-iphonesimulator/Boop.app
xcrun simctl launch $UDID io.mrkuhne.boop -preview shell -vtab ma -boop.appearance dark    # args after the bundle id (README l. 42)
xcrun simctl io $UDID screenshot /path/shot.png            # the Simulator tool's screenshots can be stale; project skill recommends this one
xcrun simctl io $UDID recordVideo --codec h264 /path/clip.mp4   # stop with SIGINT (Ctrl-C / kill -INT)
```
`.claude/skills/boop/SKILL.md:95-97,118` recommends a private simulator per issue (`xcrun simctl create "Boop · <id>" "iPhone 17 Pro Max"` → boot → install/launch → delete at the end) and `simctl io … screenshot`.
`xcrun simctl terminate $UDID io.mrkuhne.boop` before relaunching with other args. A recorded video example is in `docs/superpowers/plans/2026-11-11-boop-b2-gerinc.md:156`.

### 8.2 New files, assets, resources
- `Boop.xcodeproj` uses **file-system synchronized groups** (`PBXFileSystemSynchronizedRootGroup` for `Boop`, `BoopTests`, `BoopWidgets`, `BoopLive`: `project.pbxproj:56-61`, wired at `:115,137,153`; no
  exception sets exist). Any `.swift`, `.xcassets`, `.ttf` placed anywhere under `ios/Boop/**` is compiled/bundled with no project edit. `Boop-Info.plist` sits outside the synced folder (no `UIAppFonts` entry).
  `BoopLive/` is compiled into both app and widget extension.
- App asset catalog: `ios/Boop/Assets.xcassets` (AppIcon, Kaja, Ikon, Edzes folders). Add a new folder with an `.imageset` (+ `Contents.json`); reference with `Image("name")` / `UIImage(named:)` (main bundle). A
  separate new `.xcassets` anywhere under `ios/Boop/` also works (synced group).
- Package assets: `BoopKit/Sources/BoopDesign/Resources/` is processed by `resources: [.process("Resources")]` (`Package.swift:35`); drop an `.xcassets`/`.ttf`/image there, no manifest edit; load with
  `Image("name", bundle: .module)` from inside BoopDesign. New Swift files under `BoopKit/Sources/BoopDesign/**` are picked up by SwiftPM automatically (the empty `Menta/` dir is a ready slot).
  Package targets: `BoopAPI`, `BoopCore`, `BoopDesign`, `BoopShared` (+ test targets). BoopDesign has no dependencies (iOS-only).
- After adding files run `node scripts/gen-codemap.mjs` and `node scripts/lint-docs.mjs` (project rule; the `docs/CODEMAP.md` is regenerated on every change).

### 8.3 Tests a new shell must not break (`ios/BoopTests/**`, Swift Testing `@Test`)
- `BoopDestinationTests` (restored places, router hands the destination once, workout route reaches the router, `home` asks for no route), `HiddenAreasTests` (hidden rooms unreachable, old `terv` key opens
  nothing, core rooms land on their tab: `shellPlace`), `CaptureSheetTests` (doors count/order, no hidden door, every door opens something real, quick sheets' units), `QuickSheetsWhenTests`,
  `EtelRoomReloadTests` (`ShellView.mealDone(_:current:meal:moment:ritmus:)` static function signature, `SV:121`), `MaRitmusTests`, `MaFoodRowsTests`, `RitmusRemindersTests`, `WeeklyReviewTests`,
  `BoopChatTests`, `MealMomentTests`/`MealMomentPageTests`, `NaploPageTests`, `EdzesMaTabTests`. Kit: `VKAppearanceTests` (token values, AA contrast per look — **editing `VK` values breaks these**),
  `VilagosKitTests.tabsInOrder` (**fixes `VKTab` order ma, naplo, edzes, test**), `VKPageTests`, `VKZoomClipTests`, `DesignKitTests`.
  Renaming `shellPlace`, `ShellView.mealDone`, `VKTab` cases or the `CapturePick`/`QuickLog` enums needs the tests updated in the same change. A 5th tab means changing `VKTab` (test) or leaving it and adding a new tab enum.

## 9. Traps (from `docs/features/boop-ios.md` §9 and the code)
1. **Presentations at page level, never inside the tab tree** (`boop-ios.md` §9 "Presentations", l. ~2016): sheets/covers/dialogs hang on `ShellView`, and the page reads the flag in its body; reading
   `scenePhase` on `RootView` itself stopped every presentation (hence the invisible `SyncTriggers`). `confirmationDialog` inside scroll content does not present. A new shell must keep this hanging point
   (and the `covered` bookkeeping) above whatever hosts the tabs.
2. **Two presentations never overlap**: the pick is queued and run in `onDismiss` (`SV:89-98`), covers asked while a sheet/review is up wait (`SV:256-290`). The capture panel is a layer, not a sheet, so a
   pick opens its target at once (`SV:140`). Do not turn the panel into a sheet without re-adding the wait.
3. **A cover that hosts pages needs its own `NavigationStack`** (`SV:240-250`); `navigationDestination` outside a stack silently does nothing (`boop-ios.md` l. 56). New pages: push with `navigationDestination` + `.vkPage()`;
   `fullScreenCover` only for flows that take over the screen; short forms are sheets.
4. **Tab bar**: native `TabView` + `tabViewBottomAccessory` + `tabBarMinimizeBehavior(.onScrollDown)`; the system detects every tab's `ScrollView`, so pages needed no hook (l. 152). `.vkPage()` hides the bar with
   `toolbarVisibility(.hidden, for: .tabBar)`; the accessory must be turned off by the shell (`tabViewBottomAccessory(isEnabled:)`, iOS 26.1+) or it remains as a lone row and the bar fails to come back after a
   pop (`mezo-r36n9.367`, `VS:236-250`). The "+" is a `Tab(role: .prominent)` on iOS 27 / `.search` on 26 that is never selected (`VS:60,77`). `.tint(VK.ink)` is on the TabView; pushed pages reset `.tint(nil)` (`VS:52`).
   All tabs stay mounted once opened (state survives tab switches). `BarFloor` (fade + glow, `VS:281`) is an overlay inside each tab, `ignoresSafeArea(edges: .bottom)`.
5. **Scroll**: `.refreshable` leaks into every sheet below it (apply it inside, not outside `.sheet`, l. ~2025); `nkTopBounceLock()` clamps top overscroll; `.defaultScrollAnchor(.bottom)` +
   `onScrollGeometryChange` drive the chat; `.geometryGroup()` before `.blur` on meal/recipe pages must stay (tap areas drift otherwise, `DrawerBlurHostTests`). A custom header that overlays a
   `ScrollView` must keep the page's `nkInitialScrollY`/safe-area handling: every main page already pads its own top (`Ma header` `.padding(.top, 6)`).
6. **Zoom transitions**: source and destination ids must be equal `Hashable`s; the clip radius is clamped (diamond bug `.373/.375`); disabled under Reduce Motion; only `RoundedRectangle` sources.
   `navigationDestination(for: ShellPage.self)` is declared **inside** each tab's `NavigationStack`; ids are `ShellPage` values, so changing the enum changes zoom ids (`MaPage.swift:150,252`, Test tiles).
7. **Swipe back**: hiding the nav bar kills UIKit's edge pop; `VKSwipeBack` restores it with a guard that never pops the root (pop on root freezes the stack). Keep `.vkPage()` on every pushed page.
8. **Safe areas**: the ground is `VK.ground.ignoresSafeArea()` in the shell `ZStack` (`VS:42`); the toolbar is hidden so pages start under the status bar and pad themselves; the chat adds its own
   top inset (`topInset` 76/128) and bottom `composerRoom`; `CapturePanel` hard-codes `padding(.bottom, 92)`; `VKFloatingPlus` hard-codes `78/18`. A different bar height means adjusting those three.
9. **Dynamic Type / VoiceOver bar** (`boop-ios.md` Kész, ha…): header controls clamp at `.xxLarge`; every control needs a label; never emoji; never "Mezo" in a visible string.
10. **Never call `ReminderHub`/store creation from the shell**: it is activated in `RootView` before the Ma tree (`RV:98`). The shell's `onChange(of: covered)` writes `router.shellCovered`; skipping it lets the
    workout player open over a half-typed sheet.
11. **Dead code is referenced by comments**: `KezdolapView` (ring home, `ShellView.swift:134` comment), `VKBottomChrome` (removed). Do not revive. `Boop/Kezdolap/` still compiles.
12. Weak spots found: `README` `-previewHome` stale (§1.4); `AppearanceCard` comment says no SF Symbols (stale); duplicate week-letter tables (§3.1); time-zone inconsistency Budapest vs device (§3.1).

## Open points (could not be settled by reading)
- Exact `.app` path and whether the Simulator build needs `CODE_SIGNING_ALLOWED=NO`: the README only shows `test`; not run (no builds allowed).
- Where each page's header is pinned for the iOS 27 prominent "+" tab; only iOS 26 fallback (`.search`) was reasoned from code comments.
- Which server `open_screen` names beyond the 11 in `VS:140-155` exist: the server list is not in the iOS repo; unknown names are silently ignored.
