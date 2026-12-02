# Boop Étel — colour and life across the whole area

> bd `mezo-r36n9.229` · epic `mezo-r36n9` · decisions #140, #187–#195 (called #144 and #145 for the first two until 2026-12-02) · 2026-11-29 · **spec OK 2026-11-29**,
> both spike rounds accepted 2026-11-30 · plan `docs/superpowers/plans/2026-11-30-boop-etel-szin.md` (waits for its OK)

## 1. Intent — why
Owner, 2026-11-29: every Étel page, main and sub, feels „nagyon sötét és élettelen és színtelen"; the green
background is fine; „ez most csak UX UI kérdés". Before: `assets/etel-szin/elotte-1.jpg`, `elotte-2.jpg` (12 views,
sample data). The settings pages and the logged-meal page were reviewed in code only.

## 2. Goals · non-goals · anti-goals
**Goals:** colour visible on the first screen and after scrolling on every Étel page; each meal recognisable by its
own tone; works with or without a photo; more readable secondary text.
**Non-goals:** functions, page order, controls, data, scoring, server, other rooms, the green sky's own colours.
**Anti-goals:** garish or rainbow pages; meaning carried by colour alone; red as judgement (amber stays the weakest
tone); white cards; blur or material on each card; emoji; "Mezo" in a visible string; anything #119 or #142 retired.

## 3. Owner's decisions
1. Direction **B**, which contains A (#187). Green + honey + coral stay the main colours (#140).
2. Every existing recipe has a stock photo (#188, done: 30/30 in production, MD5 equal to the reviewed files).
3. Spike strength (#189): **calm** („Nyugodt", 2026-11-29), picked from `assets/etel-szin/kor1-parban-*.jpg`; the spike had
   recommended the livelier one. This is the strength only: the round-1 OK comes after the §6 checks. Values so far
   are the first (calm) ones in each `EtelLook.pick` of the spike's `ios/Boop/Etel/EtelLook.swift`; they became the
   accepted values with that OK (point 5).
4. Logged-meal cards on Ma (#190, #191): the **tidier layout** („mehet a rendezett", 2026-11-29), from
   `assets/etel-szin/kor1-kartyak-elotte-utana.jpg`. Picture and text start at the top; the rows' kcal and score end
   under the card's total; the arrow stands under the „+"; macros sit in equal columns without pills; a line parts the
   card's head from its meals. No field or control is removed. The same message asked for **kcal and its budget in
   one line** and **an icon of its own for the AI score**. Both are built. Score icon:
   the **orb with a spark, filled to the score** („Szikrás gömb", picked 2026-11-29); the bowl is dropped. The number
   always stands beside it. The notes record no OK for the one-line kcal. This is not the round-1 OK.
   **Changed 2026-11-30** (replaces „the rows' kcal and score end under the card's total" and „no field is removed" for
   the rows' kcal): „duplán van rajta a kcal szám... elég felső sorban a kcal, alatta legyen nagyban csak az AI score".
   The kcal stands only in the card's head, with only the score, large, under it. In a card with several
   meals each one's kcal also stands small beside its time (the owner's pick with the round-1 OK).
5. **Round 1 (Ma + Receptek) accepted** (#192) („Jobb oldali, elfogadom", 2026-11-30), with the one-line kcal: beside the meal's
   name where it fits, otherwise on one line under it; only at accessibility sizes may the number and its budget part.
   Images: `assets/etel-szin/kor1-vegso-{ma,receptek,kicsi-nagybetu}.jpg`. Accepted values: the calm ones in the spike's
   `EtelLook.swift`. Ground #2C5650 → #264C47 → #2A5750. Card gradients (from → to): base #2B665B → #235A56, hero
   #226B55 → #225966, breakfast #775A12 → #6E4A1A, morning snack #804C28 → #70402C, lunch #1F6B4D → #1C5D58, afternoon
   snack #8A4636 → #783A3C, dinner #78405C → #643A5C, drink #226865 → #21596A; a quiet card mixes 45 % of #28534D into
   them. Secondary text: white 90 %. Lit number #C6F5B8, „249 g" #FFC9B6. Land 0.4, faded at its lower edge. Photos keep
   their natural colours. Header: name and icons #0B2B27, shade #0F2F2B at 68 %, a soft dark patch (35 %) behind the
   orb's number; the sentence under the headline grows with the text size. Score on Ma: orb icon 30 pt, number 23 pt,
   growing with the text size. The §6 checks that were not done stay open (`assets/etel-szin/spike-atadas.md`,
   Session 6): they go to the plan's *Kész, ha…* list and the production build.
6. **Round 2 (Kamra, Hét, weekly menu as the sub-page, pantry item as the drawer) accepted** (#193) („elfogadom a 2. kört, mehet
   a terv", 2026-11-30, in the fő session). Images: `assets/etel-szin/kor2-vegso-{kamra-het,menu-fiok,kicsi-nagybetu}.jpg`.
   Accepted choices: a drawing and a colour per food group on rows, filter chips and the drawer; NOVA in its own
   blue-violet scale (#E3F5FF, #C4E4FB, #93C0F7, #B09DF8), always with words or „NOVA n"; Hét bars start at zero and are
   split protein, carbs, fat (from the bottom) by kcal share (4 · 4 · 9) with a legend, plain green without macro data,
   an outline for a gentle day, a white frame for today; the target number stands only in the line above the chart;
   weekly menu rows in their meal tone with the recipe's photo or a drawing; the pantry drawer's top card in its
   group's `deep` colour, 25 % mixed with #28534D. All 17 group colours: `EtelGroup.of` in the spike's
   `EtelLook.swift` at `8595ca6d8`. The OK covers the look of these four views, not the other Étel pages and drawers,
   and not the unchecked items of `assets/etel-szin/spike-atadas.md`, Session 7.

## 4. Approaches
| | What | Trade-off |
|---|---|---|
| A | Palette only in bars, rings, icons and charts | Fastest; the cards and page stay dark |
| **B (picked)** | A + tinted cards, food art, colour to the page end | Medium; needs an Étel exception and new art |
| C | Light cards, dark text | Largest; breaks with the other rooms, glare at night |

## 5. Design (owner OK 2026-11-29)
- **Meal tones:** breakfast honey, morning snack peach, lunch green, afternoon snack coral, dinner rose. The current
  meal has the strongest tint; skipped and still-ahead meals are softer but still coloured. Drinks and water: mint.
- **Macros, everywhere in Étel:** kcal green, protein coral, carbs honey, fat mint (`EtelPalette.dayMacro`), always
  with a label. Meal tone belongs to card surfaces, macro colour to data marks, so the shared hues do not mix.
- **Cards:** static tinted gradient fill with a matching edge; no blur. Strength is tuned in the spike.
- **Page and drawers:** the green fades gently to the end of the page and of every drawer, never into near-black.
- **Photos:** inside Étel content, food photos show in natural colour (no 0.8 saturation / −0.06 brightness). Sky
  photos keep their toning. A scrim stays wherever text sits on a photo.
- **Meal without its own photo:** when the meal is exactly one recipe, it shows that recipe's photo (display only,
  nothing is stored). Own photo first → recipe photo → drawn art.
- **Drawn food:** one hand-drawn family in the app's own icon style, picked by food group, coloured background. Used
  for new recipes without a photo, meals without one, and pantry groups.
- **Receptek:** larger photo area on the cards; category bar in the meal tones. **Kamra:** a colour and drawing per
  food group; processing level uses separate, labelled tones. **Hét:** kcal bars split by macro share of kcal; if a
  day has no macro data, a plain green bar; gentle and still-running days keep their outline. Weekly menu rows use
  meal tones. **Sub-pages** (recipe, logged meal, pantry item, composer, capture, settings, supplements): same cards,
  page end and macro colours. Settings stay calm, with accents only. The recipe evaluation's look stays.
- **Text:** small secondary text reaches at least 4.5:1 contrast on its real background.

## 6. States and quality bar
Empty, loading, error, offline, gentle mode, over budget; smallest iPhone; largest Dynamic Type; VoiceOver labels on
touched controls; Reduce Motion; Reduce Transparency and Increase Contrast; a colour-blind check (labels, plus
different lightness). Instruments on Receptek and Ma scrolling. Photos are downsampled and cached
(see `mezo-r36n9.61`), and cached content appears at once. Every existing control and data field stays.

## 7. Builder constraints and left to the builder
Étel-only: `ios/Boop/Etel/**` and `Hue.fuel`. A shared-kit change needs a parameter whose default keeps today's look.
Left to the builder: exact tint values, drawings, the food-group mapping and file layout, within the approved spike.
`mezo-r36n9.227` also edits Étel files: the spike may start, **the build waits for its merge**.

## 8. Order
Spec OK → spike (Ma + Receptek first; after its first OK Kamra, Hét, one sub-page, one drawer) → spike OK → plan with
*Kész, ha…* → plan OK → build.

## Prior art
One short search pass. The Apple pages below were cited in the recon report; no other app was examined.
- **Adopted:** glass takes its colour from what is behind it, so it needs colour there; use colour with a consistent
  meaning and never as the only signal ([Materials](https://developer.apple.com/design/human-interface-guidelines/materials),
  [Color](https://developer.apple.com/design/human-interface-guidelines/color)).
- **Deliberately different:** the same report says to keep Liquid Glass tint sparing. These cards are static fills
  in the content layer, not Liquid Glass; the bars and floating controls stay neutral.
- **Rejected:** colours taken from each photo (unpredictable, muddy) and animated meshes behind lists (one
  [forum report](https://developer.apple.com/forums/thread/772331) describes slow scrolling; unconfirmed).

## Codebase terrain
- Cards: `nkGlass` = white 7 % (`Napkelte/Glass.swift`), inner card = white 6 % (`NKSectionCard.swift`); page ground
  and `Hue.fuel` in `Tokens.swift`; photo tone, `NKCardPhoto` and `NKThumb` in `Etel.swift`. All but `Hue.fuel` are
  shared by every room. Page heads and sub-pages: `Area.swift`.
- `EtelPalette` is used only by `RecipeScoreCard` and `RecipeDimensionDetail`. `EtelMa.mealRow` shows only the meal's
  own photo; meal items already carry `recipeId`.
- Traps: shared-kit leaks; no Reduce Transparency handling in `ios/` today; extra blur hurts scrolling; regenerate
  CODEMAP after the merge. The recon skipped CODEMAP and the feature docs, so the plan must start with both.
