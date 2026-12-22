# Átépítés 28 — Rutin varázsló (Atlas · Porcelán, behind the switch)

> bd `mezo-r36n9.421.44` · branch `feat/atepites-28-rutin-varazslo` · skill `/atepites` · first cut = the spike (#292).
> **For agentic workers:** run inline (`superpowers:executing-plans`); one owner OK covers look and plan.

**Goal.** The Rutin wizard in the Porcelán look, chapters Rólad · Cél · Edzés · Jóváhagyás, behind
`PorcelanLook.on`, sharing every store, model and server call with today's wizard. The new wizard opens only when all
its steps exist: `PRVReady` stays off in release until row **28b** (Étel · Alvás · Láncaid) ships, so a half-new
wizard never reaches the phone.

## Scope of this run (row 28) and what is split off (row 28b)

| Part | This run (28) | Later (28b) |
|---|---|---|
| Frame | chapter bar, overline head, foot with the server state, close with „Félbehagyod?" | — |
| Rólad | intro (show page), Rólad (1), „Már ismerlek" (show page) | — |
| Cél | Cél (2), Életmód (3) + „Hogyan számoltam?" sheet | — |
| Edzés | Edzés (4), Sport (5), Hét (6), Hangsúly (7), Program (8) | — |
| Blokképítő 9–11 | stays today's builder pages (row 21's content) | rebuilt in row 21 |
| Étel 12–19 | — | Arány, Hatás, Étel show page, Étkezés, Célok, Kiegészítők, Receptek, Kamra, Menü (+ fill and workshop sheets) |
| Alvás 20, Láncaid 21 | — | Alvás show page, Alvás, Láncaid |
| Jóváhagyás 22 | review, building, finale | — |

## Architecture

- `ios/Boop/Rutin/RutinWizardFlow.swift` (`RTWizardFlow`): every move of the wizard (index, save, stale-programme
  guard, intake sync, template, approve, loader), extracted from `RTWizard`; the old and the new view both drive it.
  `RTModel.blocked(on:)` and `netStatus` moved out of the old frame unchanged.
- Shared door `RutinWizardCover` (`RutinHub.swift`): `PorcelanLook.on && PRVReady.on` → `PRVWizard`, else `RTWizard`.
  Every entry (Ma card, Rutin page new/modify, end of Indulás, chat plan card, Edzés room, Mezociklus home, Testadatok,
  Test nudge, Diet settings) goes through it.
- New views in `ios/Boop/Porcelan/RutinVarazslo/` (`PRV…`); pure text builders in `PRVLines` with unit tests.
- Approve stays one `POST /api/seasons/rutin` through `RTModel.approve()`; no server, API or data change.

## Sorting (elöl / ajtó mögött / elhagynám)

99 shown rows on this run's screens: **72 elöl, 9 ajtó mögött, 18 elhagyásra javasolva.**
Behind a door: Rólad edit sheet; the block length note (VoiceOver); the „Hogyan számoltam?" sheet (parts, rest-day
frame, training day, sport day, formula and ±150); „Mit jelentenek?" sheet; per-day minutes of a programme (VoiceOver).
Proposed to drop (owner decides at the OK): Rólad ring and „N / 5 adat"; „×1,35" factor; two hard-coded sample facts
(bug `mezo-r36n9.510`); Cél curve chart (the before → after well says it); „30 napos átlagod" (fake) and the macro
tiles (the Arány step shows the real split); Edzés info line; Sport „+ Másik sport" (stores nothing) and info line;
Hét time grid (repeats the day picks) and info lines; Hangsúly „még N sorozat fér bele" line in the normal state;
Program count headline, the „kétszer hetente" sentence (the reasons say it) and the fits-time reason (the minute line
says it); Jóváhagyás „Koppints bármelyik sorra" (VoiceOver hint); loader fake sublabels; finale confetti (the haptic
stays).

## New patterns (kanon §10 after the OK)

1. **Wizard step head**: the chapter's clay mark and name as a coloured overline, the question big, one why line.
2. **Pace keys**: three low raised keys with drawn bars and the amount, the middle marked as the usual one.
3. **Tier switch**: Tartás · Építés · Hangsúly as one sunken track with a raised key in the tier's colour.

## Tasks

1. Unit tests first (`superpowers:test-driven-development`): `PRVLines` (marks and chapters per step, Láncaid on/off,
   range, start line, approve titles, kcal line, pace) and `RTWizardFlow` (Láncaid skip, review with no programme →
   Hangsúly, back, stale-programme bounce, resume index).
2. Apply the owner's corrections from the look OK; drop exactly the rows he agreed to.
3. Pictures (only if approved): two new full-screen show-page scenes, man and woman (intro „Építsük fel együtt",
   „Már ismerlek"); round `s10`, `round_cap_usd` 0.50, `TOTAL_TARGET` raised by 0.50 with his words.
4. Verification round: light and dark, largest text, smallest iPhone, Reduce Motion, offline / failed approve, close
   mid-way, edit (pre-filled) vs new, keyboard on number steps, every entry with the switch on, switch off unchanged.
5. Gates, books, fresh-context review on the most capable model, merge, push, close.

## Kész, ha…

- [ ] **Parity:** every row of this run's screens is elöl or ajtó mögött with a still or a test, or dropped by the
      owner at the OK; every control, input, route and state of today's steps 0–8 and 22 exists.
- [ ] **Switch off:** today's wizard unchanged (app tests green, one still); `PRVReady` off in release.
- [ ] **Entries:** with the switch and `-prvReady` on, every entry opens the new wizard (Ma card, Rutin page new and
      modify, end of Indulás, chat card).
- [ ] **Behaviour:** each step's validation and disabled Tovább, back keeps answers, close mid-way asks and keeps the
      draft, modify opens on the review pre-filled, review rows open their steps, approve failure / offline shows the
      problem and stays on the review.
- [ ] **Looks:** light and dark, largest accessibility text, smallest iPhone, Reduce Motion; keyboard on number steps.
- [ ] **VoiceOver:** every control labelled, moved texts carried by labels, figures hidden.
- [ ] **Canon:** Rutin teal lead, chapter hues (Edzés rose), one scene per show page, symbols through `PCSymbol`,
      checked against `kanon.md`, `kepek.md`, `docs/IZLES.md`; the ten checks of `elso-valtozat.md` §3 on every screen.
- [ ] **Gates:** `xcodebuild test` BoopKit and Boop; `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0/0.
- [ ] **Books (last commit, after rebase):** `terkep.md` row 28 kész + row 28b; `kanon.md` §10; `kepek.md` if
      pictures; `docs/IZLES.md` if he rejects something for good; `docs/features/boop-ios.md`; roadmap row and
      milestone; decision in `14-decisions.md`; `docs/CODEMAP.md`.
- [ ] **Shipped:** fresh review, merged `--no-ff` to main and pushed, issue closed, tracker backup; phone install by
      the coordinating session on the owner's word.

## Amire most adsz engedélyt

- Beolvasztás a fő ágba (a kapcsoló mögött; kikapcsolva a mai varázsló marad).
- Képkeret: legfeljebb 0,50 dollár (2 új egész képernyős kép, férfi és nő); eddig 10,78 dollár ment el, ezzel
  legfeljebb 11,28 a 13 dolláros plafonból. Nélküle a beköszöntő képek maradnak (ugyanazokat látja az Indulásban is).
- A telefonra telepítés a koordináló munkameneté, a te szavadra.

## Result (2026-12-22)

Owner OK: **„Mehet, képekkel"** (look, plan, drops and the 0.50 USD picture budget). Done:

- First cut kept; review fixes: the blocking week warning keeps its fix line, the budget legend wraps at large text,
  tier keys say their muscle, Reduce Motion on two animations, the burn is shown on „Már ismerlek" only with a known
  weight, the opening page drops its chapter marks on short screens and at the largest text, the review's per-day
  energy is written only when the days differ, the approve button is „Jóváhagyom" at the accessibility sizes.
- Pictures: round f28, `pc-ind-rutin` and `pc-ind-ismer` (man and woman), six made, four kept, 0.36 USD booked;
  `TOTAL_TARGET` 11.44 → 11.69.
- Tests: `BoopTests/PRVWizardTests.swift` (19). Full BoopKit and Boop suites run; the only failures were the known
  timing-flaky kit tests (LearningPause, Sport store, MorningClient; mezo-r36n9.217) and `EsteFlowTests`
  (mezo-r36n9.501), all green when re-run alone, plus one crash in an unrelated in-flight test that did not repeat.
- Checked: dark and light, man and woman, the largest text, iPhone SE (3rd generation), the old wizard with the
  switch off (unchanged), every entry through `RutinWizardCover` (code; only the old onboarding builds the old wizard).
- Not checked live: approve against the real server (the preview has no server; the path is today's, shared), the
  phone (the new wizard stays off in release until 28b).

**Eltérések a tervtől:** the Hangsúly „N nap · M perc" line was also dropped (the Edzés and Hét steps show it); the
picture ledger's committed sum was 11.19, not the 10.78 the plan quoted (the ledger books two rounds more
conservatively), so the target moved 11.44 → 11.69 and the run used 0.36 of its 0.50.
