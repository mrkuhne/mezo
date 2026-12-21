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

## Parity (37 rows: 33 megvan, 4 removed on the owner's word)

| # | Old | New | |
|---|---|---|---|
| 1 | Back | round back | megvan |
| 2 | Title „Heti tanulás" | page lead | megvan |
| 3 | Eyebrow Az alapod / Legutóbbi hét / Korábbi hét | VoiceOver label of the week (owner: „a legutóbbi hét felirat nem kell") | megvan |
| 4 | Week range | under the title (owner round) | megvan |
| 5 | Before → after kcal | before → after in one size (owner round) | megvan |
| 6 | Status pill | `PCStatusPill` | megvan |
| 7 | Step kcal / „nem változott" | removed by the owner („a 30 és 90 meg a biztos nem kell"); before → after says it | eltávolítva |
| 8 | ± and confidence | removed by the owner (same words) | eltávolítva |
| 9 | Status sentence | removed by the owner („ilyen bullshit szövegek nem kellenek") | eltávolítva |
| 10 | Loading | bones in the lead | megvan |
| 11 | Empty „Még nem tanultam" + line | lead well | megvan |
| 12 | Scene `merleg` | beside the title, bigger (owner round) | megvan |
| 13 | Offline line | quiet line | megvan |
| 14 | Older-week note + „Legutóbbi hét" | under a rule in the lead | megvan |
| 15 | Seven days: weekday, mark, kcal, short word | cells; the short word goes to VoiceOver (the mark says it) | megvan |
| 16 | Weigh-in dot + „mérés volt" | same | megvan |
| 17 | „Koppints egy napra a jelöléshez" | raised cell + hint | megvan |
| 18 | „N jó nap" | group head | megvan |
| 19 | Days loading / no data / error | bone / quiet line | megvan |
| 20 | Accessibility sizes: days as rows | rows | megvan |
| 21 | Miért: headline, rows (jó napok, mérések, kihagyott, víz), method, ✓/✗ | pearl note (method) + well rows; the headline removed by the owner | megvan |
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

## Owner round (2026-12-21)

His words: „mehet a lila. a felső rész nagyon kaotikus … a kép legyen nagyobb. a legutóbbi hét felirat nem kell. a
dátumot tegyük a heti tanulás alá … a kalória változás legyen egységes info, nem kell külön méret. az elég jó nap volt,
frissítettem nem kell … a frissült állapot mehet, mellette ez a 30 és 90 meg a biztos nem kell. a miért részben ez az
»elég jó napod volt« szöveg nem kell. a mennyi kell a tanuláshoz részen a 4/4 és 3/2 nincs egy sorban."

Done: violet fixed (the `-htHue` switch removed); the date under the title, the figure at 210 pt; the lead keeps only
before → after in one size, „kcal alap" and the status pill; the status sentence, step, ± and confidence are gone (also
from VoiceOver); the Miért headline is gone; the need rows have a fixed check slot and number column. The day sheet's
before → after follows the same one-size rule.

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

## Review round (fresh context, 2026-12-21)

Fixed: the base before → after and its unit row stack at the largest text sizes instead of truncating; a week change
clears the last week's tiles; the Miért group keeps its heading (only the headline sentence went); the „i" sheet's
„Mit jelent a ± szám?" became „Mennyire vagyok biztos?" (the lead shows no ± any more); unmarkable days are no longer
read as buttons. Left as in the classic page (parity, not new): the collecting dial shows while history first loads,
and a failed first load with nothing cached reads „Még nem tanultam". The weeks strip fits the 12 weeks the client asks
for; more weeks would need wider spacing.

## Owner round 2 (2026-12-21, decision #290)

His words: „most a heti tanulás felett van üres tér, az ne legyen, és alá menjen be a kcal változás. kcal alap nem kell,
tegyünk kcal ikont a második szám mellé. frissült nem kell. a mennyi kell a tanulásgoz szekció fölösleges, mert duplázva
van az info, vegyük ki. korábbi hetek minek van itt? jobb fentre max tegyünk egy history ikont és ott ha megnyitod vigyen
egy korábbi hetek oldalra, ahol lehet nézegetni korábbi heteket, de ennyi, ide nem kell."

Done: the base before → after under the week beside the figure (figure 176 pt, no empty space above the title), the
clay kcal flame by the new value, no unit text, no status pill (the status is in the VoiceOver label); the coloured
card remains only for loading and „Még nem tanultam". „Mennyi kell a tanuláshoz" removed (`PHTNeedRow`, `PHTCollecting`
gone; the collecting count stays in the „i" sheet's „Az elején" part). Korábbi hetek: a clock round button in the head
(only when there are weeks) pushes `PHTHistoryPage` (scene `naptar`, the strip, the legend, one row a week, latest
first); a pick opens that week on the page with the older-week note and „Legutóbbi hét". Parity rows 6 (status pill),
22 (gauge) and 24 (history on the page) change accordingly: the pill and the gauge removed on his word, the history
moved.
