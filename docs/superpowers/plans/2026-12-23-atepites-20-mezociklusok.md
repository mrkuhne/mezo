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
- **Elhagynám:** see „Dropped".

Parity count (rows = control, shown field, state or route of today's screens):

| Screen | Rows | Elöl | Ajtó mögött | Elhagynám |
|---|---|---|---|---|
| Home (with the Rutin-off rows, same condition as today) | 34 | 27 | 4 | 3 |
| Library, pick sheets | 10 | 0 | 10 | 0 |
| Details and menu | 27 | 22 | 2 | 3 |
| Closing report | 14 | 13 | 0 | 1 |
| Weekly review and its card | 30 | 30 | 0 | 0 |
| **Sum** | **115** | **92** | **16** | **7** |

### Dropped (only with his OK)

1. Home: the „Rekordok –" box (always empty; its explanation stays behind the info button).
2. Home: the small ring inside the current week (how much of the week has passed).
3. Home: the hint „Koppints egy hétre az összegzéséért".
4. Details: the split's name beside the length (the days are listed below).
5. Details: the reassuring sentences („Nézd át nyugodtan …", „Így ment, és innen …").
6. Details: „Zárójelentés és Boop értékelése" under the result.
7. Report: the one-line verdict on top (the first sentence of the evaluation right below it).

Merged, nothing lost: the details' second „Zárójelentés" button (the result card opens it); the six stat sheets into one.

### Decisions put to him

| Question | Proposal | Default if he says only „Mehet" |
|---|---|---|
| The weekly proposal has no live door | its card on the block's home while a block runs | build it |
| „Atlas javasol egy újat" and „Éves terv" in the library | drop both doors (starting belongs to the Rutin, year plan dropped); then `UjBlokk/` has no door with the Rutin on and row 22 can be hidden | drop, only in the new look and only while the Rutin is on |
| „Indítás" / „Újrafuttatás" on a template or closed run | keep: the Rutin wizard cannot start a saved template | keep |

## The ten checks (`elso-valtozat.md` §3), preview data

Ticked on home, library, details, report and weekly review: 1, 2, 3, 4, 5, 6, 7, 10. Two notes:
- **8:** no new picture; the weekly review uses the existing exercise scenes, a muscle without its own scene gets the
  nearest one.
- **9:** the details page is about two and a half screens (days and muscles); everything else is within two.

## Steps after the OK

1. The three decisions above; the weekly card must not make the page jump when it arrives after the page.
2. States: loading, error, offline, long pause, first and light week, missing report data, AI pending / off / failed.
3. Every entry with the switch on; one still with the switch off; smallest iPhone, largest text, Reduce Motion, VoiceOver.
4. Tests: pure text builders (week line, standing line, review words, dropped doors); both suites.
5. Fresh-context review (most capable model), fixes, books, merge, push, close.

## Kész, ha…

- [x] Parity: all 115 rows reachable or dropped by him, with a still or a test.
- [x] Running, planned, finished, discarded, paused and no block; first week with little data; light week.
- [x] Weekly review: every card and answer, accept all, keep all, take an answer back, finish, already applied, empty, error.
- [x] Report with missing data; evaluation pending, off, failed. Loading, error, offline on every page.
- [x] Entries with the switch on: Edzés tile, library, old area page and its weekly card, home's weekly card, report from details.
- [x] Switch off: old look unchanged (tests, one still).
- [x] Light and dark, largest text, smallest iPhone, Reduce Motion, VoiceOver labels; charts said in words.
- [x] No page scrolls past its content (found and fixed in the first cut: an empty foot took a whole screen).
- [x] BoopKit and app tests, codemap, lint-docs 0 errors; fresh-context review done.
- [ ] Books, merge, push, issue closed, backup, simulator deleted. Phone install: the coordinator, on his word.

## Amire most adsz engedélyt

- Merge to main and push, behind the switch (default off). No phone install, no server, data or API change.
- Picture budget 0 USD.
- Files: `ios/Boop/Porcelan/Mezociklusok/**`; the body pick in the six old files of this area; the shared books.
- The seven drops and the three defaults above.

## The owner's OK

„Mehet", typed by the owner in this row's session (2026-12-23): look, plan, the seven drops and the three defaults.

## Eltérések a tervtől

- **The tab bar steps aside.** Inside the Edzés tab the floating bar lay over the two buttons at the foot of the weekly review
  and of a block's details. New small part `pcOwnFoot()` (`BoopDesign/Porcelan/PCOwnFoot.swift`), one set in `PCChromeState`
  and one condition in `PorcelanShell`: a page with its own foot hides the bar while it is on screen.
- The details' menu is a short sheet (it was half empty), full height again at the accessibility sizes.
- An error over the foot's buttons stands on its own card, because the page scrolls under it.
- The details' lead button says „Pillanat…" while it works; „Indul…" was wrong while deleting.
- The independent review found four shown fields missing that were not among the seven drops; all are back: the start date of a
  running or paused block, how often a template has run, „nincs jelentés” on a closed run, the finished weeks in the report.
- The home's rows wait up to 1.5 seconds for the weekly card, and a late card comes under them.
- The weekly proposal is read again after a resume, and a closed run tints only the weeks it really finished.
- The weekly review froze for seconds at its first opening when the computer was very busy. Cause: a page opened with
  `navigationDestination(isPresented:)` from a page that was itself pushed. The review and the report now open by item
  (1 of 20 openings under the same extreme load, about 18 of 22 before); the rest is `mezo-r36n9.521`.
