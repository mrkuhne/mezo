# Étel colour spike — handoff 4 (mezo-r36n9.229, 2026-11-29)

**Start with the last section (session 4).** It replaces older lines here about the icon choice, `-etelPont`,
`-etelSor`, `looseRow`, `EtelMacroStrip`, the recipe row's wrapping pills and what is unchecked.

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

## Session 4 (branch `claude/spike-boop-etel-szin-4-a58750`): round-1 checks begun, round 1 NOT accepted
The owner was shown nothing and asked nothing in this session. No kit file was changed. The last build passed; no tests
were run. All screenshots use invented data.

**Built**
- The orb is the only score icon. Also removed: `-etelPont`, `-etelSor`, `looseRow`, `EtelMacroStrip`.
- Card head (`headLine` / `headStack`, `ViewThatFits`): one-line kcal + budget. Short of room, MOST moves above the
  name, then the total moves under the name on its own line. Number and budget split into two lines only if that line
  does not fit either. Before, a small iPhone showed „1 488 / 1 400 k…" beside MOST.
- Meal row: `tidyRow` is the picked layout. `stackedRow` (name and macros under the picture) is used at accessibility
  sizes, or where the name's longest word or the macro columns do not fit. The word is measured by a hidden last line
  in `rowName`; as the first line it pushed the name below the kcal's baseline. In `stackedRow` the line between meals
  keeps its 72 pt indent below accessibility sizes.
- `EtelMacroLine` can tighten or stack. Before, the small iPhone's whole page was too wide at the largest normal text
  size (xxxL).
- Kalória ring: more inner padding at accessibility sizes, because its text touched the ring. Gentle mode: the hero is
  no longer 40 pt shorter, which had cut off the ring's top. The same height rule is on main.
- Receptek: the carousel photo is in an overlay, because on the small iPhone it had widened the card over its
  neighbour. Recipe-row facts now run under the score ring: one line on the Pro Max, two on the small iPhone.
- DEBUG flags: `-etelAllapot toltes|hiba|offline` (`hiba` affects only the recipe list; `offline` is a faked read error,
  add `-previewOffline YES`), `-etelKartyak YES -etelNehez YES` (long names, four-digit numbers, scores 5 to 100),
  `-etelKartyak YES -etelKihagyva YES` (Tízórai and Vacsora skipped). „még 980" beside 7 217 eaten is only a mismatch
  in the sample data.

**Looked at** (Pro Max = 8625F41E, small = iPhone SE 3, 375 pt; default text size unless noted)
- Orb, Pro Max crops, `kor1-gomb-szintek.jpg`: 5, 25, 50 / 75, 100, 91. The quarter steps can be told apart, and the
  number is beside each. Fill contrast was not measured.
- Final head and row code, parts of Ma only (`kor1-ell-ma-meretek.jpg`): both phones at default size; the small one
  also at accessibility xxxL (AX5). On the Pro Max only the hero was seen at AX5.
- **Seen only before the last row fix:** xxxL text on both phones, MOST above the name, and the AX5 row on the Pro Max.
  Look at these again.
- Ma on the Pro Max, part of the page per state (`kor1-ell-ma-allapotok.jpg`): empty, error, loading, faked offline,
  over budget, gentle mode, skipped Tízórai. The gentle-mode ring in this image is still cut off; the first picture
  in `kor1-ell-receptek.jpg` shows the fix.
- Receptek: empty, loading, failed and faked-offline on the small iPhone, before the carousel and row changes (no
  image kept). After them: the filled page on both phones at default size and AX5 (`kor1-ell-receptek.jpg`).

**Open defects, not fixed**
1. Receptek at AX5: the score ring shows „…" instead of the number, on both phones. On the small iPhone, names break
   inside a word („Chiapud-ing" without a hyphen). Not checked whether main does the same.
2. Receptek hero at AX5: „83 pont" is a darker green than at default size. Measure its contrast.
3. Small iPhone carousel, default size: the facts end in „38 g feh…", although two lines are allowed.
4. When the recipe list fails or is offline, the page title says „Még üres a recepttárad", while the card below shows
   the error. That title text is on main too; whether main shows it on failure was not checked. This is a text/state
   problem rather than a colour one: raise it as a follow-up.
5. Seen but not investigated: at AX5 the shared tab bar cuts „Receptek" short.

**Not checked:** contrast on any screenshot (no measurement was made), including the orb; Receptek at xxxL; drinks,
water and supplements at larger sizes; open, MOST and skipped windows at AX5; skipped Vacsora; the hero's second page;
waiting or failed captures; a real network cut and cached content; VoiceOver; Reduce Motion; Reduce Transparency;
Increase Contrast; a colour-blind view; swipe and long-press; Instruments; whether other rooms kept their look; a
comparison of every control and data field with main. Round 2 has not started.

**Tools:** `etel-proba-4-eszkozok/` in the series' shared notes folder: `b.sh` (build + install), `shot.sh`, `size.sh`
(text size), `crop.swift`, and `con.swift` (contrast in a pixel box; it compiled but was never run or validated). The
shell scripts contain this worktree's path, this session's scratch path and the deleted SE's id: change them first.
`simctl` needs `DEVELOPER_DIR`. The small simulator made here is deleted: create a new one. 8625F41E has the last
build, at default text size; keep it and delete it at spike end.

**Next:** fix 1–3 → look again at the cases above → contrast and the remaining §6 checks → final images (none exist
yet) → ask for the round-1 OK, pointing out the one-line kcal and the cases where it moves or splits → round 2 → its
own OK.
