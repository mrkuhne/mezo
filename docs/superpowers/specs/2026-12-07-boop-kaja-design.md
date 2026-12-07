# Boop Kaja szekció — design

- **Date:** 2026-12-07 · **Issue:** `mezo-r36n9.288.8` (programme `mezo-r36n9.288`, epic `mezo-r36n9`)
- **Status:** draft, waiting for owner approval
- **Parent spec:** `2026-12-07-boop-vilagos-ujrahuzas-design.md` — §11 (dark look, decision #202) is the look; §5.1
  (hidden areas) is amended here for recipes and pantry.
- **Inputs:** owner brief 2026-12-07 (chat), Bevel Nutrition screenshots (dark: page top, macros / net energy /
  contributors, timeline page; light: trends, page top — reference only, not committed), the S4 Edzés spike round 2
  (`docs/design_2.0/prototypes/boop-ios-spike/edzes-ful/v2-*.png` on `feat/boop-vilagos-s4-edzes`).

## 1. Intent and why

The owner wants the food section rethought in the Bevel direction: **one page** that answers "how am I eating today,
and why" at a glance, with the deeper data a tap away. Today's Étel room is a Napkelte room with its own inner tab
bar (Ma · Receptek · Kamra · Hét); the new app has **one bottom bar** (Ma · Napló · Edzés · Test + "+"), so rooms lose
their inner tabs. He loves Bevel's "Food Quality Contributors" — the score explained as rows that push it up or down —
and wants it extended with what Boop already computes for every meal (the 8-dimension meal score, WHO checks, macro
balance, processing, glucose band), plus real micronutrients and worked-out goals.

## 2. Goals, non-goals, anti-goals

**Goals**
- One **Kaja page**, top to bottom (owner's order):
  1. the **S4 day picker** (Ma + date, calendar button, week strip H–V; each day's mark = that day's Kaja score ring);
  2. a **big Kaja-pontszám** in the centre, **locked** until enough is logged („Rögzíts még X kcal-t a mai
     pontszámhoz”), with two small cards under it (Minőség · Vércukorhatás);
  3. a short row **Receptek · Ételek · Kamra** — each opens a simple full-screen **search page**;
  4. **Kaja-célok** card;
  5. **Makrók** (dot matrices) and **Nettó energia** (eaten vs burned on one scale);
  6. **Vércukorhatás** as a **day timeline** (owner, 2026-12-07: „kerüljön ki az oldalra mint egy napi timeline”);
  7. **Minőségi tényezők** (contributors), top 8 of the day;
  8. **Idővonal** of the day's meals → a full-screen timeline page.
- **Real micronutrients** (owner chose this over "use what we have", 2026-12-07) and **automatic, editable goals**
  (owner, 2026-12-07: „automatikus és átírható”).
- 24 automatically computed contributors (owner approved the list, 2026-12-07: „tetszik”).
- **Staged** delivery in one session (owner, 2026-12-07: „mehet igen”): step 1 the page on today's data, step 2 the
  micros.

**Non-goals**
- A Kaja tab in the bottom bar (the bar stays Ma · Napló · Edzés · Test + "+").
- The weekly menu, shopping list, Hét tab, seasons — stay hidden (parent §5.1).
- A measured glucose curve (no CGM); the day curve is an estimate from the existing per-plate band.
- Re-tuning the meal score (`FORMULA_VERSION` 6), the glucose rule or its owner-approved texts.
- Lightening the deep food screens (composer, meal detail, recipe detail/import, pantry detail) — they open in their
  current look until their S6 slice (mixed look accepted, parent §3).

**Anti-goals (failure even if it works)**
- A Bevel clone: no Bevel name, copy, icons, emoji food pictures or assets. Our own glyphs (or the existing drawn
  food art), our own words.
- Missing data shown as zero or as a penalty: a contributor with no data is hidden and does not count; a goal with no
  data reads „nincs adat”.
- Two different "day food scores" in the product: the Kaja score is the one food score of a day everywhere (Ma card,
  Napló „Mai számok”, week strip). The dayclose base score stays an internal companion number, not shown as a food
  score.
- A glucose number on screen (the index stays private — `GlucoseResponse.swift` rule 1); "magas" never blames.
- A plain list page (boop skill §2): the page has a hero, cards, its own graphics.

## 3. Constraints

- iOS SwiftUI (`ios/`), backend Spring (`backend/`), contract first in `api/` (`_platform-api-backend.md` §7).
- Hot spots: `api/openapi.yml` + `ios/BoopKit/Sources/BoopAPI/**` (agree with the S3 Napló session
  `local_157e77bb…` before touching), Liquibase master, `ResetDatabase`. `ios/Boop.xcodeproj` is not needed (synced
  groups).
- The day picker is **S4's kit component** (`VKWeekStrip`, `VKCalendarButton`, `VKCalendarSheet` in
  `BoopDesign/Vilagos/`), agreed 2026-12-07 with the S4 session: S4 lands it on main first; Kaja consumes it and never
  forks it. Until it lands the spike copies it locally (throwaway).
- Look: parent §11 (dark ground `#0D0C0F`, VK card, rings with glow, mesh-gradient header, Liquid Glass chrome).
  Kaja's hue: a new `VKHue.kaja` (our own — a warm green-to-lime pair, distinct from Regeneráció's green; settled in
  the spike). Macro dots keep §11's colours.
- Bar: Dynamic Type largest sizes, VoiceOver on every control, smallest iPhone width, reduced motion, empty / loading
  / error / offline, cached content instantly (ServerCache), no heavy work at launch.
- Privacy: no personal health values in commits, docs, Notion; examples are invented.

## 4. Approaches

| Approach | What | Trade-off |
|---|---|---|
| **Staged (chosen)** | Step 1: the whole page with today's data (score, 18 contributors, goals without micros, glucose day timeline, search, timeline page). Step 2: micros + the AI tags → 6 more contributors, micro goals | The owner holds the page within the series; the first days score without micros, the page says so |
| All at once | Everything incl. micros in one release | One finished release, but days later and one big risky merge |
| Phone-side score | Compute the day score and contributors in Swift from the meals | No contract change, but a second scoring engine next to the server's and no other consumer (Napló, Boop's words) sees the same number — rejected (house rule: the server's number is the single source) |

Owner picked **Staged** (2026-12-07).

## 5. What the owner decided

### 5.1 Entry and navigation
- Ma's **Kaja card** opens the Kaja page (full-screen, replaces today's Étel room as the `.fuel` destination). Deep
  links / notifications that pointed at the Étel room land on the Kaja page.
- The "+" stays the logging door (food photo / text / barcode etc.).
- **Recipes and pantry come back** — as search pages from the Receptek · Ételek · Kamra row, not as tabs. The Hét tab,
  weekly menu and shopping list stay hidden. (Amends parent §5.1: split today's single `HiddenArea.receptek` flag into
  a visible recipes/pantry part and a hidden menu part.)

### 5.2 The Kaja score
- 0–100, **built from the contributors**: each contributor has a maximum weight; positives add up to their weight,
  negatives subtract up to theirs; contributors with no data drop out and the positive weights are renormalised so a
  missing measure is never a penalty. Score = clamp(Σ⁺ − Σ⁻, 0, 100).
- **Locked** until the day's eaten kcal reaches **40 % of the day's kcal target** (session's call, owner saw it):
  the ring shows a lock and „Rögzíts még X kcal-t a mai pontszámhoz”. Past days with too little logged stay locked
  („Kevés rögzítés ezen a napon”).
- Two small cards under the ring: **Minőség** (the positive sum vs its max, as a word + bar) and **Vércukorhatás**
  (the day's glucose word: how many expected spikes) — both "–" while locked.

### 5.3 Search pages (Receptek · Ételek · Kamra)
Each is one full-screen page: search field at the top, results below, the row shows counts like
„12 recept · 34 étel · 8 a kamrában”.
- **Receptek** — his recipes (name search), tap → existing recipe detail; "Új recept" → existing import.
- **Ételek** — his own foods: usuals, previously logged foods, and the shared food catalog (incl. barcode products);
  tap → log it (existing serving confirm in the composer).
- **Kamra** — his pantry shelf, search falls through to the catalog; tap → existing pantry detail; add from catalog.

### 5.4 Kaja-célok (automatic, editable)
Three groups (owner approved 2026-12-07):

| Group | Nutrients | Display |
|---|---|---|
| Energia és makrók | kcal, fehérje, szénhidrát, zsír (from the goal engine; more on training days, as today) | bar to the target |
| Érd el | rost, víz (step 1); kálium, magnézium, kalcium, vas, cink, C-, D-, B12-vitamin, folsav (step 2) | bar to the target, flag when under |
| Ne lépd túl | hozzáadott cukor, só, telített zsír | bar to the limit, red when over |

- Targets are **automatic**: energy/macros from the goal engine (unchanged), water/fibre from diet settings
  (unchanged), micros and limits from the European reference values (EFSA DRV / EU NRV) for his sex, age and weight;
  the sugar limit = 10 % of the day's energy, salt 5 g, saturated fat 10 % of energy.
- **Every goal can be overridden** by him (a value or „vissza az automatikusra”); overrides persist per account.
- The card shows „X / Y cél teljesült ma” + the three groups as mini bars; tap → **Célok page** with each goal's
  today value, target, and 7-day average, and the edit control.
- Micros not yet known (step 1, or a meal without micro data) read „nincs adat”, never 0.

### 5.5 Makrók and Nettó energia
- **Makrók**: three dot matrices (fat, carbs, protein; §11 colours), grams and a g / % toggle; tap → macro detail
  (existing data per meal).
- **Nettó energia** = eaten − burned, where **burned = active energy (sport + movement)** from the day's wearable data
  (`Brief.Day.activeKcal`; HealthKit fallback). One horizontal scale (burned side warm, eaten side cool, marker at the
  net), the two numbers (égetett · evett) on the right. No wearable data → burned „nincs adat”, the scale shows
  eaten only.

### 5.6 Vércukorhatás — day timeline
- An **estimated** day curve from 00:00 (or the first meal −1 h) to now: each meal with known carbs adds its plate
  band's shape (the existing low / mid / high 3-hour shapes of `GlucoseCurve`) at its time; overlapping shapes add up.
  No numbers on the axis, only time; a „becsült” label; meals as small markers under the curve.
- Tap a bump → that meal's existing glucose card (expectation, tip, improve).
- Feeds the **Vércukor-kiugrás** contributor (count of high-band meals) and the small Vércukorhatás card.
- Meals without known carbs leave a gap marker („nincs adat”), never a flat line.

### 5.7 Minőségi tényezők (contributors)
Rows: our glyph, name, a bar with a dot (positive green to the right / negative red to the left of a centre tick),
the signed points („+8”, „−3”), arrow → detail (what it measures, today's value, which meals caused it, one tip).
The page shows the **8 with the largest absolute effect**; „Összes tényező” → a page with all that have data today.
A contributor with no data today is not shown and does not count.

| # | Tényező | Sign | Measures (day level) | Step |
|---|---|---|---|---|
| 1 | Rost | + | fibre vs goal | 1 |
| 2 | Növényi változatosság | + | distinct plant categories | 1 |
| 3 | Hüvelyes, olajos mag | + | any legume / nut / seed today | 1 |
| 4 | Feldolgozatlan étel | + | kcal share from NOVA 1–2 | 1 |
| 5 | Fehérje | + | protein vs goal | 1 |
| 6 | Fehérje elosztva | + | main meals reaching a per-meal protein floor | 1 |
| 7 | Edzés utáni evés | + | a meal within 2 h after a workout (training days only) | 1 |
| 8 | Makró-egyensúly | + | P/C/F energy shares vs target shares | 1 |
| 9 | Víz | + | water vs goal | 1 |
| 10 | Rendszeresség | + | meals in his usual windows, none missed | 1 |
| 11 | Hozzáadott cukor | − | free sugar above 10 % of energy | 1 |
| 12 | Só | − | salt above 5 g | 1 |
| 13 | Telített zsír | − | saturated fat above its limit | 1 |
| 14 | Ultra-feldolgozott étel | − | kcal share from NOVA 4 | 1 |
| 15 | Vércukor-kiugrás | − | meals in the high glucose band | 1 |
| 16 | Késői evés | − | a large meal within 3 h before his usual bedtime (sleep data) | 1 |
| 17 | Alkohol | − | the Napló alcohol toggle | 1 |
| 18 | Érzékenység | − | a food on his sensitivity list | 1 |
| 19 | Zöldség és gyümölcs | + | portions today (reference 5) | 2 |
| 20 | Teljes kiőrlésű gabona | + | whole-grain share of grains | 2 |
| 21 | Omega-3 | + | fish / omega-3 source in the last days | 2 |
| 22 | Vitaminok, ásványi anyagok | + | micro goals met | 2 |
| 23 | Feldolgozott hús | − | cured / processed meat | 2 |
| 24 | Olajban sült | − | deep-fried / breaded food | 2 |

Everything is computed automatically from what he logs, the wearable data (sleep, workouts) and what Boop already
extracts from the meal photo / text — no extra AI call (owner condition: „autoamtikusan számolható”).

### 5.8 Idővonal and the timeline page
- On the page: the day's meals in time order (time, glyph/photo, name, kcal and macros), tap a meal → existing meal
  detail; „Teljes nap” → the **timeline page**.
- **Timeline page** (full-screen, like Bevel's): close button, date with picker, a row of the day's **score rings**
  (Terhelés · Regeneráció · Alvás · Kaja) on top, then an **hour grid** with a „+” on every hour (opens the composer
  with that time preset), meals placed at their time with their kcal and macros, a „now” line. Workouts and sleep
  from the day's data appear on the grid as their own quiet markers (read-only).

## 6. Step 2 — micronutrients (server)

- **Data per meal item**: kálium, magnézium, kalcium, vas, cink, C-, D-, B12-vitamin, folsav (+ the step-2 tags:
  plant/veg/fruit portions, whole grain, omega-3 source, processed meat, deep-fried), each with a source
  (`label` / `database` / `estimated`).
- **Sources, in order**: the product's own nutrition data (barcode / Open Food Facts) → a public food composition
  database matched per ingredient (builder picks the dataset; free and redistributable, e.g. USDA FoodData Central,
  CC0) → Boop's estimate in the **same** AI draft call that already estimates kcal/macros (schema extended, no new
  call). Estimated values are marked in the detail.
- Recipes and pantry foods carry the same fields; a recipe's micros sum its ingredients.
- **Old meals**: no micro data → „nincs adat” (the owner was told past days will be incomplete). The builder may
  backfill a recent window if cheap; list it.
- Goals for micros follow §5.4; contributor #22 and the „Érd el” group fill in.

## 7. Calls made by the session (owner may override)

- **One aggregated day payload** for the page (score, lock, contributors, goals, net energy, glucose points, meals)
  from the server, cached per day in ServerCache; no per-card requests. Contributors and the score are computed on the
  server (one engine; Napló and Boop's words can read the same number).
- **Lock threshold** 40 % of the day's kcal target.
- **Burned = active energy** only (not basal), matching the owner's „sport/aktivitás”.
- **Kaja hue** new, our own; settled in the spike.
- **Ma's Kaja card and Napló's „kaja-pontszám”** switch to the new score (one food score). Napló is S3's folder:
  coordinate, don't edit.
- **New folder** `ios/Boop/Kaja/` for the page and its new sub-pages; `ios/Boop/Etel/` keeps the deep screens
  (composer, meal detail, recipes, pantry), reused unchanged. Today's `EtelRoom` stays in code, unreachable.
- Contributor weights, the plant-category list, the per-meal protein floor, "usual bedtime", the step-2 dataset and
  the matching method are the builder's, documented in `docs/features/fuel.md`.

### 7.1 Builder-check answers (session's calls, 2026-12-07)

- **The day score uses only the contributors**, not the per-meal scores. The meal score's facts (NOVA, fibre, sugar,
  salt, sat fat, plant category, macro shares) feed the contributors directly. „Minőség” (small card) = Σ⁺ against
  its renormalised maximum, as a word (gyenge / közepes / jó / kiváló) and a bar.
- **Step 1 needs no AI change**: meal lines already carry a plant `category` (vegetables, fruits, grains, legumes,
  nuts_seeds — `mezo.fuel.scoring.plant-diversity`), so #2 and #3 are step 1. Only #19–#24 need the extended draft
  schema (step 2).
- **History-based contributors hide until there is history**: Rendszeresség uses the day plan's meal windows
  (`FuelPlan.windows`) and needs ≥ 7 logged days; Késői evés uses his median bedtime of the last 14 nights from
  sleep data and is hidden without ≥ 5 nights.
- **Recipe / pantry un-hide**: today's `.receptek` flag splits into `.menu` (Hét tab, weekly menu, shopping list —
  stays hidden) and recipes/pantry (visible). Entry points from recipe/pantry screens into menu screens stay behind
  the `.menu` guard (the guard is central; deep screens are not rewritten).
- **The week strip's rings** come from the same day payload: it carries a `week` summary (the seven days' score /
  locked state), so one request fills the strip; past days come from cache.
- **Goals inputs**: sex, birth date and height are in the biometric profile (NOT NULL); weight = latest weigh-in
  (goal engine's), fallback the profile's last known. **Overrides change the Kaja targets only** (what the page,
  the goals list and the score measure against); the goal engine, the season and the training-day logic are not
  touched. An override of kcal/macros therefore is fixed for every day until reset (shown as „saját cél”).
- **Timeline page rings**: Terhelés · Regeneráció · Alvás come from the Boop day brief, which already serves past
  dates (Ma's past-day view); the Kaja ring from the day payload. A missing score shows the ring's no-data state.
- **Order**: the spike copies S4's week strip locally; the production page uses S4's `VKWeekStrip` and merges after
  S4's kit merge lands on main (S4 lands its kit first, agreed). If it slips, every Kaja step that does not need it
  goes first. API contract edits are agreed with S3 Napló before touching `api/openapi.yml`.

## 8. Left to the builder

- Contributor weights and caps (documented, tunable in `application.yml` like the meal-score weights).
- The exact day payload shape and endpoint name (contract-first; one GET by date).
- How the override is stored (a small per-user table) and the EFSA table encoding (age/sex bands).
- The timeline page's hour range (default 06:00–24:00, scrolled to now).
- Which deep screen each search result opens when two fit.
- Whether `EtelStore` is extended or a small `KajaStore` wraps it.

## 9. Prior art (recon, 2026-12-07)

- Bevel Nutrition (owner's screenshots): score ring locked until enough kcal, Food Quality / Glucose Impact cards,
  My Foods row, goals card, macro dot grids, net energy scale, contributor rows with signed points, full-day timeline
  page with score rings on top.
- Our own: the 8-dimension meal score (`MealScoringService`, formula 6), the per-plate glucose band
  (`GlucoseResponse.swift`, web `glycemicBand.ts` port), goal-engine day targets (`DayTargetProjector`), diet
  settings (fibre, water), sensitivity profile, usuals, the shared pantry catalog incl. barcode products.

## 10. Codebase terrain (recon, 2026-12-07)

- iOS Étel room: `ios/Boop/Etel/EtelRoom.swift` (`EtelStore` l.34: day, plan, recipes, shelf, profile; `load` l.125;
  view l.1029 with four tabs). Day points today = plain mean of meal points in Swift (`EtelLogic.swift:412`) — replaced
  by the server score.
- Models `BoopCore/Etel/FoodModels.swift` (`FoodDay` l.255, `Meal` l.105, `MealItem` l.66 with fibre/sugar/salt/
  sat-fat/NOVA, `MealBreakdown` l.218); client `FoodClient.swift` (day, plan, usuals, recipes l.224, pantry(query:)
  l.468, lookup(barcode:) l.210). `FuelDayResponse.energy` exists on the server but is not mapped.
- Composer `Etel/Composer.swift:24` (`MealStart` entrances incl. recipe/pantry/usual/barcode/serving) — reused for
  logging and the timeline's „+ on an hour”.
- Hidden guard `Shell/HiddenAreas.swift` (`.receptek` covers recipes + pantry + Hét today).
- Ma Kaja card `Ma/MaCards.swift:8`, opened via `MaPage.swift:40` → `RoomEntry(.fuel)` → `VilagosShell.swift:83`.
- Burned energy: `Brief.Day.activeKcal` (`BoopCore/Morning/Brief.swift:94`), HealthKit `HealthDay.activeKcal`.
- Server scoring: `feature/nutrition/service/MealScoringService.java` (per meal; no day aggregate);
  `companion/service/DayEvaluationEngine.java` (closed-day base score, internal).
- S4 day picker: `feat/boop-vilagos-s4-edzes` — `VKCalendar.swift`, week strip (to become `VKWeekStrip`).

## 11. Addendum (2026-12-07, during the build)

- **One dial for every score** (owner, spike rounds): the Kaja hero uses `VKDialRing`, the dial the other score pages (Terhelés, Regeneráció, Alvás) move to as well; S4 adopts it once it is on main. Recorded in `_dontesek.json` (`d-2026-12-07-boop-szamlap`).
- **Daily 20 g creatine goal** (owner: „vegyünk fel napi 20g kreatint”): a target-group goal `creatine`, automatic value 20 g, overridable like every other goal (`d-2026-12-07-kaja-kreatin`).
- **Recipes and pantry are visible again**: only the weekly menu (Étel › Hét) stays hidden — the Kaja search needs both.
- **Step 2 as built** (session calls): the composition table is a curated 174-food subset of USDA SR Legacy (CC0) held in memory, not a DB table; micros are computed at read time from item names and grams, so every past day has them and no backfill write was needed (the approved 14-day backfill became unnecessary). Not yet: Boop's AI estimate of micros in the draft call and Open Food Facts label micros — follow-up issue; the meal page does not list micros yet.
