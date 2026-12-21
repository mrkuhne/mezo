# Átépítés 25 — Testadatok (`mezo-r36n9.421.31`)

Branch `feat/atepites-25-testadatok`. A sync: the prototype's Porcelán page (`PTestadatokPage`, now in
`ios/Boop/Porcelan/Testadatok/`) against today's `TestadatokPage`, plus the body-value editors in Porcelán. Hue: Test
violet. First cut built and shown in the simulator (stills in the session notes folder `25-testadatok/`).

## Map (from today's code)

**Entries** (switch on): the Test page's Testadatok card and its round arrow (A6), the chat's „testadatok” screen card
(`PorcelanShell.openScreen`) → `PTestadatokRoot`. Already true on main; re-proved in this run. The settings sheet, the
bell and the new first run (row 30) have no Testadatok door. The Ma Monday card opens Heti tanulás (row 26).

**Screens:** the page (loaded · loading · no data yet · error with retry · offline · no store); the editors Nem,
Születési dátum, Magasság, Testzsír, Életmód; the Kaja beállítások and Koffein-stop sheets (Étel's, row 16); the Rutin
(row 28); the weigh-in logger (row 1, done).

**Reachable only with the Rutin off** (`RutinFeature.defaultOn = true`, no setting writes it): the guided setup
`TDWizard`, the goal editor `TDGoalSheet`, the sleep-time editor (`TDEditSheet(.anchor)`), the Rutin-off „Napi ritmus”
row. Kept as today (owner's choice in the look round).

**Parity:** 52 rows on the Rutin-on path (hero 8, goal 7, learned base 6, body rows 11, sleep 5, kaja 4, page states and
doors 6, editors 5); every one *megvan* in the first cut.

## Changes

1. `PTestadatokPage`: the hero is the one coloured card (`lead`, violet); goal, learned base and sleep cards white;
   Test's data on violet marks (seats, spark, course bar, base segment), food honey, movement rose; the learned-base
   card shows only the learned value, in the row of its mark like the goal card (owner, 2026-12-21: „az áthúzott
   kalória nem kell, elég a 2183 és legyen egy sorban az ikonnal”); the formula value and the difference to it are
   carried by the VoiceOver label; symbols through `PCSymbol`; an empty row names itself in grey; no goal →
   „Még nincs célod”; no data yet but complete → „Hamarosan kiszámolom”; without the scene the title sits beside the
   back button; `-holdLoading` and the DEBUG `-tdSheet` hook as on today's page.
2. `PTDEditSheet` (`PTestadatokSheets.swift`): `PCSheetPage` + `PCSheetFoot`; Nem as two tiles with the man and the
   woman, Születési dátum a wheel in a well with the age, Magasság and Testzsír on `PCScale` (same ranges and steps),
   the Health body fat a well row with a round „Átveszem”, Életmód as three tiles with the level bars and the chosen
   one's line in a well. Same store call, same errors, same wizard fallback.
3. `TDEditDraft` (new, pure, tested): the editors' start values and payload, used by both looks' sheets.

## Kész, ha…

- [ ] 52 / 52 parity rows with a still or test; switch off unchanged (app tests pass, one still)
- [ ] both entries land on the new page; light, dark, largest text, smallest iPhone, loading / empty / error / offline
- [ ] VoiceOver: every control labelled, removed words in labels, figures hidden
- [ ] canon: one coloured card, violet, one scene, `PCSymbol`, drawn controls
- [ ] `xcodebuild test` BoopKit + Boop; `gen-codemap`; `lint-docs` 0 errors
- [ ] books: `terkep.md` row 25, `docs/features/boop-ios.md`, roadmap, decision in `14-decisions.md`
- [ ] merged to main and pushed; phone install by the coordinator on the owner's word

## Amire most adsz engedélyt

Merge to main and push; no picture spend (0 USD; total stays at the booked ~10.94 of 13); no other issue's files
(`TDShared.swift`, `HetiTanulas*`, `PTestWeight*`, `Suly/` untouched).
