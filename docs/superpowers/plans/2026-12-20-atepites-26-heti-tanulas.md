# Átépítés — 26 Heti tanulás (`mezo-r36n9.421.34`)

> Map row 26 of `.claude/skills/atepites/terkep.md`. One rebuild unit (~650 lines of old view code, one page and two
> sheets), no new picture, no hot spot. The first cut behind the switch is on `feat/atepites-26-heti-tanulas`.

## What the area is today

**Screens:** `HetiTanulasPage` (page; loaded · loading · empty „Még nem tanultam" · offline · an older week · no day
data · day error), `TDDaySheet` (a day's mark: ask · busy · error · offline · done with the base before/after or the
formula line). `MaTanulasCard` in `HetiTanulasParts.swift` is dead code (nothing opens it) and stays as it is.

**The card** is already Porcelán in both done places: `PMaTanulasCard` on Ma (A2) and the raised tile on „A heted"
(row 5, using the shared tested `aHetedDayMarks`). Nothing to rebuild there.

**Entries** (all reach the page through `HetiTanulasPage`):

| Entry | Route | With the switch on |
|---|---|---|
| Ma's weekly card (`PMaTanulasCard`, old `MaTanulasScene`) | `push(.testadatok(.het))` → `TestadatokRoot(start: .het)` | new page |
| „A heted" Heti tanulás tile (both looks) | `onHeti` → `push(.testadatok(.het))` | new page |
| Testadatok page's learned-base card (`PTestadatokRoot`, old `TestadatokRoot`) | `navigationDestination` → `HetiTanulasPage` | new page |
| `-previewTestadatok het` | `push(.testadatok(.het))` | new page |

**The door:** `HetiTanulasPage` becomes a thin door (`PorcelanLook.on` → `PHetiTanulasPage`, else
`HetiTanulasClassicPage`, the old page renamed, body unchanged). No caller, no row-25 file and no shell file changes.

## The new screens (`ios/Boop/Porcelan/HetiTanulas/`)

- `PHetiTanulasPage`: head back · wordmark · „i"; the page lead „Heti tanulás" with the `merleg` scene; **the one
  coloured card** (lead well): week, status pill, the old base struck through, the new base big, the step with a drawn
  arrow, ± and how sure, the status sentence; an older week adds the note and „Legutóbbi hét". „A hét napjai": seven
  day cells, raised = he can mark it, pressed = he cannot; mark glyph, kcal, weigh-in dot. „Miért": Atlas's pearl note
  (the headline and the method sentence) over a well of reason rows with clay icons and ✓ / ✗. „Mennyi kell a
  tanuláshoz": a well with the two needs as day capsules (the needed one ringed) or, for a new learner, a dial to 10.
  „Korábbi hetek": capsule bars by status, the picked week's number pressed in (row 12's day-picking strip), a legend.
- `PHTDaySheet`: the canon sheet (title „Kedd, dec. 8.", the `iras` scene), the kcal in a well with the kind as a pill
  and the why sentence; two big raised answers „Teljes volt" / „Hiányos volt" (the given one pressed in), „Jelölés
  törlése" when marked; after a mark the sentence, the base before/after in a lead well, „Kész".
- `PHTInfoSheet`: „Hogyan számolok?" behind the „i" (the score-page rule): the four explainer parts in one well.
- `PHTWhy`: a pure builder of the „Miért" words and rows (tested in `PHetiTanulasTests`).

## Parity (37 / 37)

| # | Old | New | |
|---|---|---|---|
| 1 | Back | round back | megvan |
| 2 | Title „Heti tanulás" | page lead | megvan |
| 3 | Eyebrow Az alapod / Legutóbbi hét / Korábbi hét | VoiceOver label of the week (text diet, §5.1) | megvan |
| 4 | Week range | lead head | megvan |
| 5 | Before → after kcal | before struck, after big, no arrow in text | megvan |
| 6 | Status pill | `PCStatusPill` | megvan |
| 7 | Step kcal / „nem változott" | drawn arrow + value | megvan |
| 8 | ± and confidence | same line | megvan |
| 9 | Status sentence | same | megvan |
| 10 | Loading | bones in the lead | megvan |
| 11 | Empty „Még nem tanultam" + line | lead well | megvan |
| 12 | Scene `merleg` | page lead | megvan |
| 13 | Offline line | quiet line | megvan |
| 14 | Older-week note + „Legutóbbi hét" | under a rule in the lead | megvan |
| 15 | Seven days: weekday, mark, kcal, short word | cells; the short word goes to VoiceOver (the mark says it) | megvan |
| 16 | Weigh-in dot + „mérés volt" | same | megvan |
| 17 | „Koppints egy napra a jelöléshez" | raised cell + hint | megvan |
| 18 | „N jó nap" | group head | megvan |
| 19 | Days loading / no data / error | bone / quiet line | megvan |
| 20 | Accessibility sizes: days as rows | rows | megvan |
| 21 | Miért: headline, rows (jó napok, mérések, kihagyott, víz), method, ✓/✗ | pearl note + well rows | megvan |
| 22 | Gauge: collecting (X / 10) or weekly (headline + two rows) | dial / capsule rows | megvan |
| 23 | 12 weeks chart, tap picks, value of the picked, index labels | capsule strip, same | megvan |
| 24 | Legend of four statuses, „N hét" | same | megvan |
| 25 | „Koppints egy hétre a részleteiért." | hint on every bar | megvan |
| 26 | Explainer (4 parts, collecting variant) | „i" sheet | megvan |
| 27 | Scroll to top on a picked week | same | megvan |
| 28 | DEBUG `-tdScroll` `-tdExplainer` `-tdWeek` `-tdDay` | same | megvan |
| 29 | Sheet eyebrow date + title kind | title weekday + date, kind as pill | megvan |
| 30 | kcal felírva | well | megvan |
| 31 | Why sentence | well | megvan |
| 32 | „Te tudod a legjobban…" | same | megvan |
| 33 | Offline / error lines | same | megvan |
| 34 | „Teljes volt" / „Hiányos volt" | two raised answers | megvan |
| 35 | „Jelölés törlése" when marked | secondary button | megvan |
| 36 | Busy „Jelölöm…" | under the answers | megvan |
| 37 | Result sentence (3), before/after or formula line, „Kész" | same | megvan |

Not carried: the old page's `toast` state (never set anywhere: dead).

## Az én döntéseim

- The page's hue: **Test violet** (its main page, `kanon.md` §3). The owner sees Napló blue too (`-htHue naplo`).
- Scenes: `merleg` on the page (as today), `iras` on the day sheet, `tervez` on the „i" sheet; no new picture.
- Status colours: updated in the page's hue, stable softer, holding honey, learning quiet; day marks green / honey /
  red / quiet (green and red only as small marks).

## Kész, ha…

- [ ] Parity 37 / 37 with stills or tests; nothing invented.
- [ ] Switch off: the old page unchanged (app tests pass; one still).
- [ ] Entries: Ma card, A heted tile, Testadatok card (both looks) land on the new page with the switch on.
- [ ] Looks: light and dark, largest accessibility size, iPhone SE width, loading / empty / offline / older week /
      day sheet states, Reduce Motion.
- [ ] VoiceOver: every control labelled, the removed texts carried by labels, the figure hidden.
- [ ] Canon: one coloured card, the page's hue, one scene, `PCSymbol` everywhere, checked against `kanon.md`,
      `kepek.md`, `docs/IZLES.md`.
- [ ] Gates: `xcodebuild test` BoopKit + Boop; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 26 `kész`, `docs/features/boop-ios.md`, roadmap + milestone, decision in `14-decisions.md`.
- [ ] Shipped: merged to main and pushed; **the phone install and walk-through are the coordinator's, on the owner's word**.

## Amire most adsz engedélyt

Merge to main and push. No phone install (the coordinator's). Picture budget: **0 dollár** (eddig 10,94, ezzel is
10,94). No file of another running issue.
