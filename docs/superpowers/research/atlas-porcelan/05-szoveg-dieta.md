# 05 · Text diet on the five main pages

Owner request (2026-12-14), the philosophy to carry over: remove the text we write needlessly; where possible let a
gauge, a progress bar or colour tell a value's direction and its scale; do not write out what is obvious; use icon
buttons (a checkmark instead of „Mentés”, a pencil, a plus).

Scope: the five main pages (Ma, Étel, Napló, Edzés, Test) of the Porcelán face, plus the save / cancel buttons of the
Napló journal sheet. Detail pages keep their text for now.

## Rules every page follows

1. **Cut a text when a visual already says it** — a dial's colour or band, a ring's fill, a bar, a glyph ring's state
   (dashed = missed, filled = done), a highlighted item — or **when it repeats something on screen** (a headline that
   restates the big number, an eyebrow that restates the day the strip already shows, a subline that restates the
   title, a pill that restates a bar).
2. **Value, direction and scale are drawn:** a dial with its `band:` for the target / normal range, bars, colour by
   direction (`PC.better` good, warm for over, neutral), a small up / down arrow instead of a „több / kevesebb”
   sentence.
3. **Buttons:** secondary actions become `PCRoundButton` icons — `checkmark` (OK / done / save / „Rendben”),
   `pencil` (fill in / edit), `plus` (add), `arrow.right` (open), `play.fill` (start), `arrow.left.arrow.right`
   (swap), `arrow.uturn.backward` (make up a missed one). The page's one primary action may keep a single short word
   next to its icon.
4. **Nothing is lost for VoiceOver:** every removed text moves to the `accessibilityLabel` / `Value` / `Hint` of the
   element that now carries the meaning; every icon-only button has an `accessibilityLabel`.
5. **Keep:** data values and units, names the user cannot infer (a session's name, a meal), Atlas's own texts (they
   are content), group heads only where a page has three or more groups, empty / error / offline messages (one line).
6. No control, route, sheet, state or data field is removed; nothing is invented.

## What changed

(filled in per page below)
