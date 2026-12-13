# ATLAS · Tengerszem — before / after function map

Design experiment `mezo-r36n9.432`, branch `spike/atlas-tengerszem`. Purpose: show where every function of the old app lands in the new look, so
nothing is lost. **Status: built in code on 2026-12-13; the After columns are read from the code of the five faces
(`ios/Boop/Tengerszem/TS*Face.swift` and their section files), simulator verification is pending — a later pass fills §9.**

Sources. Before: the six audits in `audit/` (`00-keret` … `06`), read against `main` @ `ebdd02570`. After: the built faces (named per section), `01-utmutato.md` §6, §9, §10 and the kit as built (`02-designrendszer.md`).

How to read the tables:

- **Taps** count the tab-bar tap that lands on the page as 1, then each tap needed to reach the function. Swipes and scrolling are not counted but are named.
- **Layer**: *glance* = the first screen, in a mist pane over the plate; *explore* = open ground under serif section heads; *deep* = an expandable fold (`TSFold`) or the existing sub-page, one tap away.
- **Change** values: *same* (same content, same place in the order, new look) · *moved* (different place or page) · *progressive disclosure* (was always visible, now opens on demand) · *merged* (two things became one) · *changed* (the behaviour or the look of the function itself differs) · *dropped*. Where the old table used *folded* / *promoted*, they now read *progressive disclosure* / *moved*.
- Hungarian names are the on-screen names. The companion is "Atlas" in every new string (the old "Boop" strings stay in old components that are embedded unchanged).

## 1. Ma

Face: `TSMaFace.swift` (glance, message, host sections), `TSMaDay.swift` (the three rows, the Idővonal); host `MaPage` keeps state, loaders, sheets and the sections it still builds itself (weekly card, Szokások, Rutin, Szakértők — `section(s)`). Order on the page: glance · problem · Atlas's message · weekly card · „A mai napod" · Szokások · Rutin · Szakértők · Idővonal.

| Function | Before: where (taps) | After: where (taps) — read from the code | Change | Why |
|---|---|---|---|---|
| Date and day choice | Hero title + calendar button, calendar sheet only; no week strip (1 to open the sheet, 2 to choose) | Shared header `TSMainHeader`: date line opens the calendar sheet (1); week of pebbles, a past day is one tap (1 + 1) | moved | One header and one shared day on all five pages |
| Back to today | "Vissza a mai napra" capsule | "Vissza mára" capsule in the header on a past day (1) | same | Shared header |
| Week strip by VoiceOver | none | Actions „Előző hét" / „Következő hét" on the strip | changed | New accessibility |
| Account | Round account button in the hero | "Fiók" icon button at the right of the header (1) | same | Same sheet, now on all pages |
| Three score dials, each opens its score page | Hero, three rings (1 + 1 = 2) | Glance pane: three tarns, Regeneráció large, Terhelés and Alvás beside it (stacked at accessibility sizes); each opens its score page (2). Disabled on a past day (as before) | same (reshaped) | Ring becomes the tarn gauge |
| Dial values, bands, "over" marker, captions, no-data state | Under each dial | Inside the tarn (number, target-band ring, thin outer ring when over 100) and the caption beside it; "–" and bones while loading | same | Parity |
| Atlas's headline for the day | Boop scene card | Glance pane, serif, above the tarns (`maiCopy(.forma).headline`) | moved | Interpretation first |
| Boop's message and "Beszéljük meg" | Boop scene card; the whole card opens the chat; text cut at 5 lines | Explore: „Atlas üzenete" with the time; text in serif, **not cut**; only the „Beszéljük meg" button opens the chat (2) — tapping the text does nothing | changed | Deliberate: one explicit way into the chat |
| "Boop a tegnapodról" row and sheet | Row under the scene (today only) | Row „Atlas a tegnapodról" under the message, same sheet (2), only when yesterday's review exists | same | Rename |
| Problem card ("Újra") | Top of the list | `TSProblem` right under the glance; retry reloads the day or today's brief | same | One state family |
| Empty card (seven states) | Card in the list | `TSEmpty` with the Nap page's own copy; action for not connected / offline / sync failed | same | One state family |
| Loading skeleton | Placeholder cards | Glance bones + `TSSkeleton` for the message and three rows | same | One state family |
| A mai napod — Étel (kcal, three macros, points) | Carousel slide 1 (1 + swipe + 1) | Row „Étel" (kcal against target, three macros, „N pont" badge, today only); opens the Étel tab (2) — no zoom transition | changed | Carousel → three rows; the food room is now a tab, so the zoom is gone |
| A mai napod — Sport (session, time, state, steps) | Carousel slide 2 | Row „Mozgás": time badge, session state, steps; opens the Edzés tab (2) | changed | Three rows visible at once |
| A mai napod — Egészség | Carousel slide 3, today only | Row „Egészség", today only: summary line; opens the Test tab (2); absent on a past day | changed | Same |
| Swipeable day carousel | One carousel | Removed: three rows, all visible | changed | No carousel inside a card |
| Szokások, Rutin, weekly card ("A heted" / "Heti tanulás"), Szakértők | Cards in the list | The host's own components, unchanged, in the host's section order (`maSections`); same actions and routes | same | Parity; not re-drawn |
| Idővonal | Last section, always open | Last section, always open (a waterline with a pebble per event, the sleep carries its Alvás score) | same (reshaped) | Not folded in the built face |
| Pull to refresh | none known | none (`refresh: nil`) | same | — |
| Ask Atlas (was "Kérdezd Boopot") | System bottom accessory | Bar: Atlas entry, folded it reads „Kérdezd Atlastól" with a mic (1) | moved | Custom bar |

Not on Ma before and not added (audit 01 §0): `observations`, `conflict`, `capacity`, `energy`, `tonightTip`, `nextMealTip`, `intention`, `calendar`, `hrToday`, `weight`, `recovery`, `nightsKnown`, `Brief.Line.link`.

## 2. Étel

Face: `TSEtelFace.swift` (glance, states), `TSEtelSections.swift` (jobs, meals, hour grid), `TSEtelExplore.swift` (Makrók, Célok, Minőség, glucose ridge, factors, doors); host `KajaRoot` (`Kaja/KajaPage.swift`, `tsInput`). Order: glance · jobs · Mai étkezések (+ hour fold) · Makrók · Célok · Minőség és vércukorhatás (+ ridge) · Minőségi tényezők fold · Tovább.

| Function | Before: where (taps) | After: where (taps) — read from the code | Change | Why |
|---|---|---|---|---|
| Reach the page | Ma carousel slide → pushed room with a back button (2) | Own main tab (1); plain food-room requests land on the tab; the pushed room (close button) still exists for other entries | moved | Food is the second main page |
| Date and day choice | Hero title, own week strip, calendar button; own day | Shared header; the strip's pebbles are filled by each day's food score; the host follows `TSDay` | moved | One header, one day |
| Day score (tarn 132 pt, word, locked / no-data) → score page | Hero dial between cutlery (1 + 1) | Glance pane: score tarn (ochre) with the word, „zárva" with a lock when locked; opens `KajaScorePage` (2) | same (reshaped) | Ring → tarn |
| The one sentence | Under the dial | Glance, top, Atlas serif with the Atlas mark: unlock kcal / „Kevés rögzítés ezen a napon." / the summary / „Még nem rögzítettél ma." | same | Interpretation reads as serif |
| Stale / offline label | In the hero | Line under the header „Nincs net — a legutóbb mentett állapot"; no day and offline → `TSProblem` with retry | same | One offline family |
| Net energy (eaten − burned, scale, égetett / evett) | Card below goals and macros | Glance, beside the tarn: number, −1500…+1500 level with the zero tick, „égetett" (bolt) and „evett" (flame) | moved | A one-number answer in the first screen |
| Record a meal — today | "+" per hour at the bottom; global plus | Glance: primary „Étkezés rögzítése" opens the composer at now (2); global plus unchanged | moved | The page's one action |
| Record a meal — past day | "+" at an hour of that day | Glance primary reads „Étkezés rögzítése erre a napra", opens the hour fold and scrolls to it; the hour's "+" then records to that day (3: tab, button, "+") | changed | A meal is never logged to the wrong day |
| Meal saved from the global "+" | Page refreshed on its own | The tab reloads (`shellMealTick`) | changed | New: the tab stays current |
| Job cards (analysing / ready / failed / photo waiting; Megnézem, Újra, Elvetem, Fotó feltöltése) and the ready drawer | Below the hero | Under the glance, never folded; same actions and discard confirmation | same | Parity |
| Day's meals | Bottom: hour grid 06:00–22:00 | Explore: „Mai étkezések" / „A nap étkezései" as rows with a small tarn per meal (the drawn food art is replaced by outline symbols and small tarns); empty line when none | changed | The empty hours were most of the scroll |
| Hour grid + hour "+" | Every row | Fold „Teljes nap óránként" (closed; opens on its own while the day has no meal); the grid is a list, so two meals in one hour no longer overlap; „most" marker (3: tab, open fold, "+") | progressive disclosure | Fixes the old overlap |
| Meal tap → meal page | Timeline card / glucose marker (1 + 1) | Meal row, hour-grid meal, or glucose marker → meal page (2) | same | Sub-pages unchanged |
| Makrók (g / % toggle, three macros) | Card | Explore: „Makrók" with g / % chips (page-local) | same (reshaped) | Drawn in the palette |
| Kaja-célok (met / of, „Érd el", „Ne lépd túl", goals page, editor) | Card | Explore: „Célok" in groups Energia és makrók · Érd el (3 + "more") · Ne lépd túl; **empty groups are hidden**; „Minden cél és a beállításuk" opens the goals page (2) | changed | Fewer empty lines |
| Minőség and Vércukorhatás (two small cards) | Two-up cards | Explore: „Minőség és vércukorhatás", two stats with a level each | same (reshaped) | Parity |
| Glucose curve with meal markers | Card "Vércukorhatás ma", only with meals | Under the stats as a ridge, only with meals; title „Vércukorhatás ma" or, on a past day, „Vércukorhatás aznap"; markers open the meal | same (reshaped) | Series → ridge |
| 23 quality factors → factor page | Section, always open | Fold „Minőségi tényezők" (closed); rows show the server's value text; row → `KajaFactorPage` (3: tab, open fold, row) | progressive disclosure | Long tail |
| Search door, Heti menü, Bevásárlólista | Doors below the cards; week doors only with a running Rutin season | Explore end, section „Tovább": rows „Receptek · Ételek · Kamra", „Heti menü", „Bevásárlólista" (the last two only with a menu store) (2) — not folded | moved | Doors, same conditions |
| Pull to refresh | `.refreshable` | `TSPage(refresh:)` → host reload | same | Parity |
| Loading / hard error | `KajaEmptyState` | Page-shaped skeleton; `TSProblem` with retry (offline wording differs) | same | One state family |
| Food shown on Ma | Carousel slide | Row „Étel" on Ma opens this tab | moved | Ma no longer repeats food detail |

Not on the live page before and not added: the old `EtelMa` content (kcal-left ring, plan windows, kímélő banner, drinks and water cards, supplements card, swipe-to-delete, Hét / Receptek / Kamra tabs) — dormant (audit 02 §2.4).

## 3. Napló

Face: `TSNaploFace.swift` (page, manual and automatic rows), `TSNaploParts.swift` (glance, review, journal), `TSNaploRows.swift` (averages, folds, lines); host `NaploPage`.

| Function | Before: where (taps) | After: where (taps) — read from the code | Change | Why |
|---|---|---|---|---|
| Date and day choice | Hero calendar + own strip with entry marks | Shared header; marks: check on a closed day, dot on a day with a check-in, journal line or close | moved | One header, one day |
| Four check-ins + count | Scene „A nap négy bejelentkezése" | Glance pane: eyebrow, „N / 4 kész", the four moments as one strip of pebbles | same (reshaped) | One strip |
| All four answers | Carousel of dial slides | The four moments sit side by side, all visible; no swiping | changed | Carousel removed |
| Done moment tap → answers | Tile tap | Tap a done pebble toggles its answers inline in the glance (`VKCheckInDetail`) (2) | same | Parity |
| Now / missed pebbles | Not tappable (pill on a missed tile only) | The "most" pebble opens the check-in, the missed pebble opens the catch-up — both tappable | changed | Added |
| "Pótlom" | Pill on a missed tile → cover | Glance button „Pótlom · <moment>" (2) plus the missed pebble | same | The page's single action |
| "Most kitöltöm · …" / "Új bejelentkezés" | Scene CTA | Glance button „Most kitöltöm · <moment>"; „Új bejelentkezés" (secondary) when nothing is open, today only | same | Parity |
| „Írok egy sort" | none | Glance button (today, when nothing else is open): scrolls to the journal field and focuses it | changed | Added |
| Atlas's close sentence | Evening close only | Glance: Atlas's line about the closed day (already on the phone) | changed | Added |
| „Atlas a napról" (past-day review) | Top card on past days | Explore, inline on a past day: „Atlas a napról" with „Másnapra" | same | Voice section |
| Bejegyzések („Mai bejegyzések") | Card below the averages | Explore: field „Mi történt ma?", „Mentés", „Másik napra", „Hozzáírás", lines (2) | same | Parity |
| A napod átlaga (Energia, Hangulat, Feszültség, Test) | Carousel of dial slides | Explore: one block per series — four moments as stones (`TSBars`, 0–10) with the week mean as a dashed line; hidden when no check-in answered | changed | Stones, not ridges; carousel removed |
| Kézi rögzítés (Víz +2 dl, Koffein ±, Alkohol ±, Kiegészítők, Sport rögzítése; read-only beyond 7 days) | Section, always open | Fold „Kézi rögzítés" (closed) (3: tab, open, tap); steppers hidden when not writable; past-day title „… · ezen a napon" | progressive disclosure | Long tail |
| Automatikus (Lépés, Edzés, Kardió, Stressz, Kaja-pontszám) | Section, always open | Fold „Automatikus" (closed); small tarns for steps and food score; the Edzés row still switches to the Edzés tab | progressive disclosure | Long tail |
| A heted | Row between the averages and Kézi rögzítés | Last on the page, the host's own `AHetedNaploRow`, not folded (2) | moved | Closes the page |
| Pull to refresh | none | `TSPage(refresh:)` | changed | Added |
| Food data failed | Silent | `TSProblem` with retry inside the manual fold | changed | Added |
| Offline | none | Quiet line „Nincs net — amit most írsz, a telefonon marad…" | changed | Added |
| Loading / empty | `NaploPlaceholderCards` | `TSSkeleton` (A heted still shown) | same | One state family |
| Typo | „estei" | fixed | changed | Copy fix |

## 4. Edzés

Face: `TSEdzesFul.swift` (page, glance, lanes), `TSEdzesSections.swift` (A heted, Izmok, Tovább, Mezociklus), `TSEdzesGate.swift` (gate); hosts `EdzesRoom` (feed, covers, sheets) and `NapView` (gate). Order: header + lanes · glance · A heted · Izmok terhelése · Tovább.

| Function | Before: where (taps) | After: where (taps) — read from the code | Change | Why |
|---|---|---|---|---|
| Date and day choice | Hero calendar + own strip | Shared header; pebbles: check = something done, dot = something planned; under them two lanes (terem stone dash, sport dusk dot; done filled, planned outlined, missed blush); a future day picked in the room's calendar shows „Előre nézed…" + „Vissza mára" | moved | One header, one day (the shared day cannot hold a future day) |
| Today's session (name, focus, facts, progress, state) | Poster or card (1) | Glance pane: session with „N % megvan" level; loading `TSSkeleton`, problem `TSProblem` | same | One job |
| Primary action | „Indítás" / „Folytatom" / „Megnézem a mai eredményt" | „Indítás" / „Folytatás" / „Eredmény" (1 + 1) | changed | Shorter words |
| Másik nap / Mégis a mai napot csinálom / Aznapi mozgás | Buttons in the today block | Quiet links under the primary button (when nothing to start, the first is the outlined lead; „Másik napot csinálok ma" on such a day) | same | Parity |
| Egyedi edzés | Carousel card | Quiet link on a rest / empty day, and row in „Tovább" (2) | moved | — |
| Gated states (no brief) | `NapView` wrapper | `NapView` keeps the gate and draws it with `TSEdzesGate` (tarn for syncing, problem/empty copy, action, empty-calendar note) | same | Host keeps its logic |
| A heted — Kardió, Izom | Carousel slides (swipe) | Two tarns side by side (stone), word and band; no swiping | changed | Carousel removed |
| A heted — Sport (done / planned, three rows, Részletek, Rögzítés) | Carousel slide 3 | Block „Sport a héten" under the tarns, same actions | changed | Carousel removed |
| Izmok terhelése | Card, ten-pill levels | Section: eight groups, one row each with the muscle mark, a **continuous** level (terem stone, sport dusk) and a %, key „terem / sport"; `TSEmpty` when none | changed | Continuous instead of 10 pills |
| Colours | Terem orange, sport blue | Terem stone, sport dusk everywhere on the page | changed | Palette |
| Mezociklus card → `MezoHomePage` | Card below the today block | „Tovább": card with week x / n and week bars (2); not folded | moved | End of the page |
| Build card | In place of the Mezociklus card | Glance when there is no mezociklus and nothing today; otherwise in „Tovább" | same | Same condition |
| Egyedi sport | Carousel card | „Tovább" row (2) | moved | — |
| Gym settings | Slider button in the hero | Slider icon in the header (2) and „Tovább" row „Terem-beállítások" (2) | same | Both routes |
| Loading of the today block | `VKSkeleton` | `TSSkeleton` | same | One state family |

Still not reachable on this page, as before (nothing new is exposed): „Pihenő vége" (rest-end sheet), the week-review deck, `BlockLoadPage`, the exercise carousel, the missions badge, the Gyakorlatok / Előzmények tabs, "A mai terhelés" body map, "Hol tartasz" arc, "Következik".

## 5. Test

Face: `TSTestFace.swift` (glance, Alvás, Súly, Testadatok), `TSTestTrends.swift` (nine series); host `TestTab`. Order: glance · Alvás · Súly · Testadatok és célok · nudge · „Hosszú távon" folds.

| Function | Before: where (taps) | After: where (taps) — read from the code | Change | Why |
|---|---|---|---|---|
| Date and day choice | Hero calendar + strip with weigh-in marks | Shared header; check = a weigh-in that day | moved | One header, one day |
| Egészségfigyelő (headline, sentence, N of M, off chips, loading) | Card below the scene carousel | Glance pane: eyebrow, verdict with „n/m normál"; bones while loading; `TSEmpty` for learning / no reading | moved | The page's question first |
| „Kapcsold össze" | Summary card button | Glance primary button when `connect` (2) | same | Parity |
| Scene carousel | Three scenes, swipe | Stacked sections Alvás, Súly, Testadatok és célok | changed | Carousel removed |
| Alvás (last night, times, status, score, 14 nights + band, Részletek, Rögzítés) | Scene 1 | Section: 14 nights as stones against the usual band with „szokásos" text; „Rögzítés" → sleep sheet (2), „Részletek" → sleep room (2) | same (reshaped) | Series → stones |
| Súly (trend kg, pace, goal, latest, note, Részletek, Mérés) | Scene 2 | Section: figures plus a **weight ridge** drawn from the existing weight series („Trend · 30 nap"); „Mérés rögzítése" (2), „Részletek" (2); `TSProblem` retry | changed | Ridge added |
| Testadatok és célok (daily base, goal, source, button) | Scene 3 | Section: „Napi alap" kcal, ridge of the weekly base, primary label from the host (wizard or details) (2); `TSProblem` retry | same (reshaped) | Parity |
| Nudge card | Between the summary and the groups | After Testadatok, before the long trends; the old `TDNudgeCard` embedded unchanged, same actions | moved | — |
| Nine trend series | Three group carousels | „Hosszú távon": three folds (Testösszetétel, Szív és légzés, Erőnlét és hőmérséklet), **first open**; a ridge per series with the usual band, one tint (rose) for all nine; **scrub**: drag along a ridge to read a value | progressive disclosure | Long tail |
| Group empty sentences | Per card | Per fold, `TSEmpty` | same | Parity |
| Rögzítés (sleep, weigh-in) | Buttons in the scenes | Buttons inside the Alvás and Súly sections (not in a fold) plus the global plus | same | Stayed in the sections |
| Past-day behaviour, pull to refresh | Host logic | Unchanged host logic; no pull to refresh (`refresh: nil`) | same | — |

## 6. Structural moves

| Move | Before | After | Source |
|---|---|---|---|
| Food promoted to a main tab | A pushed room under Ma's carousel | Étel is tab 2; Ma keeps one summary row that opens it (no zoom); plain food-room requests land on the tab (`TSShell.open`); a meal saved from the global "+" refreshes it | `TSShell`, `TSEtelFace` |
| One header, one day | Three week strips, each page its own day | `TSMainHeader` on every page, `TSDay.shared`, hosts follow with their own day-change function; the week strip has VoiceOver actions „Előző hét" / „Következő hét" | `TSDay`, `TSPage` |
| Ma's carousel → three rows | One carousel „A mai napod" | Three rows (Étel · Mozgás · Egészség), all visible, one tap each; the Kaja zoom is gone | `TSMaDay` |
| Carousels removed | Ma, Napló (answers), Edzés (A heted, free cards), Test (scenes, trend groups) | Rows, all four moments side by side, tarns, stacked sections, folds | guide §3 |
| Long tails fold | Hour grid, 23 factors, manual and automatic rows, nine trends | `TSFold`: „Teljes nap óránként", „Minőségi tényezők", „Kézi rögzítés", „Automatikus", three trend folds. Not folded in the face: Szakértők, Idővonal, Mezociklus, the doors | per page |
| Rings → tarns | `VKDialRing` | `TSDepthGauge` (Ma, Étel, Edzés) | guide §2.3 |
| Scores and series | Ring and glow line | Tarn, ridge (Étel glucose, Test), stones (Alvás, Napló averages), `TSLevel` | guide §2 |
| Colour per domain | Terem orange, sport blue | Terem stone, sport dusk | `TSEdzesSections` |
| Interpretation voice | "Boop" | "Atlas", serif; `TSAtlasNote` | guide §3, §7 |
| Layers | A flat scroll of equal cards | Glance pane → explore → deep on every page | guide §3 |
| Bar steps aside | Bar stays with the system bar | The bar slides away while a tab has a pushed page | `TSShell` |
| Look switch | One look | `TSLook`: `-look tengerszem`; `eredeti` is unchanged | `TSTokens.swift` |
| Score pages | Ring page | `TSScoreFace`: weather of the domain, tarn in a mist pane, values, Atlas's reading with „Beszéljük meg", „A nap", „Trendek" as ridges | `TSScoreFace` |

## 7. Global navigation

| | Before | After |
|---|---|---|
| Main pages | Four tabs: Ma · Napló · Edzés · Test | Five equal tabs: Ma · Étel · Napló · Edzés · Test (`TSTab`) |
| The bar | The system `TabView` with the system minimise | Custom `TSBar`; it folds on scroll (`TSChrome.fold`) into the active tab's icon + „Kérdezd Atlastól" + mic + „+"; a tap on the folded icon opens it again |
| Ask the AI | `tabViewBottomAccessory` row | The Atlas entry in the bar (1); folded it widens into „Kérdezd Atlastól" with a mic; both open the chat |
| Quick capture | A prominent "Rögzítés" tab; floating plus on pushed room pages | A sage plus at the right edge of the bar; the same `CapturePanel`; the old floating plus stays on pushed room pages |
| Selected day | Per page | Shared (`TSDay.shared`) across pages |
| Routing | `VilagosShell` | `TSShell`: the same, plus Étel as a tab |
| Pushed pages | Bar stays | Bar slides away and hides while a tab has a pushed page |

## 8. What did not move

About a hundred sub-pages stay where they are, reached by the same routes (`ShellPage.room / score / aHeted / testadatok / chat`, navigation destinations, sheets
and covers owned by the hosts). They are re-skinned through the old kit under the look (guide §9, `TSLook.on`): ground, ink, hues, cards, buttons, rings → tarns,
glossy icons → outline symbols. Examples (each unchanged in content and route): the score page, the meal page, the factor page, the weekly menu and shopping list,
the recipe and pantry pages, the sleep room, the weight room, Testadatok and its wizard, the workout player, briefing and ceremony, Mezociklus pages and the block
builder, Szokások, Rutin, Szakértők, A heted, the chat, the capture sheets, the account sheet. Business logic, loaders and presentations stay in the hosts; a face only draws.

## 9. Still to verify in the simulator

Built in code on 2026-12-13, not yet seen. A later pass ticks these and corrects the tables where a face differs.

- [ ] Ma: three tarns open their score pages; the rows open Étel, Edzés and Test; the Egészség row is absent and the tarns are disabled on a past day; only the „Beszéljük meg" button opens the chat; the message is not cut.
- [ ] Étel: tab and plain food-room request agree; past-day „Étkezés rögzítése erre a napra" opens the hour fold and the hour "+" logs to that day; today's button opens the composer at now; two meals in one hour do not overlap; empty goal groups hidden; „Vércukorhatás aznap" on a past day; a meal saved from the global "+" refreshes the tab.
- [ ] Napló: four moments side by side; done pebble shows answers, now and missed pebbles open their flows; „Pótlom", „Írok egy sort", pull to refresh, offline line, food-data retry; averages hidden when empty; past-day review only on past days; manual rows read-only beyond 7 days.
- [ ] Edzés: gate states (loading, problem, offline, not connected) still wrap the face; „Indítás / Folytatás / Eredmény"; Másik nap and Mezociklus, Egyedi edzés / sport, Terem-beállítások reachable; stone and dusk colours; continuous muscle levels.
- [ ] Test: verdict states (connect, loading, learning, no reading); weight ridge; nine ridges in three folds with the first open, scrub works; Rögzítés reaches both sheets; nudge shows.
- [ ] Shared day: change the day on one tab, switch tab, the same day is shown; the calendar sheet writes `TSDay`; VoiceOver „Előző hét / Következő hét".
- [ ] Bar: five tabs, folds on scroll and reopens, mic and "+" work, steps aside on a pushed page.
- [ ] Dynamic Type at the largest sizes, VoiceOver labels, smallest iPhone width, reduced motion on every page; no string says Boop or Mezo (old embedded components excepted).
- [ ] No field, unit, route or conditional block of the audits is missing (audit 04 §12 and the interaction tables of 01, 03, 05).
