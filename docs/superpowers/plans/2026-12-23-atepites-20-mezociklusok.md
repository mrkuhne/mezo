# Átépítés 20 — Mezociklusok (map, first cut, plan)

> bd `mezo-r36n9.421.60` · branch `claude/atepites-20-mezociklusok-42d434` · skill `/atepites` · 2026-12-23
> The first cut is built behind the switch („Új kinézet", default off); this plan finishes it after the owner's one OK.

## Scope (the cut, `SKILL.md` §3)

| Piece | This run | Note |
|---|---|---|
| Home (`MezoHomePage`): running, paused, planned only, none; loading, failed, offline | yes | |
| Library sheet, pick sheet, the stat sheets | yes | the six stat sheets become one info sheet |
| One block's details (`MezoDetailPage`) and its „…" menu | yes | |
| Closing report (`MezoReportPage`) | yes | |
| Weekly review (`WeekReviewDeck`, `WeekReviewEntrance`) | yes | has no live door today, see Entries |
| Restart and close sheets, start today and delete on the home | no, hidden | only with the Rutin off (`RutinFeature.enabled` is on); the old sheets stay behind the same condition |
| Year plan (`EvesTervPage`), new-block wizard (`UjBlokk/`) | no | year plan dropped (owner); wizard is row 22 |
| `BlockLoadPage` + `MuscleWeeksPage` („Izmok ezen a héten") | no | only door is the old area page |
| Block builder (`BlockBuilderPage`) | no | row 21, same shared door |

## Entries

| Entry | Lands on | With the switch on |
|---|---|---|
| Edzés tab, Mezociklus tile (running or paused block) | home | new |
| Edzés tab, build card (no block) | Rutin wizard | unchanged |
| Old area page (a workout habit's „Rögzítem"), all tiles, hero's planned card | home, detail | new faces through the same body pick |
| Old area page, weekly card | weekly review | new; **the only door today** |
| Home, „…" | library: details, „Boop javasol" (→ `UjBlokk`, **still reachable**), „Éves terv" | new sheet |
| Closed run's details | report | new |
| Chat, bell, widgets, „+" panel | none lead here (`sub:"mezo"` is dead code) | none |

Production, read only: four weekly proposals so far, two applied, two never answered.

## How it is built

- Each old type picks its face in its own `body` (`PorcelanLook.on ? porcelainFace : classicFace`); one state, one model.
- New files in `ios/Boop/Porcelan/Mezociklusok/`, prefix `PMc`. Hue rose (`.load`), skin `.edzes`.
- The home gets a `WeekReviewModel` of its own from `plan`, for the weekly card (new door, needs his OK).

## Sorting (`elso-valtozat.md` §2)

- **Elöl, home:** block's name and state; the weeks as tappable bars with one sentence for the picked week; the main
  action (edit / resume / look); the weekly review's card when there is one; pause and save to template.
- **Elöl, details:** name, state, weeks; for a closed run the result card (door to the report); the days; the muscles;
  the bottom actions.
- **Elöl, report:** result, Atlas's sentence, planned and done sets per week, strength, own words, Atlas's words.
- **Ajtó mögött:** where he stands / what a pause does / the start date / the length (info button); templates, closed
  runs, planned runs, new block (library button); delete and template edit (menu).
- **Elhagynám:** see the list under „Dropped" once the first cut stands.
