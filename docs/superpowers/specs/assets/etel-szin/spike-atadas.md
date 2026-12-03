# Étel colour spike — handoff 5 (mezo-r36n9.229, 2026-11-29)

**Start with the last section (session 5), then session 4.** Session 5 replaces session 4's "Open defects", "Not
checked", "Tools" and "Next". Session 4 replaces older lines about the icon choice, `-etelPont`, `-etelSor`,
`looseRow`, `EtelMacroStrip` and the recipe row's wrapping pills.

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

## Session 5 (branch `claude/spike-boop-etel-szin-5-7ad608`): layout fixes, round 1 NOT accepted
Length guard fired: handoff. The owner was shown no images and asked nothing. No final images exist. The last build
passed; no tests were run. All screenshots use invented data. SE = iPhone SE 3 (375 pt), AX5 = the largest text size,
xxxL = the largest normal one.

**Fixed, and seen on screenshots taken after the fix**
- Session 4's defects 1–3. Score ring: the number is sized with the ring, and a small ring grows with the text up to
  66 pt (AX5, both phones, Receptek). **`EtelScoreRing` is shared**: Kamra, Hét, composer, recipe and pantry detail use
  it too and were not looked at. Recipe rows: name and pills go under the picture at AX sizes, or where the longest
  word does not fit (AX5 both phones). AX hero „83 pont" uses the same light green (`look.hot`) as the default size;
  its contrast is **not measured**. Carousel: cards take 0.74 of the width when the carousel is under 360 pt wide, so
  the first card's facts fit at default size on the SE (the other cards were not swiped to). Values joined by
  no-break spaces came later; only xxxL was captured after that.
- „ÚJ RECEPT" tiles: height follows the text, no 2-line limit on the subtitle, titles may shrink to 75 %. The fixed
  116 pt height is on main too. Seen at xxxL only, with „Receptműhely" partly behind the „+" on the SE; not seen at
  default size after the fix.
- „A KÖNYVTÁRAD" at AX sizes: „8 recept" moved under the head (SE, AX5).
- Ma at AX sizes (`rowOrStack`): open window, skipped window, drinks, water and supplements go under each other; the
  buttons no longer break. Seen at AX5: open window, water and supplements on both phones (water buttons on the SE
  only partly), skipped Tízórai on the SE, drinks on the Pro Max. The default-size HStacks were rebuilt with the same
  spacing, but **only supplements on the Pro Max were seen at default size afterwards**; xxxL was not seen afterwards.
- Page end: the mirrored land ended in a hard line at the real scroll end (the same mask and spacer are on main). New
  kit value `NKRoomLook.landFades`, default `false` = today's mask; only Étel turns it on. Seen on Ma: default size on
  both phones, AX5 on the Pro Max.

**Re-checked:** the cases session 4 saw only before its last row fix: Ma rows and heads at xxxL on both phones,
including MOST above the name, and the AX5 rows on the Pro Max. Also parts of Receptek at xxxL.

**One-line kcal, for the owner's question** (from the heavy sample unless noted)
| | Pro Max | SE |
|---|---|---|
| default size | not in this session's images; session 4 looked at it | same |
| xxxL | beside the name, four digits too; MOST moves above the name | one line, under the name |
| AX5 | under the name; „1 790 / 700 kcal" one line (normal sample), „1 698 / 1 400 kcal" two | under the name; „200 kcal keret" one line, „1 790 / 700 kcal" two (both normal sample) |
Suggested recommendation: keep this. It splits only where the line does not fit.

**Contrast: no app screenshot has been measured.** `ocr.swift` (in Tools) finds the words on a screenshot and prints
each one's contrast: the most common colour in the word's box against its most distant 1 % of pixels. On `val.swift`'s
synthetic image (flat background, 36 px text) it was within 0.02 of the calculated values for four strengths, after a
fix for an early reading about 2 % high. It was not validated on gradients, photos, smaller or thin text. Crowded
boxes, icons and the floating „+"/tab bar can mislead it, so check each low result by eye. It misses non-text (orb
fill against its card, bars, dots): measure those separately. Usage: `ocr 4.5 file.png …`.

**Compared with the merge base (`git diff`, `grep` counts):** the same number of button / tap lines in Ma (17),
Receptek (5) and PendingMeals (3). This was before the AX changes on Ma and was not run as a full comparison of data
fields. The reviewed diff lines showed no field removed; „pont" is now the icon, and the row's VoiceOver label still
says „pont" (code only). The kit diff was read, not run in other rooms: except for `landFades`, added later with its
own default, each new value falls back to the old one. `origin/main` had no commit touching `ios/Boop/Etel` or
`BoopDesign` since the merge base, at this session's start.

**„Még üres a recepttárad" on a failed list: in `origin/main`'s code too, by reading only.** A failed load sets
`recipesLoaded = true` and leaves `recipes` empty. `EtelRoom` passes that empty list to `etelTabVerdict`, which never
sees `recipesProblem`, so a first load that fails gets the empty title. It was not run on main. Not fixed in the
spike: report it with the round-1 result; it is in the bd note as a follow-up (no ticket created).

**Seen, not fixed**
- SE at AX5: „étkezésedről" breaks in the shared `NKAskRow`, and the capture-tile labels nearly fill their tiles.
- AX5, both phones: the shared tab bar cuts „Receptek".
- Drinks at AX5: „2" / „g fehérje" splits over two lines.
- Between meals on the Receptek list, `EtelMenuToggleRow` and the divider keep their 96 pt indent when a row stacks
  below AX sizes (code only).
- Default size, Pro Max: the supplement summary is cut with „…" (one-line limit, also on main).

**Not checked:** contrast; the six §6 states on this build (session 4's partial looks are the only ones); Receptek
end of page; drinks on the SE and skipped Vacsora at AX5; hero page 2 at default size; waiting or failed captures; a
real network cut and cached content; VoiceOver; Reduce Motion; Reduce Transparency; Increase Contrast; a colour-blind
view; swipe and long-press; Instruments; other rooms on screen; a full comparison of controls and data fields.

**Images** (check images, not final ones; each is older than any fix named after it)
- `kor1-ell5-receptek-alap.jpg`: default size, SE ×3 + Pro Max. Before the tile fix.
- `kor1-ell5-receptek-legnagyobb.jpg`: AX5, SE ×3 + Pro Max ×3. Before the „8 recept" move.
- `kor1-ell5-ma-legnagyobb-sorok.jpg`: AX5. First picture = the „8 recept" move; the rest = heavy Ma, before
  `rowOrStack`.
- `kor1-ell5-nagy-betu.jpg`: xxxL, top row SE, bottom row Pro Max. Before the second tile fix and `rowOrStack`.
- `kor1-ell5-ma-legnagyobb.jpg`: the last build. Top row SE, bottom row Pro Max: four AX5 pictures, then the
  default-size page end.

**Tools:** `etel-proba-5-eszkozok/` in the shared notes folder. `b.sh`, `shot.sh` and `size.sh` contain this
worktree's path, this session's scratch path and the deleted SE's id (D99C7DB5…): change them first. Compile the
`.swift` files with `swiftc -O`. A cold build took several minutes, so run it in the background; a later one fits in a
foreground call. `-previewScroll 99999` stops at the page end. A failed build does not stop `b.sh`: it installs the
old app, so read the `** BUILD` line. This session's SE is deleted. 8625F41E has the last build at default text
size; keep it, and delete it at spike end.

**Next:** default size and xxxL on both phones with this build (Ma rows, „ÚJ RECEPT" tiles, carousel) → contrast on
screenshots, including the orb and „83 pont" → the remaining §6 checks, saying what the simulator cannot cover → final
images → ask for the round-1 OK (one-line kcal, with the table above; report the title problem) → only then round 2 →
its own OK.

## Session 6 (branch `claude/spike-boop-etel-szin-6-2ac8a6`): ROUND 1 ACCEPTED (2026-11-30), hand-off to round 2
Last build passed; no tests were run. All screenshots use invented data.

**Looked at.** Default size: Ma and Receptek in five scroll steps each, Pro Max and SE (before the fixes below; the
steps overlap except on the SE's Ma, where water and supplements were captured but only run through the word tool).
xxxL and AX5: four steps per page on both phones, not to the page end. After the last change only these were captured
again: the final images, the page tops at AX5, gentle mode and over budget.

**Fixed.** Every new kit value defaults to today's look; only Étel sets them, and other rooms were not run.
- `headInk` (dark green): the room name and the header icons on the light sky. Only `NKAreaPage`; `NKAreaSubPage`
  keeps white icons, so **look at it in round 2**. The weak header was not caused by the spike (the sky and these text
  colours are the same at the merge base). Kamra and Hét share this header, so they get the change too.
- `headShade` (#0F2F2B at 0.68): a soft shade behind the header's words, plus a soft dark patch (0.35) behind the big
  orb's number. The patch is drawn only when `headShade` is set.
- `proseScales`: `NKHueText` (the sentence under the headline, `NKHighlight`'s text) has a fixed size, so it stayed
  tiny at AX5. In Étel it now grows. `NKHighlight`'s text also follows the room's `soft` strength.
- „249 g" #FFC9B6; the hero labels and „Menübe jöhet" use `etelSoft`; a drink's „2 g fehérje" stays together.
- Sample only: budget 3 600 and 325 kcal left, so the hero's numbers agree (eaten 3 275 with drinks).

**Contrast on real screenshots.** `ocr` agreed within about 0.04 with a separate pixel sampler (`px`) on four real crops
(sky, hills, hero card, glass chip), and two of those areas were also looked at enlarged. That covers these kinds of
ground, not every case; dots, icons and box edges still give false readings.
| | before | after |
|---|---|---|
| „Étel" in the header | 1.8–1.9 | 4.9 (SE reading) |
| „ÉTEL · MA / RECEPTEK" | 2.5–2.8 | 4.7–5.0 (both phones) |
| „249 g" | 4.15 | 4.8 (Pro Max) |
| „Menübe jöhet" | 4.4 | no reading under 4.5 (Pro Max) |
| gentle-mode sentence | 4.1–4.5 | no reading under 4.5 (Pro Max) |
| „83" / „pont" | not measured | 5.6 / 5.9–6.1 (Pro Max). On the SE the word tool had no low reading; the separate SE sample is invalid (its box cut the digits) |
| score orb icon on four card colours (3:1 needed) | fill 3.35–3.8, ring 5.7–6.5 | unchanged |
| big orb's number (27 pt, 3:1 needed): median / level at the lightest tenth of nearby pixels | 4.5–5.0 / 2.0–2.4 | 7.2–7.7 / 3.2–4.2 |
- Word-tool runs: Ma at four and Receptek at three default-size scroll steps on the Pro Max, the SE page tops and SE
  Ma at 1860, and the 12 state pictures. In the runs made after the fixes, small text under 4.5 was left only in the
  **shared tab bar's unselected labels** and the system clock (4.36). The other low readings were dots, bars, plus
  signs, and `I`/`1`/`O`/`Q` marks. These runs do not cover every scroll step, or text at xxxL and AX5.
- **Not fixed:** the unselected tab labels, about 2.4–4.5 depending on what is behind the bar. Every room uses the bar.
  It was not measured on main. Put it in the plan.

**Six states** (Pro Max, default size, top of each page, once): empty, loading, error, offline and gentle mode on Ma and
Receptek; over budget on Ma (two steps). Only defect: the gentle-mode text, fixed. `kor1-ell6-allapotok.jpg` was made
before that fix, the orb patch and `proseScales`. Ma's „error" is `-etelDay error`. Offline is a preview flag, not a real
network cut, and cached content was not tested. The failed and offline Receptek pages do show „Még üres a recepttárad"
(seen here; on main only from reading the code). Also seen: over budget, the title says „−120 kalória van még hátra",
and the spike does not change that line. Neither is fixed.

**One-line kcal:** the final SE pictures agree with session 5's table: beside the name at default size, one line under
the name at xxxL, and „1 790 / 700 kcal" on two lines at AX5.

**Left for the plan's *Kész, ha…* list and the production build (the fő session's call: deferred, not passed):**
VoiceOver, Reduce Motion, Reduce Transparency, Increase Contrast, the colour-blind check, scrolling performance in
Instruments, photo downsampling and caching.
**Also not checked:** the states on the SE or with large text; hero page 2 at default size; waiting or failed captures;
swipe and long-press; other rooms on screen; a full comparison of controls and data fields; `headInk` with Increase
Contrast.
**Seen at AX5, not fixed:** the shared tab bar cuts „Receptek", and „Szokásos" nearly fills its tile.

**Round 2 must look at:** the shared `EtelScoreRing` (changed in session 5) on Kamra, Hét and the sub-pages, and the
header on sub-pages (above).

**Final images:** `kor1-vegso-ma.jpg` and `kor1-vegso-receptek.jpg` (Pro Max, default size, three steps each);
`kor1-vegso-kicsi-nagybetu.jpg` (all SE: Receptek and Ma at default size, then Ma at xxxL and at AX5).

**Tools:** `etel-proba-6-eszkozok/` in the shared notes folder: session 5's tools plus `px` (separate contrast check),
`orb` (number on an uneven ground) and `cols` (icon fills). The `.sh` files hold this session's paths and ids.
**Simulators:** 8625F41E has the last build at default size: keep it. This session's SE (101F63D2) was deleted at the hand-off.

**Next:** round 2 (see the end of this section).

### Owner feedback on round 1 (2026-11-30), built; the variant was picked with the OK below
Verbatim: „duplán van rajta a kcal szám... elég felső sorban a kcal, alatta legyen nagyban csak az AI score". This is
not the round-1 OK.
- **Built as asked (code default):** Ma's meal rows no longer show their kcal. Only the card's head does. On the right
  stands only the score, large: the orb icon 30 pt (was 19), the number 23 pt (was 13). A meal without a score shows
  only the arrow there. The row's VoiceOver label still says the kcal (code only), and the meal's own page shows it
  (code only). The name's and score's tops are aligned now, not their baselines.
- **What it costs:** in a card with several meals the head is their sum, so one meal's kcal is seen only after a tap.
  `-etelTetelKcal YES` is an alternative for those cards only: „10:20 · 210 kcal" on the small time line. Recommended to
  the owner; they have not answered. Remove the variant they do not pick.
- Looked at: both variants on the Pro Max at default size; the default one on the SE at default size, xxxL and AX5.
  The alternative was not seen on the SE or with large text. Word tool on four of these default-size pictures: no card
  text under 4.5. The last build passed; no tests were run.
- Images: `kor1-pontszam-ket-valtozat.jpg` (left as asked, right with the small kcal). `kor1-vegso-ma.jpg` and
  `kor1-vegso-kicsi-nagybetu.jpg` were made again with the default; `kor1-vegso-receptek.jpg` did not change.

### Round 1 accepted (2026-11-30)
Verbatim: „Jobb oldali, elfogadom" = the right-hand picture of `kor1-pontszam-ket-valtozat.jpg` **and** the round-1 OK
for Ma and Receptek, which were shown together with the one-line kcal.
- The pick is now the only version and `-etelTetelKcal` is gone (the paragraphs above describe the two variants as they
  were shown): the kcal stands in the card's head, the right side of a row shows only the large score, and in a card
  with several meals each meal's kcal stands small beside its time. A card with one meal shows its kcal only in the head.
- Looked at after the change: Ma's cards at default size (Pro Max, SE), at xxxL (Pro Max, SE) and at AX5 (SE only).
  Nothing broke; at AX5 only the top of the time line of „1 120 kcal" was above the tab bar, and it was on one line. Word
  tool on three of these default-size pictures (two Pro Max, one SE): no card text under 4.5; the only other low hits
  are arrows (4.4–4.5, graphics need 3). The last build passed; no tests were run.
- **Accepted images:** `kor1-vegso-ma.jpg`, `kor1-vegso-receptek.jpg`, `kor1-vegso-kicsi-nagybetu.jpg`. Ma's pictures were
  made again with the pick after the OK, except Ma's top picture, which shows no changed row fully. The Receptek
  pictures were not changed.
- **Accepted values:** the first (calm) value of each `EtelLook.pick`, and the other values in `EtelLook.swift`; the main
  ones are in spec §3.5. The lively values behind `-etelSzin elenk` are still in the code, for comparison only.
- Every limit listed above stays open. „Accepted" covers the look, not the unchecked items.

**Round 2 (started by the fő session):** Kamra, Hét, one sub-page, one drawer, with its own OK. First look at what round 1
changed there but nobody has looked at: `EtelScoreRing` (Kamra, Hét, sub-pages), the new header on Kamra and Hét, and the
sub-page header (white icons, no `headInk`). Drawers were still on `NK.ground` in the first handoff. Take over
8625F41E, which has the last build at default text size. Follow-ups for the plan: the shared tab bar's labels, the two
titles, and the deferred list above.

## Session 7 (branch `claude/spike-boop-etel-szin-7-5294fb`): ROUND 2 ACCEPTED (2026-11-30), spike finished
Last build passed; no tests were run. All screenshots use invented data. Sub-page = **weekly menu** (meal tones and food
pictures together), drawer = **pantry item** (food-group colour, drawing and macro colours together).

**Built.**
- **Kamra:** `EtelGroup` = a drawing and a colour for each of the 16 categories + „Egyéb" (7 new drawings, `genfood.py`),
  on the rows, the filter chips and the drawer. NOVA has its own blue-violet scale (`etelNovaTone`: #E3F5FF, #C4E4FB,
  #93C0F7, #B09DF8), with words or „NOVA n" beside it. The group's name stays written. The macro dots and tinted add
  buttons follow Ma and Receptek.
- **Hét:** `EtelWeekBars` starts **from zero** (the old bars started at 85 % of the smallest value, which a split bar
  cannot do). From the bottom: protein, carbs, fat by kcal share (4 · 4 · 9), with a legend. Plain green without macro
  data, an empty outline for a gentle day, a white frame for today, which is still split. The target number stands only
  in the line above the chart (the second copy on the dashed line is gone). Protein bars are coral. Day cards, weekly
  averages, menu card and list card are coloured too. A day still ahead is no longer `.disabled`, which faded its text.
- **Weekly menu:** every meal row is in its meal tone, with its recipe's photo or a drawing. A snack labelled „Tízórai"
  gets the morning tone. The page sets `EtelLook.room` itself, so it looks the same from the Sunday review (not seen
  there). The swap drawer got the green ground (not seen). Menu card rows on Hét have drawings, not recipe photos.
- **Pantry drawer:** the top card wears the food group's `deep` colour, 25 % mixed with #28534D; `EtelMacroTiles` got
  `coloured` (default off), and only this drawer sets it, so the recipe page and the composer stay as they were. The
  evaluation's look is unchanged; at accessibility sizes only its sentence goes under the ring.

**Shared kit, default = today's look:** `NKSheetFrame` reads the room's `ground` and `headShade`, `NKAreaSubPage` reads
`headInk` and `headShade` (plus a second 70 % layer, because its eyebrow stands higher), and `-previewScroll` now works
on sub-pages. **This reaches every Étel sheet that uses `NKSheetFrame` and every Étel sub-page, also the recipe, meal and
list pages. Of these, only the weekly menu and the pantry item were looked at.** Other rooms were not run. Inside Étel,
the Kamra settings text and the „nincs adat" pills are now white 90 % (the pills may appear elsewhere in Étel).

**Looked at.** Pro Max, default size: all four views, with more scroll steps on Hét and in the drawer. SE, default:
all four. SE, xxxL and AX5: the four views were first seen before the layout fixes, and only the changed parts again:
at xxxL Hét numbers, the menu's day cards and Kamra's numbers; at AX5 the menu's day cards, Kamra rows and the drawer's
evaluation, and (before the last fixes) Hét numbers, chart, day card and Kamra's add buttons. No full page at AX5.
States, Pro Max at default size, once each: Kamra empty, loading, error, offline; Hét empty week, loading, error,
offline, no macro data (green bars) and one gentle day in the week; menu approved, seeding and none; an estimated
pantry item. Most were taken before the last small fixes (settings text, menu height, sub-page shade). „Offline" is a
preview flag, not a real network cut; cached content was not tested. The `-previewRecovery` picture only showed the top of Hét.
A day over its target is a bar above the line (Tuesday in the sample); no separate over-budget state was seen on the
four views. After the shared changes, Ma (one step) and Receptek (two) were looked at again at default size: no visible
change.

**Fixed from the checks:** Hét numbers (AX5) and Kamra numbers (xxxL) broke: one per line from xxLarge. Add buttons are
2 × 2 from xxLarge; their text shrinks to fit (not seen again at AX5). Kamra rows and menu rows stack at accessibility
sizes. The week's date, the chart's head and the menu card's head wrap (the menu card's head was not seen again). Menu
names get three lines. The sub-page eyebrow was about 3.6; it has no reading under 4.5 now. The drawer's eyebrow had one
3.3 reading („A"), and settings subtext 3.3–3.5; neither has a low reading now.

**Contrast, word tool on 18 default-size screenshots (11 Pro Max, 7 SE) after the last change.** Left under 4.5, besides dots, icons, misread
marks and text scrolled under the status bar: the clock and unselected labels of the shared tab bar (known), and **the small names in the
evaluation grid** („Rost & mikro", „Feldolgozottság · NOVA"…): **3.07–3.23, fails**. That is `DimensionGrid` in
`MealCard.swift`, which `mezo-r36n9.227` owns, so it was not changed. The separate pixel tool was not used in this
session. xxxL, AX5, colour marks (3:1) and the state pictures after the last fixes were not measured (an earlier run
on the state pictures found only the settings text and the menu eyebrow, both fixed since).

**Not checked:** everything on the deferred list in Session 6; the remaining views, states and text sizes above; protein
page 2 of the hero; the list card on Hét; the swap drawer; other Étel drawers and sub-pages with the new ground and
header; the menu from the Sunday review; past menu days; search results, catalogue rows and all 17 groups on screen;
a full comparison of controls and data fields.

**Follow-ups for the plan:** `DimensionGrid` names' contrast, after the `.227` merge; a failed or offline Kamra says
„Még üres a kamrád" (same kind as Receptek's wrong title; its copy was not changed here); at AX5 on the SE the
evaluation grid cuts names („Ajánlá sok") and the shared tab bar cuts „Receptek" and „Kamra". Session 6's follow-ups also stand.

**Images:** `kor2-elotte-utana-{kamra-het,menu-fiok}.jpg` (first look, before the fixes; „before" is the merge base with
the same shelf, week and menu samples, and the orb's 74/81 differs only because the day sample does);
`kor2-vegso-{kamra-het,menu-fiok}.jpg` (Pro Max, after the last change); `kor2-vegso-kicsi-nagybetu.jpg` (all SE: four
at default size after the last change, two at xxxL, three at AX5 from slightly earlier builds); `kor2-allapotok.jpg`
(only the green bars are from the last build).

**Preview flags added:** `-etelHetMa 5` (the sample week seen on its sixth day), `-etelHet ures|nincsmakro`,
`-etelAllapot ures` (empty shelf; its other values now also cover shelf and week), `-etelSheet menu|list|kamra-fish`,
`-evadMenu approved|seeding|none` (existing). **Tools:** `etel-proba-7-eszkozok/` (`nezetek.sh` takes the seven main pictures).
**Simulators:** 8625F41E has the last build at default text size: keep it until the round-2 OK, then delete it. This
session's SE (7F5576EE) is deleted.

### Round 2 accepted (2026-11-30)
Verbatim, in the fő session: „elfogadom a 2. kört, mehet a terv". Both rounds are accepted, so the spike is finished.
- **Accepted images:** `kor2-vegso-kamra-het.jpg`, `kor2-vegso-menu-fiok.jpg`, `kor2-vegso-kicsi-nagybetu.jpg`. The
  `kor2-elotte-utana-*` pictures are the first look, not the accepted one.
- **Accepted values and choices:** this section's „Built" list, as the code stands at `8595ca6d8` (`EtelGroup`,
  `etelNovaTone`, `EtelLevelBar`, `EtelWeekBars`); summary in spec §3.6. The „waiting for the OK" wording above is history.
- The OK covers the look of the four views. Every „Not checked" item and the `DimensionGrid` failure stay open and go to
  the build plan, `docs/superpowers/plans/2026-11-30-boop-etel-szin.md`.
- **Simulator:** the fő session deleted 8625F41E-7177-479C-BFCC-A0C2CF29A515, as bd note 21 announced (reported by the
  fő session, not checked here). Every older line that says to keep or take it over no longer applies.

### Which pictures are here (build step 1/10, 2026-11-30)
Only the accepted and comparison pictures named in the plan, `minta/`, the credits and the rollback were brought over
from the spike, by path. The other pictures this file names (`kor1-elenk-*`, `kor1-nyugodt-*`, `kor1-ell*`,
`kor1-gomb-szintek.jpg`, `kor1-kartyak-ikon*`, `kor2-allapotok.jpg`, `kor2-elotte-utana-*`) stay on the pushed spike
branch `claude/spike-boop-etel-szin-7-5294fb` (`8595ca6d8`). That branch is never merged.
