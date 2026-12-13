# Csillagkép — build notes (working memory of the session; read after a compaction)

## Tools
- Simulator: `Boop · mezo-r36n9.436`, udid `8D14BDD6-BB3E-4636-A085-1153EA760C25` (iPhone 17 Pro Max, iOS 27.2).
- Scratchpad `S=/private/tmp/claude-501/s/443680910602/scratchpad`: `$S/build.sh` (xcodebuild → `ios/build/app`, prints
  errors + BUILD line), `WAIT=4 $S/run.sh <name> [launch args]` (install, launch with `-preview shell -atlas.look csillag`,
  screenshot → `$S/shots/<name>.jpg`; Read that jpg to look). Add `-boop.appearance light|dark`, `-vtab ma|etel|naplo|edzes|test`.
- Bash cwd drifts: always absolute paths. `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- Swift 6 language mode, iOS 26 target (glassEffect, onScrollGeometryChange, zoom transitions are available).

## What exists (kit `ios/BoopKit/Sources/BoopDesign/Csillag/`)
`CKTokens` (CK colours/space/motion, `Font.ckDisplay/ckFixed`, `.ckLabel()`, `.ckBody()`, `\.ckLook`) · `CKSky`
(`CKSky`, `CKSeed`, `CKBarFloor`) · `CKSurface` (`.ckPanel(.panel|.lit)`, `.ckChrome(in:)`, `CKPrimaryButtonStyle`,
`CKSecondaryButtonStyle`, `CKPressStyle`, `CKIconButton`, `CKSectionHead`, `CKChip`, `CKStatus`, `CKNumber`, `CKStar`,
`CKAtlasMark`, `CKBone`, `CKNotice`) · `CKViz` (`CKArc`, `CKOrbit`, `CKSpark`, `CKBars`, `CKTicks`, `CKMeter`, `CKNode`)
· `CKGlobe` (`CKGlobe`, `CKOrbitValue`, `CKArmillary`) · `CKChrome` (`CKTab`, `CKTabGlyph`, `CKChromeState`,
`.ckChromeScroll`, `\.ckChrome`, `CKBar`) · `CKHeader` (`CKWeekDay`, `CKHeaderAction`, `CKHeader`, `CKWordmark`,
`CKCompactHeader`, `CKPage`).
App side `ios/Boop/Csillag/CKShell.swift`: `AtlasLook`, `CKDay` (shared day, `@Environment(CKDay.self)`),
`CKPushedKey` + `.ckPushed()`, `CKShell`, `\.ckActive`. Switch: `ShellView.shellRoot`.

## How each page gets its new face (parity by construction)
- **Ma** — `MaPage` (state inline). Make the needed members internal (drop `private`), branch the body on
  `@Environment(\.ckLook)`, face in `Csillag/Ma/CKMa.swift` as `extension MaPage`. Keep every modifier after the
  ScrollView (tasks, sheets, covers, navigationDestination). Data: `dailyScores(brief)` → `ScoreRing(kind, percent,
  band, caption, accessibility, fraction, over)`; zoom source ids `ShellPage.score(kind)`, `"rutin-card"`,
  `"rutin-scene"`, `.aHeted`, `.testadatok(.het)`; sections from `sections` (`MaSection`: problem, boop, tanulas,
  napCarousel, szokasok, rutinCard/rutinScene, szakertok, timeline); day lenses read `brief.day` (kcalSoFar/kcalTarget,
  proteinG/proteinTarget, carbsG, fatG, session{title,exercises,minutes,doneMinutes,done,time,plannedTime},
  sport[{sport,minutes,doneMinutes,done,time}], steps, stepsGoal); health lens = `maHealthSummary(bodyInputs(vitals:
  suly:brief:today:), load: testLoad(vitals))` + `bodySummaryText(_).headline` (see `MaHealthSlide` for gap states and
  the 2 s deferred `suly.load()`); timeline `dayTimeline(brief)`; Atlas message `maiCopy(brief,.forma).headline` +
  `brief.brief.map(\.text)`, `maClock(brief.generatedAt)`; yesterday row `yesterdayReview`.
- **Étel** — `KajaRoot(onClose:)` is the tab root; `KajaPage(model: KVModel, stale:, onClose:, onPick:, onCalendar:,
  onOpen:(KajaRoot.Sub), onMeal:, onFactor:, …)` is a pure view → write `CKEtelFace` with the same inputs and branch
  where `KajaRoot` builds `KajaPage`. Re-home the orphaned Étel room: push `.room(RoomEntry(.fuel, tab: "Receptek"|
  "Kamra"|"Hét"))` (CKShell routes a fuel entry WITH a tab to the legacy `NapView`/`EtelRoom`).
- **Napló** — `NaploPage` (state inline): same recipe as Ma (`extension NaploPage` in `Csillag/Naplo/`).
- **Edzés** — `EdzesRoom.vilagosFace` = `EdzesFulView(model: fulModel, actions: fulActions)` → branch to
  `CKEdzesFace(model:actions:)` (pure: `EdzesFulModel`, `EdzesFulActions`). Also `EdzesFulFixtureTab` (DEBUG `-edzesFul …`).
- **Test** — `TestTab` builds `TestPage(state: TestState, onCalendar:, dateLine:, week:[NaploWeekDay], onPickDay:,
  onWeek:, onSleep:, onSleepLog:, onWeight:, onWeightLog:, onConnect:, testadatok:, showNudge:, onTestadatok:,
  onWizard:, onNudgeStart:, onNudgeLater:)` → branch to `CKTestFace` with the same inputs.
- Shared day: each page calls `ckDay.share(ymd, today:)` in its pick and follows `ckDay.ymd` on change.
- Pushed pages keep the shipped look; `CapturePanel` pads 92 pt for the old bar (needs a Csillag `+` panel).
- Mic in the bar opens the chat (the shipped accessory's mic was decorative); `BoopTabView.mic()` is private.

## Not done yet / ideas queued
Week strip is swipe + slide (not finger-following paging) · remove unused `CKNight` in CKTokens · capture panel
re-skin · metric detail (Test) · five detail pages: Ma score, Étel score, Napló check-in detail, Edzés muscles, Test
metric · fal.ai assets (≤ 1 USD; runner on branch `spike/boop-atlas-ma`) · docs 02-designrendszer, 03-funkcioterkep,
04-ertekeles.
