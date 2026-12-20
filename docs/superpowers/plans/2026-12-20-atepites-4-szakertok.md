# Átépítés — 4 Szakértők (plan)

Issue `mezo-r36n9.421.30` · branch `claude/atepites-4-szakertok-2683a7` · skill `/atepites` · epic `mezo-r36n9.421`.

## What he gets

With „Új kinézet" on, the Szakértők page and the day's sheet („Ma a szakértőktől") open in Atlas · Porcelán, in Ma's
teal; Ma's Szakértők card names the expert and shows the council when there is nothing else to draw. Switch off: the
old screens, untouched.

- **Door** `SzakertokDoor` (`ios/Boop/Porcelan/Szakertok/PSzkParts.swift`): page + sheet, used by both Ma cards
  (`SzakertokRow`, `PMaSzakertokRow`). Every entry goes through it.
- **Page** `PSzakertokPage`: the council lead (the one coloured card: seven faces, names, summary, Atlas's line),
  then Kísérlet · Jóslatok · Mérleg · Véleményeik rólad; read-only facts in wells, the opinions as „A heted"'s deck.
- **Sheet** `PSzakertokTodaySheet` + `PSzkCard`: the canon's sheet, the day's cards as the deck (single card full
  width), every kind with its answers; an answer sinks into a stamp; „Megtartom" still opens the habit wizard
  (old look until row 29b).
- **Expert faces**: each expert's clay icon on a seat in the hue of the area it speaks for (Edző rose, Szomnológus
  violet, Táplálkozó honey, Doki teal, the rest the action colour); Atlas is the pearl. No new picture, no character
  (canon §6: the experts have their own faces).
- **Words**: the server still writes „Boop · …" titles; the new screens say Atlas (`PSzk.voice`, tested); the server
  rename is `mezo-r36n9.421.36`.

## Entries (each lands on the new screen with the switch on)

1. Ma card head „Szakértők ›" → page. 2. Ma card lead line, „+N", the round action buttons → sheet. 3. Monday
„+N heti jóslat a Szakértőknél" → page. 4. Sheet's record card „Mind a szakértők" → page. Checked and not entries:
the chat's Szakértők sheet (no door to the page), the check-in's finishing page (only the exit to the check-in), A heted,
the bell.

## Parity: 56 / 56 rows megvan

Ma card (16): head door · expert named · lead line → sheet · weekly block + feedback · „+N heti jóslat" · experiment
beads · record beads · council when neither · „+N további ma" · tick Igen/Nem · Rögzítem a mérést · Döntök ·
Válaszolok · Megnézem a próbát · Reggeli kérdés kitöltése · error line.
Page (23): back · council faces + spoken names · summary · Atlas's line · running experiment (whose, n/14, title, days,
what is measured, where it is answered) · status card with data bars · closed experiments (yes vs no means, outcome,
kept / let go) · calm Kísérlet · pending prediction (threshold, sentence, when; weekly: baseline) · resolved (verdict,
note) · weekly „Hasznos volt?" · calm Jóslatok · records (hits/total, percent from 10, last ones, one spoken sentence) ·
percent footnote · calm Mérleg · opinion count · three answers · answered stamp · calm opinions · error line · not yet
available · loading · failed / offline with „Újra".
Sheet (17): title + close · deck with dots · confirm · record + „Mind a szakértők" · tick (n/14, days, question,
Igen/Nem, recorded line) · 1–10 one-tap ask · hours stepper + Rögzítem · offer Belevágok / Most nem + recorded ·
result Megtartom / Még 7 nap / Elengedem + recorded · Megtartom → habit wizard · new prediction (+ holnapra) ·
resolved prediction (+ last five) · waiting + bars + check-in · ready · weekly block + feedback · error line ·
VoiceOver hints on every answer.
DEBUG: `-szakertokPage` / `-szakertokToday` kept; `-szakertokScroll` replaced by the kit's `-pcScrollY`; new
`-pSzkState failed|offline|loading`.

## New patterns

None. Built from `PCWell`, `PCTile`, `PCGlyphSeat`, `PCAtlasMark`, `PCGroupHead`, `PCSheetPage`, `PCStepper`, the
primary / secondary buttons, „A heted"'s deck (`PAHetedDeck`) and the weekly block of A2 (`PSzWeeklyBlock`).

## Kész, ha…

- [ ] Parity 56 / 56 with stills (light + dark) — page, sheet kinds, Ma card.
- [ ] Switch off unchanged: `SzakertokMaCardTests` and the app suite green; one still with the switch off.
- [ ] Entries 1–4 land on the new screens (stills / tap-through in the simulator).
- [ ] Looks: largest accessibility size, iPhone SE width, empty / loading / failed / offline, Reduce Motion.
- [ ] VoiceOver: every control labelled, faces hidden, council read once.
- [ ] Canon: one coloured card, Ma's teal, no character, symbols via `PCSymbol`; `kanon.md`, `kepek.md`, `IZLES.md`.
- [ ] Gates: `xcodebuild test` BoopKit + app; `PSzkTests` (voice, page model); `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row `kész`, `kepek.md` expert-face line, `boop-ios.md`, roadmap + milestone, decision in
      `14-decisions.md`.
- [ ] Shipped: merged to main (`--no-ff`, detached `origin/main`), pushed, primary checkout fast-forwarded.
      **Phone install: the coordinator, on the owner's word.**

## Amire most adsz engedélyt

- Merge to main and push (switch default off, so nothing changes for him until he flips it).
- The small Ma-card change (expert named, council fallback) in `PMaLegacyCards.swift` and the door line in
  `SzakertokRow.swift`.
- Picture budget: **0 USD** (no new picture).
