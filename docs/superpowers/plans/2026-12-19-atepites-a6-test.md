# Átépítés A6 — Test főoldal (sync) · `mezo-r36n9.421.7`

> `/atepites` Alap 6, the last main page. The Test main page in Atlas · Porcelán (`PTestPage`, `PTestParts`) was cut
> from the code of 2026-12-13 and came to main with A1 behind the „Új kinézet" switch. This run checks it against
> today's Test page (`ios/Boop/Test/`) and builds what is missing, in the canon. Switch off stays today's app exactly.

## What changed on the old page since 2026-12-13

Only the bell (`917afab66`, `mezo-r36n9.460`): `CsengoBell` in the old head. In Porcelán the bell comes from the shared
header (A2, `pcBell`, set by the shell): the Test page shows it and it opens the to-do sheet (still `bell`). Nothing else
in `ios/Boop/Test/` changed (`git log --since=2026-12-13 -- ios/Boop/Test` has only the A1 face switch, the icon round
and the calendar commit).

## Entries (all through the shared door `TestTab`, where `PorcelanLook.on` picks `PTestPage`)

| Entry | Where | With the switch on |
|---|---|---|
| Test tab | `PorcelanShell.tabPage(.test)` → `select(.test)` | `TestTab` → `PTestPage` |
| Ma / Napló asking for the tab | `onTab` → `select` | same |
| Chat card „test", notification / deep link | `openScreen("test")`, `shellPlace(for:)` → `open(.tab(.test))` | same |

## Routes out of the main page (each proved with the switch on: `-testOpen <door>`, stills `r-*`)

| Door | Lands on |
|---|---|
| Alvás card / arrow | Alvás page (old look; its row 24b is later) |
| Súly card / arrow | `PTestWeightPage` (Porcelán, teal: the owner sees the hue in row 24) |
| Testadatok card / arrow | `PTestadatokPage` |
| Alvás „+" / Súly „+" | the quick sleep / weight logger |
| „Kapcsold össze" | the Health connect cover |
| „Kitöltöm lépésről lépésre", nudge „Beállítom" | the Rutin wizard (or `TDWizard` without Rutin) |
| Calendar · „Ma" · bell · settings | `PCCalendarSheet` (violet, weigh-in marks) · today · to-do sheet · account |

## Parity list (51 rows: 48 megvan as the prototype has it, 3 built in this run)

Header: calendar with the weigh-in marks (the week strip's dots, #267) · the day and „Ma" · bell · settings.
Body card: the figure by the profile's sex · weight trend with today's weigh-in · sleep · body fat · pulse · HRV.
Egészségfigyelő: headline and sentence (spoken; the headline shows when there is no dial) · normal / checked dial and
dots · off pills · „Kapcsold össze" · loading bones.
Alvás: last night (or „–") · bed and wake times (spoken) · status (glyph, spoken) · score dial · 14 nights with the
usual band · card and arrow → page · „+" → logger.
Súly: trend kilos · pace with arrow · goal (spoken) · latest weigh-in (body card) and its gap to the trend (spoken only, owner round 2: one flag line) ·
kilos to goal · offline note · trend spark · card and arrow → page · „+" → logger.
Testadatok: daily base · learned / formula seal and source line (spoken) · goal pill · base history spark · footnote
(spoken) · empty line · loading bone · card and arrow → page · the guided setup button when data is missing.
Nudge: Atlas note with „Beállítom" · „Most nem" (xmark).
Groups: per group a head and a carousel of reading cards (value, unit, status glyph, trend) · the empty group line;
the usual band became status colour and dot (owner round 1).
Page: a past day shows that day · the one shared day · Health re-read when the app returns · weight reload after a
weigh-in · the connect and wizard covers.
Removed on purpose and staying removed (owner rounds 1–2, `05-szoveg-dieta.md`): the eyebrows, „Részletek / Rögzítés /
Mérés" words, status pills as text, the long empty Testadatok paragraph, „Megnyitom".

**Built in this run:**

1. **The three cards open their pages with the zoom again** (Alvás, Súly, Testadatok; `vkZoomSource` with the shell's
   own page ids). The prototype had dropped it (`04-rendszer-es-audit.md` §3, „those pushes slide"); `kanon.md` §4 says
   pushed pages open with the zoom from their card, and today's page does.
2. **VoiceOver says „nincs éjszaka"** on the Alvás card when there is no night (the old page showed „Nincs éjszaka";
   the prototype's label said only „Alvás").
3. **The goal flag and the offline mark go through `PCSymbol`** (they were bare system symbols; the flag is now the
   clay flag icon).
4. **VoiceOver, after the review:** the three cards are announced as buttons again (the old cards' `.combine` kept the
   trait; the prototype's `.ignore` dropped it), and the Egészségfigyelő card says „N a M értékből normál" (the dial's
   own label is swallowed by the one-element card).

DEBUG only: `-testOpen sleep|weight|testadatok|sleepLog|weightLog|connect|wizard` calls the page's doors, so the routes
can be proved without tapping.

## Az én döntéseim

- Hue violet, the scene stays the prototype's („test", the man or woman beside the readings), the body card is the lead.
- No new picture, no new pattern.
- **The calendar's marks cover every month**: the Test page hands it every weigh-in (the app reads all of them), so the
  limit the Étel run found (#269: dots only in the month it opens on) does not apply here. Checked on December and
  November.
- The weight page stays teal, as the prototype has it; that hue is the owner's to see in its own run (row 24).

## *Kész, ha…*

- [ ] Parity: all 51 rows megvan (stills + code), nothing new invented.
- [ ] Switch off unchanged: app tests green, one still of the old page.
- [ ] Entries: tab, chat card and other pages land on `PTestPage`; every door of the list above lands where it says.
- [ ] Looks: light / dark, largest text, smallest iPhone, empty / no-Health / loading / nudge, a past day, Reduce Motion
      (code paths).
- [ ] VoiceOver: every control labelled, the no-night card says so, the figure hidden.
- [ ] Canon: violet, one coloured card, one scene, `PCSymbol`; `kanon.md`, `kepek.md`, `IZLES.md` checked.
- [ ] Speed: a day change 34–42 of 42 frames (`-pcSlide YES`).
- [ ] Gates: `xcodebuild test` BoopKit + app; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` A6 kész, `docs/features/boop-ios.md`, roadmap row + milestone, `14-decisions.md`.
- [ ] Shipped: merged to main, installed on the phone, walked through switch on and off.

## Amire most adsz engedélyt

- Beolvasztás a fő ágba (`--no-ff`), telepítés a telefonodra (ha a telefon nem látszik, ez marad az egyetlen hátralévő lépés).
- Képköltség: **0 dollár** (nincs új kép; az eddigi összeg nem nő).
- Más jegy fájljához nem nyúlok (a fejléc és a váz az A2-é, a Napló az A4-é).
