# Étel colour spike — handoff 2 (mezo-r36n9.229, 2026-11-29)

Branch `claude/spike-boop-etel-szin-2-31b69d` (contains handoff 1's drawings and sample photos). Throwaway: never merge.

## Where it stands
- Ma and Receptek are built in two strengths, calmer and livelier. Both build and were looked at on iPhone 17 Pro Max,
  default text size, at the top, middle and end of the page: `kor1-{elenk,nyugodt}-{ma,receptek}.jpg`.
- **The owner picked the calm strength („Nyugodt", 2026-11-29)** from `kor1-parban-*.jpg` (left lively, right calm); the
  livelier one had been recommended. Do not reopen that. Round 1 is not accepted until the §6 checks are shown and
  the owner says so; round 2 has not started.

## What was built
- `ios/Boop/Etel/EtelLook.swift`: every value (`EtelLook.pick(calm, lively)`), `EtelTone` (surface, tile, bright),
  `.etelTone(_:quiet:lit:)`, `.etelSoft` secondary text (white 90 %, 100 % with Increase Contrast), `etelFoodArt`
  (name words, then slot), `EtelDish`, `EtelArtTile`, `EtelMacroStrip`, `EtelStore.picture(of:)`.
- `BoopDesign/Napkelte/RoomLook.swift`: environment value `nkRoomLook`, set on `EtelRoom`. Its defaults are meant to be
  today's look. Readers: `nkGlass`, `nkPhotoTone`, `NKMono`, `NKBare`, `NKStatRow`, `NKAskRow`, `NKGround`,
  `MirroredLand`. `NKCardPhoto` got `scrim: Bool = true`. `NKPhotoSky` keeps its toning by its own values.
- `EtelRoom`: Ma now also loads the recipe library, because `recipeImages` was only filled by Receptek. This is one more
  request set when Ma opens; the plan must decide how to do it.
- Layout changes that came with it: meal picture 52 → 68 pt, the time and macros on separate lines, a drawing on open
  and skipped windows, recipe row picture 58 → 84 pt (so "40 perc" wraps to a second line), carousel photo 112 → 164 pt
  and carousel height 204 → 250.
- The secondary-text change was a regex over `EtelMa`, `EtelReceptek`, `EtelFaces` and `PendingMeals` (white 40–79 % in
  `foregroundStyle`), so it also changed shared Étel pieces that were not looked at.

## Checked, and not checked
- Calculated only: 90 % white on the two end colours of each solid fill is at least 4.6:1 (lively breakfast), all
  others higher. The ground colours were calculated at 86 % white and gave at least 5.2:1. **Not** measured on
  screenshots. **Not** calculated: the floating lights over the ground, quiet (mixed) paints, white-filled chips and
  pills, the search prompt, amber/coral/green text, and the hero's second page.
- **Not checked:** empty, loading, error, offline, gentle mode, over budget, a skipped meal, smallest iPhone, largest
  Dynamic Type, VoiceOver, Reduce Motion, Reduce Transparency, Increase Contrast, colour-blind view, scrolling
  performance, other rooms (that the defaults really keep their look), and the pages that now inherit the look without
  being designed (Kamra, Hét, sub-pages, drawers). No tests were run. Drawers still use `NK.ground`.
- The tinted tab bar and the "+" over the page are the existing controls; they were not changed.

## Preview flags and commands
- Calm is the default; `-etelSzin elenk` shows the lively values. `-etelMinta <absolute path to minta>` = the fuller library plus
  the real photos; the fuller day only when `-etelDay` is not set. Add `-previewDrinks YES` for drinks. The simulator
  app can read that host folder. Meal titles and numbers are invented.
- Launch: `xcrun simctl launch --terminate-running-process <udid> io.mrkuhne.boop -preview shell -previewHome etel
  -etelMinta <path> -previewDrinks YES [-etelTab Receptek] [-previewScroll 800]`, wait about 6 s, then
  `xcrun simctl io <udid> screenshot <file>`.
- States: `-etelDay empty|error|over`, `-previewRecovery YES`, `-previewRecipes empty`. No loading or failed recipe
  list flag was seen; add a DEBUG one if needed. Offline was not looked up.
- Build, from `ios/` with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`: `xcodebuild build -project
  Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,id=<udid>' -skipPackagePluginValidation
  -skipMacroValidation -derivedDataPath build/app > <scratch>/build.log`, then only
  `grep -E "error: |\*\* BUILD" | cut -c1-200`. `tools/sheet.swift` makes contact sheets.
- The simulator `Boop · etel-proba2` (8625F41E-7177-479C-BFCC-A0C2CF29A515) has the round-1 build with the calm default.
  Take it over for the rest of the spike (no other session uses it) and delete it at spike end.

## Next
The checks above on the calm strength → the owner's round-1
OK → round 2 (Kamra, Hét, one sub-page, one drawer) → second OK → accepted values and screenshots into the spec and bd.
Rules and scope: spec §5–§8 and the bd notes.
