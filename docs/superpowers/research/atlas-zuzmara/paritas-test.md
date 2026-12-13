# Paritás — Test (Atlas · Zúzmara, `mezo-r36n9.439`)

One row per item of `audit/05-test.md`. Zúzmara files: `ios/Boop/Zuzmara/Test/ZMTestPage.swift` (container),
`ZMTestTiles.swift` (tiles), `ZMTestSulyRoom.swift` (the Súly room in the look, hooked in `Suly/SulyRoom.swift` behind
`ZMLook.isOn`). Flag off: the shell mounts `VilagosShell` → `TestTab` and `SulyRoom.classic`, unchanged.

Legend: **kept** = same place/role, restyled · **moved** = reachable elsewhere / another shape · **not reachable** = gone.

## 1. Entry, data, lifecycle

| Audit item | Status | Where in Zúzmara |
|---|---|---|
| Init `onSleep` / `onWeight` / `onTestadatok` (shell call) | kept | `ZMTestPage` same signature; `ZMShell` unchanged |
| Env stores `TestadatokStore`, `VitalsStore`, `SulyStore`, `RitmusEnvironment`, `MorningStore`, `HealthLink`, `RutinHub`, `\.openPick`, `\.scenePhase` | kept | same `@Environment` reads in `ZMTestPage` (+ `ZMDay`) |
| `.task` vitals load · nudge flag then `testadatok.load()` · `suly.load()` · `weightTick` reload · foreground vitals reload | kept | same modifiers, same order |
| No pull-to-refresh | moved | the board now has pull-to-refresh (`ZMPage refresh`): the same three loads, forced — an addition, no new call |
| Local state `connecting`, `pastDay`, `pastBrief`, `calendarOpen`, `wizard`, `nudgeDone = true` | kept | same `@State` |
| State builder `bodyInputs` → `testLoad` → `testState` (+ `-previewTest` DEBUG override) | kept | `ZMTestPage.state`, identical inputs; `-holdLoading YES` now also holds Test (review only) |

## 2. Composition

| Audit item | Status | Where |
|---|---|---|
| Hero: calendar button, „Test", date line | kept | `ZMHeader` (ATLAS · Test) + `ZMCoinButton(.calendar)`; date line `ZMDay.dateLine` („Ma, december 13.") |
| Week strip (Mon–Sun, weigh-in marks, VO words, swipe/VO week actions, future locked) | kept | shared `ZMWeekStrip` via `zday.week(allowFuture: false)`: weigh-in = tick, „Volt / Nem volt mérlegelés.", „Még nem jött el." |
| Scene carousel (3 paged scenes, dots) | moved | no carousel: Alvás = slate focus tile (full width), Súly + Testadatok = `ZMPair` (one column at accessibility sizes) — everything visible without paging |
| Alvás: eyebrow, last night / „Nincs éjszaka", bed–wake times, status, score „N pont", 14 night bars with usual band and dotted missing nights | kept | `ZMTestSleepTile`: label, `ZMNumeral`, times, status dot line, score chip, `ZMTestNightBars` (kit `ZMBars` + band strip, dashed stub for a missing night) |
| Súly: goal line, trend kg / „–", pace + arrow + verdict colour, latest weigh-in + delta, to-goal, note (offline age / unreachable) | kept | `ZMTestWeightTile`; verdict colour → dot; arrow → rotated kit chevron; „unreachable" note → `ZMErrorTile` with retry on the board |
| Súly `Weight.series` (unused before) | moved | now drawn as a 30-day hairline `ZMSpark` in the Súly tile (existing data) |
| Testadatok: „Napi alap" + kcal, goal pill, source line, loading bone, empty copy, 12-week spark, footnote | kept | `ZMTestBodyTile` (tinted), `ZMChip` for the pill, `ZMSpark`, bones while loading |
| Egészségfigyelő card: eyebrow, headline, sentence, dial n/m, off chips, „Kapcsold össze", skeleton, combined a11y label | kept | `ZMTestWatchWindow` = the page's one `ZMWindow(.test)`: coin n/m (filled, ring), chips with thaw dots, connect button, bones; same label |
| Hero states (summary / loading / unavailable / learning / no fresh) | kept | same `testHero` strings; coin „–" in learning / no-measurement |
| Nudge „Pontosabb napi keret…" Beállítom / Most nem, per-account flag, animated away | kept | `ZMTestNudge` (tinted), same copy, hints, `TDNudge` flag and order |
| Metric groups Testösszetétel / Szív és légzés / Erőnlét és hőmérséklet, 8 trend cards | kept | `ZMTestGroup`: section head + milk tiles two by two (`ZMNumeral`, status dot line, `ZMSpark` with band, period label) |
| Group with nothing measured → quiet sentence | kept | quiet milk tile with the group's sentence |
| Wrist temperature as ± deviation, stale „N napja mérve", „Nincs mai adat", „Még nincs elég adat", nil never 0 | kept | same `Metric` values; tile shows them verbatim |
| Page end clearance | kept | `ZM.bottomClearance` (folding bar) |

## 3. Interactions

| # | Control | Status | Where / taps |
|---|---|---|---|
| 1 | Calendar → `VKCalendarSheet` (future locked, „Ma") | kept | header calendar coin → same sheet; pick → `zday.pick(date:)` → Test |
| 2 | Strip day tap | kept | `ZMWeekStrip` → `zday.pick` |
| 3 | Strip swipe / VO „Előző hét / Következő hét" | kept | `zday.shift(weeks:allowFuture: false)` |
| 4 | Scene carousel paging | moved | not needed: the three scenes are on the board |
| 5–6 | Alvás body / „Részletek" → Alvás room (zoom) | kept | tile body + „Részletek" button, 1 tap; zoom source `ShellPage.room(RoomEntry(.alvas))` |
| 7 | „Rögzítés" → `openPick(.quick(.sleep))` | kept | Alvás tile, 1 tap |
| 8–9 | Súly body / „Részletek" → Súly room (zoom) | kept | the Súly tile's upper part (chevron) is the Részletek button, 1 tap; zoom source `.room(RoomEntry(.suly))` |
| 10 | „Mérés" → `openPick(.quick(.weight))`, reload on `weightTick` | kept | Súly tile, 1 tap |
| 11 | Testadatok body → `push(.testadatok(.page))` (zoom) | kept | tile body, zoom source `.testadatok(.page)` |
| 12 | Testadatok primary: wizard cover (Rutin or `TDWizard`) / page | kept | tile button, same label and rule, same `.fullScreenCover` |
| 13 | „Kapcsold össze" → `connectCover` → `ConnectFlow` | kept | in the window |
| 14–15 | Nudge „Beállítom" / „Most nem" | kept | nudge tile |
| 16 | Trend cards: paging only, no tap | kept | metric tiles are not buttons (one a11y element each) |
| 17 | Bar folds on scroll | kept | `ZMPage` → shell `zmScrollSink` |
| — | Past day pick: brief for that day, Súly cut, vitals re-judged, „Rögzítés/Mérés" not day-aware, rooms open today | kept | same `pick` logic, driven by `ZMDay` both ways (Test never looks ahead; Étel/Edzés's future pick clamps to today here) |
| — | „Vissza ma" (new) | kept | `ZMHeader` pill on a past day |

## 4. Routes

| Route | Status | Where |
|---|---|---|
| Calendar sheet | kept | page-level `.sheet` on `ZMTestPage` |
| Alvás room (`NapView(.alvas)` → `AlvasRoom`) | kept | unchanged page, pushed by the shell |
| Súly room (`NapView(.suly)` → `SulyRoom`) | kept | `SulyRoom` mounts `ZMTestSulyRoom` when the look is on: Ütem dial (slate), Ma · Test · Napló (`ZMPillToggle`, same scene storage), highlight + „Súly rögzítése", figures, plan curve, week list, goal row (Évad hidden → plain), rule / body info sheets, ask row („Kérdezd meg Atlast…", opens the chat), pull-to-refresh, read on open, back + „+" coins, edge-swipe back, error / loading / empty states |
| Testadatok és célok (+ Heti tanulás) | kept | unchanged pushed page |
| Wizard cover | kept | page-level `.fullScreenCover`, both paths reload Testadatok |
| Health connect cover | kept | page-level `connectCover` |
| Weight / sleep log sheets | kept | shell's quick sheets via `openPick` (never instantiated locally) |
| Chat | kept | shell bar's Atlas coin / field |

## 5. Debug flags

| Flag | Status |
|---|---|
| `-previewTest default\|off\|empty\|nohealth` | kept |
| `-testDay yyyy-MM-dd`, `-testCalendar YES` | kept (`-testDay` now goes through `ZMDay`; `-zmDay` works too) |
| `-testScroll sleep\|comp\|heart\|other` | moved → `-zmScroll 0…1` (the shared `ZMPage` has no per-block anchors) |
| `-previewTestadatok nudge` | kept |
| `-holdLoading YES` | kept, now also holds the Test board in its loading look |
| `-sulyTab`, `-sulyState`, `-previewRoom suly` | kept (Súly room); `-zmScroll` also opens the frost Súly room scrolled |

## 6. Accessibility and motion

| Item | Status |
|---|---|
| „Test" header trait, VO labels and hints on every control, scene bodies one element with a spoken label | kept (sleep length spoken as „óra / perc") |
| 44 pt targets, action rows fold to a column (`ViewThatFits`), board one column at accessibility sizes (`ZMPair`) | kept |
| Charts hidden from VO (data in labels) | kept |
| Reduce Motion: reveal, nudge, sparks/bars/dial draw-in, shimmer still | kept (`ZMMotion.resolve`, kit parts) |

## 7. Checked in the Simulator (iPhone 17 Pro, iOS 27.2)

Light top / middle / bottom, dark top / middle, past day (`-zmDay 2026-12-09`: „Vissza ma", ring on today),
loading (`-holdLoading YES`), Súly failed + no Health (`-sulyState error -previewVitals none`: retry tile, learning
sleep), not connected (`-previewTest nohealth`: „Kapcsold össze" window), off values + nudge (`-previewTest off -previewTestadatok nudge`: 7/9 coin, off chips), Súly room Ma / Test /
Napló in light and dark, an accessibility text size (board one column, actions stacked), flag off (`-look eredeti`:
the classic Test tab). Fixed in the round: the Testadatok tile label wraps to two lines instead of truncating, a
drawn thermometer for wrist temperature (the kit has none), a real trend arrow instead of a turned chevron, the Súly
room's end clears the shell's floating „+".

Not reachable: **none**.
