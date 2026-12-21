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

## Sorting by place (`elso-valtozat.md` §2, #292; owner 2026-12-21: „Igen, rendezd át”)

The page shows 35 rows. **Elöl 28** (hero: base, learned mark, build bar, movement, goal cut, today's budget; goal: target,
tempo, kg/week, date, course start/now, Rutin door; learned base: value, spark, Heti door; body: sex, birth+age, height,
weight + log, body fat, activity; sleep: need, bed, wake, night strip, Rutin door; food: diet, caffeine stop).
**Ajtó mögött 2:** the Health body-fat value + „Átveszem” (only in the Testzsír sheet, adopt then „Mentem”); the
week's state mark (on the Heti tanulás page; spoken on the card). **Elhagyva 5** (owner OK): the base number in the
hero legend (the big number), the target number under the course (the card's big number; a target mark ends the bar),
„Napi étkezések” (Rutin's data; the Rutin opens from the goal and sleep cards), the big „Rutin” button with the Rutin
on (kept with it off: the only door to the setup), the „7 / 10” text on a new user (the dots; spoken).
The learned card keeps the learned value although the hero shows the same number: the owner's own word (2026-12-21).
The weight row stays although the goal course shows the weight: this pushed page has no shared „+”, so its „+” is the
only way to log weight here. Checks §3 ticked on the page and the five sheets: sibling cards share icon-in-seat +
number + round button; goal icon the clay target; sleep mark in its seat at the same number size; the empty hero says
one sentence (`ptdMissingSentence`, tested); Életmód has one note.
Goal card (owner 2026-12-21: „nem értem … mi a saját, mi a 0,4 mi a febr 1."): „82,0 kg célsúly” on top, a bare progress
bar, then one sentence („Most 84,1 kg, még 2,1 kg van hátra. Heti 0,4 kg-mal február 1. körül éred el.”,
`ptdGoalSentence`, tested); the tempo name „Saját” is spoken only; maintain shows today's line. IZLES gets a dated line
for both of his corrections in the last commit.

## Kész, ha…

- [x] every parity row reachable (elöl or ajtó mögött) or dropped by the owner (the five above), with a still or test; `elso-valtozat.md` §3 ticked; switch off unchanged (app tests pass, one still) — fresh review: old sheet behaviour-identical, every route reachable
- [x] both entries land on the new page (shell route `.testadatok(.page)`); light, dark, largest text (legend and goal row stack), smallest iPhone (SE 3rd gen), loading / empty / error / offline (no saved data); real-scroll header shelf
- [x] VoiceOver: every control labelled, removed words in labels, figures hidden
- [x] canon: one coloured card, violet, one scene, `PCSymbol`, drawn controls
- [x] `xcodebuild test` BoopKit + Boop; `gen-codemap`; `lint-docs` 0 errors (app 1236 passed; EsteFlowTests and kit MorningClientTests failed under load, passed alone — known `mezo-r36n9.501` / `.217`)
- [x] books: `terkep.md` row 25, `docs/features/boop-ios.md`, roadmap, decision in `14-decisions.md`
- [x] merged to main and pushed; [ ] phone install by the coordinator on the owner's word

## Amire most adsz engedélyt

Merge to main and push; no picture spend (0 USD; total stays at the booked ~10.94 of 13); no other issue's files
(`TDShared.swift`, `HetiTanulas*`, `PTestWeight*`, `Suly/` untouched).
