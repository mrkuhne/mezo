# Átépítés 12 — Étel aloldalai · `mezo-r36n9.421.17`

> `/atepites` row 12 of `terkep.md`. The pages pushed from the Étel page, in Atlas · Porcelán behind the „Új kinézet"
> switch: the daily score and the two other readings (sync), one factor's page, the search, the goals and the goal
> editor (new). Switch off stays today's app exactly. One OK (look + plan); no picture spent.

## Entries — every way in passes the one door `KajaRoot` (`ios/Boop/Kaja/KajaPage.swift`)

The four pages open nowhere else (no notification, widget, bell or chat link reaches them; checked 2026-12-19). The
switch picks at the door's navigation destinations, so each entry lands on the new page:

| Entry | With the switch on |
|---|---|
| Étel page: score dial, Minőség, Vércukorhatás readings, „Mind a N" | `PEtelScorePage`, `PEtelQualityPage`, `PEtelGlucosePage`, `PEtelFactorsPage` |
| Étel page: a factor row; any reading page or the factor list: a factor row | `PEtelFactorPage` (both factor doors go through one `factorPage(…)`) |
| Étel page: the search door; the weekly menu (old, row 15): „Receptek" | `PEtelSearchPage` |
| Étel page: the goals card and its arrow | `PEtelGoalsPage` → `PEtelGoalEditor` |

## Screens and parity (58 rows, 58 megvan)

- **Napi pontszám** (13): back · title · dial with locked / no score · the day's word · week-average sentence · „Így jön
  ki" (up, down, score, the slice bar, its spoken key) · „Ami a legtöbbet számított" (prototype) · meals → that meal,
  spoken · the week's bars, spoken · „Hogyan számolunk?" (now in the „i" sheet).
- **Minőség, Vércukorhatás** (sync, content unchanged): the same frame; their „how" text in the „i" sheet; the glucose
  page keeps „Becslés az ételeidből, nem mérés." visible under its curve.
- **Egy tényező** (17): back · name · every factor to switch to (scrolls to the chosen one, spoken, selected) · the day
  strip (points, weekday, date, a tap picks the day, older days load at the start, title and range, average, loading,
  spoken with its hint) · picked day's date and „Vissza a naphoz" · points or „Nincs adat", the note, the most it can
  give or take · the meals that gave / took it (four titles by limit and day; time · kcal; opens the meal; hint) ·
  „Hogyan javíts rajta" / „Hogyan kerüld" · „Mit mér és miért" · the source line.
- **Keresés** (15): back · title · field with its prompt, clear, spoken „Keresés" · four modes · four filters · recipe,
  usual and pantry rows with their lines and kcal / protein · a row opens the recipe or the pantry food · „+" logs it ·
  a row with nothing to do is off · spoken row and hint · loading · empty and unreachable lines · the typed pantry
  search (300 ms) · the keyboard steps away on scroll.
- **Étel-célok + szerkesztő** (13): title · the rule sentence · three groups · name, value / goal, unit, bar, over the
  limit in red, „saját cél" · „Automatikus: X" for his own · „Automatikusan számolva" (spoken) · Rutin on: changed in the
  Rutin · Rutin off: pencil → editor · editor: name, the computed value, the number, „Mentem" (off until valid, busy),
  „Vissza az automatikusra", the failure toast, water in litres.

Shared logic moved into tested builders, used by both looks: `KVFactorWeek` (the strip's days, numbers, title,
average, spoken text) and `KajaSearch` (the results, their lines, the load). The goal ruler's step and range:
`PEtelGoalScale`.

## Az én döntéseim

1. **The three readings take the Ma score pages' frame** (`PScoreDetailPage`, #275): back · ATLAS · „i", the dial on
   its plinth with the scene beside it, the word in a pill, one sentence; „Hogyan számolunk?" moves into the „i" sheet
   (the Ma sheet's pattern). The old head was a raised tile that did nothing (grammar §2.1): gone.
2. **Search:** the field (pressed-in well), the modes (one raised tray, the chosen one pressed in, as the bottom menu)
   and the filters (chips) stay pinned while the results scroll; results on trays of twelve rows, lazy. Clay icons:
   recipe the open book, usual meal the clock, pantry the jar (the old food-group drawings belong to the old look).
3. **Factor page:** the factors as raised discs, the chosen pressed in, in honey; the strip with no card; a gift teal,
   a take red, a limit grey, as the factor rows on the Étel page; the lead card honey.
4. **Goals:** while the Rutin is on (today), the rows are read-only wells and one sentence says where they change; the
   editor (only with the Rutin off) is the ruler, a tap on the number types it.
5. Title „Étel-célok" (the Étel page's own heading; the old said „Kaja-célok"). No new scene: `etkezik`, `alma`,
   `seta`, `foto`, `cel` reused.

## The Étel page itself, shortened (owner, 2026-12-19, in this run's look round)

> „nem túl sok scrolling ez az oldalra?" · „a célokat és a minőségi tényezőket előbb nézem meg mint amit már logoltam"
> · „ez a timeline így nem tetszik, a kártyás sorolás vagy egy kártyán sorolás a logolt ételekre jobban tetszik ahol van
> kcal makró és AI score. koppintásra meg kaja részletek" · „az hogy hánykor logoltam tökre nem fontos. és a kcal ne
> subtitle legyen. legyen a kártya egy sorban … és kapjon saját ikont kérlek a makró"

The Porcelán Étel page (A3, `PEtelPage`) was five to six screens long; it is a little over two now. Only the new look changes.

- **Order:** energy and macros · job cards · the three readings · search · goals · factors · the meals · weekly menu.
- **Meals:** `PEtelMealShelf` replaces the hour grid (`PEtelDayGrid`, removed): one tray, a row per meal — Atlas's
  score in front as a seal (`PEtelScoreSeal`: the number, a rim filled as far as the score, a small still spark on
  its top right corner; owner: „vegyük le a kép ikont a kaja előtt és tegyük oda az AI scoret", „a jobb felső
  sarkában legyen egy pici spark szerűség, nem kell mozognia"), the name, then one line of protein, carbohydrate, fat and energy as equal
  values; no time, no meal picture; a tap opens the meal. One „+" in the head logs a meal (the hourly „+" buttons
  went with the grid; the composer sets the time).
- **Goals and factors, only what matters** (owner picked „Csak ami számít" of three ways, 2026-12-19): pure builder
  `KajaFocus` with tests. Goals card: a limit he ran past, a target under three quarters of what the day should have
  by now (never before 10:30; a past day counts whole), three rows at most, and a closing line that counts the rest
  („A többi 4 cél rendben"). Factors: „Legtöbbet adta" (two) and „Legtöbbet elvitt" (two), then „Mind a 23". The whole
  lists are on their pages, one tap away.
- **My proposal in the same cut:** the glucose curve leaves the main page (the third reading says it, its page has
  the curve).
- **Macro icons of their own:** three new clay icons — `protein` a chicken drumstick, `carbs` a round loaf, `fat` a
  half avocado — with `flame` for energy, drawn by `PEtelMacroIcon` on the meal rows, the three macro tiles and the
  search rows. They stand for no system symbol, so the lightning, the leaf and the drop keep their meaning elsewhere.

## Kész, ha…

- [ ] Parity: 58 / 58 megvan, with stills and the builder tests.
- [ ] Switch off: the old pages unchanged (app tests pass; one still of the old search and factor page).
- [ ] Entries: every row of the table above lands on the new page with the switch on.
- [ ] Looks: light and dark, the largest accessibility size, the smallest iPhone, loading / empty / unreachable, Reduce
      Motion, a past day (the factor strip's picked day).
- [ ] VoiceOver: every control labelled, removed texts in labels, the figure hidden.
- [ ] Canon: honey hue, one scene, one coloured card, `PCSymbol`, drawn controls; `kanon.md`, `kepek.md`, `IZLES.md`.
- [ ] Speed: lists lazy, nothing heavy at open.
- [ ] Gates: `xcodebuild test` BoopKit + app; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 12 `kész`, `kanon.md` §10 (pinned search list, mode tray), `docs/features/boop-ios.md`,
      roadmap + milestone, a decision in `14-decisions.md`.
- [ ] Shipped: merged to main. Phone install later, with the A1 session's batch (owner: „majd telepítjük később").

## Amire most adsz engedélyt

- Merge to main (no server change, no data change).
- Pictures: three macro icons, **at most 0.15 USD** (eddig 9,67, ezzel legfeljebb 9,82 dollár).
  Spent: **0.054 USD** (round `e12`, six tries, three kept). Owner OK: „Mehet így” (2026-12-19, his own answer in this
  session).
- The Étel page's own file (`PEtelPage.swift`, row A3, kész; its session is idle).
- No phone install in this run.
- Files of another issue: none.
