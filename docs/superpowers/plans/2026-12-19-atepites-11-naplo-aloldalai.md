# Átépítés 11 — Napló aloldalai (`mezo-r36n9.421.11`)

> Map row 11 of `.claude/skills/atepites/terkep.md`. Branch `feat/atepites-11-naplo-aloldalai`. Owner's scope choice,
> typed in this session on 2026-12-19: **„A: a kettő vissza"**, then, after the stills, the gym catch-up out (see below).

## What the area is today

| Screen | Swift type | Reachable today? |
|---|---|---|
| Days list | `NapokTab` (`ios/Boop/Naplo/NapokTab.swift`) | **No**, in either look. The owner dropped „Korábbi napok" on 2026-12-07 (`mezo-r36n9.288.9`: „drop Korábbi napok (the Edzés calendar replaces it)"). Only the unreferenced old home (`KezdolapView` → `NapokOnlyRoom`, `NapView(initialNapTab:)`) still builds it |
| A day's sheet | `NaploDayDetail` (same file) | **No**, same reason (plus the DEBUG `-previewOpen naploDay`) |
| Catch-up block | `NaploCatchUpBlock`, `NaploCatchUpModel` (`NaploCatchUp.swift`) | The block: no. Its check-in and close doors live on the Napló page's four moments (A4, `PNaploHero` „Pótlás") |
| Gym catch-up | `NaploGymCover` → `WorkoutAsPlannedSheet` (`Edzes/WorkoutAsPlanned.swift`) | **No**, in either look: lost with the day sheet (#104 „Megvolt"); the owner wants it on the Edzés page (`mezo-r36n9.509`) |

The Napló page with the header calendar is a day's details for any day (A4, `PNaploPage`). So the run does not rebuild
the list or the sheet (removed on purpose stays removed, skill §4); it brings back the evening summary that went with them.

## What he gets (switch on)

**A closed past day's evening.** Under the writing well, pressed in (it only shows): „A nap mérlege", „A nap célja",
„Energia este", „Atlas céljai" (the old „Boop céljai"), and the evening's line unless the well already shows it word
for word.

**Not the gym catch-up.** The first cut also put the past day's „Edzés pótlása" door and a Porcelán Megvolt sheet on
the Napló; the owner took it out after the stills (2026-12-19: „az az edzés pótló cucc ide nem is kell. az Edzés fülön
kéne tudni utólag rögzíteni edzést. erre kéne ott egy funkció majd"). It is its own issue: `mezo-r36n9.509`.

**No Edzés line on the Napló** (owner, watching the simulator: „az egész edzés blokkot vedd ki a naplóból").

**„Más nap" is a small calendar** (owner: „a naplónál a másik nap gomb béna, legyen egy kis naptár ikon helyette és
akkor nyíljon le egy naptár"). Main gained Keret's shared `PCWhenPicker` meanwhile (the journal sheet and every
Porcelán quick logger use it), so the change is made there: „Ma · Tegnap" and a calendar round button that drops a
graphical month open in a well; a picked day closes it. A time choice keeps „Más időpont".

Switch off: nothing changes (the old Napló page, the old sheets and loggers are untouched).

Owner's OK for this scope: „Mehet" (2026-12-19, typed in this session).

## Entries

| Entry | With the switch on |
|---|---|
| Napló page, a past day picked in the calendar | the evening summary — new |
| `.nap(.napok)` (old Napok doors, `naplo` deep link, Évad's day dots) | already the Napló tab (`shellPlace`, A1) |
| The bell, the Ma cards, notifications | none open this area today |

## Parity list

| # | Old | Porcelán | State |
|---|---|---|---|
| 1 | Days list rows (date, rating word, goal, energy line, journal line, pending, empty day) | the calendar's day marks + the Napló page of that day | removed on purpose (2026-12-07) |
| 2 | Day sheet head (date) | `PCHeader` day + „Ma" | megvan (A4) |
| 3 | Moments with done marks | `PNaploHero` four moments | megvan (A4) |
| 4 | „Check-in pótlása: …" doors | hero „Pótlás" | megvan (A4) |
| 5 | „A nap még nincs lezárva" + „Lezárom a napot" | hero evening moment's catch-up | megvan (A4) |
| 6 | „Edzés pótlása: <title>" door | — | moved out by the owner: Edzés page, `mezo-r36n9.509` |
| 7 | `NapErtekelesCard` (Atlas about the past day) | — | removed on purpose (A4 round 6: no Atlas message) |
| 8 | `ClosedDayCard` rows | `PNaploEveningSummary` rows | **new, built** |
| 9 | `ClosedDayCard` quote (text / waiting for transcript) | same, unless repeated in the well | **new, built** |
| 10 | Energy curve, tapped dot → answers | hero moment tap → `PNaploCheckInDetail` | megvan (A4) |
| 11 | „A nap sorai" | `PNaploJournalWell` lines | megvan (A4) |
| 12 | The day's meal photos | Étel page of that day → meal page | elsewhere (Étel) |
| 13 | Napló's Edzés line (minutes, opens Edzés) | — | removed by the owner (#276) |
| 14 | „Más nap" chip + compact date picker | calendar round button + month in a well | **changed by the owner, built** |

9 / 9 rows that stay on the Napló are covered (rows 1, 7 removed on purpose; row 6 goes to the Edzés page; row 12 lives on the Étel page).

## Az én döntéseim

- The evening summary is pressed in (read-only), Napló blue icons: star, target, bolt, clipboard. No title over it
  (owner: no section titles); VoiceOver reads it as „Az esti zárás".
- Only on a past day (that is what was lost); today's evening stays in the close flow.
- `NapokTab` / `NaploDayDetail` stay in the code untouched until the closing run (Zárás) removes the old screens.

## Kész, ha…

- [ ] Parity: rows 8, 9 shown in stills; nothing invented
- [ ] Switch off unchanged: app tests pass; one still of the old Napló on a past day
- [ ] Entries: a closed past day picked in the calendar shows the summary; today and an open day do not; the calendar opens from the journal sheet and the quick loggers
- [ ] Looks: light and dark, largest accessibility text, iPhone SE width, Reduce Motion
- [ ] VoiceOver: the summary's rows and line labelled
- [ ] Canon: one coloured card (the writing scene), Napló blue, every symbol through `PCSymbol`
- [ ] Gates: `xcodebuild test` BoopKit + app (builder test `PNaploEveningTests`); `gen-codemap`; `lint-docs` 0 errors
- [ ] Books: `terkep.md` row 11 `kész`, `docs/features/boop-ios.md`, roadmap + milestone, decision in `14-decisions.md`
- [ ] Shipped: merged to main; **phone install left for the shared install** (owner, 2026-12-19: „majd telepítjük később")

## Amire most adsz engedélyt

- Merge to main (local `--no-ff`, push).
- Pictures: **0 USD** — no new picture, only existing icons (spent so far 9.37 of 10 USD, unchanged).
- No phone install in this run.
- No file another issue owns. One kit file is touched after the owner's word: `BoopDesign/Porcelan/PCSheet.swift` (Keret's `PCWhenPicker`; Keret merged and idle).
