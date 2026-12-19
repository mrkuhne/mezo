# Átépítés 11 — Napló aloldalai (`mezo-r36n9.421.11`)

> Map row 11 of `.claude/skills/atepites/terkep.md`. Branch `feat/atepites-11-naplo-aloldalai`. Owner's scope choice,
> typed in this session on 2026-12-19: **„A: a kettő vissza"**.

## What the area is today

| Screen | Swift type | Reachable today? |
|---|---|---|
| Days list | `NapokTab` (`ios/Boop/Naplo/NapokTab.swift`) | **No**, in either look. The owner dropped „Korábbi napok" on 2026-12-07 (`mezo-r36n9.288.9`: „drop Korábbi napok (the Edzés calendar replaces it)"). Only the unreferenced old home (`KezdolapView` → `NapokOnlyRoom`, `NapView(initialNapTab:)`) still builds it |
| A day's sheet | `NaploDayDetail` (same file) | **No**, same reason (plus the DEBUG `-previewOpen naploDay`) |
| Catch-up block | `NaploCatchUpBlock`, `NaploCatchUpModel` (`NaploCatchUp.swift`) | The block: no. Its check-in and close doors live on the Napló page's four moments (A4, `PNaploHero` „Pótlás") |
| Gym catch-up | `NaploGymCover` → `WorkoutAsPlannedSheet` (`Edzes/WorkoutAsPlanned.swift`) | **No**, in either look: lost with the day sheet (#104 „Megvolt") |

The Napló page with the header calendar is a day's details for any day (A4, `PNaploPage`). So the run does not rebuild
the list or the sheet (removed on purpose stays removed, skill §4); it brings back the two things that went with them.

## What he gets (switch on)

1. **A past day's gym catch-up.** On a past day of the last seven, when the block's template day for that weekday was
   not done that week and no workout is open on the phone (the old rules, `NaploCatchUps.compute`, `gymDone`), the
   Edzés line's tile gets a second line „Edzés pótlása · <the day's title>". It opens the **Megvolt sheet** in
   Porcelán (`PWorkoutAsPlannedSheet`, same `WorkoutAsPlannedModel`): the plan's sets, a tap opens the weight field,
   „Mikor" with „A terv ideje" / „Más időpont", one primary „Megvolt". Booking shows the old toast and the door goes.
2. **A closed past day's evening.** Under the writing well, pressed in (it only shows): „A nap mérlege", „A nap
   célja", „Energia este", „Atlas céljai" (the old „Boop céljai"), and the evening's line unless the well already shows
   it word for word.

Switch off: nothing changes (the old Napló page never had either).

## Entries

| Entry | With the switch on |
|---|---|
| Napló page, a past day picked in the calendar | the gym door and the evening summary — new |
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
| 6 | „Edzés pótlása: <title>" door | `PNaploGymCatchUpRow` on the Edzés tile | **new, built** |
| 7 | `NapErtekelesCard` (Atlas about the past day) | — | removed on purpose (A4 round 6: no Atlas message) |
| 8 | `ClosedDayCard` rows | `PNaploEveningSummary` rows | **new, built** |
| 9 | `ClosedDayCard` quote (text / waiting for transcript) | same, unless repeated in the well | **new, built** |
| 10 | Energy curve, tapped dot → answers | hero moment tap → `PNaploCheckInDetail` | megvan (A4) |
| 11 | „A nap sorai" | `PNaploJournalWell` lines | megvan (A4) |
| 12 | The day's meal photos | Étel page of that day → meal page | elsewhere (Étel) |
| 13 | Megvolt: title, „Edzés pótlása · <day>" | sheet head | **built** |
| 14 | Megvolt: loading · error + „Újra" | bones · well + „Újra" | **built** |
| 15 | Megvolt: sets rows, tap → kg field + „Kész" | raised tray rows → well with field + round tick | **built** |
| 16 | Megvolt: „Mikor", „A terv ideje" / „Más időpont", time picker | same, `PCChip` | **built** |
| 17 | Megvolt: hint line, problem line | same | **built** |
| 18 | Megvolt: „Megvolt" (busy, disabled), close (not while booking), no swipe-away while booking, toast, re-read | same | **built** |

16 / 16 of what is still in the app is covered (rows 1, 7 removed on purpose; row 12 lives on the Étel page).

## Az én döntéseim

- The gym door rides on the Edzés tile (one raised shelf, a hairline between), not a tile of its own. Icon: the clay
  calendar (`calendar.badge.plus`), rose seat (training data wears its own hue).
- The evening summary is pressed in (read-only), Napló blue icons: star, target, bolt, clipboard. No title over it
  (owner: no section titles); VoiceOver reads it as „Az esti zárás".
- Only on a past day (that is what was lost); today's evening stays in the close flow.
- The Megvolt sheet has no character (small number editor, `kanon.md` §6) and keeps one primary word, „Megvolt".
- `NapokTab` / `NaploDayDetail` stay in the code untouched until the closing run (Zárás) removes the old screens.

## Kész, ha…

- [ ] Parity: rows 6, 8, 9, 13–18 shown in stills; nothing invented
- [ ] Switch off unchanged: app tests pass; one still of the old Napló on a past day
- [ ] Entries: the past day in the calendar shows both; the door opens the sheet; a booking closes the door
- [ ] Looks: light and dark, largest accessibility text, iPhone SE width, loading / error, Reduce Motion
- [ ] VoiceOver: door, rows, summary, sheet controls labelled
- [ ] Canon: one coloured card (the writing scene), Napló blue, every symbol through `PCSymbol`
- [ ] Gates: `xcodebuild test` BoopKit + app (builder test `PNaploEveningTests`); `gen-codemap`; `lint-docs` 0 errors
- [ ] Books: `terkep.md` row 11 `kész`, `docs/features/boop-ios.md`, roadmap + milestone, decision in `14-decisions.md`
- [ ] Shipped: merged to main; **phone install left for the shared install** (owner, 2026-12-19: „majd telepítjük később")

## Amire most adsz engedélyt

- Merge to main (local `--no-ff`, push).
- Pictures: **0 USD** — no new picture, only existing icons (spent so far 9.37 of 10 USD, unchanged).
- No phone install in this run.
- No file another issue owns: `PorcelanShell`, the kit, `Capture/`, `Csengo/`, `Shell/`, `Napertekeles/` untouched.
