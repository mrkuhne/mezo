# Paritás — Napló (Atlas · Zúzmara, `mezo-r36n9.439`)

The Zúzmara Napló (`ios/Boop/Zuzmara/Naplo/`) against the audit `audit/03-naplo.md`. Same stores, builders, routes,
sheets and covers as `NaploPage`; with the look off the shell mounts `VilagosShell` → `NaploPage`, unchanged.

## The 22 interactions (audit §3)

| # | Control (audit) | Status | Where in Zúzmara |
|---|---|---|---|
| 1 | Calendar button | kept | header calendar coin („Naptár") → the same `VKCalendarSheet` (90-day entry dots, no future); the pick moves the shared `ZMDay` |
| 2 | Week-strip day (×7) | kept | shared `ZMWeekStrip` in the header; future days locked; marks: tick = entry (`NaploWeek.hasEntry`), today = ring of check-ins done |
| 3 | Week-strip swipe / VoiceOver „Előző hét", „Következő hét" | kept | same strip; `ZMDay.shift(weeks:allowFuture:false)` clamps to today like `NaploWeek.shift` |
| 4 | Done moment tap → answers | kept | done coin in the slate focus tile toggles the answers tile under it (`ZMNaploCheckInDetail`, same data as `VKCheckInDetail`); extra close button |
| 5 | „Pótlom" | kept | pill under each missed coin (7-day window) → the same page-level catch-up cover (`CheckinView` / `EsteView`) |
| 6 | „Most kitöltöm · X" | kept | focus tile button → `openPick(.cover(.checkin / .este))` |
| 7 | „Új bejelentkezés" | kept | focus tile button (today, no open moment) → `openPick(.cover(.checkin))` |
| 8 | Average carousel swipe | moved | „A napod átlaga" is one tile; a `ZMPillToggle` switches Energia · Hangulat · Feszültség · Test (one tap instead of a swipe); at accessibility sizes all answers stacked, no switching |
| 9 | A heted row | kept | milk tap tile (coin done/steps, memoir title) → `onHeted` (push), now also a zoom source |
| 10 | Víz „+2 dl" | kept | Víz tile button (`etel.addWater(200)`, note under the marks) |
| 11 | Koffein − / + | kept | Koffein tile stepper (44 pt), only inside the 8-day window (`NaploPage.markWritable`); minus disabled at 0 |
| 12 | Alkohol − / + | kept | Alkohol tile stepper, same rules |
| 13 | Kiegészítők (today) | kept | door tile → `openPick(.quick(.supplements))`; today only |
| 14 | Sport rögzítése | kept | door tile → `openPick(.quick(.sport))`; every day |
| 15 | Journal text field | kept | journal tile, today only; the window above asks „Mi történt ma?", the field invites „Írd ide, egy sor is elég…"; label „Napló sor: mi történt ma?" |
| 16 | „Mentés" | kept | journal tile → `env.captureJournal(at: now)`; same error line |
| 17 | Keyboard „Mentés" / „Kész" | kept | page-level keyboard toolbar, same rules |
| 18 | „Másik napra" / „Hozzáírás" | kept | journal tile → `openPick(.quick(.journal))`; the sheet itself is restyled behind the flag (`ZMNaploJournalSheet`, same save) |
| 19 | Edzés row | kept | Edzés tap tile → `onTab(.edzes)` |
| 20 | Scene phase → active | kept | `refresh()` |
| 21 | Meal draft arrival | kept | `env.mealDraftsTick` → `loadFood()` |
| 22 | Scroll down | moved | `ZMPage` reports the offset → the Zúzmara bar folds (shell); keyboard dismisses interactively |

Not reachable: **none**.

## Content, states, routes (audit §2, §4–§8)

| Audit item | Status | Where |
|---|---|---|
| Hero: title, date line, calendar, week strip | kept | `ZMHeader` (Napló · date sentence · „Vissza ma" on a past day · strip) |
| „Boop a napról" (past day review: chips, text, „Másnapra") | kept | „Atlas a napról" milk tile at the top of a past day; the text in Atlas's voice |
| Four check-ins: count, open line, four moments with time / energy / state, footnote | kept | slate focus tile: „N / 4 kész", „A … bejelentkezés most nyitva", four coins (filled = done, glacier = open, dashed = missed, clock = ahead) |
| Check-in answers: answers grid, note, „Az órád ekkor" (pulzus, HRV + „lejjebb", lépés, alvás), „még a telefonon" | kept | answers tile |
| Averages: day average, vs. the week line (good / not), four moment values | kept | averages tile: numeral, dot + line, four coins |
| Manual rows: Víz value / target / „most nem elérhető", Koffein, Alkohol („– csésze" never set), note line | kept | Víz tile (meter), mark tiles, note under them |
| Journal lines: time, text, not-sent mark, empty text | kept | journal tile; not-sent = frost wave glyph, read as „még nincs elküldve"; the empty text („Ma még nincs napló-sor." / „Erre a napra nincs napló-sor.") is said once, in the window |
| Automatic: Lépés (/goal), Edzés (perc / tervezett / 0 perc), Kardió, Stressz (+ word vs. usual), Kaja-pontszám (/100, „még zárva", „nincs pontszám") | kept | Lépés · Edzés pair, Kardió · Stressz pair, Kaja tile: the tick dial carries the number, the words say „pont a 100-ból" (or the state) |
| Past-day rules (read-only check-ins, no Kiegészítők, marks only 8 days, „Hozzáírás", past wording) | kept | same conditions |
| Shared day | new | `ZMDay` ↔ Napló's `selected`, both ways; Napló clamps a future pick to today |
| Loading (`env == nil`) | kept | skeleton tiles (slate + milk) + A heted; `-holdLoading YES` shows them too |
| Error / offline | new | header „nincs net" chip from `env.online`; an error tile with „Újra" when the food day cannot be read (was a silent „most nem elérhető") |
| Empty | new | today with no check-in: „Még nincs átlag" empty tile (past days hide the block, as before) |
| Pull to refresh | new | `refreshNaplo(force: true)` + food + marks + past brief (same calls) |
| Routes out (calendar, catch-up cover, check-in / close covers, quick sheets, A heted, Edzés tab) | kept | all of them, same presenters (`\.openPick`, page-level cover and calendar) |
| Debug hooks `-naploDay`, `-naploScroll`, `-naploCalendar` | kept | plus the shell's `-zmDay`, `-zmScroll`, and `-naploSlot 06:30…` (opens that done check-in's answers) |

## Small deviations (decided in the build)

- „A délbeni / estei bejelentkezés" → „déli / esti": the moment's adjective is written out instead of appending „i".
- The journal sheet keeps „Melyik nap" defaulting to Most (audit trap T3), as before.
- The window tile shows Atlas's question („Mi történt ma?" / „Mi történt aznap?") and the day's count of lines and
  the last line's time; the lines themselves stay in the journal tile (no line is cut off in the picture).
- Kiegészítők and Sport rögzítése sit side by side as two stacked doors (coin above the words), so neither title
  breaks mid-word; on a past day Sport is one full-width door.
- At accessibility sizes the focus tile's one-line eyebrow reads „Bejelentkezések" (VoiceOver still hears „A nap négy
  bejelentkezése").

## Found in the simulator and fixed

- **Past day without „Atlas a napról".** In the Zúzmara shell the page appears twice while the shell settles; the
  first read of the day's review was cancelled by the disappear, and the store's 10-minute re-ask pause made the
  second visit skip it — the tile never came. The page now starts that same read outside the view's life (one call,
  not cancelled). `NaploPage` has the same pattern but its shell does not trigger it; `ZMMaPage` reads yesterday the
  same way and may share the race (not this page's file).

## Checked in the simulator (iPhone 17 Pro, iOS 27.2)

Today light / dark (top, middle, bottom), a past day with review and four done coins, a past day with a missed
moment („Pótlom"), the answers tile (`-naploSlot 10:00`), loading (`-holdLoading YES`), offline (`-previewOffline
YES`: „nincs net" chip), accessibility XL (coins in two columns, tiles stacked), the Zúzmara journal sheet, and with
the flag off: `NaploPage` and the old journal sheet unchanged. Pictures: `kepek/naplo-*.png`.
Not checked by eye: VoiceOver reading order, Reduce Motion (code path: `ZMMotion.resolve` / `zmReveal`), the catch-up
cover and calendar sheet (same presenters as before, not restyled).
