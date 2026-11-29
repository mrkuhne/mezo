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

## Logged-meal cards (session 3, branch `claude/spike-boop-etel-szin-3-fc6647`) — layout picked, icon open
The owner found the logged-meal cards "a bit untidy" without saying what. `kor1-kartyak-elotte-utana.jpg` = before,
after, before, after (same invented day, iPhone 17 Pro Max, default text size). **The owner picked the tidier layout**
(spec §3.4).
- **Seen before:** the total and the rows' kcal ended at different x (44 pt „+" vs a narrow arrow); macro and points
  pills of different widths; picture and numbers centred, so they drift beside a long name and without points; nothing
  between the total and the meals. The x mismatch, the centring and the points pill are on main too; the spike added
  the macro strip and enlarged the picture.
- **Built (code default; `-etelSor regi` = before):** `EtelMa.tidyRow`, `EtelMacroLine`. Top-aligned, kcal + points end
  under the total, the arrow stands under the „+", plain points, macros in three equal columns with a dark ring around
  each dot, a line under the card head, picture 68 → 60 pt, no 3-line limit on names. No field or control was removed
  or moved elsewhere. Cost: names have about 35 pt less width, so medium names wrap sooner.
- Accessibility text sizes still use the old row (`looseRow`), only with the new spacing and lines.
- **Not checked on the new rows:** other screen sizes, any other text size, contrast, VoiceOver, swipe / long-press,
  the spec §6 states. No tests were run. The fallback drawings can mislead (chicken leg on „Proteinszelet", apple on
  „Banán" and „Étcsokoládé"); not changed.
- **Other Étel screens with logged meals:** Ma's ITALOK rows (looked at, aligned) and the Hét day sheet (looked at:
  uneven pills, scores aligned; its drawer still ends near-black, round 2). The meal's own page was not looked at.
- `-etelKartyak YES` (with `-etelMinta`, add `-previewScroll 720` / `1200`) = the varied day, `Etel/EtelMinta.swift`,
  DEBUG only. Simulator 8625F41E has this build.

### Owner feedback after the pick, built, waiting for the icon choice
Verbatim (2026-11-29): „mehet a rendezett. nekem az fura hogy a kcal / kcal keret nem egy sorban van, hanem kettőben.
meg az AI score lehetne valami saját ikonnal". Nothing in this section has been approved on screen yet.
- **One line:** „520 / 600 kcal", „700 kcal keret", „110 kcal" in every window card's head, also open windows. Two
  lines only at accessibility sizes. It has `minimumScaleFactor(0.8)`; whether it fits a small iPhone with MOST and
  four-digit numbers is not checked.
- **Score:** `EtelPoints` / `EtelScoreIcon` replace the visible word „pont"; VoiceOver still says „82 pont". Two icons:
  Boop's orb with a spark, filled to the score (code default, recommended), and a bowl with a spark (`-etelPont tal`).
  The kit's `StillOrb` was tried at 17 pt and dropped: too dark, its level unreadable. The icon is only on Ma's meal
  rows; the score ring on Receptek and Hét is unchanged.
- Images: `kor1-kartyak-ikon.jpg` = picked layout, orb, bowl, orb further down the page (91 and 42 points);
  `kor1-kartyak-ikon-kozel.jpg` = orb, bowl close up. „Zabpalacsinta gyümölccsel" still takes two lines.
- `looseRow` (accessibility sizes) also uses `EtelPoints` now; not looked at. Everything under "Not checked on the
  new rows" is still unchecked, plus the icon's contrast. Both builds passed; no tests were run.
- **Next:** the icon choice (then remove the other variant and record it in spec §3.4) → §6 states and contrast on calm
  → round-1 OK → round 2.
