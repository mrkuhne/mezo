# ATLAS · Tengerszem — before / after function map

Design experiment `mezo-r36n9.432`, branch `spike/atlas-tengerszem`. Purpose: show where every function of the old app lands in the new look, so
nothing is lost. **Status: the After columns are "planned (guide §6)" — the five page faces are being built while this is written. The
columns will be corrected against the built faces; see the checklist at the end.**

Sources. Before: the six audits in `audit/` (`00-keret` … `06`), read against `main` @ `ebdd02570`. After: `01-utmutato.md` §6 (information architecture), §9 (the
old kit under the look) and §10 (face recipe), plus the kit as built (`02-designrendszer.md`).

How to read the tables:

- **Taps** count the tab-bar tap that lands on the page as 1, then each tap needed to reach the function. Swipes and scrolling are not counted but are named.
- **Layer**: *glance* = the first screen, in a mist pane over the plate; *explore* = open ground under serif section heads; *deep* = an expandable fold (`TSFold`) or the existing sub-page, one tap away.
- **Change** values: *same* (same content, same place in the order, new look) · *moved* (different place or page) · *folded* (was always visible, now opens on demand) · *merged* (two things became one) · *promoted* (went up a layer or to the tab bar).
- Hungarian names are the on-screen names. The companion is "Atlas" in every new string (the old "Boop" strings stay in old components that are embedded unchanged).

## 1. Ma

Before: a tab of `MaPage` — a hero with three score dials, then a vertical list of cards in this order: problem, Boop message, weekly card, carousel "A mai napod", Szokások, Rutin, Szakértők, Idővonal (audit 01 §2.0).

| Function | Before: where (taps) | After: where (taps) — planned (guide §6) | Change | Why |
|---|---|---|---|---|
| Date and day choice | Hero title + calendar button, calendar sheet only; no week strip (1 tap to open the sheet, 2 to choose) | Shared header: date line (opens the calendar) + week of pebbles; past days are one tap on the strip (1 + 1) | moved | One header and one shared day on all five pages |
| Back to today | "Vissza a mai napra" capsule under the date on a past day | "Vissza mára" capsule in the header | same | Same function, shared header |
| Account | Round account button in the hero | Account button at the right of the shared header (every page) | same | Same sheet, now on all pages |
| Three score dials (Terhelés, Regeneráció, Alvás), each opens its score page | Hero, three `VKDialRing`s (1 tap to open a score page: 2) | Glance: three tarns — Regeneráció large, Terhelés and Alvás beside it; each opens its score page (2) | same (reshaped) | One job per page: the day's state in the first screen; ring becomes the tarn gauge |
| Dial values, bands, "over" marker, captions, no-data state | Under each dial | Inside / under each tarn; the same numbers and captions | same | Parity |
| Boop's message (headline + brief lines + time) and "Beszéljük meg" | Boop scene card; opens the chat | Glance: Atlas's one headline (serif); the longer message in explore with the same chat route | moved | Interpretation is Atlas's voice, serif, first |
| "Boop a tegnapodról" row and sheet | Row under the Boop scene (today only); opens the yesterday review sheet | Explore: "Atlas a tegnapodról" row, same sheet | same | Rename only |
| Problem card ("Újra") | Top of the list when the brief fails | `TSProblem` under the header | same | One state family |
| Empty card (not connected / syncing / failed / learning / no calendar / offline / ready) | Card in the list when no brief | `TSEmpty` / `TSProblem` with the same seven copies and actions | same | One state family |
| Loading skeleton | Placeholder cards | `TSSkeleton` (fog over bones), only when nothing is cached | same | One state family |
| A mai napod — Kaja slide (kcal so far / target, three macros, points) | Carousel slide 1, swipe + tap (1 + swipe + 1) | Row "Étel" in "A mai napod" with a one-line summary; opens the Étel tab (2) | folded + promoted | The carousel hid two of three areas; food is now a tab, Ma keeps a one-row summary (guide §6) |
| A mai napod — Sport slide (session, time, state, steps, "Indítás" decoration) | Carousel slide 2 (1 + swipe + 1) | Row "Mozgás": session and steps summary; opens the Edzés tab (2) | folded | Carousel → three rows, all visible at once |
| A mai napod — Egészség slide (Egészségfigyelő dial, headline, gap states) | Carousel slide 3, today only (1 + swipe + 1) | Row "Egészség": the verdict line; opens the Test tab (2); absent on a past day as before | folded | Same |
| Szokások card (chains, "Megvan", "Rögzítem", empty card, "Befejezem", room, wizard, deep link) | Card in the list (1 to see) | Explore section "Szokások", same actions and routes | same | Parity; sub-pages unchanged |
| Rutin card / scene (planned, running, half-done, ended; wizard) | Card in the list | Explore section "Rutin", same states and routes | same | Parity |
| Weekly card: "A heted" or "Heti tanulás" ("Megnézem", "Rendben") | Card in the list, today only | Explore: the weekly card, same two variants and the same dismiss | same | Parity |
| Szakértők card (lead card, Igen/Nem, "Döntök", "+N további", today sheet, page) | Card in the list | Deep: Szakértők (opens on demand or its existing page) | folded | Long tail; the page's job is the state of today (guide §6) |
| Idővonal (the day's sleep, check-ins, meals, workouts, sport) | Last section of the list, always open | Deep: Idővonal, folded | folded | Long tail |
| Ask Atlas (was "Kérdezd Boopot" accessory) | System bottom accessory (1 tap) | Atlas entry in the bar (1 tap); the chat is the same pushed page | moved | Custom bar |

Not on Ma before and not added (audit 01 §0): `observations`, `conflict`, `capacity`, `energy`, `tonightTip`, `nextMealTip`, `intention`, `calendar`, `hrToday`,
`weight`, `recovery`, `nightsKnown`, `Brief.Line.link`. The `etel` store loaded by `MaPage` but unread stays unread.

## 2. Étel

Before: **not a tab.** A pushed page (`KajaRoot` → `KajaPage`) reached from Ma's carousel (tab 1 + swipe + slide tap = 2 taps, then a back button to leave), from chat cards, and from the "+" panel's food chips. The live page has: hero (title, date, week strip, dial between cutlery, one sentence), job cards, Minőség + Vércukorhatás cards, search door, week doors, Kaja-célok, Makrók, Nettó energia, glucose curve, 23 quality factors, Idővonal with the hour grid (audit 02 §2).

| Function | Before: where (taps) | After: where (taps) — planned (guide §6) | Change | Why |
|---|---|---|---|---|
| Reach the page | Ma carousel slide → pushed room, with a back button (2) | Second tab of the bar (1) | promoted | Food is the second main page |
| Date and day choice | Hero title, week strip, calendar button; own day (`KajaStore.date`) | Shared header and `TSDay`; the host follows it with its own `select` | moved | One header, one day |
| Day score (dial 168 pt, word "kiváló nap" … , locked/no-data states, tap → score page) | Hero dial between cutlery (1 + 1 for the score page) | Glance: the day's score tarn + Atlas's sentence; tap opens `KajaScorePage` | same (reshaped) | Ring → tarn gauge |
| The one sentence (what adds most / pulls down; unlock kcal; "Még nem rögzítettél ma") | Under the dial | Glance: Atlas's serif sentence | same | Interpretation reads as serif |
| Stale label ("Nincs net — a legutóbb mentett állapot") | In the hero | Quiet line under the header | same | One offline family |
| Net energy (eaten − burned, scale, égetett / evett) | Card "Nettó energia", below goals and macros | Glance: net energy | promoted | A one-number answer belongs in the first screen |
| Record a meal (hour "+" buttons, composer, photo / text / barcode / drink / recipe / pantry via the global plus) | "+" per hour in the day grid at the bottom; global plus | Glance: "Étkezés rögzítése" button (same `MealComposerSheet`); global plus unchanged | promoted | The one action of the page |
| Job cards (analysing / ready / failed / photo waiting; Megnézem, Újra, Elvetem, Fotó feltöltése) and the ready drawer | Below the hero | Under the glance, same actions | same | Parity |
| Today's meals / day timeline | Bottom: 17-row hour grid, 06:00–22:00 | Explore: hours that have meals first; the full hour grid one tap away | folded | The empty hours were most of the scroll |
| Hour grid "+" at a chosen hour (past hours of the shown day) | Every row | Inside the full hour grid | folded | Same behaviour, one tap deeper |
| Meal tap → meal page | Timeline meal card / glucose marker / score / factor pages (1 + 1) | Same routes from the meal rows | same | Sub-pages unchanged |
| Makrók (g / % toggle, Zsír · Szénhidrát · Fehérje) | Card | Explore: Makrók as a `TSSplit` + three numbers, g / % toggle kept; protein = blush, carbs = sand, fat = sky | same (reshaped) | Macros drawn in the palette |
| Kaja-célok (met / of, energy-and-macros, "Érd el", "Ne lépd túl", goals page, editor) | Card | Explore: Célok, same goals page and editor | same | Parity |
| Minőség and Vércukorhatás (two small cards) | Two-up cards below job cards | Explore: Minőség + Vércukorhatás | same | Parity |
| Vércukorhatás ma — glucose curve with meal markers | Card, only with meals | Explore: the glucose curve as a ridge, markers open the meal | same (reshaped) | Series → ridge |
| 23 quality factors (sorted, missing dimmed) → factor page (14–63 days) | Section, always open (1 scroll + 1 tap) | Deep: expandable block of all 23 factors; row → `KajaFactorPage` | folded | Long tail |
| Search door "Receptek, ételek, kamra" | Door below the small cards | Deep: doors Receptek · Ételek · Kamra | folded | Door, not content |
| Heti menü, Bevásárlólista (only with a running Rutin season) | Week doors | Deep: doors, same condition | folded | Door |
| Pull to refresh | `.refreshable` on the page | `TSPage(refresh:)` | same | Parity |
| Loading / hard error / offline | `KajaEmptyState` skeleton and error | `TSSkeleton` / `TSProblem` / quiet line | same | One state family |
| Food shown on Ma | Carousel slide with kcal and macros | One row on Ma that opens this tab | moved | Ma no longer repeats food detail |

Not on the live page before and not added: the old `EtelMa` content (kcal-left ring, plan windows, kímélő banner, drinks and water cards, supplements card, swipe-to-delete, Hét / Receptek / Kamra tabs) — dormant (audit 02 §2.4).

## 3. Napló

Before: tab with hero (title, date, calendar, week strip with entry marks), then: "Boop a napról" (past days only), "A nap négy bejelentkezése" scene, "A napod átlaga" carousel, "A heted" row, "Kézi rögzítés", "Mai bejegyzések" journal card, "Automatikus" (audit 03 §2).

| Function | Before: where (taps) | After: where (taps) — planned (guide §6) | Change | Why |
|---|---|---|---|---|
| Date and day choice | Hero calendar button + own week strip (`NaploWeekStrip`) with entry marks | Shared header; marks = "something recorded" dots from data the host already has | moved | One header, one day |
| The four check-ins (Reggel / Délben / Délután / Este; done, now, missed, upcoming) + count | Scene "A nap négy bejelentkezése" (1) | Glance: the day's check-ins and the close as one strip of moments | same (reshaped) | One strip |
| Done moment tap → its answers inline | Scene tile tap | Tap on a done moment opens its detail | same | Parity |
| "Pótlom" (catch up) | Pill on a missed tile → catch-up cover | Glance: the one thing still open — "Pótlom" | promoted | The page's single action |
| "Most kitöltöm · …" / "Új bejelentkezés" | Scene CTA | Glance: the open action | promoted | Same |
| "Atlas a napról" (past-day review, chips) | Top card on past days | Explore: "Atlas a napról" on past days | same | Voice section |
| A napod átlaga (Energia, Hangulat, Feszültség, Test; day mean, vs week, four moments) | Carousel of dial slides (1 + swipe) | Explore: the averages as ridges, same four series and numbers | same (reshaped) | Series → ridge; carousel removed |
| Bejegyzések / Mai bejegyzések (text field "Mi történt ma?", Mentés, "Másik napra", "Hozzáírás", lines, pending icon) | Card below the averages | Explore: Bejegyzések, same field and save | same | Parity |
| Kézi rögzítés (Víz +2 dl, Koffein ±, Alkohol ±, Kiegészítők, Sport rögzítése; read-only past 7 days) | Section, always open | Deep: folded block | folded | Long tail |
| Automatikus (Lépés, Edzés, Kardió, Stressz, Kaja-pontszám) | Section, always open | Deep: folded block; the Edzés row still switches to the Edzés tab | folded | Long tail |
| A heted (weekly review row, progress dial) | Row between the averages and Kézi rögzítés | Deep: A heted | folded | Long tail |
| Loading / empty states | `NaploPlaceholderCards`; no page-level error | `TSSkeleton` / `TSEmpty` | same | One state family |

## 4. Edzés

Before: the tab is gated by the morning brief (`NapView`); with a brief, `EdzesFulView`: hero (calendar, title, gym settings button, week strip), today block (poster or card), Mezociklus card or build card, free cards carousel (Egyedi edzés, Egyedi sport), "A heted" carousel (Kardió, Izom, Sport), "Izmok terhelése" (audit 04 §2).

| Function | Before: where (taps) | After: where (taps) — planned (guide §6) | Change | Why |
|---|---|---|---|---|
| Date and day choice | Hero calendar + `EdzesFulWeekStrip` | Shared header and `TSDay`; the host maps the day to its own `fulDay` | moved | One header, one day |
| Today's session (name, focus, facts, progress, state: rest / workout / catch-up / sport / done) | Poster or card at the top (1) | Glance: today's session — name, length, state | same | One job: what do I train |
| Indítás / Folytatom / Eredmény ("Megnézem a mai eredményt") | Poster / card button | Glance: the one action | same | Parity |
| Másik nap / "Mégis a mai napot csinálom" / "Aznapi mozgás" | Buttons in the today block | Under the glance, same actions | same | Parity |
| Loading state of the today block | `VKSkeleton` | `TSSkeleton` | same | One state family |
| Gated states (no brief: loading / problem / offline / not connected) | `NapView` wrapper | Kept by the host (`NapView` is not replaced) | same | Host keeps its logic |
| A heted — Kardió and Izom load (value, word Tanulom / Alacsony / Optimális / Magas, band) | Carousel slides 1–2 (1 + swipe) | Explore: two tarns | same (reshaped) | Dial → tarn; carousel removed |
| A heted — Sport (done / planned, first three rows, Részletek, Rögzítés) | Carousel slide 3 | Explore: Sport next to the tarns | same | Parity |
| Izmok terhelése (8 muscle groups, terem / sport legend, empty line) | Card near the bottom | Explore: same eight groups; the unisex muscle map stays | same | Parity |
| Mezociklus card (week x / n, split, week bars) → `MezoHomePage` | Card below the today block (1 tap to open: 2) | Deep: Mezociklus → block | folded | Long tail of planning |
| Build card ("Építsd fel a Rutinod" / "Mezociklus építése") | In place of the Mezociklus card | Deep, same condition | folded | Same |
| Egyedi edzés, Egyedi sport (free cards) | Carousel of two cards | Deep: Egyedi edzés / sport | folded | Rarely first-screen |
| Gym settings ("Mi van a termemben" → `GymSheet`) | Slider button in the hero | Deep: Terem-beállítások | folded | Settings, not a daily action |

Still not reachable on this page, as before (audit 04 §2.X): the exercise carousel, "A mai terhelés" body map, "Hol tartasz" arc, "Következik", the old Mezociklus / Gyakorlatok / Előzmények tabs, the Rest-end sheet trigger.

## 5. Test

Before: tab with hero (title, date, calendar, week strip with weigh-in marks), a three-scene carousel (Alvás, Súly, Testadatok és célok), the Egészségfigyelő summary card, a nudge card, and three metric groups of trend cards (audit 05 §2).

| Function | Before: where (taps) | After: where (taps) — planned (guide §6) | Change | Why |
|---|---|---|---|---|
| Date and day choice | Hero calendar + `NaploWeekStrip` with weigh-in marks | Shared header and `TSDay`; marks = weigh-in dots | moved | One header, one day |
| Egészségfigyelő (headline, sentence, N of M normal dial, "off" chips, "Kapcsold össze", loading and gap states) | Summary card below the scene carousel (1 + scroll) | Glance: the verdict — headline, sentence, what is off | promoted | The page's question: what do my body's data say |
| "Kapcsold össze" (Health connect flow) | Summary card button | Glance, with the verdict when unavailable | same | Parity |
| Alvás scene (last night, times, status, score, 14 night bars + usual band, Részletek, Rögzítés) | Carousel scene 1 (1 + swipe) | Explore: Alvás — 14 nights as stones against the usual band; Részletek → sleep room, Rögzítés → sleep sheet | same (reshaped) | Series → stones; carousel removed |
| Súly scene (trend kg, pace, goal line, latest weigh-in, to-goal, note, Részletek, Mérés) | Carousel scene 2 | Explore: Súly — trend, pace, goal; Részletek → weight room, Mérés → weight sheet | same | Parity |
| Testadatok és célok scene (daily base kcal, goal pill, source line, primary / wizard button) | Carousel scene 3 | Explore: Testadatok és célok | same | Parity |
| Nudge card ("Pontosabb napi keret…", Beállítom, later) | Card between the summary and the groups | Under the glance, same condition and actions | same | Parity |
| Nine trend series — Testösszetétel (Testzsír, Izomtömeg), Szív és légzés (Nyugalmi pulzus, HRV, Légzésszám, Véroxigén), Erőnlét és hőmérséklet (Csuklóhőmérséklet, VO₂max) | Three group carousels of trend cards (1 + swipes) | Deep: the nine series as ridges, in three folds | folded | Long tail |
| Group empty sentences | Per group card | Per fold, `TSEmpty` | same | Parity |
| Rögzítés (sleep log, weigh-in) | Buttons inside the scenes | Deep: Rögzítés, plus the global plus | folded | Logging has the global plus |
| Past-day behaviour (weight cut to the day, sleep from the brief, vitals as of that day) | Host logic | Unchanged host logic | same | Hosts keep logic |

## 6. Structural moves

| Move | Before | After | Source |
|---|---|---|---|
| Food promoted to a main tab | A pushed room under Ma's carousel; food chips in the plus panel | Étel is tab 2; Ma keeps one summary row that opens it; plain food-room requests land on the tab (`TSShell.open`) | guide §6, `TSShell` |
| One header, one day | Three different week strips (Ma had none), each page its own day (`Date?`, `String?`, `String`) | `TSMainHeader` on every page, `TSDay.shared`, hosts follow with their own day-change function | audit 00 §0 fact 3, guide §10.3 |
| Ma's carousel → three rows | One carousel "A mai napod" (swipe to see Sport and Egészség) | Three rows (Étel · Mozgás · Egészség), all visible, one tap each | guide §6 |
| Long tails fold | 23 quality factors, hour grid, nine trend cards, manual and automatic rows, Szakértők, Idővonal always open | `TSFold` / existing sub-pages: one tap away | guide §6 |
| Rings → tarns | `VKDialRing` | `TSDepthGauge` | guide §2.3 |
| Carousels removed | `VKSceneCarousel` on Ma, Napló, Edzés, Test | Rows, open sections, ridges and stones | guide §3 "Never a carousel inside a card" |
| Scores and series | Ring and glow line | Tarn, ridge, stones (`TSBars`), `TSLevel` | guide §2 |
| Interpretation voice | "Boop" | "Atlas", serif; sentences go through `TSAtlasNote` | guide §3, §7 |
| Layers | A flat scroll of equal cards | Glance → explore → deep on every page | guide §3 |
| Look switch | One look | `TSLook`: `-look tengerszem` at launch; `eredeti` is unchanged | `TSTokens.swift` |

## 7. Global navigation

| | Before | After |
|---|---|---|
| Main pages | Four tabs: Ma · Napló · Edzés · Test (`VKTab`) | Five: Ma · Étel · Napló · Edzés · Test (`TSTab`) |
| The bar | The system `TabView`: iOS 26 glass bar, `.tabBarMinimizeBehavior(.onScrollDown)`; the minimise is the system's | A custom `TSBar` (three mist capsules); the fold follows the scroll (`TSChrome.fold`, 72 pt of travel) and settles at 0 or 1 |
| Ask the AI | A `tabViewBottomAccessory` row "Kérdezd Boopot" (enabled only on a tab root; a tap anywhere, mic included, opens the chat) | The Atlas entry in the bar; folded it widens into "Kérdezd Atlastól" with a mic; both open the chat |
| Quick capture | A prominent "Rögzítés" tab (iOS 26 role `.search`, 27 `.prominent`); never selected; floating plus on pushed room pages | A sage plus in the bar, always at the right edge; the same `CapturePanel`; the old floating plus stays on pushed room pages |
| What the minimised bar shows | The system chooses | The active page's icon only |
| Routing | `VilagosShell`: one stack per tab, `shellPlace(for:)`, `ShellPage` | `TSShell`: the same, plus Étel as a tab |
| Pushed pages | Bar stays with the system bar | Bar slides away and hides while a tab has a pushed page |

## 8. What did not move

About a hundred sub-pages stay where they are, reached by the same routes (`ShellPage.room / score / aHeted / testadatok / chat`, navigation destinations, sheets
and covers owned by the hosts). They are re-skinned through the old kit under the look (guide §9, `TSLook.on`): ground, ink, hues, cards, buttons, rings → tarns,
glossy icons → outline symbols. Examples (each unchanged in content and route): the score page, the meal page, the factor page, the weekly menu and shopping list,
the recipe and pantry pages, the sleep room, the weight room, Testadatok and its wizard, the workout player, briefing and ceremony, Mezociklus pages and the block
builder, Szokások, Rutin, Szakértők, A heted, the chat, the capture sheets, the account sheet. Business logic, loaders and presentations stay in the hosts; a face only draws.

## 9. To verify against the built faces

- [ ] Every After row above exists in the built face (open each page; compare to the table).
- [ ] The layer of each function matches (glance / explore / deep) and the tap count.
- [ ] Ma: the three tarns open the same three score pages; the three rows open Étel, Edzés and Test; the Egészség row is absent on a past day.
- [ ] Étel: the tab and the plain food-room request agree; the hour grid and the 23 factors fold; meal taps still reach the meal page; pending job cards show for all days as before.
- [ ] Napló: the strip carries the four check-ins and the close; "Pótlom" and the open-moment action work; past-day review appears only on past days; manual rows read-only beyond 7 days.
- [ ] Edzés: the `NapView` gate (loading, problem, offline, not connected) still wraps the face; Indítás / Eredmény / Másik nap work; Mezociklus and the free cards are reachable in the deep layer; the gym settings sheet still opens.
- [ ] Test: Egészségfigyelő states (connect, loading, learning, no reading) intact; the nine series are in three folds; Rögzítés reaches both sheets.
- [ ] Shared day: change the day on one tab, switch tab, the same day is shown; the host's own calendar sheet writes `TSDay`.
- [ ] No field, unit, route or conditional block of the audits is missing (walk each audit's parity list: audit 04 §12 and the interaction tables of 01, 03, 05).
- [ ] Every new string says Atlas, none says Boop or Mezo; old embedded components that still say Boop are listed in the face reports.
- [ ] Update the Change and After columns of this file where the built face differs from the plan.
