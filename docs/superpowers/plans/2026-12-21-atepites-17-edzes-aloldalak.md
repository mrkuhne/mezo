# Átépítés 17 — Edzés aloldalai (first cut + plan)

> bd `mezo-r36n9.421.43` · branch `claude/atepites-17-edzes-aloldalak-491b69` · skill `/atepites` · 2026-12-21
> The first cut is built behind the switch („Új kinézet", default off); this plan finishes it after the owner's one OK.

## Scope (the cut, `SKILL.md` §3)

| Piece | This run | Where else |
|---|---|---|
| Swap sheet („Mit csinálsz ma helyette?", day and whole block) with the shared exercise finder, its exercise page, rows and suggestion cards | yes | the finder is also opened by the day editor and the custom workout (row 21's pages): they get the new face too |
| Records sheet („Rekordok") | yes | |
| Technique sheet and its video (all states) | yes | also opened from the exercise settings (row 21) |
| Gym („Mi van a termemben") | yes, with a new door to „Pihenő vége" | |
| „Pihenő vége" | yes | today it has no live door in either look; the new gym door restores one |
| Other day („Melyik napot csinálod ma?") | yes | |
| „A terv szerint csináltam" (`WorkoutAsPlannedSheet`) | no | `mezo-r36n9.509` designs its door on the Edzés page; a Porcelán draft is in commit 048149624 |
| „Aznapi mozgás" page + the „Egyedi edzés" list page | no | new map row 17b (≈ 900 lines, blocks shared with the ceremony of row 19) |
| Custom workout editor (`BlockBuilderPage .custom`) | no | row 21 |
| Player technique pieces (`PlayerTechnique.swift`) | nothing to do | row 18 already has their Porcelán twins |

## How it is built

- Each old sheet type picks its face in its own `body` (`if PorcelanLook.on { porcelainFace } else { classicFace }`): one state,
  one store, every caller lands on the new face. `ExerciseFinder` hands its inputs to `PExerciseFinder` with its own
  bindings (selection, path, filters) — a binding read through a stored copy is stale.
- Call sites that wrapped a VK sheet style use `edzesSheetStyle` (Porcelán style + Edzés skin when on, VK when off).
- The player's four sheets (swap, records, technique, gym) are routed in `PWorkoutPlayerSheets.swift` with the
  Porcelán style.
- New files: `ios/Boop/Porcelan/EdzesAloldalak/` — `PAloldalParts`, `PRecordsSheet`, `PEdzesSettings` (gym, rest end,
  other day), `PTechniqueSheet`, `PExerciseFinder`, `PFinderDetail`, `PSwapTop`.

## Sorting (`elso-valtozat.md` §2)

About 110 shown items: about 97 in front, 1 behind a door, 12 proposed for dropping.

- **Behind a door (new):** „Pihenő vége" sits in the gym sheet as its own row (today unreachable).
- **Proposed for dropping (owner decides at the look OK); VoiceOver keeps the first three and the „Ezt cseréled" word:**
  1–3. Records: the dates under „Összesített csúcs", „Becsült egyismétléses maximum", „A legtöbb egy edzésen".
  4. Finder: the summary line „N gyakorlat · Hát, a termedben" (the chips already show the filter).
  5. Finder: the count beside each muscle group's head.
  6–9. The small eyebrow over the titles: „Edzés közben", „Mezociklus végéig", „Edzés · beállítások", „Másik nap"
     (the title already says it).
  10. Technique: „A képek a gyakorlattárból jönnek."
  11. Exercise page: the grey labels under the three facts (now one line each, e.g. „közepesen fárasztó").
  12. Swap: the „Ezt cseréled" label over the outgoing exercise (the swap icon beside it says it).

## First-cut checks (`elso-valtozat.md` §3)

All ten ticked on every screen, with two notes:
- §9 (one or two screens): the finder is a full list by nature — it follows the approved long-list-with-search
  pattern (`PEtelSearchPage`), the suggestions lead.
- §8: the rest-end alarm choice uses the clay clock as a stand-in (the set has no alarm icon); picture budget 0, so
  it stays the clock.
- §10: the simulator panel could not be attached (access not granted in this session); the simulator
  „Atlas · Edzés aloldalai" is left on the swap sheet.

## *Kész, ha…*

- [x] Parity: every row of the map's parity list reachable (still or test), the 12 above dropped only on his word.
      → the review found 6 shown texts missing outside the 12; all restored.
- [x] Switch off: old swap, records, gym, technique, finder unchanged (app tests pass; stills taken 2026-12-21).
      → app suite 1390 green.
- [x] Entries: with the switch on, the player's swap / records / technique / gym (also during rest), the Edzés page's
      gym and other-day doors, the day editor's finder and the exercise settings' technique land on the new faces.
      → swap and settings also seen from the block builder; the technique from the exercise settings and closing back into the player only read in code.
- [x] Looks: light and dark, accessibility XXXL, iPhone SE (3rd gen), empty / loading / error / offline states
      (search with no result, swap without suggestions, records with none, video offline / failed / save failed,
      gym with nothing missing), Reduce Motion.
      → stills; Reduce Motion read in code only.
- [x] VoiceOver: every control labelled; dropped texts carried by labels where listed; figures hidden.
      → labels read by the tests and the review; not walked with VoiceOver itself.
- [x] Canon: one tinted card per sheet, rose (Edzés) hue, one scene, symbols through `PCSymbol` where the set knows them.
      → after the review a picked suggestion no longer adds a second tinted card.
- [x] Gates: `xcodebuild test` BoopKit and Boop (flaky `EsteFlowTests` / kit timing re-run alone); `gen-codemap`;
      `lint-docs` 0 errors.
      → kit 2207 (3 timing suites re-run alone), app 635 + 755 (EsteFlowTests re-run).
- [x] Review: one fresh-context review on the most capable model with the parity map and the diff.
      → 15 findings, all fixed.
- [x] Books (last commit, after rebase): `terkep.md` row 17 `kész` + row 17b; `kanon.md` §10 if a new pattern;
      `docs/features/boop-ios.md`; roadmap milestone; decision in `14-decisions.md`; `docs/CODEMAP.md`.
      → #302.
- [ ] Shipped: merged `--no-ff` from detached `origin/main`, pushed, primary checkout fast-forwarded, issue closed,
      tracker backup committed, `bd dolt push`. Phone install: by the coordinating session on his word.

## Amire most adsz engedélyt

- Merge to main and push.
- Picture budget: 0 USD (ledger stays at about 10.94 of 13).
- Files another issue owns: `ios/Boop/Porcelan/EdzesKozben/PWorkoutPlayerSheets.swift` (row 18, closed) — the four
  sheet arms; `ios/Boop/Edzes/EdzesRoom.swift` — three sheet-style lines.
- No phone install by this session.
