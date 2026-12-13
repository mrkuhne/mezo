# Étel (Kaja) — parity of the Zúzmara page against audit 02

Experiment `mezo-r36n9.439`, branch `spike/atlas-zuzmara`. Baseline: `audit/02-etel.md` (the live `KajaRoot` → `KajaPage`).
New page: `ios/Boop/Zuzmara/Etel/` (`ZMEtelPage`, `ZMEtelTiles`, `ZMEtelScorePage`), flag hook in
`ios/Boop/Kaja/KajaPage.swift` (`KajaRoot.page`, the `.score` destination, the first day read). `KajaRoot` keeps every
store, sheet, destination, the pull-to-refresh, the undo toast, the job watch and the routes unchanged.

Legend: **kept** = same function on the new page (where) · **moved** = reachable elsewhere (where) · **not reachable** (why).

## Page sections (audit §2.2–2.3)

| # | Audit item | Status | Where on the new page |
|---|---|---|---|
| 1a | Title + date line | kept | `ZMHeader` „ATLAS · Étel", date sentence („Ma, december 13." / „Holnap, …") |
| 1b | Week strip with the day score rings | kept | shared `ZMWeekStrip` under the header; ring = the day's food score, dot = logged but no score yet; a11y „Étel-pontszám N / Zárva / Nincs pontszám" |
| 1c | Stale label „Nincs net — a legutóbb mentett állapot" | kept | `ZMErrorTile` above the focus tile (with *Újra*) when the fresh read failed + header chip „nincs net" |
| 1d | Dial (score, day word, locked / no data) | kept | slate focus tile: `ZMDial` 136 pt, word chip („jó nap"), „zárva" / „nincs adat" |
| 1e | One sentence (legtöbbet ad / von le; unlock line; empty day) | kept | the focus tile's Atlas line (`ZMVoice`), same `KVModel.summary` / unlock / empty copy; future day: „Ez a nap még előtted van." |
| 1f | Dial tap → score page | kept | the whole focus tile is one button (hint „Megnyitja, miből áll a pontszám") + „Miből áll?" |
| 2 | Job cards (elemzi / kész / nem sikerült / a telefonon / fotó vár) | kept | `ZMEtelJobCards` right under the focus tile; *Megnézem*, *Újra*, *Elvetem* (+ the same confirm), *Fotó feltöltése*; „Boop elemzi" reads „Atlas elemzi" |
| 3 | Minőség · Vércukorhatás small cards | kept | `ZMEtelQualityPair` (ZMPair, ticks, „N pozitív tényező" / „N várható kiugrás", „–/zárva/nincs adat") |
| 4 | Search door „Receptek, ételek, kamra" | kept | the Étel window tile (`ZMWindow(.etel)`) with a „Keresés" field → search page |
| 5 | Heti menü / Bevásárlólista doors | kept | `ZMEtelWeekTiles` pair (menu status line; list coin „checked/live" or „Még üres"); only with a running Rutin, as before |
| 6 | Kaja-célok card (met/of, three groups, +N további, saját cél, nincs adat) | kept | `ZMEtelGoalsTile` „Étel-célok" → goals page; limits show overshoot past the limit tick |
| 7 | Makrók with g / % toggle | kept | `ZMEtelMacroTile`: three coins Zsír · Szénhidrát · Fehérje, `ZMPillToggle` g / %; zero goal no longer divides by zero |
| 8 | Nettó energia (net, égetett bolt, evett flame, −1500…+1500 scale, no movement data) | kept | `ZMEtelNetTile` + `ZMEtelNetScale`; bolt drawn as `ZMEtelBolt` |
| 9 | Vércukorhatás day curve (becsült, gaps, meal markers → meal, now line, hour labels, legend) | kept | `ZMEtelGlucoseTile` on `ZMSpark` (fixed 0…1.1 well, the curve's own cap, so a gentle day looks gentle), 44 pt markers; title „ma" / „aznap" |
| 10 | Minőségi tényezők (all 23 listed, sorted, „–" without data, tap → factor page) | kept | `ZMEtelFactors`: factors with data as coin rows (points, ring, the day's value text); the ones without data in a „Ma még nincs adat" / „Aznap nem volt adat" tile, each still a button |
| 11 | Idővonal: empty line, hour grid 06–22, „+" per hour, now line, meal cards (kcal/P/C/F, score) | kept | `ZMEmptyTile` (today: *Rögzítés* → the „+" panel) + `ZMEtelDayGrid`; close meals now stack instead of covering each other |

## Chrome, states, interactions (audit §2.0, §2.1, §3)

| Audit item | Status | Where |
|---|---|---|
| Back button | kept | a back coin above the header when pushed as a room (chat „lista" / „menu"); none on the tab root (`zmTabRoot`) |
| Calendar button → `VKCalendarSheet` | kept | calendar coin in the header (same sheet, unchanged) |
| Week-strip day pick | kept | moves the shared `ZMDay` → `KajaRoot.select`; swipe = previous / next week; „Vissza ma" pill |
| Loading skeleton (incl. `-holdLoading`) | kept | `ZMSkeletonTile`s under the live header (the header no longer disappears while a day loads) |
| Hard error, no cache (offline / server) | kept | `ZMErrorTile` (*Újra*) + an empty tile pointing at the „+" (*Rögzítés*) |
| Pull-to-refresh | kept | `KajaRoot`'s `.refreshable { reload() }` on the page |
| Undo toast „Visszavonás" | kept | unchanged (`KajaRoot`) |
| Ready drawer „Kész a naplózás" | kept | unchanged sheet on `KajaRoot` (old look; says „Boop · kész") |
| Glucose marker / meal card → meal page | kept | `onMeal` → `openMeal` (unchanged) |
| Hour „+" (backdating rules) | kept | `onAdd` → `MealStart(at:)` (unchanged `at(_:)`) |
| Factor row → factor page (14 → 63 days) | kept | `onFactor` (unchanged load) |
| Floating / bar „+" | moved | the Zúzmara bar's „+" on the tab root and over its sub-pages (the sub-pages' own floating „+" is dropped there only, so there is one „+"); the shell's floating „+" on pushed rooms (unchanged) |

## Deep screens (audit §5)

| # | Screen | Status | Note |
|---|---|---|---|
| 1 | Score page | kept, restyled | `ZMEtelScorePage` behind the flag: dial + word + week average, „Így jön ki" (+/−, slices), Étkezésenként (→ meal), A hét napjai (`ZMBars`), Hogyan számolunk? |
| 2–16 | Factor, search, goals, menu, list, meal page, dimension / glucose drawers, recipe, pantry, refine, composer, meal moment, ready drawer, calendar | kept | the same destinations and sheets of `KajaRoot`, reached through the same callbacks (old look inside) |
| 17–20 | Water / supplements sheets, diet / rhythm settings, recipe workshop | moved (as before) | shell „+" panel, Test → Testadatok, Rutin — not on the food page today either |
| 21–29 | Sensitivity, skip / kímélő, supplement list, recipe import, „Ezt főztem", Hét / Receptek / Kamra tabs, old dimension sheet | not reachable (as before) | dormant `EtelRoom` only in the baseline; the live Kaja page never reached them — out of scope for a look experiment |

Not reachable because of the new page: **none**.

## Verification (simulator, iPhone 17 Pro, iOS 27.2, preview data)

| Check | Result |
|---|---|
| Build | `** BUILD SUCCEEDED **` |
| Light top / middle / bottom, dark top / middle / bottom | checked (`kepek/etel-light.png`, `etel-light-lent.png`, `etel-dark.png`) |
| Score page light + dark | checked (`kepek/etel-reszlet.png`); one „+" only |
| Loading (`-holdLoading YES`) | skeleton under the live header |
| Hard error, no cache | checked with a temporary forced failure (removed): error tile + *Újra* + empty tile with *Rögzítés* |
| Offline chip (`-previewOffline YES`) | „nincs net" next to the date |
| Locked day (`-etelDay empty`) | dial „–" / „zárva", unlock line „Rögzíts még 960 kcal-t…", pair „zárva", empty timeline tile + hour grid |
| Past day (`-zmDay 2026-12-09`) / future day (`-zmDay 2026-12-16`) | loads that day, „Aznapi étkezésed", „Vissza ma" |
| Accessibility XL text | focus tile, goals, macros (rows), factor rows wrap; window tile capped at AX1 |
| Flag off (`-previewRoom etel`, no `-look`) | the old `KajaPage` |
| Not checked | taps (no simulator input in this run): week-strip pick → store, calendar pick → `ZMDay`, the room-pushed back coin; the stale-with-cache tile (each preview launch is a fresh account, so no cache survives); the future-day empty copy (preview gives every day meals) |
