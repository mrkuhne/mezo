# Átépítés 14 — Étkezés és recept oldala · `mezo-r36n9.421.45`

> `/atepites` row 14 of `terkep.md`. One logged meal's page and the recipe page, with the pages and sheets behind their
> doors, in Atlas · Porcelán behind the „Új kinézet" switch. Switch off stays today's app exactly. One OK (look + plan);
> no picture spent.

## What this run covers, what goes to its own row

| Part | Size today | This run |
|---|---|---|
| One meal's page (`MealDetailPage`) + score dimension drawer + glucose drawer | ~700 lines | yes |
| Recipe page (`RecipeDetailPage`) + its score card, allergens, steps, history | ~1 250 lines | yes |
| Recipe import (link / photo / text + per-ingredient review) and the Receptek list | ~1 360 lines | **new row 14b** „Receptlista és receptimport" |

With the switch on there is no way to the Receptek list or the import today (only the old Étel room has them), so 14b
is a real gap, not a polish item; it is the next run of this area.

## Entries — the door is the old page type itself

The switch sits at the top of `MealDetailPage.body` and `RecipeDetailPage.body` (the old branch byte for byte, renamed
`classic`); the new face is an extension in `ios/Boop/Porcelan/EtelOldalak/`, sharing every store, state and function.
So every host lands on the new page without a change of its own:

| Entry | Host | With the switch on |
|---|---|---|
| Étel page: a meal row (`PEtelMealShelf`) | `KajaItemPages` | `PMealPage` |
| Étel page: a meal of the day score page / a factor page | `KajaItemPages` | `PMealPage` |
| After logging: the moment sheet's „Részletek" | `MealMomentDetail` (cover; gets a `NavigationStack` with the switch on, for the inner pages) | `PMealPage` |
| Search: a recipe row | `KajaItemPages` (`openSearchRecipe`) | `PRecipePage` |
| Old Étel room: Receptek list (old look only today) | `EtelRoom` | `PRecipePage` once 14b gives the list a way in |

Checked and **not** an entry today, in either look: Ma and Napló open no meal (the Ma timeline shows the day's brief,
not a food meal); a recipe the chat proposes opens the chat's plan page (row 3b). Nothing is invented here; a meal door
on Ma / Napló is offered as a follow-up.

## Sorting (`elso-valtozat.md` §2): 58 shown rows — 23 elöl, 23 ajtó mögött, 12 elhagynám

**Étkezés (23):**
- *Elöl (9):* his photo · title · Atlas's score seal (small still spark) · the verdict word · Atlas's sentence ·
  protein, carbs, fat, kcal in one line with their clay icons · Javítás · Törlés (undo toast, as today) · the offline line.
- *Ajtó mögött (8):* „Miből állt" (recipe groups, amounts, kcal per item) · „Miért ennyi?" (eight dimensions with bars
  and points, weakest / strongest, confidence) · a dimension's sheet (what it measures, why so much, the numbers,
  source, how to improve, Atlas's note) · „Vércukorhatás" (its word and headline on the door; the sheet: curve, facts,
  estimate, what you will feel, now, next time flatter, disclaimer).
- *Elhagynám (6):* the slot pill („Vacsora") · the time pill (already decided: no time of day) · „N tétel" · the
  „EZ AZ ÉTKEZÉS" heading · the „erre az étkezésre" label · the rosette drawing (the seal says it).

**Recept (35):**
- *Elöl (14):* photo · name · score · verdict · Atlas's sentence and its states (writing, late + „Megnézem újra",
  error + „Újra") · per-serving macros with a „1 adag" mark · time · servings · category · „Megeszem 1 adagot" · the
  attention marks (contains / may contain an allergen, highly processed) · photo menu (take, choose, delete + its
  confirm) · „Mikor etted" button · „Menübe jöhet" switch (with its blocked and problem lines).
- *Ajtó mögött (15):* „Hozzávalók" (amounts, allergen facts: tartalmazza / nyomokban / nincs adat, the no-data note,
  processed marks) · „Elkészítés" (prep + cook time, numbered steps, source link) · „Miért ennyi?" (dimensions and
  their sheet, confidence, fits-for line, „Ha ma megennéd" day impact, rank among his recipes and its standout,
  „Így lenne jobb" tips, processing level, „Hasznos volt?" vote) · „Mikor etted" (**all** logs, not just six).
- *Elhagynám (6):* the „Receptek" crumb and „RECEPT" eyebrow · the „EGY ADAG" and „BOOP ÉRTÉKELÉSE" headings · the
  rank dot strip (now one sentence) · the second „N× etted" on the rank card · the legend „eddig ma / ez a recept"
  (the bars are labelled) · the „egy adagra" label.

No control, input, route or state is dropped.

## The owner's round, 2026-12-22 (overrides the sorting above)

> „tetszik, de subtlte nem kell a kártyákra elég a cím. a makrók, kcal, és a miért ennyiben lévő értékelések viszont
> jöjjenek ki a főloldalra kérlek , az az eredetiben tetszett."

- Doors show only their name; their state is VoiceOver's value.
- Energy and the three macros: four pressed-in tiles on the page (`PEOMacroTiles`), out of the lead card. On a recipe
  under the head „1 adag".
- The dimensions: raised tiles on the page, four in a row (`PEOScoreTiles`), a tap opens the same sheet. The page
  behind „Miért ennyi?" is gone; how sure the score is moved into the dimension's sheet.
- The recipe's other blocks (good for, „Ha ma megennéd", rank, tips, processing, vote) stay one tap away, behind
  „Illik a napodba?".

Second round, the same day, his answer to „Mehet így a két oldal a végéig, a fő változatba olvasztással együtt?":

> „oksa, szerintem ne legyen hero kártya a felső hanem full screen width legyen"

- No lead card: the photo runs edge to edge from the screen's top, behind the status bar and the round buttons, and
  melts into a full-width honey light; seal, name, word and sentence stand on the page. Without a photo the light alone.
- `PCPage` (kit) gains `shelfAfter` (default 6, unchanged elsewhere): the header's shelf waits until the photo is gone.
- This is the OK for look and plan, with that change.

## Az én döntéseim

1. **The top = the food, full width, no card:** his photo, then seal, name, word, sentence.
   No character scene on these pages (the food photo is the picture, `kanon.md` §6). Without a photo the card starts
   at the seal.
2. **Three or four doors** (raised tiles with a clay icon and the name only) carry everything else; each opens its
   own page, the bottom bar stays.
3. **„Megeszem 1 adagot" sits in the page** under the lead card (the bar is visible on these pages, a pinned button
   would cover it).
4. **Delete stays one tap with the undo toast** (today's behaviour, no new confirm). Portion scaling does not exist
   today; nothing invented.
5. **Allergen mark:** a drawn warning sign in the attention well (no clay icon exists for it; no picture spent).
6. Clay icons reused: basket (ingredients), clipboard (steps), target (fits your day), pulse (glucose), clock (when), camera. On the score tiles:
   chart (macros), flask (processing), heart (salt, sugar), jar (fibre), half avocado (fat), leaf (plants), bolt (density),
   sun (the day), cutlery (portion).

New patterns (two): **the full-width food-photo top** and **the score tiles** (with the value tiles above them).

## Kész, ha…

- [x] Parity: 58 rows; 12 dropped as listed to the owner, the rest reachable (his round moved values and score parts to
      the page). Stills, the review against the list, `PEtelOldalakTests` 7 / 7.
- [x] Switch off: app tests pass, one still of the old page, clean in the review.
- [x] Entries: the switch sits in the two old page types, so every host lands on the new page (read in code); tried live:
      the moment's „Részletek" cover. The meal row and the search row were not tapped live.
- [x] Looks: light, dark, largest text and SE, with and without photo, no score, writing, error, offline. Reduce Motion
      is handled in code (no pull-down stretch), not tried live.
- [x] VoiceOver: labels and values read in the accessibility tree; no walk with VoiceOver speaking.
- [x] Canon: honey, clay icons from the set, drawn controls; no coloured lead card, on the owner's word (#298).
- [x] Speed: the large photo loads behind the cached one; no measurement; a recipe with very many ingredients not tried.
- [x] Live on the simulator: a door opened while the recipe loads fills by itself, swipe back, delete and Visszavonás.
- [x] Gates: BoopKit 2207 and app 1358 tests; one timing test failed in each full run (`LearningPauseTests`,
      `EsteFlowTests` = `mezo-r36n9.501`) and passed when run alone. `gen-codemap` current; `lint-docs` 0 errors (two stale docs of the
      companion area are not this run's).
- [x] Books: map (14 kész, 14b new), canon §10 (three patterns), `kepek.md`, `IZLES.md`, `boop-ios.md`, roadmap, #298.
- [x] Shipped: merged to main. Phone install by the coordinating session, on the owner's word.

## Amire most adsz engedélyt

- Merge to main (no server change, no data change).
- Pictures: **none, 0 USD** (eddig ~10,94 a 13 dolláros keretből, ez nem változik).
- Files of another issue: `ios/Boop/Kaja/KajaPage.swift` (row 12, done: a preview-only hook that opens a meal or a
  recipe for stills); `ios/Boop/Etel/MealMomentDetail.swift` (the post-logging „Részletek" cover: a navigation frame
  around the page, switch on only).
- No phone install in this run.
