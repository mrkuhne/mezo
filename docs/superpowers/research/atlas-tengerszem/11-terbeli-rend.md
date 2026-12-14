# ATLAS · Tengerszem — round 6: spatial order (2026-12-14)

Owner, verbatim:

> most egy kicsit gondljuk újra az elemek térbe elhelyezését egymáshoz képest, mert sok mindent kivttünk és sok
> helyen nem szimmetrikus vagy rendezett azért az app

Rounds 4–5 took most words away; what was left kept the positions it had when it sat next to the words. Round 6
re-places what is left on one grid.

## The rules (R1–R8)

- **R1 One inset.** Every card's content sits 16 pt from its edge (`TS.pad`); one vertical rhythm inside a card
  (`TS.stack` 12) and between cards (`TS.gap` 16). Panel, glass card, door and photo card all use it.
- **R2 Two anchors per row.** A row has a leading anchor (picture / pebble / main figure) and, when it has more,
  a trailing anchor (gauge or action). Middle content is leading-aligned between them. Nothing floats in the middle.
- **R3 No lonely element.** A chip, link, „+” or small label never takes a row of its own; it joins the nearest
  row (usually as its trailing anchor).
- **R4 Actions: round icons, trailing.** A card's own action(s) are ≤ 2 round icon buttons at the trailing end of
  the row they act on (door row, the card's last row). No full-width text buttons under a door. A writer's
  three actions are one centred row.
- **R5 One door anatomy.** Picture 56 pt | title (+ one `below` line) | trailing slot. Every door on Ma has the
  same height and the same picture size, so the stack reads as a list.
- **R6 Gauge sizes.** Three sizes only: hero (≈ 120), mid (≈ 64), small (44). Gauges side by side share one
  baseline and their labels sit on one line; a group of three is centred with the hero in the middle.
- **R7 A card earns its size.** A card holding one small thing (a lone gauge) shrinks to a row and takes a
  neighbour or a meaningful strip (e.g. the metric icons) beside it.
- **R8 Symmetric where it is a group, anchored where it is a list.** Peer items (gauge trio, step dots, the two
  carousel cards, the writer icons) are centred and evenly spaced; list rows are leading-aligned.

## Audit (round-5 shots → what changes)

| Screen | Disorder | Change |
|---|---|---|
| Ma glance | 74 big left, 34/78 small right; „Regeneráció” label lower than the others; heavy left | Trio centred: Terhelés · Regeneráció (hero, middle) · Alvás; labels on one line (R6, R8) |
| Ma message | 76 pt picture + three marks, right half empty, taller than the doors | Door anatomy: picture 56, marks in the title slot, time as trailing (R5) |
| Ma doors | Tanulás and Szokások have full-width text buttons under them, Szakértők round ✓/✕ trailing; pictures 64 | All: picture 56, one row; Rendben → round check trailing; Szokások chain gauges → `below` line (sun n · moon n), Rögzítem → round button trailing (R4, R5) |
| Ma day rows | Étel row taller (badge above + macro row), Egészség row only icon + gauge with an empty middle | One row anatomy: pebble | main line + one icon line | gauge 52; Egészség middle = the metric marks (R2, R5) |
| Étel hero | Lone „+” on its own row above the number | Number + quality gauge one row; the „+” joins the two kcal cells' row as its trailing round button (R3, R4) |
| Napló writer | Three icons left, right half empty | One centred row of three (R4, R8) |
| Napló check-in | Name left, 0/4 right — fine; steps centred — fine | Keep |
| Edzés facts | 17:30 · 68 perc · 5 row, „Másik nap” chip alone under it | Facts spread evenly on one row, „Másik nap” as a round trailing icon in it (R3) |
| Edzés loads | „hét” chip alone above the two load gauges | Label joins the row (unit under the figure or one caption line) (R3) |
| Edzés sport panel | „Részletek” alone top right, then „0/3” and a big „+” | One head row: 0/3 leading, Részletek + „+” as two round icons trailing (R2, R4) |
| Test health | One 9/9 gauge alone in a big card | Row: gauge leading + the nine metric icons (flagged tinted) as a strip (R7) |
| Test sleep | Duration + photo thumbnail + 78 gauge in one head; „+ Alvás rögzítése” text button alone at the bottom | Head: duration leading, 78 gauge trailing (no thumbnail); bottom row: times leading, round „+” trailing (R2, R3, R4) |
| Test weight | kg + flag + track — ok; kcal/pace row ok | Keep, check inset |

## What round 6 changed (screens in [`showcase-r6/`](showcase-r6/))

- **Kit**: `TS.pad` 16 / `TS.stack` 12 / `TS.picture` 56; panel, glass card, door and photo card share the inset;
  `TSDoor(actionSymbol:secondSymbol:)` draws the door's actions as round icons at the trailing end of its one row.
- **Ma**: gauge trio centred with the hero in the middle (Terhelés · Regeneráció · Alvás), labels on one line; the
  message card has the door height; Tanulás „Rendben” and Szokások „Megvan/Rögzítem” + „Befejezem a láncaid” are
  round icons (check / link) and the chain counts moved under the habit name; Szakértők ✓ / ✕ via the kit; the three
  day rows share one anatomy (48 pebble | middle | 52 gauge) and stay full width when the middle is empty.
- **Étel**: the lone „+” joined the kcal cells' row; „Minden cél” is a round icon in the goals head; the glucose
  badge shares the legend row; one goal-row grid.
- **Napló**: the writer's three icons are one centred row; the step titles keep one baseline under „most/pótold”.
- **Edzés**: facts spread evenly with „Másik nap” as a round calendar icon; the „hét” chip became the gauges'
  „/hét” unit; the sport panel head is 0/3 + list + plus.
- **Test**: health = 9/9 gauge + a strip of the measured metrics' icons (flagged ones rose); sleep head = duration +
  score gauge, the record „+” on the times row; weight's record „+” on the kcal/pace row.

Left as is (session decision): the past-day „Hozzáírás” icon above the journal lines (no row to join), the Étel job
cards' text buttons, the Testadatok wizard's call-to-action button.
