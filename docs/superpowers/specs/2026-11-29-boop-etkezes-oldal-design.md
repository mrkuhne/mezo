# Boop Étel — the meal page in the recipe page's look, with the blood-sugar response card

> bd `mezo-r36n9.227` · epic `mezo-r36n9` · B4 Étel · 2026-11-29
> **Look approved** (spike round 2, decision #156, first recorded as #144, then #147: „Igen, jó így”). **Plan approved 2026-11-29**: „Igen, jó a terv”.
> Visual reference only, never merged: `spike/boop-meal-page`. Plan: `../plans/2026-11-29-boop-etkezes-oldal.md`.

## 1. Why

The owner finds the logged meal's page much plainer than the recipe page, and the web app's blood-sugar curve and its
explanation are gone. (The first report, "a meal cannot be opened", was clarified on 2026-11-29: it opens.)

## 2. Scope

**In:** `MealDetailPage` in the recipe page's style, built from components both pages share; the tappable blood-sugar
card in third place; all eight dimensions always visible; unknown fibre reads „nincs adat”.

**Out:** opening meals from Napló or Hét (**not approved**); any server, contract, scoring or AI change; a new
blood-sugar formula; the Étel colour refresh (`mezo-r36n9.229`, which waits for this merge); the recipe-only blocks
(log a serving, „Ha ma megennéd”, rank, vote, steps). General improvement tips get no card (#156).

## 3. The page, top to bottom

| # | Block | Content |
|---|---|---|
| – | Head | `NKAreaSubPage`, the meal's own photo if any; eyebrow „Étkezés” („Ital” for a drink); title `mealTitle` |
| – | Facts | pills: slot label, time, „N tétel” (hidden at 0); „EZ AZ ÉTKEZÉS” („EZ AZ ITAL”) and `EtelMacroTiles` |
| 1 | BOOP ÉRTÉKELÉSE | „erre az étkezésre”; rosette, verdict, reliability, summary |
| 2 | MIBŐL ÁLL ÖSSZE | eight coloured tiles in `etelDimensionOrder`; a tap opens that dimension's drawer |
| 3 | VÉRCUKOR-VÁLASZ | the band's word and the small curve; the whole card opens the blood-sugar drawer |
| – | MIBŐL ÁLLT | recipe parts under „<név> receptből”, then the other foods: name, amount, kcal |
| – | Action bar | Javítás · Törlés, as today; Törlés gets an opaque base so content does not show through |

**Accepted differences from the spike (owner, 2026-12-01, decision #177: „Maradjon így”):** less empty space below the
last card, no item count on „MIBŐL ÁLLT” (the pill at the top stays), and at the largest text size the amount and kcal
under the food name. Nothing else, and not the shared frame.

The page blurs behind an open drawer (no animation with reduced motion). A drawer is a real sheet: dragging it down
closes only the drawer, and the page keeps its scroll position (#143). Its one height is 85 %.

## 4. States

- **Words:** the headline is the first non-empty of coach tagline, then envelope tagline. With neither, the local
  fallback is „Erős étkezés.” (≥ 80), „Jó alap.” (≥ 60) or „Van rajta mit javítani.”. The summary is the first
  non-empty of coach summary, then envelope summary, else it is hidden. A failed coach load stays silent, as today.
- **Score without an envelope:** the points still show, all eight tiles read „nincs adat”, no reliability line.
- **No score:** the rosette shows „—”. With no tagline the headline is „Ehhez az étkezéshez még nincs pontszám.”,
  never a band. All eight tiles stay.
- **Missing or degraded dimension:** the tile shows „—”, VoiceOver says „nincs adat”, and it is never weakest or
  strongest. Its drawer opens. A degraded one keeps the server's own reason (today's behaviour); a missing one shows
  today's „Ennél az étkezésnél még nincs pontszám erre a szempontra — akkor jelenik meg, ha az étkezés pontozása
  megérkezik.”
- **Offline:** the page shows what is loaded; Javítás and Törlés are disabled with today's line.
  **Covering background (owner, 2026-12-01, decision #175: „Takaró háttér”):** only offline, the line and both
  buttons get an opaque `NK.ground` background with a soft top edge, so nothing of the page shows through them. Text,
  positions, sizes, dimming, taps and scrolling stay; the online look does not change; the shared frame is untouched.
- **Drinks** use the same page, with the „Ital” wording.

## 5. Dimension drawer (shared with the recipe page)

- **MIT MÉR** uses the meal copy (`mealDimensionMeasures`), **MIÉRT ENNYI** the server's sentence. A SZÁMOK and
  HONNAN JÖN follow when there is data. BOOP MEGJEGYZÉSE shows the coach's note, else the envelope's.
- **Names come from the app, not the server.** In the last 30 days, 4 of 30 production meals carry stored English
  labels („Fat quality”). Tiles, VoiceOver and the drawer title use `etelDimensionOrder`. Stored sentences and row
  names in those meals are not rewritten.
- **Macro shares are whole percents on the wire** (`MealScoringService` sends 31 for 31 %; the contract says %). The
  drawer multiplied by 100, and the preview fixtures used 0.28, which hid it. The shared drawer and the fixtures are fixed.
  Recipes are scored by the same service, so the recipe page very likely has this fault today (from the code; not
  seen live). This is the one intended change to the recipe page.
- **ÍGY JAVÍTHATÓ** shows only envelope tips that name this dimension. None of the 66 stored tips of the last 30 days
  does, and coach tips have no such field in the contract, so on meals it is normally absent.
- `context` gets „Napi helyzet” and the `clock-ink` glyph. It keeps the palette's rose, which `portion` shares; the
  two never meet on a meal.

## 6. Blood-sugar response

Port the web rule **unchanged**, except for the two differences at the end of this section. Read each source with `git show 'a88c6327a^:<path>'` (quote it: zsh):

- rule and tests: `frontend/src/features/fuel/logic/glycemicBand.ts`, `glycemicBand.test.ts`
- drawer and tests: `frontend/src/features/fuel/components/GlycemicGlass.tsx`, `GlycemicGlass.test.tsx`
- curve (`GLY_CURVE`): `frontend/src/features/fuel/components/folyadek/chips.tsx`
- texts, under `frontend/src/shared/i18n/messages/`: `fuel-logika.hu.ts` (`glycemic`), `fuel-etkezes.hu.ts` (`glu`);
  band words alacsony · közepes · magas. The close button says „Kész”, as in the approved spike.

Rules that stay:
1. Three bands. Never an index value, a glucose number or the words „glikémiás index”. The curve has a time axis only.
2. „Magas” is lilac, never an error colour, and no text blames.
3. Unknown sugar counts as 30 % of carbs, and the drawer says it is an estimate. Estimated sugar never leads to
   „Feleannyi édes rész”.
4. Unknown carbs: no band and **no card**. The wire always has a carbs number (required in the contract, not null in
   the database), so for a logged meal "unknown" means **it has no items**: a 0 there is an empty sum. The pure rule
   still takes optional carbs. A real 0 g is known and gives „alacsony”.
5. „Legközelebb”: never on the low band. Coach tips `nil` → the two best computed swaps and their joint result;
   non-empty → the coach's; empty → no section. Equal gains keep the web's candidate order.

Meal sugar and fibre are the sum of the known items, `nil` only when every item is unknown (the server's rollup). In
production most meals have at least partial data (28 have partial fibre with full sugar; 8 have neither).

**Deliberate difference, the low tip (owner, 2026-12-01, decision #165: „Igazodjon az ételhez”):** on the low band the web always
credited the protein and the fibre, even on a plate with 0 g fibre. Now the low tip fits the plate:

| Low band | Title | Body |
|---|---|---|
| known fibre ≥ 4 g **and** known protein ≥ 15 g | „Szép egyensúly” | „A fehérje és a rost lassan engedi fel a vércukrot: ez a tányér magától simít.” |
| anything else, also when either is unknown | „Enyhe válasz” | „Ez az étel várhatóan csak kicsit emeli meg a vércukrodat.” |

The limits are the mid band's own (4 g, 15 g), but here **both** must be reached. The level, curve, facts („rost 0 g”,
„nincs adat”), expectations, swaps and the mid and high tips are unchanged.

**Deliberate difference, unknown fibre:** when fibre is unknown, its fact reads **„nincs adat”**, not „0 g”. The calculation
still uses 0, so the band matches the web. A known 0 still reads „0 g”.

## 7. Structure

| Unit | Responsibility |
|---|---|
| `BoopCore/Etel/GlucoseResponse.swift` (new) | pure rule, texts, meal adapter, choice of the „Legközelebb” source |
| `Boop/Etel/ScoreBlocks.swift` (new) | rosette, bar, hero card, tile card, dimension names and glyphs, ingredient row; used by **both** pages |
| `Boop/Etel/ScoreDimensionDetail.swift` (renamed from `RecipeDimensionDetail`) | the one dimension drawer |
| `Boop/Etel/GlucoseViews.swift` (new) | curve, card, drawer |
| `Boop/Etel/MealScoreLogic.swift` (new) | the meal's headline, summary and points |
| `RecipeScoreCard`, `RecipeDetail` | use the shared units; no other change than §5's percents |

`MealCard` has no callers, and `MealDetail` is used only by `MealCard` and this page. Both go once the page no longer
uses them, and the text glucose tips go with them. `DimensionGrid`, `DimensionSelection` and `DimensionSheet` stay,
because the pantry page uses them.

## 8. Prior art and codebase terrain

- **Prior art:** the owner's own approved designs: the recipe page (`2026-11-27-boop-receptertekeles-design.md`,
  #140, #143) and the web card in §6. No new formula or interaction, so no new outside research was done for this
  spec.
- **Terrain:** `EtelMa` opens the page in a `.fullScreenCover`. `EtelStore.coach` holds the coach texts and
  `store.photos` the photos. `EtelSheetCard`, `EtelPill` and `EtelMacroTiles` already handle accessibility sizes.
- **Neighbours:** `.229` builds after this merge. `.230` owns the kit files, including `Area.swift`: use
  `NKAreaSubPage`, do not edit it.
- **Trap:** `.229`'s branch also uses decision numbers **#144** and **#145**, for other decisions. Whoever merges
  second must renumber their own and its references.
