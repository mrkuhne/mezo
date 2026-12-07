# Boop világos újrahúzás — Bevel-irány (design)

- **Date:** 2026-12-07 · **Issue:** `mezo-r36n9.288` (epic `mezo-r36n9`)
- **Status:** draft, waiting for owner approval
- **Inputs:** the owner's Bevel research report (Downloads/deep-research-report.md, not in repo), eight Bevel
  screenshots (Home, Recovery, Strain, Nutrition, Fitness — light mode), the owner's chat of 2026-12-07.

## 1. Intent and why

The owner finds Bevel's direction much better than Boop's: Boop has grown into an 11-orb ring of "rooms", each with
its own inner tabs, dark-only. He wants to **strip back** to a small core and rebuild it in a **light, calm,
Bevel-like** design, in Hungarian, with **three daily scores** as the spine of the product.

The product logic to copy (not the brand): **clear daily state → personal baseline → short interpretation →
concrete next step → deeper data on demand.** Terhelés raises the sleep need, sleep drives Regeneráció, Regeneráció
sets today's ideal Terhelés.

**This overrides the Napkelte canon** (dark glass, painted sky, orb ring, decision 2026-11-10) and the barless ring
home (#132–#138). The Étel exception (#187) is absorbed: the whole app becomes light.

## 2. Goals, non-goals, anti-goals

**Goals**
- Bottom bar **Ma · Napló · Edzés · Test** + a separate **"+"** (navigation and action separated).
- Ma answers in three seconds: how am I today, why, what should I do next.
- Three scores in one ring language: **Terhelés · Regeneráció · Alvás** (owner's names).
- The core only: **edzés, kaja, check-in, napló, alvás, súly**.
- Light design: light ground, white cards, colour only in rings, charts and semantic accents.
- Staged rollout: the owner holds the new structure early; deep screens are lightened slice by slice.

**Non-goals (this programme)**
- Measured stress (HR/HRV-based). Stress is shown **from the check-in answer** for now (owner 2026-12-07).
- Cycle tracking (no data in the app today) — the card comes later.
- Watch app, weather-reactive backgrounds, biological age, Bevel's AI feature list.
- Deleting code.

**Anti-goals (failure even if it works)**
- A Bevel clone: no Bevel name, assets, illustrations, painted landscapes, copy or icons.
- Raw biomarkers dominating Ma.
- "Higher = green" colouring; missing data shown as zero.
- Emoji or "Mezo" in any visible string (house rule).
- Losing a function of the core (parity: every control and data field of a core screen still reachable).

## 3. Constraints

- iOS only (SwiftUI, `ios/`), backend `backend/`. House rules in `CLAUDE.md`, `AGENTS.md`, the `boop` skill §3
  (parallel sessions, hot spots: `ios/Boop.xcodeproj/**`, `ios/BoopKit/Package.swift`, `ios/BoopKit/Sources/BoopAPI/**`,
  `api/openapi.yml`, Liquibase master).
- Owner gates for visible change: **simulator spike → owner OK → plan → owner OK** per slice (no HTML mockups).
- Bar: Dynamic Type largest sizes, VoiceOver labels, smallest iPhone width, reduced motion, empty / loading / error /
  offline states, cached content instantly.
- Today dark is forced in `RootView.swift` (`.preferredColorScheme(.dark)`) and in many sheets — must be lifted per
  screen as it is lightened, not globally in one go (mixed look during rollout is accepted by the owner).

## 4. Approaches

| Approach | What | Trade-off |
|---|---|---|
| **Staged (chosen)** | New light shell + the four tab pages first; deep screens open in their current dark look and are lightened slice by slice | A few weeks of mixed look; the owner gets the structure fast and the app stays usable |
| All at once | Repaint everything light, swap at the end | Uniform from day one, but weeks with nothing on the phone and one risky big switch |
| Parallel app | Old + new behind a switch | Safest rollback, double maintenance |

The owner picked **Staged** (2026-12-07): single user, the structure is the big win.

## 5. What the owner decided

### 5.1 Navigation
- Bottom bar: **Ma · Napló · Edzés · Test**, plus **"+"** on the right as its own button.
- **Hidden, code kept** (owner: „Rejtsük el őket, a kódot ne töröljük”): Pénz, Levél, Évad (kísérletek), Energia,
  Forma room, napi kapacitás + hét átrendezése, emlékeztetők, receptek / kamra / heti menü, the orb ring home.
  Hidden = unreachable from the UI, not deleted; background jobs that only feed hidden UI may keep running (builder's
  call whether to pause any, list it).

### 5.2 Ma (Home)
Top to bottom:
1. Date (tappable to past days) + greeting + profile.
2. **Three rings: Terhelés · Regeneráció · Alvás.** Tap → that score's detail page.
3. **Boop üzenete** — one coaching card: interpretation + concrete action for today, timestamp, arrow to chat.
4. **Kaja** summary card (kcal, macros, day food score).
5. **Sport** card (today's workout / movement).
6. **Egészségfigyelő** — short summary ("minden a megszokott tartományban" / what is off) → Test tab.
7. (Ciklus — later, not now.)
8. **Idővonal** — the day's events in one chronology (sleep, meals, workouts, check-in, journal).
- A persistent **"Kérdezd Boopot"** bar above the tab bar opens the Boop chat (no chat tab).
- Every card tappable as a whole.

### 5.3 Score detail page (shared pattern for the three)
Header (back, title, date selector, info) → big ring → two small value cards → Boop interpretation card → "Miért
nincs adat?" when missing → idővonal → trends (cards with value, "normál tartomány" status, sparkline + baseline band).

### 5.4 The three scores
- **Alvás** — existing `BoopScores.alvas` (duration vs target 70 % + quality 30 %), 0–100 %.
- **Regeneráció** — existing `BoopScores.forma` renamed in the UI (sleep, resting HR vs baseline, yesterday's load),
  0–100 %, "learning" state until enough nights.
- **Terhelés** — **new**. Built from the day's training load (session RPE × minutes and logged workouts/sport),
  steps and active energy. Logarithmic, may exceed 100 % (not capped), with a **daily target band derived from
  Regeneráció** (e.g. "Mai cél: 20–40 %"). The ring shows the target band; over-100 is shown with a marker, the label
  carries the real number.

### 5.5 Napló
- Today: **check-in**, **quick toggles** (alkohol, koffein, víz …), **free-text journal**, **activities**.
- **Mai számok** computed by the app: kaja-pontszám, **stressz (from the check-in STRESS answer)**, edzés, kardió,
  lépés.
- **Korábbi napok** list (today's "Napok").

### 5.6 Edzés
- Week strip (planned / done / rest / today).
- Today's workout with one big **Indítás**.
- No active mesocycle → a card **„Mezociklus építése / indítása”** opening one page: build new or start a template.
- Sport (röplabda, futás, bármi) lives here.
- Training load over recent weeks.
- Existing deep screens (player, briefing, ceremony, block builder, close/report) move here unchanged at first.

### 5.7 Test
- **Elöl az alvás és a súly**, then the rest: body fat %, lean mass, resting HR, HRV, respiratory rate, blood
  oxygen, wrist temperature, VO₂max.
- Ma's Egészségfigyelő links here.

### 5.8 "+" quick log
The current "Mit rögzítesz?" sheet trimmed to the core: étel (fotó, szöveg, vonalkód), víz, edzés indítása, sport,
súly, check-in, napló, alvás. Kiadás and emlékeztető go (hidden areas). Any quick log ≤ 2 taps from Ma.

## 6. Design language (direction, refined in the spike)
- Light ground (≈ warm off-white), white cards, large radii, almost no hard borders (elevation + spacing instead).
- System font (SF Pro) hierarchy: big metric number, section titles, compact metadata.
- One reusable **ring component** for every score, on Ma, detail pages, widgets.
- Score colours: Terhelés warm yellow/orange, Regeneráció green, Alvás violet/indigo (our own values, not Bevel's).
- **Baseline-relative semantic colour**: each metric has polarity (higher good / higher bad / neutral); deviations
  coloured as better / worse than *your* normal; non-significant change stays grey.
- Missing data states explicit: no permission, calibrating ("2 / 14 éjszaka"), missing today, stale, estimated
  (dotted line). Never zero for missing.
- Restrained motion: ring sweep on first appear / value change only; reduced motion → fade.
- Our own header treatment instead of Bevel's painted landscapes.

## 7. Slices (each its own session, issue, branch; spike + plan OK where visible)
| # | Slice | Depends on | Parallel with |
|---|---|---|---|
| S0 | **Spike** (throwaway, simulator): Ma + Regeneráció detail, light → owner OK on the look | — | S2 |
| S1 | **Világos kit + váz**: light tokens + ring + card components, tab shell, Boop bar, "+" trimmed, hidden areas, Ma page (Terhelés ring wired when S2 lands, placeholder state until then) | S0 OK | S2 |
| S2 | **Terhelés pontszám** (backend + API field on the day payload + target band) | — | S0, S1 |
| S3 | **Napló fül** | S1 | S4, S5 |
| S4 | **Edzés fül** (+ Mezociklus építése / indítása page) | S1 | S3, S5 |
| S5 | **Test fül** + Egészségfigyelő | S1 | S3, S4 |
| S6+ | Lightening the deep screens one by one (player, block builder, food composer, check-in, sleep sheet …) | S1 | each other, per folder |

S2 owns the API hot spots (`api/openapi.yml`, `BoopAPI`) while it runs; S1 owns `RootView`/`Shell`/the kit.

## 8. Calls made by the session (owner may override)
Settled after the builder check; none changes what the owner gets.
- **Score contract.** Alvás and Regeneráció already reach the app through the Boop day brief
  (`BoopBriefService`/`BoopBriefMapper` → `BoopScores`); `BoopDay` already carries `steps`, `activeKcal` and the
  workout load. S1 consumes the existing fields; **S2 adds `terheles` (+ target band) as an optional field** and owns
  `api/openapi.yml` / `BoopAPI` while it runs. S1 renders the Terhelés ring's "no data yet" state until the field
  exists, so S1 and S2 run in parallel.
- **Stress in Napló** = the check-in STRESS answer on its own scale, polarity *higher = worse*, **missing (not zero)
  on a day without a check-in**; latest answer of the day.
- **Hidden means unreachable everywhere**: one central route guard (tab/orb entries, deep links, notification taps,
  widgets, quick-log doors, food-composer recipe/pantry entrances). Notifications that only serve hidden areas are
  not scheduled. Code and data stay.
- **Parity scope** = the core screens. A core screen's entrance into a hidden area (e.g. recipe/pantry chips in the
  food composer) is removed with the area; this is not a parity break.
- **The Boop chat is lightened in S1** (it is reached from the bar on every tab). Deep screens may stay dark until
  their S6 slice; status bar follows the screen.
- **The "Kérdezd Boopot" bar shows on all four tabs**; the old chat entry (ring centre orb) goes with the ring.
- **Reuse before rebuild**: Napló's "Korábbi napok" reuses `NapokTab`/`DaySheet`; Edzés's week strip reuses the
  existing Edzés Terv week data where it fits.
- **Ownership**: S1 owns `ios/Boop/{RootView.swift,Shell,Kezdolap,Capture,BoopChat}` and the new light kit folder in
  `BoopDesign`; each later slice owns its tab's folder. Before claiming, every slice checks `bd list --status=in_progress`
  for overlapping "Owns:" paths.

## 9. Left to the builder
- The exact Terhelés formula, the target-band mapping from Regeneráció, its learning period — documented in the S2
  spec section and the feature doc.
- Token values, radii, the ring's stroke and the header treatment — settled in the S0 spike with the owner.
- How "hidden" is implemented (routing removed vs. flag) as long as code stays and nothing hidden is reachable.
- Whether the Idővonal reuses existing day-sheet data or a new aggregate (prefer one aggregated day payload; no
  per-card requests).
- Which Ma cards show what when their data is missing.

## 10. S2 — the Terhelés formula and target band (builder, 2026-12-07, `mezo-r36n9.288.2`)

Production shape checked read-only (2026-12-07, no values copied): gym instances carry per-set RIR on most done sets
and active seconds; sport logs (volleyball) carry RPE and minutes; Health workouts are few (strength, minutes, kcal,
rarely HR); the daily metric row has steps on every synced day and active energy on about half of them. **HR-zone
strain is therefore not possible today** — the score is session-RPE based (Foster), with movement on top.

**Load units (TE, "terhelés-egység") for one local day**
- **Each training session once** (the same dedupe as `yesterdayLoad`: the owner's logs are the truth, a matched
  Health workout only lends minutes; unmatched Health workouts count on their own):
  `RPE × minutes`.
  - Gym RPE = `10 − mean RIR` of the session's done, non-skipped sets, clamped 5–10; no RIR → 7.
  - Sport RPE = the log's RPE (1–10); none → 6.
  - Unmatched Health workout → RPE 5.
- **Movement:** `steps / 1000 × 20` (10 000 steps = 200 TE). No steps but active energy → `activeKcal × 0.6`.
  (Training steps sit inside the step count; the overlap is small next to the session term and accepted.)
- **No data at all** (no steps, no active energy, no session) → **null, never 0** ("nincs adat").

**From units to percent (logarithmic, not capped):** `score = round(100 × ln(1 + TE/300) / ln(1 + 1200/300))`.
1200 TE = 100 % (a hard day: 2 h match at RPE 7 + 10 000 steps ≈ 93 %). Example values: 3 000 steps ≈ 11 %,
10 000 steps ≈ 32 %, 60 min gym at RPE 8 + 4 000 steps ≈ 65 %, that gym session + a 2 h match + 10 000 steps ≈ 112 %. Both constants live in
`mezo.boop.terheles.*` so they can be tuned without a release of the app.

**Target band from Regeneráció (forma):**

| Regeneráció | Mai cél | Meaning |
|---|---|---|
| 85–100 | 60–90 % | ready for a hard day |
| 70–84 | 45–75 % | normal training day |
| 50–69 | 30–55 % | moderate |
| 35–49 | 15–35 % | easy, movement only |
| 0–34 | 0–20 % | rest |
| unknown (learning) | none | "Tanulom" |

An active kímélő mód caps the band at 0–20 %. **State:** `nodata` (score null), `learning` (score but no band),
`under` / `in` / `over` against the band. Recomputed on every brief read (the day is live), so the ring fills during
the day.

**Contract:** `BoopBrief.terheles` (optional, absent for old servers): `{ score: int|null, targetMin: int|null,
targetMax: int|null, state }`. Boop's words get one `[Terhelés]` line in the prompt context (score, band, state);
no new verdict key.
