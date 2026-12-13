# Paritás — Edzés (Atlas · Zúzmara, mezo-r36n9.439)

One row per item of `audit/04-edzes.md` (§2–§4, §6, §12). The page is `ZMEdzesFace` (`ios/Boop/Zuzmara/Edzes/`),
fed by the unchanged `EdzesFulModel` + `EdzesFulActions` of `EdzesRoom`; every sheet, cover and push stays in the room.
Hooks behind `ZMLook.isOn` only: `EdzesRoom.vilagosFace` (face), `EdzesRoom` briefing cover (detail page),
`NapView.gate` (the brief-gated states of the tab). Flag off = `EdzesFulView` / `WorkoutBriefing` / Napkelte page.

| Audit item | Status | Where in Zúzmara |
|---|---|---|
| **Header** | | |
| Calendar button → `VKCalendarSheet` (marks, latest = block end) | kept | header calendar coin → `actions.calendar` (room's sheet) |
| Settings button „Mi van a termemben" → `GymSheet` | kept | header settings coin (label „Mi van a termemben") → `actions.openSettings` |
| Title „Edzés" + day title + date line | kept | `ZMHeader` page „Edzés", shared date line („Ma, december 13."), „Vissza ma" on another day |
| 7-day strip (letter, number, today, selected) | kept | shared `ZMWeekStrip` (`ZMDay.week(allowFuture: true)`), swipe = week |
| Gym mark ×4 + sport dot ×4 | moved | one mark per day (kit marks): done (gym or sport) = `.done` full dot, planned = `.dot` outline (the kit's documented Edzés mark, not `.tick`), running today = `.ring(progress)`, missed = `.missed` dashed, rest = none; the gym/sport split per day lives only in the VoiceOver words („Edzés megvolt, Sport tervezve.") |
| Day switching → other-day card | kept | `ZMDay` ↔ `fulDay` both ways (`actions.pickDay`; a calendar pick moves every page) |
| **Today** | | |
| Loading skeleton | kept | `ZMSkeletonTile(.slate)` (also `-holdLoading YES`) |
| Poster (workout / pótlás / rest) | moved | the slate focus tile (one tile for poster and card) |
| Card (done, sport, none, past, future) | kept | the slate focus tile; glyph per kind |
| Unreachable („Most nem érem el") | kept | `ZMErrorTile` with the line + „Újra"; „nincs net" pill in the header when the store says offline |
| Pull-to-refresh | added | the page pulls the room's own loads (training day, week, sport, schedule); the old face had none |
| Badge („3. hét · 2. nap") / age text | kept | chip at the head's right / footnote |
| Focus („Mell, hát, váll, kar") / line | kept | under the title |
| Facts (kezdés, kb. hossz, gyakorlat) | kept | three `ZMCoin`s („17:30 kezdés", „62 kb. perc", „6 gyakorlat") |
| Progress + „FUT" | kept | `ZMTicks` (36) + „N% megvan", „FUT" chip; today's strip mark = progress ring |
| Indítás / Folytatom / Megnézem a mai eredményt | kept | on-slate primary button, one tap (→ `actions.start` / `actions.result`) |
| Másik nap / Másik napot csinálok ma | kept | quiet button beside the primary / link when no primary |
| Mégis a mai napot csinálom | kept | link |
| Aznapi mozgás | kept | button (no primary) / link (with primary) → `actions.movement` |
| Nothing (no mezociklus, nothing today) | kept | no focus tile; the build window says it |
| **Mezociklus** | | |
| Mezo card (title, split, date text, week x/y, bars + phase name, deload dashed, a11y) | moved | the page's window tile (`ZMWindow(.edzes)`), white bars, whole tile → `actions.openMezo` |
| Build card (Rutin vs template copy, button) | moved | window tile with the same copy and CTA → `actions.buildOrStart` |
| **Free cards** | | |
| Egyedi edzés → custom layer (list, edit, new, start) | kept | `ZMPair` tile → `actions.customWorkout` (layer unchanged) |
| Egyedi sport → `SportLogSheet` | kept | `ZMPair` tile → `actions.customSport` |
| Carousel paging | moved | two side-by-side tiles (no carousel) |
| **A heted** | | |
| Kardió + Izom dials (status word, band, value, learning text) | kept | two `ZMDial` tiles side by side; status word + good/watch dot; „Optimális sáv: …" / „Még tanulom…" |
| Sport (count, planned, rows, Részletek, Rögzítés) | kept | sport tile: coin done/planned, up to 4 rows (+ detail line, which the old slide hid), „Rögzítés" (`logSport`), „Részletek" (`openSport`) |
| Carousel inside the section | moved | three tiles (no carousel) |
| **Izmok terhelése** | | |
| 8 groups: mark, name, %, gym/sport split bar, legend | kept | one tile, 2 columns (1 at accessibility sizes); `VKMuscleMark` kept as is (fed glacier/steel); `ZMEdzesSplitMeter`; legend terem/sport |
| Empty text | kept | `ZMEmptyTile` with the same sentence |
| **Presentations (room-owned, unchanged)** | | |
| Briefing | moved | Zúzmara `ZMEdzesBriefing` (detail page, behind the flag) — every field and act of `WorkoutBriefing` |
| Player · ceremony · result · other-day · gym · mezo flow · new block · year plan · Rutin wizard · custom layer · movement layer · calendar · sport log | kept | untouched in `EdzesRoom` |
| Rest-end sheet, week review, block load, builder entrances | not reachable | already unreachable from the Világos face (audit §2.X); unchanged, not re-exposed |
| **Brief gating (NapView)** | | |
| Loading / failed brief / not connected / syncing / offline / learning | kept | `ZMEdzesGate`: same `napScreen` decision and actions, frost header + skeleton / `ZMErrorTile` / `ZMEmptyTile` |
| **Briefing detail page** | | |
| Close, day line, title, lede | kept | close coin, „Eligazítás" + day-line chip, slate tile title + lede |
| Time range (±10 %), counts (gyakorlat, éles sorozat, küldetés) | kept | `ZMNumeral` „54–66 perc" + three coins |
| Warning (kímélő mód / exercise warning) | kept | milk tile with the watch dot |
| Missions (photo, kind, exercise, target, from, Vállalom/Elengedem, Miért ez?) | moved | vertical list of tiles (was a carousel); toggle locked while running; „Miért ez?" sheet |
| Engine sentence card | kept | Atlas tile in `ZMVoice` (the engine's sentence, unchanged) |
| Line-up (number, thumb, muscle, name, mission star) | kept | list tile; mission mark = target glyph |
| Start button labels (Indulás · N küldetéssel / küldetés nélkül / Vissza az edzéshez) | kept | pinned at the bottom (always in reach) |

## Checked in the simulator (iPhone, iOS 27.2, `-preview shell -look zuzmara -zmtab edzes`)

- Top / middle / bottom in light and dark (`kepek/edzes-light.png`, `edzes-dark.png`, `edzes-light-lent.png`).
- Fixtures `-edzesFul rest|running|none`: rest-day tile with „Másik napot csinálok ma", running tile („FUT", ticks,
  „38% megvan", „Folytatom", ring mark), no-mezociklus build window with no focus tile.
- Past day (`-zmDay 2026-12-09`: done card, „Vissza ma") and next week (`-zmDay 2026-12-16`: future card, empty marks).
- Loading (`-holdLoading YES`), the error tile with the no-net pill (`-zmEdzesState offline`, a review-only switch in
  `ZMEdzesFace`), the brief-gated tab (`-previewEmpty YES`, light and dark).
- Briefing top and bottom, light and dark (`kepek/edzes-reszlet.png`).
- Largest accessibility text size: the today head, the sport summary and the sport rows stack into one column.
- Flag off (`-look eredeti -vtab edzes`): the old Edzés face draws as before.

## Not verified

- VoiceOver was not run; labels, hints and the combined elements are checked in code only.
- Reduce Motion: the bars' grow and the reveals go through `ZMMotion.resolve`; not watched with the setting on.
- Smallest iPhone width: only one simulator size was used.
- Taps were not driven (no tap tool on this machine's simulator CLI): the day switch was checked through `-zmDay`
  (ZMDay → room), the room → ZMDay direction (calendar sheet pick) only in code.
