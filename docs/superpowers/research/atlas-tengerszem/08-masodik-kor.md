# ATLAS · Tengerszem — round 2: built from the reference

> 2026-12-13 · branch `spike/atlas-tengerszem` · round 1 is tagged `atlas-tengerszem-r1` · showcase in
> [`showcase-r2/`](showcase-r2/).

## 1. The owner's feedback on round 1 (verbatim)

> „szerintem ez jó irány lehetne, de nagyon nem kaptuk el a referenciát, a referencia glassosabb, áttetszőbb, puhább
> színek vannak benne, ez most kicsit túl safe lett az eredetihez és túlságosan tartja az eredeti struktúrákat. kicsit
> engedd el a meglévő elemeket - funkciót ne veszítsünk, de újra gondolhatsz mindent. minél inkább a referencia kép
> elemeiből építkezzünk"

Round 1 had deliberately held back on the reference: solid "shore" cards on a calm ground, glass only for chrome,
the photo only as a band at the top, raised contrast. Round 2 reverses those choices.

## 2. What changed

| Round 1 | Round 2 | Where |
|---|---|---|
| Photo plate at the top, solid fog ground below | **One tall photograph behind the whole page** (and behind every pushed page), drifting slightly with the scroll | `TSBackdrop`, `TSPage`, `TSShell`, `VK.ground` → `TS.groundVeil` |
| Solid shore cards, sections on open ground with serif heads and waterlines | **Every block is a frosted glass panel with a small caps title**; nested items on lighter glass | `tsGlass(.pane/.inner/.chrome/.clear)`, `TSPanel`; `tsShore`/`TSCard`/`TSMistPane` now map to glass |
| Tuned, stronger hues (contrast first) | **The reference palette**: sage 5E8B7E, sky A7C7E7, slate 2F3E46, fog F1F5F4, blush E8AEB7; data hues softened to pastels | `TSTokens` |
| Pebbles (day strip, active tab) | Rounded glass tiles; the active tab sits on a soft sage tile, as in the reference's nav | `TSWeekStrip`, `TSBar` |
| Tarn gauges as the main score form | Big numbers in progress cards, nested tiles, round score badges, soft bars, slider-style range tracks | faces |
| — | **Reference parts**: photo card with a round play button, numbered steps, progress card with soft bars, underline tabs, chips, round sage buttons, big check, painted illustrations | `TSGlass.swift` |
| 10 landscape plates | + 10 tall backdrops (5 pages × light/dark) and 5 painted pastel illustrations | `Tengerszem.xcassets` `ts-bg-*`, `ts-il-*` |

## 3. The five pages, re-laid

| Page | First screen now | Reference parts used |
|---|---|---|
| **Ma** | the day's verdict in bold sans on the photo → MAI ÁLLAPOT progress card (Regeneráció big, Terhelés and Alvás as glass tiles) → ATLAS ÜZENETE with a painted sun and "Beszéljük meg" → "Atlas a tegnapról" as a photo card | progress card, nested tiles, illustration, photo card, secondary glass button |
| **Étel** | headline in bold sans + italic serif → NETTÓ ENERGIA (big number, round score badge, slider-style balance track, égetett/evett tiles, "Étkezés rögzítése") → meals as a 2-column grid of picture cards; "Étkezések / Óránként" and "Gramm / Százalék" as underline tabs | slider track, round badge, picture cards, underline tabs |
| **Napló** | the four check-ins as **numbered steps** (done / missed / now) with the open one's button; the other catch-ups as chips → the day's text field as a glass text area; the empty day as a painted reeds moment | steps, chips, text area, illustration |
| **Edzés** | today's workout as a big **photo card with a play button** → Kezdés / Kb. hossz / Gyakorlat glass tiles and "Indítás" → A HETED as two tiles with slider-style optimal bands; sport rows as picker rows with a round "+" | photo card, tiles, slider track, picker rows, round button |
| **Test** | EGÉSZSÉGFIGYELŐ as the reference's **success modal** (big check, bold line, count chip) → ALVÁS as a progress card (big duration, painted moon, soft bars for 14 nights) → SÚLY with a range track | success mark, progress card, soft bars, illustration |

The score page and every page a tab pushes now show the tab's photograph through their (veiled) ground; the score
page's reading, day and trends sections moved into glass panels.

## 4. Parity

No function was dropped; the faces still call the same host actions and bindings (the hosts and business logic are
untouched). Moves worth knowing:
- Ma: the three tarns became a big number + two tiles, all still tappable into the score page.
- Étel: the hour grid became the "Óránként" tab (replaces the meal cards instead of sitting under them); the g/% chips
  became an underline tab; the Célok card got an explicit "Minden cél…" button. Meal cards use the painted leaf as
  their picture (the meal model carries no photo).
- Napló: each pebble's caption split into the step note (time) and one energy line under the steps; every
  catch-up-able moment is reachable from its step and from a chip.
- Edzés: Kardió and Izom as two tiles (both values stay visible) instead of a tab switch.
- Test: the health watcher had no details navigation before, so none was added.

## 5. Cost and limits

- Images this round: 10 backdrops at 0.03 USD + 5 illustrations at 0.015 USD = **0.345 USD**; experiment total
  **0.495 of 1.00 USD**.
- Not verified this round: finger gestures, the largest Dynamic Type sizes and a VoiceOver walk on screen, scroll
  smoothness with many frosted layers (each panel is a blur; Instruments not run on the saturated machine), the
  phone. Host-built blocks on Ma (habits, routine, experts, weekly learning) became glass through the shared card
  surface but were not re-laid.

## 6. Round 3 (same evening): doors, new pictures, thinner glass

Owner, verbatim: „alakulunk, már csak a grafikákat meg ikonokat kéne cserélni szerintem pl a rutin kártya, a
szakértők kártya vagy a heti tanulás kártya. talán kicsit áttetszőbb glass kártyák? vagy lehet ezekre nem kéne ennyi
info elsőre hanem csak hogy visz valahova és ott mutatni őket részletesen.”

- **Doors instead of full cards** (`TSDoor`): on Ma, Heti tanulás / A heted, Szokások, Rutin and Szakértők are now
  light glass cards with a painted picture, a small caps name, one title, one line and a chevron; the whole card opens
  the existing detail page (Testadatok hét / A heted, the Szokások room, the Rutin page or wizard, the Szakértők today
  sheet → page). The detail graphics (rings, streak dots, weeks road, weight curve, experiment dots) live only on
  those pages now.
- **Card-only quick actions stay on the door**: Heti tanulás „Rendben”, Szokások „Befejezem a láncaid” and the next
  habit's „Megvan” / „Rögzítem” (two buttons when both apply). Szakértők' answer buttons moved to its today sheet,
  which already has every one of them.
- **New painted pictures** in the reference's gouache style: stepping stones (Szokások), a trail to a flag (Rutin),
  five pastel pebbles (Szakértők), an open notebook with a leaf (Heti tanulás); 4 × 0.015 USD. Experiment image total
  **0.555 of 1.00 USD**.
- **Icons**: the Ma day rows (Étel, Mozgás, Egészség) lost their painted tarn icons; a thin line icon sits on a round
  glass pebble with a thin progress ring.
- **Thinner glass**: the pane veil went from 36 % to 24 % white (dark 40 % → 30 %), nested glass 44 % → 38 %.
- Screens: [`showcase-r3/`](showcase-r3/).
