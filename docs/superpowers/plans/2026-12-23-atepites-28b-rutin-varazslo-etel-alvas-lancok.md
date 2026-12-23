# Átépítés 28b — Rutin varázsló: Étel, Alvás, Láncok (Atlas · Porcelán, behind the switch)

> bd `mezo-r36n9.421.47` · branch `claude/atepites-28b-rutin-varazslo-07d1fa` · skill `/atepites` · first cut = the spike (#292).
> **For agentic workers:** run inline (`superpowers:executing-plans`); one owner OK covers look and plan.

**Goal.** Steps 12–21 of the Rutin wizard in the Porcelán look, so the whole wizard exists, then `PRVReady` on in
release: with „Új kinézet" on, building or changing a Rutin runs through the new wizard and creates exactly what
today's does. Switch off = today's wizard, untouched.

## Architecture

- Same frame as row 28: `PRVWizard` drives the shared `RTWizardFlow` and `RTModel`; approve stays one
  `POST /api/seasons/rutin`. No server, API or data change.
- New views in `ios/Boop/Porcelan/RutinVarazslo/`: `PRVEtel` (Arány, Hatás, Étel show page, Étkezés), `PRVCelok`
  (Célok, goals sheet, Kiegészítők and its sheets), `PRVReceptek` (Receptek, fill, Kamra, workshop door), `PRVMenu`,
  `PRVAlvas` (Alvás show page, Alvás, day sheet, Láncaid). Pure builders in `PRVFoodLines` (`PRVLines`, `PRVMemo`),
  tested in `BoopTests/PRVWizardTests.swift`.
- Not ours, used as they are: the block builder steps 9–11 (row 21, `Blokkepito/`), the recipe workshop and the review
  of a recipe draft (row 14b, `Receptek/`; it swaps inside `RecipeWorkshopSheet`, so the wizard gets it without a
  change; `RTFillReview`'s place in `PRVFill` takes 14b's `PRecipeReview` once that is on main).

## Sorting (elöl / ajtó mögött / elhagynám)

| Page | elöl | ajtó | elhagynám | Proposed to drop |
|---|---|---|---|---|
| Arány | 14 | 1 | 3 | percent beside each gram; infos „A fehérje az alap", „A menü is ehhez igazodik" |
| Hatás | 10 | 0 | 2 | „Ha változik a heted"; „A célodat egyik sem lassítja" |
| Étel show page | 4 | 0 | 0 | — |
| Étkezés | 9 | 0 | 3 | 6:00 / 24:00 marks; „koppints, ha átírnád" (did nothing); the separate „A legjobbat kérem" button (the 4 key says „ajánlott") |
| Célok | 6 | 8 | 1 | „N kizárva" |
| Kiegészítők | 10 | 5 | 2 | the big count; „nem Boop ajánlásaként" |
| Receptek + fill | 23 | 0 | 0 | — |
| Kamra | 6 | 0 | 2 | „A kamrádból töltöttem be…"; „Ez később is megy" |
| Menü | 14 | 0 | 3 | calories under every day key; day name + day type head (VoiceOver has them); „N / M étkezés beosztva" (the bars and the open-slot pill say it) |
| Alvás show page | 4 | 0 | 0 | — |
| Alvás | 8 | 5 | 2 | the 24-hour strip with made-up times; the „7 ó 30 + × 6 perc" formula |
| Láncaid | 9 | 0 | 0 | — |
| **Sum (154)** | **117** | **19** | **18** | |

Behind a door: „Napi célok és korlátok" (goal, value, recommended, source, floor and limit groups, reset, EFSA / WHO);
„Miért pont ezek?" (evidence, source, why only these); own supplement form; „Egy napod" (his real times on a training,
sport or rest day).

## Fixed made-up values and dead ends (mezo-r36n9.510)

- The sleep day strip showed invented hours; „Egy napod" is built from his own wake, bed, meal and session times.
- A hard-coded 450-minute default in the sleep text is gone; the meal rows' chevrons that opened nothing are gone.
- „Forma pontszám" says Regeneráció, today's word.
- Kept as today and told to the owner: a swap on Menü changes only the preview; it is not sent on approve (sending it
  would be a server change).

## New patterns (kanon §10 after the OK)

1. **Day keys with fill bars**: a day's raised key with one short bar per meal, lit when it has a recipe.
2. **The chain as beads**: habits on a cord, a new one with „új", a tap leaves it out (struck through, „kimarad").
3. **A night in one well**: moon and bedtime, the cord of the night, sun and waking.
4. **Number keys with „ajánlott"** under the recommended one (meals a day, sleep anchor).

## Tasks

1. Owner's corrections from the OK; drop exactly the rows he agreed to.
2. Tests first: the approve request of the new wizard equals today's for the same answers (new and Módosítás);
   a new Láncaid habit is in the plan, a skipped one is not (421.52); draft kept over close and resume on a food step.
3. Picture, only if approved: one full-screen kitchen scene, man and woman, round `f28b`, `round_cap_usd` 0.30,
   `TOTAL_TARGET` 11.643 + 0.30 = 11.95 with his words. The sleep page keeps `pc-ind-hajnal`.
4. Take over 14b's review in `PRVFill` and row 21's pages in `builderStep` if they are on main by then.
5. `PRVReady` on in release as he decides about steps 9–11; the `mezo-r36n9.510` note updated.
6. Verification round, gates, fresh-context review on the most capable model, books, merge, push, close.

## Kész, ha…

- [x] **Parity:** every row above is elöl or ajtó mögött with a still or a test, or dropped by the owner at the OK;
      every control, input, route and state of steps 12–21 exists.
- [x] **Same result:** a test compares the approve request of the new and the old wizard; Láncaid habits kept (421.52).
- [x] **Switch off:** today's wizard unchanged (tests green, one still).
- [x] **Entries:** with the switch on every entry opens the new wizard: Ma card, Rutin page new and Módosítás, end of
      Indulás, chat plan card, and a half-done draft resumes on its step.
- [x] **Behaviour:** validation per step, back keeps answers, closing mid-way asks and keeps the draft, no recipes,
      empty pantry, failed loads, menu generated and swapped, workshop failing, own supplement added and deleted, sleep
      past midnight, approve failing / offline, keyboard on the number and name fields.
- [x] **Looks:** light, dark, the largest accessibility text, iPhone SE, Reduce Motion.
- [x] **VoiceOver:** every control labelled, moved texts carried by labels.
- [x] **Canon and first cut:** `kanon.md`, `docs/IZLES.md`, the ten checks of `elso-valtozat.md` §3 on every screen.
- [x] **Gates:** BoopKit and Boop suites; `gen-codemap`; `lint-docs` 0 errors.
- [x] **Books (last commit, after rebase):** `terkep.md`, `kanon.md` §10, `kepek.md` if a picture, `docs/IZLES.md` if he
      rejects something for good, `boop-ios.md`, roadmap row and milestone, `14-decisions.md`, `CODEMAP.md`.
- [ ] **Shipped** (all but the phone install, which waits for the owner's word): fresh review, merged `--no-ff` to main and pushed, issue closed, tracker backup; phone install by the
      coordinating session on the owner's word.

## Amire most adsz engedélyt

- Beolvasztás a fő ágba, a kapcsoló mögött; „Új kinézet" bekapcsolva az új varázsló nyílik.
- A 18 elhagyásra javasolt apróság elhagyása.
- Képkeret: legfeljebb 0,30 dollár (egy konyhai jelenet, férfi és nő); eddig 11,64 ment el, ezzel legfeljebb 11,94 a
  13 dolláros plafonból.
- A 9–11. lépés (blokképítő): ha az új még nincs a helyén, a mai nyílik meg a varázslón belül, amíg elkészül.

## Result (2026-12-23)

- Owner's OK: „Mehet, képpel". Built as planned; `PRVReady` is gone, the shared door opens the new wizard with the switch.
- Checks: BoopKit suite 2233 tests (the two known timing tests of `mezo-r36n9.217` red in the full run, green alone);
  the app suite and `PRVApproveTests` green; all pages in dark, light, the largest text and on the small iPhone; failed,
  loading and empty kitchen states; a live run through close, resume, change and approve on the sample data.
- Fresh-context review: 0 must fix, 7 should fix, 5 minor. Eleven fixed; one kept (below).
- Not checked: the approve against the real server (a test holds the request equal to today's), the phone.

### Eltérések a tervtől

- An unpicked eating style shows its split as a bar only (VoiceOver says the grams); its grams stand in the tiles on a tap.
- Waking can be stepped past midnight; it wraps instead of leaving the clock.
- „Miből áll a heted" no longer promises a week after the approve when no recipe is picked: none is made then, in either look.
- Unreachable recipes and pantry are said to be unreachable, not empty.
- DEBUG launches for the failed and empty kitchen reads (`-previewFail`, `-previewPantry empty`).
- Row 14b's recipe review and row 21's builder were not on main at the merge. The review came later the same day (`mezo-r36n9.421.67`);
  steps 9–11 open today's builder until row 21.
