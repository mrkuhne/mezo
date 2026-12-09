# Boop Rutin — the creation wizard (Évad → Rutin)

- **Issue:** `mezo-r36n9.317` (epic `mezo-r36n9`)
- **Date:** 2026-12-09 · **Status:** draft for the owner's OK
- **Driving request:** owner, 2026-12-09 (relayed by session `local_176c7962`), plus the answers in this session.

## 1. Intent — why

Today the same things are set in several places that compete: the body goal on the Test page, the sleep goal, the
block start/stop in Edzés, the Kaja goals, the season (Évad, now hidden). A new user is blocked outright: no block can
start without a season, and the season cannot be created from the app (a tester's block was written by SQL on
2026-12-08). The owner wants **one guided place — the Rutin — that sets everything**, and the rest of the app reads it.

A **Rutin** is the owner's new name for the season (Évad): one plan of **4–8 weeks** with one goal and **exactly one
training block of the same length**. It is created, and later modified, with one full-screen wizard.

Success: on Monday 2026-12-14 the owner starts his own Rutin from an empty account state, built entirely in the wizard;
a brand-new user goes from registration through the wizard to a working plan (kcal, block, menu, sleep) with no SQL.

## 2. Owner decisions (this session, verbatim answers)

| # | Question | Answer |
|---|---|---|
| R1 | Where does the Rutin live after creation? | **A card at the top of Ma + its own Rutin page**; „Módosítás” reopens the same wizard prefilled („Ma kártya + oldal”). |
| R2 | Rutin vs block | **One Rutin = one block (mezociklus), same length, start and end together.** The year plan („Éves terv”) is dropped for now and hidden, picked up later („az éves tervet most engedjük el”). |
| R3 | His running season | **Delete it**; he will build a new Rutin from empty and start it **next Monday (2026-12-14)** („a mostani rutint pedig törölhetjük … jövő hét hétfőtől indítok majd újat”). |
| R4 | How far the Rutin plans food | **A full weekly menu**: favourite recipes slotted into every meal of every day, pantry-based recipes written by AI on his approval, a shopping list („Teljes heti menü”). |
| R5 | Goals | **Fogyás · Tartás · Lean bulk · Izomépítés (bulk)**, with the paces in §5.2 („Igen, ez a négy”). |
| R6 | New user at registration | **The full wizard right after registration, leavable at any step**, resumed from the Ma card („Teljes, félbehagyható”). |
| R7 | Release | **All in one release, target Monday 2026-12-14** („mehet most egyben az egész”). |
| R8 | Food additions (owner, unprompted) | The wizard also sets **dietary restrictions** (lactose, gluten…), **micronutrient goals and limits** (e.g. max sugar), **supplements** (fish oil, creatine), all **adjusted for sex**, and **preferred recipes + pantry items** that the smart AI slots into the menu or turns into new recipes. |

From the original request (owner's message): goal setting leaves the Test page; the sleep-goal setting leaves the
sleep area; block **editing** stays in Edzés but block start/stop moves to the Rutin; „always state that the app gives
hypertrophy training”; the weekly Sunday Rutin review is the **next** step (out of scope, follow-up issue).

## 3. Goals, non-goals, anti-goals

**Goals**
- One wizard creates a Rutin end to end: body data → goal → energy → training + sport → impact → week → meals →
  food rules → recipes → block → sport details → day-type nutrition → sleep + day timeline → approve.
- On approve, everything is calibrated from it: goal engine targets, gym + sport slots, the block, meal windows,
  Kaja goals, supplements, allergens, the weekly menu, the sleep need and anchor.
- The Rutin is visible every day (Ma card) and has one page; modifying it is the same wizard, prefilled, any step.
- Nothing competes: the removed settings (§7) read the Rutin and link to it instead of editing their own copy.
- Every number has a plain explanation and a fold-out with the exact maths and the data used.

**Non-goals**
- The weekly Sunday Rutin review (follow-up issue).
- The year plan (hidden, code kept).
- A new expenditure model: the existing goal engine, served-target model and weekly learning stay.
- A web UI.

**Anti-goals** (a failure even if it technically works)
- A second copy of any number or setting (a second kcal calc, a second sleep writer, a second allergen list).
- A wizard that writes half a plan: nothing changes in the app until *Jóváhagyom*.
- A long, tiring flow: no step without a prefill or a suggested default; no step that blocks on the network without a
  way back.
- Emoji, SF Symbols other than chevrons, or „Mezo” in a visible string.

## 4. Constraints

- **Look: the current Világos direction** (light + dark, `BoopDesign/Vilagos/`, `VKFlowFrame`, `VKGlass`, `VKButton`,
  drawn `ikon-*` art), **not Napkelte** — the app moved to Világos on 2026-12-07/08 (decision #205); the request's
  „Napkelte” predates that. Own drawn icons everywhere; existing app icons may be reused.
- Reuse the shipped engines (decision #62 spirit): season preview/fingerprint/activate, goal engine
  (`TdeeBootstrapService`, `GoalPrescriptionCalculator`, `DayTargetProjector`), `SleepNeedRule`, `DayPlanService` +
  `WindowPlacer`, `MenuPlanner` + `ShoppingListBuilder`, Tervajánló candidates + `BlockBuilderPage`, sensitivity
  profile, `KajaGoalService` overrides + EFSA references, the supplement stack, Receptműhely (AI recipe drafts).
- Backend: contract first, Liquibase in `1.1.0/`, ArchUnit (season-side adapters, consumer-owned ports), focused ITs
  with Testcontainers. Wire names stay (`/api/seasons`, `SeasonDraft`); only visible strings say Rutin.
- Production writes need the owner's exact OK (the plan names the season deletion, §9).
- Privacy: health values stay on the phone or in the owner's DB; nothing in logs, docs or Notion.

## 5. The wizard

> **§5a (the approved spike, 2026-12-09) supersedes this section wherever they differ** — step order, the block
> steps, day-type nutrition, supplements, goals and the look. §5.0–5.14 stay as the detail of each step's content.

Full screen (`fullScreenCover`), one decision per screen on `VKFlowFrame`: lit head (back, crumb „Rutin · n / 20”,
eyebrow, title, line), progress dots, content, a pinned primary button. Between steps short **calculating beats**:
the user's own numbers fill in with a counting animation and a small info card says what is being calculated
(„Számolom az alapanyagcserédet a súlyodból és a testzsírodból…”); under Reduce Motion they appear without motion.
Every step is prefilled (from the account, Health, or a suggested default) and has *Vissza*. The close button asks
„Félbehagyod? Ott folytatod, ahol abbahagytad.” and keeps the draft.

### 5.0 Üdv (intro)
What the Rutin is (4–8 weeks, one goal, one block, the app calibrates from it), the five groups ahead (Rólad, Cél és
energia, Edzés és hét, Étel, Alvás), roughly 8–10 minutes. Modify mode skips it.

### 5.1 Rólad — personal data
Sex, birth date, height, weight, body fat (optional). **„Kitöltöm az Egészség appból”** asks HealthKit read access at
this point for sex, birth date, height (new read types: `biologicalSex`, `dateOfBirth`, `height`) plus the already
read weight and body fat; an empty answer silently leaves manual entry (never „nem engedted”). Weight prefills from
the Súly trend. Saved to the profile only on approve (§6.1).

### 5.2 Cél — goal and length
Four cards (R5) and a pace each, in % body weight per week:

| Goal | Server trajectory | Paces |
|---|---|---|
| Fogyás | `cut` | 0,25 · 0,5 · 0,75 |
| Tartás (formálódás) | `maintain` | — (±1 kg band) |
| Lean bulk | `bulk` + `goalKind = lean_bulk` | 0,1 · 0,15 · 0,25 |
| Izomépítés (bulk) | `bulk` + `goalKind = bulk` | 0,25 · 0,4 · 0,5 |

Then **either a target weight or a length** (4–8 weeks). Target weight → the wizard shows how many weeks that takes at
the chosen pace and caps at 8 (with a line „8 hét alatt X kg-ig jutsz; a többi a következő Rutin”). Start date:
**next Monday** by default, or today. The length also sets the block length (R2). The engine's pace verdict
(`aggressive` / over the rate cap) shows as a warning line.

### 5.3 Életmód — lifestyle and energy
Three day types (Ülő · Vegyes, sokat mozgok · Fizikai munka — the profile's DESK/MIXED/PHYSICAL) and **steps per day**
(suggested from Health's last 30 days average, else per type: 5 000 / 8 000 / 12 000; free entry). Steps refine the
NEAT factor (§6.3). Then the **energy reveal**: base burn (BMR), everyday movement, the goal's balance → **daily
kcal + protein / carbs / fat**, as a stacked bar, with a plain paragraph: which equation (Mifflin-St Jeor, or
Katch-McArdle when body fat is known), which of his data was used, and that it is a starting estimate that Boop
refines weekly from his logging and weight. **„Hogyan számoltam?”** folds out the full maths line by line with his
numbers.

### 5.4 Edzés és sport — training volume
- Gym sessions per week (2–6), session length (45 / 60 / 75 / 90 min), intensity (Kényelmes · Kiegyensúlyozott ·
  Kemény) → the block's training style: Kiegyensúlyozott → `balanced`, Több volumen → `volume`, Kemény/erő → `heavy`
  (shown as „Kiegyensúlyozott · Volumen · Erő”). A fixed line: „Boop hipertrófiás (izomépítő) edzést ad.”
- Sport sessions per week and their kind (the existing sport enum: röplabda, futás, …), count per kind.

### 5.5 Hatás — impact
Before → after: training-day kcal, rest-day kcal, sport-day kcal, protein, carbs, the week's total, and the sleep need,
from the season preview (`SeasonNumbers`). One line per change in plain words („A heti 4 edzés miatt edzésnapon
+320 kcal, főleg szénhidrát”). *Rendben* or *Visszamegyek* (jumps back to 5.3 or 5.4).

### 5.6 A hét — weekly layout
A Monday–Sunday timeline; gym and sport sessions are chips placed on days and times (drag, or tap a day → sheet).
Suggested layout first (gym days spread, sport on his usual days from the sport schedule). **Warnings** (deterministic,
§6.6): two hard sessions within 24 h; the same muscle group trained again within 48 h (from the chosen split once the
block exists, else by session count); more than 3 days without training; a rest day missing for 7 days; late
session within 3 h of the bedtime. Each warning says why (recovery) and what to do.

### 5.7 Étkezések — meal split
Suggested meals per day from wake, bedtime and training times (`WindowPlacer`), e.g. 4 meals + a pre-workout snack.
He can change the count (3–6) and each meal's name and time. A verdict chip always shows: **Optimális** / **Elfogadható**
/ **Nem ideális** with the reason (protein spread ≥ 3 feedings of ~0,4 g/kg, ≥ 3 h gaps, a meal 1–3 h before and
within 2 h after training, last meal ≥ 2 h before bed) and **„A legjobb: …”** with one tap to apply it.

### 5.8 Étrend — food rules
- **Korlátozások:** the sensitivity profile (EU-14 allergens + lactose, gluten etc., level allergia / intolerancia /
  kerülöm) and the NOVA rule — the same profile the Étel room uses.
- **Célok és korlátok:** fiber, water, sugar / salt / saturated-fat limits, the micronutrients — prefilled from the
  EFSA references by **sex and age** (as Kaja does today); he can set his own value per line.
- **Kiegészítők:** creatine (default = today's 20 g, owner decision 2026-12-07; the Kaja creatine goal follows the
  Rutin's dose instead of the fixed constant), fish oil (omega-3), vitamin D, magnesium, plus anything already in his
  supplement stack — on/off + dose + time of day. That list is the scope (my call).
- **Sex-adjusted:** protein g/kg stays the goal engine's; the sugar limit and micronutrients by sex/age (EFSA); iron and
  calcium references differ by sex — every line names whose reference it uses.

### 5.9 Receptek és kamra — recipes for the menu
- Pick favourite recipes (his recipes; filters by meal type, allergens already applied) → these become the Rutin's
  allowed recipes (`season_allowed_recipe`).
- Pick pantry items to cook from.
- **„Írj receptet a kamrámból”**: the smart AI (Receptműhely) drafts 1–3 recipes from the picked pantry items, within
  his restrictions and the meal's macro window; each draft opens for review (*Elmentem* / *Másikat* / *Elvetem*).
  Saved drafts join the favourites.
- A **menu preview**: the first week's slots filled from the picks (`MenuPlanner` over the chosen windows), showing
  where recipes are missing („Vacsorához még 2 recept kellene”).

### 5.10 Blokk — the training block (embedded)
The existing Tervajánló inside the wizard: Alapok prefilled from 5.2 (weeks) and 5.4 (days, minutes, style) → the 2–3
split candidates → pick one → the full **block builder** (days, exercises, sets, techniques, add / swap / delete) as it
works in Edzés today. The block is created as a **template, not started**; it starts with the Rutin (§6.5). Modify mode
on a running Rutin opens the running block in the builder.

### 5.11 Sport részletek — optional
Per sport session: expected intensity (Könnyű · Közepes · Kemény · **Változó / nem tudom**), kind (edzés / meccs),
duration. „Nem tudom” uses the sport's default energy. Skippable as a whole.

### 5.12 Dinamikus étrend — day-type nutrition
Deterministic code computes three options from the season preview; the AI writes a short, personal explanation and
recommends one:
- **Egyenletes** — today's served-target model (each day = base + its planned movement + goal balance).
- **Enyhe szénhidrát-ciklus** — same kcal per day, carbs shift from fat: training days +15 % carbs, rest days −15 %
  (fat balances, protein constant).
- **Erős szénhidrát-ciklus** — ±30 %.
A week strip shows each day's kcal and macro split by day type (gym / sport / gym + sport / rest). A line says the
evidence is about adherence and performance, not a fat-loss promise.

### 5.13 Alvás — smart sleep and the day timeline
Recovery need → sleep duration from `SleepNeedRule` (base + training load, cap 8 h 30, labelled „az edzésből
számolva”); he chooses **wake time or bedtime** (the anchor) and sees the other. Then the **day timeline** for a gym
day, a sport day and a rest day: sleep, meals, gym, sport on one strip (swipe between day types).

### 5.14 Jóváhagyás — approve
A summary grouped like the intro (each row → jump to its step): goal and dates, daily energy, the week, the block, meal
split + food rules + supplements, the menu, day-type nutrition, sleep. *Jóváhagyom és indítom* (or *…hétfőn indul*).
On success a short calibration animation lists what was set („Kalóriacél beállítva · Edzésblokk kész, hétfőn indul ·
Heti menü összeállítva · Alvásigény 8 ó 06 p”) and lands on Ma.

## 5a. The approved flow (simulator spike rounds 1–5, owner OK 2026-12-09 „Jóváhagyom”)

Executable reference: branch `spike/boop-rutin`, `ios/Boop/RutinDemo/` (throwaway, DEBUG, never merged; the
`BlockBuilderPage` patch on that branch uses DEBUG-only types and is re-done properly). Screens: `assets/rutin/r4/sheet-*.png`, `assets/rutin/r5/` (earlier rounds only on the spike branch).

**Twenty numbered steps**, three un-numbered interstitials, a building loader and a finale:

| # | Step | Content (changes against §5 in bold) |
|---|---|---|
| — | Üdv | §5.0 |
| 1 | Rólad | §5.1 |
| — | „Megismerlek” | interstitial: his numbers count up |
| 2 | Cél | §5.2 — **the only place the length (4–8 weeks) is set** |
| 3 | Életmód | §5.3 — day type **and** steps both move the kcal at once; „Hogyan számoltam?” is a sheet with a waterfall build-up (base burn → movement → training → goal balance), not a text fold-out |
| 4 | Mennyit edzel? | sessions per week + session length. **No training-style choice here** (it was duplicated; it lives in step 7) |
| 5 | Sportolsz mellette? | sport on/off, sessions, intensity (Könnyű · Közepes · Kemény · Változó), length — §5.11 folded in |
| 6 | Mikor edzel? | **He sets the days himself**: each gym day with a slot (reggel · délután · este), sport days and the sport start hour. „Boop, javasolj” fills a suggestion only on his tap. Warnings §6.6 |
| 7 | Mezociklus · edzésmód | the builder's Mezociklus content: style, techniques, weekly-review mode, the week-by-week ramp. **Weeks are not editable: „N hét — a Rutinod hossza”**; the ramp shows the Rutin's N weeks; no per-muscle table yet |
| 8 | Mezociklus · Mire figyeljünk? | **muscle tiers** Tartás · Építés · Hangsúly per muscle with the weekly budget card (the Tervajánló Alapok „Izmok” part) |
| 9 | Mezociklus · Melyik program? | **the 2–3 split candidates** for his days, minutes and weeks; he picks one (no „Mikor kezdjük”: the Rutin's start) |
| 10 | Mezociklus · A napjaid | the builder's Napok content for the chosen programme (exercises, sets, add / swap / delete) |
| 11 | Mezociklus · Az izmaid | the builder's Izmok content (weekly work per muscle from the chosen tiers) |
| 12 | Így oszlik el a heted | **one choice replaces §5.5 + §5.12**: *Minden nap ugyanannyi* · *A napjaidhoz igazítva* (default, recommended) · *Erős szénhidrát-ciklus*; the weekly total is the same in all three; a week strip shows each day's kcal |
| — | „Jön az étel” | interstitial |
| 13 | Hányszor eszel? | §5.7 |
| 14 | Célok és korlátok | **own page**; only lines backed by an EFSA / WHO reference, each showing its source; every line adjustable with „vissza az ajánlottra” |
| 15 | Kiegészítők | **own page; few, evidence-backed**: creatine, vitamin D, omega-3, caffeine (off by default); each with a one-line reason and source. He sets the **daily amount**; Boop splits it into doses **never above the per-dose cap** (creatine ≤ 5 g) pinned to his meals. Own supplements are added separately and marked as his, not Boop's advice |
| 16 | Mit szeretsz enni? | **own page**: recipe picker (grid, meal filter) + „Írj nekem új recepteket” |
| 17 | Főzzünk a kamrádból | **own page**: pantry chips → generated recipe drafts for review |
| 18 | Az első heted menüje | **own page**: week map with each day's kcal; the selected day's kcal against its target and three macro bars; each meal row with its kcal and macros; *Csere* per meal |
| — | „Jön az alvás” | interstitial |
| 19 | Mennyit aludj? | §5.13 — **the hours are selectable** (stepper, „vissza az ajánlottra”), then the anchor (wake or bedtime) which moves the other |
| 20 | Jóváhagyás | §5.14 |
| — | Építem / Kész | 0 → 100 % loader naming what is being set, then the finale → Ma |

Decisions behind it (owner, spike feedback, verbatim in the session): „nekem kell megadni a napokat”; „a mezociklus hét
száma nem térhet el a Rutin hosszától”; „mezo építőt is alakítsuk át wizardra”; „kreatinból max 5g ajánlott egyben”;
„inkább legyen kevesebb kiegészítő de az legyen medically alátámasztva”, the same for goals and limits; „a heti
menünél szeretném látni a makrókat és kcalt a napra”; tiers and the programme choice come right after the edzésmód.

**Look.** Fewer cards: each step has a living full-bleed hero holding the step's own graphic, bare content on the
ground (sections, hairline rows), glass only for real objects (budget, candidates, recipes); the primary button is
pinned over a ground fade. Motion: staggered entrance, counting numbers, drawn charts — all still under Reduce Motion.
Switches are our own drawn control (the system toggle did not take taps reliably inside the scrolling step).

**Consequences for §6.** (a) §6.5: the wizard drives one `NewBlockModel` (tiers → candidates → generate →
template-only) and then one `BlockBuilderModel` on that template; `BlockBuilderPage` gets a proper wizard chrome
(header, no tabs, „Tovább”, weeks locked) instead of the spike patch. (b) §6.7: modes are `even` (weekly average every
day) · `by_day` (today's served-target model, default) · `strong_cycle` (by_day + carbs→fat shift on rest days);
`mild_cycle` is dropped. (c) §5.8 supplements: the default creatine dose is **5 g/day** in the wizard; the Kaja
creatine goal follows the Rutin's daily amount (the 2026-12-07 20 g constant becomes the loading option, 4 × 5 g).
(d) Supplement doses: `daily amount`, `per-dose cap`, doses pinned to meal slots — stored on the supplement stack.

**Reference values** (checked against the original documents on 2026-12-09 — table in §5b).

## 5b. Reference values (checked against the original documents, 2026-12-09)

Adults. Each line is shown in the app with its source; the user may override any of them.

| Line | Value | Source |
|---|---|---|
| Creatine | 3–5 g/day maintenance; loading 5 g × 4 a day (≈ 0,3 g/kg) for 5–7 days. Per-dose cap in Boop: 5 g | Kreider et al., ISSN position stand: creatine, JISSN 2017 — doi.org/10.1186/s12970-017-0173-z. *The loading protocol was read verbatim; the „3–5 g/day” maintenance phrase must be re-read in the paper before the app quotes it (the paper also gives 3 g/day for 28 days).* |
| Vitamin D | AI 15 µg/day (assumes minimal skin synthesis); UL 100 µg/day | EFSA J 2016;14(10):4547; UL: EFSA J 2012;10(7):2813 (kept in 2023) |
| EPA + DHA | AI 250 mg/day | EFSA J 2010;8(3):1461 |
| Fibre | AI 25 g/day (all adults; the US 38 g for men is not used) | EFSA J 2010;8(3):1462 |
| Calcium | PRI **1 000 mg at 18–24 y, 950 mg from 25 y**, same for men and women | EFSA 2015, doi.org/10.2903/j.efsa.2015.4101 |
| Iron | PRI 11 mg men; 16 mg premenopausal women; 11 mg postmenopausal women | EFSA 2015, doi.org/10.2903/j.efsa.2015.4254 |
| Magnesium | AI 350 mg men, 300 mg women | EFSA 2015, doi.org/10.2903/j.efsa.2015.4186 |
| Free sugars | < 10 % of energy (strong recommendation); < 5 % (≈ 25 g) is a further, conditional one | WHO Guideline: Sugars intake, 2015 |
| Salt | < 5 g/day (sodium < 2 g) | WHO Guideline: Sodium intake, 2012 |
| Saturated fat | < 10 % of energy | WHO Guideline: Saturated and trans-fatty acid intake, 2023 |
| Caffeine | 3–6 mg/kg about 60 min before exercise (as low as 2 mg/kg may work); single dose ≤ 200 mg, habitual ≤ 400 mg/day for non-pregnant adults; ≤ 200 mg/day in pregnancy and lactation | Guest et al., ISSN position stand: caffeine, JISSN 2021 — doi.org/10.1186/s12970-020-00383-4; EFSA J 2015;13(5):4102 |
| Protein | 1,4–2,0 g/kg/day; in a deficit 2,3–3,1 g per kg **fat-free mass** may be needed | Jäger et al., ISSN position stand: protein, JISSN 2017 — doi.org/10.1186/s12970-017-0177-8 |

Corrections against the spike: calcium depends on age (the spike showed 950 mg for everyone); the sugar line's wording
(„feltételes” applies to the 5 % step, not the 10 %). Boop is not a medical device: the supplement page says so in one
plain line, and caffeine is hidden for a user who marks pregnancy or breastfeeding if that field ever exists (not in
scope now).

## 6. How it works (decided parts)

### 6.1 Draft and approve
- The wizard keeps a **local draft** per account (Codable file in the per-user storage folder) with the current step;
  it survives closing the app and is resumed from the Ma card. Health values never go into `@SceneStorage`.
- Every step re-previews through the server (`POST /api/seasons/draft/preview`, or `…/{id}/preview` when modifying),
  persisting nothing. The profile, food rules and menu picks are part of the draft too.
- **Approve = one server call** that, in one transaction, writes everything: profile (full read-merge-PUT semantics),
  season + goal (create + activate, or apply with the fingerprint), slots, block (template → start on the Rutin's start
  day), fuel settings (meals per day) + slot templates per day type, sensitivity profile, Kaja goal overrides,
  supplement stack, allowed recipes, day-type nutrition mode, sleep need + anchor. A stale fingerprint → re-preview once
  and show „Közben változott valami, újraszámoltam.” Builder's call: a season-side orchestrator over consumer-owned
  ports, or the existing per-feature endpoints called in order with compensation — **one transaction is preferred**.

### 6.2 Season model changes
- `weeks` **4–8** for a Rutin (contract, `FirstSeasonAssembler` clamp, DB check relaxed to allow it; old rows keep
  their values).
- New draft fields: `goalKind` (`cut|maintain|lean_bulk|bulk`), `activity` (`level`, `stepsPerDay`), `training`
  (`sessionsPerWeek`, `minutes`, `style`), sport slot `intensity` (`easy|moderate|hard|unknown`) + `kind`, `meals`
  (`count`, named windows per day type), `nutritionMode` (`even|mild_cycle|strong_cycle`), `foodRules` reference
  (applied to the owning features on approve, not duplicated in the season).
- A planned Rutin **becomes active on its start day** (the same lazy-on-read pattern as `PlannedBlockStarter`, or a
  daily job), and its block starts the same day.
- One active Rutin; ending it (*Rutin lezárása* on the Rutin page) closes the block too. At its end the Ma card offers
  the next Rutin, prefilled from this one.

### 6.3 Steps → energy
`TdeeBootstrapService` gets steps as an optional input: when `stepsPerDay` is known the NEAT factor is interpolated from
it (anchor points in `application.yml`, e.g. ≤ 4 000 → 1.20, 8 000 → 1.35, ≥ 12 000 → 1.50, bounded by the chosen
level ± one step); without steps it is today's level factor. Formulas stay labelled as estimates; weekly learning
(Heti tanulás) still corrects the base.

### 6.4 Lean bulk
Server trajectory `bulk`; `goalKind` keeps the user's choice for display, the pace presets and the rate cap
(lean bulk ≤ 0,25 %/week).

### 6.5 Block
`NewBlockModel` gets a **create-template-only** path (generate → createTemplate, no start); the template id goes into
the draft (`block: {source: template, templateId}`), and the season's activation starts it through the gate
(`SeasonService.attachBlock`). The block's weeks = the Rutin's weeks. The `SEASON_REQUIRED` gate stays: the Rutin is the
only way to start a block.

### 6.6 Week warnings
A pure rule set (Swift, unit-tested; or server-side if the capacity hints are reused) over the placed sessions:
hard-session spacing < 24 h, same-muscle < 48 h (from the block's day muscles when known), > 3 days idle, no rest day,
session < 3 h before bedtime. Constants in one place.

### 6.7 Day-type nutrition
A new deterministic rule after `DayTargetProjector`: for `mild_cycle` / `strong_cycle` the day's kcal is unchanged and
carbs move ±15 % / ±30 % by day type with fat balancing (fat floor 0,6 g/kg, carbs floor 1 g/kg); protein unchanged.
It must not double-count movement and must not revive `dayTypeShiftKcal`. The Kaja goals, the day plan and the menu
read the resulting day targets. The AI explanation is one cheap-model call at step 5.12 (cached per draft fingerprint).

### 6.8 Menu
The weekly menu engine is **un-hidden** and driven by the Rutin: allowed recipes = the picks, windows = the meal split,
targets = the day-type targets; the menu is generated on approve for the first week and then weekly as today
(`MenuJob`); the shopping list follows. Where it shows: Étel › Hét (as decided in #133). Pantry recipe drafts use
Receptműhely (`/api/recipe/workshop/turn`) with the picked pantry items and restrictions in the prompt; saved through
the normal recipe create.

### 6.9 Rename
Every visible „Évad / évad / évadhoz” becomes „Rutin / rutin / rutinhoz” in the app, the server's Hungarian bundles,
the AI context lines (`[Évad]` → `[Rutin]`), and the docs/handbook. Wire and code identifiers stay.

## 7. What changes elsewhere (nothing competes)

| Place | Today | After |
|---|---|---|
| Test › Testadatok | Cél card + goal sheet; Alvás card with editable anchor; „Vezetett beállítás” wizard | Basic data only (sex, birth date, height, weight, body fat, activity). Goal and sleep shown read-only from the Rutin with „A Rutinban módosítod”. The old wizard is replaced by the Rutin wizard (Test tab card + onboarding). |
| Sleep area | sleep-goal editing (via the Testadatok Alvás card) | Read-only need + anchor from the Rutin. The bedtime reminder toggle stays. |
| Edzés | Új blokk, Indítás ma, Újraindítás, Lezárás, Éves terv, the year block „Indítás”, Következik card | Removed (hidden). Editing the running block (days, exercises, techniques, weeks) stays. **Szünet / Folytatás stays** (illness, travel — my call: a pause is not a new plan). „Új blokk” points to the Rutin. |
| Kaja goals | own value per goal on the Kaja page | Shown; editing opens the Rutin's Étrend step (my call: one place). |
| Étel settings | sensitivity profile, meals per day | The sensitivity profile stays editable there too — it is a fact about him, like height (my call); meals per day moves to the Rutin. |
| Onboarding | profile → weight → Health → old wizard (step 4) → hello | profile → Health → **Rutin wizard** (leavable) → hello. |
| Ma | — | Rutin card at the top: none → „Építsük fel a Rutinod”; half-done → „Folytasd (n / 20)”; planned → „Hétfőn indul”; active → „3. hét / 8”, goal line, today's gym/sport/kcal; ended → „Jöhet a következő Rutin”. |
| Rutin page (new) | (hidden Évad room) | Head with the week ring (week / N), goal and course, this week (sessions, day-type kcal), the block, food (menu link, rules), sleep, *Módosítás* (wizard, prefilled, opens on the summary), *Rutin lezárása*. |

Ongoing behaviour reuses what exists: weekly kcal re-check = Heti tanulás (logging completeness already flagged);
weekly weight/rep progression with approval = the block's weekly review. The Sunday Rutin review = follow-up.

## 8. Slice map (one release, R7)

All slices land behind one switch on the phone (`rutinEnabled`) and merge separately; the switch flips with the
release on or before 2026-12-14.

| # | Slice | Content |
|---|---|---|
| R-S1 | Server: Rutin model | weeks 4–8, draft fields, lean bulk, steps → NEAT, sport intensity, planned → active on start day, one-call approve, day-type nutrition rule, rename in bundles + AI lines |
| R-S2 | Server: food | meals/slot templates, food rules apply, supplements → Kaja creatine, menu un-hidden + driven by the Rutin, pantry recipe drafts via Receptműhely, the 5.12 AI explanation |
| R-S3 | App: wizard core | steps 5.0–5.6, 5.13, 5.14, local draft + resume, calculating beats, Health prefill |
| R-S4 | App: food + block | steps 5.7–5.12, embedded block builder (template-only path) |
| R-S5 | App: surfaces | Ma card, Rutin page, removals (§7), onboarding, rename sweep |
| R-S6 | Ship | prod season deletion (§9), deploy, install, his Rutin built on the phone |

## 9. Production data change (needs the plan's exact OK)

His active season „Őszi súlytartás” (since 2026-11-20): **closed through the normal close path** (the sleep goal gets
its base back) and then soft-deleted (`is_deleted = true`) with its goal, so the app shows the empty Rutin state.
Rollback: `is_deleted = false` on the same rows (ids recorded in the issue before the change). His running block
(since 2026-12-07) keeps running until his new Rutin starts on Monday; the new Rutin's block then replaces it (the old
one archived, its history kept).

## 10. Approaches considered

1. **Extend the shipped 8-step „Vezetett beállítás” into the Rutin wizard (chosen).** Same frame (`VKFlowFrame`,
   step graph, previews through the season), same save path (`TestadatokStore.applyGoal` pattern) widened to the whole
   draft; the old wizard disappears. Cheapest, no second wizard.
2. Revive the hidden Évad „Új évad” (five steps, Napkelte look). Rejected: wrong look, and two wizards would remain.
3. A server-driven generic step engine (server sends the steps). Rejected: heavy, and every step needs native controls
   (rulers, timelines, the block builder).

## 11. Prior art (researcher)

- **MacroFactor** (help.macrofactorapp.com/en/articles/126; macrofactor.com/expenditure-v3): equation-based starting
  estimate, honestly labelled as off by hundreds of kcal, then data-driven. **Adopted:** label the first number an
  estimate, expose inputs and maths; weekly learning already exists. Not adopted: a new adaptive algorithm.
- **ISSN protein position stand** (pubmed 28642676): 1.4–2.0 g/kg, more in a deficit, spread every 3–4 h → the meal
  verdict's protein-spread rule.
- **Apple HIG onboarding** (developer.apple.com/design/human-interface-guidelines/onboarding): short, skippable,
  permissions in context. **Adopted:** Health access asked at step 5.1 only, every step prefilled/skippable, progress
  visible.
- **HealthKit authorization** (developer.apple.com/documentation/healthkit/authorizing-access-to-health-data): read
  denial is indistinguishable from no data → silent manual fallback.
- **SceneStorage** (developer.apple.com/documentation/swiftui/scenestorage): only small, non-sensitive state → the
  draft lives in a file, not in scene storage.
- Unverified by the sweep (background knowledge, marked so): 48–72 h same-muscle spacing, carb cycling as an
  adherence tool rather than a physiological advantage, cut 0,5–1 %/week, lean bulk 0,25–0,5 %/week.

## 12. Codebase terrain (investigator)

- Season: `backend/.../feature/season` (`SeasonService` create/activate/apply/close, `SeasonPreviewService`,
  `SeasonDraftMath`, `SeasonFingerprint`, `SleepNeedRule`, `FirstSeasonAssembler`), contract `api/feature/season/season.yml`
  (`SeasonDraft` :395, `SeasonNumbers` :449). Gate `TrainService.requireSeason` → `SeasonGateAdapter`.
- Goal engine: `TdeeBootstrapService` (BMR Katch-McArdle / Mifflin × NEAT DESK 1.20 / MIXED 1.35 / PHYSICAL 1.50 +
  weekly EAT), `DayTargetProjector` (served target; every delta lands in carbs), `PersonalNutritionFallback`.
- Food: `DayPlanService.placeWindows` / `WindowPlacer`, `fuel_settings.mealsPerDay` (3–6), slot templates per day
  type, `MenuPlanner`, `ShoppingListBuilder`, `KajaGoalService` (EFSA by sex/age, overrides, creatine fixed 20 g),
  sensitivity `/api/sensitivity`, supplements `/api/medication`, Receptműhely `/api/recipe/workshop/turn`.
- iOS: `ios/Boop/Testadatok/TDWizard.swift` (8 steps on `VKFlowFrame`, `TDProgressDots`, `TDWizardPath`),
  `TestadatokStore.applyGoal`, `ios/Boop/EdzesTerv/UjBlokk/UjBlokkFlow.swift` + `BoopCore/Train/NewBlockModel.swift`
  (`choose()` starts the block — needs a template-only path), `BlockBuilderPage`, `ios/Boop/Ma/MaPage.swift`,
  `ios/Boop/Shell/HiddenAreas.swift` (Évad, menu hidden), Edzés start/stop doors in `MezoHomePage.swift:408-424`,
  `EdzesRoom.swift`, `KovetkezikCard.swift`. HealthKit reads no sex / birth date / height today.
- Traps: ArchUnit + CODEMAP after merges; activity level has no server default (always send it); a gym-day change
  re-arranges a running block in the same accept; `SEASON_REQUIRED` handling across iOS tests; the gate is off in the
  test profile; Testcontainers for the backend suite; `GoalInvariantValidator` (cut target < start, bulk > start,
  window ≥ 7 days).

## 13. Builder-check answers (my calls)

1. **Approve is one server call and one database transaction.** Ports are in-process, so one Spring transaction spans
   the season-side adapters. A failure writes nothing; the phone shows „Nem sikerült elmenteni, semmi nem változott.
   Próbáld újra.” and keeps the draft. Pantry recipes saved at 5.9 are ordinary recipes, saved on their own tap.
2. **The old block until Monday:** deleting the season does not touch a running block (the gate only checks new
   starts), so he trains with it through Sunday. The new Rutin's activation archives any current block (normal close
   path, history kept) before it starts the Rutin's block (`uq_mesocycle_one_current`).
3. **Modifying a running Rutin** uses the existing apply path (fingerprint, goal update from today, slots, sleep). The
   start date and goal start stay; the length can change within 4–8 weeks but not below the weeks already done; a goal
   change re-baselines from today's weight (target clamped by `GoalInvariantValidator`); gym-day changes re-arrange the
   running block (existing `BlockDayArrangeService`); the block is edited, never restarted. Changing the goal *kind* is
   allowed and applies from today.
4. **Menu gaps are acceptable:** a slot without a fitting recipe stays empty in the menu with „Ide nincs még recept”,
   and the Étel day plan fills it with its normal suggestions. The release does not wait on a full menu.
5. **Numbers:** the carb-cycle percentages, floors and the background-knowledge figures in §11 are Boop's starting
   rules, labelled as such in the fold-outs, tunable in config. Sex is M|F as the profile allows.
6. **Draft file:** versioned; an unreadable or older-version draft is dropped and the wizard restarts prefilled from the
   account. Profile edits in the draft are invisible elsewhere until approve.
7. **Health:** no step history → the per-type step defaults; Health never answers for sex → manual choice.
8. **Step count:** the crumb counts the 14 steps 5.1–5.14 („Rutin · n / 20”); the intro is not counted; the optional
   5.11 counts and can be skipped.

## 14. Left to the builder

The exact orchestration of the one-call approve (§6.1), whether the week warnings live in Swift or reuse capacity
hints, the NEAT anchor values, the drag interaction details of the week timeline, the wording of every info card
(Hungarian, plain, no jargon), the calculation animation timing, and the menu preview's exact layout — all within
the approved spike.
