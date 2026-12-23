# Átépítés 14b — Receptlista és receptimport · `mezo-r36n9.421.61`

> `/atepites` row 14b of `terkep.md`. The recipe list, the four ways a recipe comes in (link, text, photo, „Ezt
> főztem", the recipe workshop) and the per-ingredient review, in Atlas · Porcelán behind the „Új kinézet" switch.
> Switch off stays today's app exactly. One OK (look + plan); no picture spent.

## What this run covers

| Part | Today | New |
|---|---|---|
| Recipe list | `Etel/EtelReceptek.swift` | `Porcelan/Receptek/PRecipesPage.swift` |
| Import from a link, a text, a photo | `Etel/RecipeImport.swift` (`RecipeImportSheet`) | `PRecipeImport.swift` |
| „Ezt főztem" | `Etel/CookedCapture.swift` | `PCookedCapture.swift` |
| Recipe workshop | `Etel/RecipeWorkshop.swift` | `PRecipeWorkshop.swift` |
| The review and „Másik" | `Etel/RecipeReviewBody.swift`, `ReviewOtherPicker.swift` | `PRecipeReview.swift` |

Shared, unchanged: `RecipeImportModel`, `CookedCaptureModel`, `WorkshopModel`, `EtelStore`, `EvadStore`, the photo
pickers, the pantry form (`PantryAddSheet`, row 15's). Out: the pantry, the menu, the shopping list (row 15), the
Rutin wizard (row 28b). `PRecipeReview` + `PRecipeReviewFoot` take any `RecipeImportModel`, so 28b can use them.

## Entries

| Entry | With the switch on |
|---|---|
| Étel page | **new door** „Receptek" (nothing led here before) → the list |
| Étel search | a recipe still opens its page; the search is unchanged. Its door on the Étel page now reads „Keresés" (was „Receptek, ételek, kamra", which would repeat the door under it) |
| Menu page, „receptek" link | the list, with „Menübe jöhet" on once a recipe is chosen; the whole list while none is (was: the search) |
| Menu opened from the bell or the chat (`RoomEntry(.fuel, sub: "menu")`) | same page, same link |
| Weekly review's menu page | has no recipes link today; unchanged |
| The recipe workshop inside a wizard (`Rutin/RutinSteps`) | the switch sits in `RecipeWorkshopSheet`, so it is the new workshop there too |
| The chat | cannot open an import today; nothing invented |
| Old Étel room | only the old look reaches it (`PorcelanShell.roomPage` sends every food entry to `KajaRoot`) |

## Sorting (`elso-valtozat.md` §2): 71 shown rows — 41 elöl, 22 ajtó mögött, 8 elhagynám

**List (24)**
- *Elöl (15):* the four ways in · search and its clear button · „Menübe jöhet" filter · meal filters · picture · name ·
  Atlas's score · kcal, szénhidrát, fehérje, zsír · allergen and processing marks · loading, empty, no hit, error +
  „Újra" · the menu switch's problem line.
- *Ajtó mögött (3):* „Menübe jöhet" (the recipe's page, or a long press on the card) and its blocked reason · the meal
  it is for · the cooking time (both on the recipe's page).
- *Elhagynám (6):* the three totals on top · the meal-share bar · the „best three" shelf (the same recipes again) · the
  count at „A könyvtárad" · the counts in the filter chips · the grey lines under the four ways in.

**Import, „Ezt főztem", workshop (21)**
- *Elöl (19):* the three sources · link and text field · camera, library · „Kiolvasom" · what is being read · not a
  recipe / failed with the way back and what was kept · dictation with its states · photo strip, add, remove ·
  „Elemzés" · three starters · the talk · the plan with amounts and „nincs a kamrádban" · „Átnézem és mentem" · the
  photo promise („csak elolvasom, nem őrzöm meg").
- *Elhagynám (2):* the eyebrows („EZT FŐZTEM", „A TERV") · the grey line under each source.

**Review (26)**
- *Elöl (7):* name · servings · meal · each ingredient that asks something, with its answer (a doubtful amount is
  changed right there) · the ones that are fine · allergens on the ingredient itself, and one line naming the
  ingredients without full allergen data (today's separate box repeated the same marks) · the save with its reason for waiting, „és rögzítem mára", the
  left-out acknowledgement.
- *Ajtó mögött (19):* an ingredient's sheet: amount, what was read, „Másik", „Kamrába", the food facts, „Minden adat a
  kamrában", „Kiveszem" / „Visszateszem" · „Részletek": weight and whether it is an estimate, the steps, the source.

No control, input, route or state is dropped.

## Az én döntéseim

1. The review is sorted by what needs him: a card per open question on top, the rest one quiet list.
2. An amount is edited on the ingredient's own sheet; only where the amount itself is the question is it on the card.
3. **New guard:** a reviewed draft is never thrown away silently; closing asks first, and swiping down is off there.
   („Vissza a leíráshoz" / „Vissza a beszélgetéshez" go one step back at once, as today: what he wrote stays, the
   corrections of that review do not.) While a save is on its way the close waits for it.
4. **New help:** when the camera is refused, the page says so and leads to Beállítások (today: a black camera).
5. The four ways in sit in one row, so recipes start on the first screen on the smallest iPhone too.
6. Honey hue; scenes `recept` and `fozes`; „Linkből" wears the document icon (there is no clay link icon).

## Kész, ha…

- [ ] Parity: every row above reachable, stills or tests; the dropped rows are his OK.
- [ ] Switch off unchanged: app tests, one still.
- [ ] Entries: each row of the table proved.
- [ ] Looks: light, dark, largest text, SE, empty / loading / error / offline, no camera, keyboard up, Reduce Motion.
- [ ] VoiceOver labels; the figure hidden. Canon and first-cut checks ticked.
- [ ] The save sends today's request (`PReceptekTests.theSaveIsTodays`).
- [ ] Gates: BoopKit and app tests, `gen-codemap`, `lint-docs` 0 errors. One fresh-context review.
- [ ] Books; merged and pushed. Phone install by the coordinating session.

## Amire most adsz engedélyt

- Merge to main (no server change, no data change). Pictures: **none, 0 USD** (11,64 of 13 spent so far).
- Files of other rows: `Kaja/KajaPage.swift`, `Porcelan/Etel/PEtelPage.swift` (the door), one switch line each in the
  three old sheets. No phone install in this run.
