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

> **Superseded by §11 (owner, 2026-12-07):** after the S0 spike the owner chose the **dark** variant
> („menjünk a sötéttel”). The structure, the ring language, the semantic colours and the missing-data rules below
> still hold; the light ground / white cards do not. Build from §11.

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

> **Formula superseded 2026-12-12** by [`2026-12-12-boop-terheles-szemelyes-design.md`](2026-12-12-boop-terheles-szemelyes-design.md); the target band below still holds.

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

## 11. S0 — the agreed look: dark (spike, owner OK 2026-12-07, `mezo-r36n9.288.1`)

Round 1 (plain light, white cards) was rejected as plain next to Bevel and Sleep Cycle. Round 2 showed a premium kit
in **light and dark**; the owner picked **dark** („menjünk a sötéttel”, decision #202). Executable reference:
`docs/design_2.0/prototypes/boop-ios-spike/BoopSpike/Vilagos{Kit,Ma,Regen}.swift`, launch
`-vilagos YES -vilagosTheme dark` (+ `-vilagosScreen regen`, `-vilagosVariant learning|nodata`,
`-vilagosScroll top|mid|bottom`); screenshots `vilagos-v2-*.png` / `vilagos-v2-osszkep-*.jpg` next to it.
The programme name „világos” stays as a name only. Native SwiftUI only (MeshGradient, Canvas, `glassEffect`).

**Ground and ink**
| Token | Value |
|---|---|
| ground | `#0D0C0F` (0.05, 0.047, 0.06) |
| ink / ink2 / ink3 | white / white 64 % / white 36 % |
| track (ring, tick, dot off) | white 8 % |
| hairline | white 8 % |
| card | radius 24 continuous; fill white 8.5 % → 3.5 % top-to-bottom; 1 pt border white 14 % → 3 %; no shadow |

**Score hues** (our own; gradient pair = light end → strong end)
| Score | strong | light |
|---|---|---|
| Terhelés | `#FA8521` | `#FFC74D` |
| Regeneráció | `#21B880` | `#8CE6A8` |
| Alvás | `#6E5CF2` | `#B39EFF` |
Semantic: better `#21A86B`, worse `#ED5C45`, no significant change = ink2. Macro dots: fehérje `#F26185`,
szénhidrát `#FAB833`, zsír `#669EFA`.

**Rings**
- Ma: diameter 86 pt, stroke 9; detail hero: 200 pt, stroke 16. Track white 8 %, a faint inner guide circle
  (white 5 %, 1 pt).
- Value arc: angular gradient light-end 35 % → light-end → strong, round cap, **glow** = shadow in the strong hue
  75 %, radius 10. Sweep 1.0 s ease-out on appear; reduced motion → no sweep.
- Terhelés target band: hatched (dash 1.4 / 2.6) stroke at full width, strong hue 70 %. Over 100 %: marker on the
  track (spec §5.4), label carries the real number.
- Learning: N equal segments (one per needed night), learnt ones filled (hue 85 %), centre „5/14 · tanul”.
- No data: track only + a grey capsule in the centre (Ma) / „–%” + „Nincs mai adat” (detail). Never 0.
- Number: SF Pro **Light**, 0.29 × diameter (Ma) / 64 pt (detail), „%” SF Rounded medium at half size in ink2.

**Type** (Dynamic Type styles): greeting `.title` bold; section `.title3` bold; card title `.subheadline`
semibold ink2 with an ink3 glyph and a trailing arrow; big values `.largeTitle` rounded semibold with the unit
`.title3` medium ink3; body `.body` with 3 pt line spacing; meta `.footnote` ink3. Gauges and the tab bar cap at
`.xxLarge` (VoiceOver reads the full text); everything else scales.

**Header („our own lighting”)**: the top of Ma and of each score page is one panel with only its bottom corners
rounded (radius 40), filled with a 3 × 3 MeshGradient of deep tones of the page's hue(s) (Ma: ember → plum → ink-blue;
Regeneráció: deep green → teal → warm brown; no data: greys), a 1 pt bottom rim light (white 12 %), reaching under
the status bar. No pictures, no landscapes.

**Curves („the orange striping”)**: base line in a quiet blue-grey (`#9EBDC7` 85 %, 2.2 pt), the usual band as a
hue-13 % strip; wherever the line leaves the band it is redrawn in the hue with a 6 pt blur glow under it. The last
point is a lit dot (hue, white core, blurred halo). Gaps stay gaps.

**Depth and ghosting**: neighbouring days ghosted at the hero's edges (32 % opacity, 1.2 pt blur); quiet facts behind
a chart in ink3 at 55 %; long coaching text fades out over its last lines; content fades under the top buttons and
the bottom bar (ground gradient).

**Other pieces**: steps as a tick bar (44 ticks, lit ones glow in the hue); Egészségfigyelő as a 40-tick dial
(green ticks, „5/5 normál”); macros as a 7 × 3 dot matrix per macro; the timeline's icons in hue-25 % discs with a
soft hue glow, rails fading from the hue.

**Chrome**: „Kérdezd Boopot” bar + tab bar + separate „+” are Liquid Glass (`glassEffect(.regular)`) with filled
glyphs and a selected-tab pill (white 14 %), a soft green → amber glow under them. Top buttons: glass circle
(back) + glass capsule (share, info). Boop's face: a small amber orb with a soft glow.

**Kept from the light round, not built**: the light theme exists in the spike (`-vilagosTheme light`, raised
„bevel” discs) only as reference; S1 builds dark only.

## 12. Kaja-minta look canon, app-wide (owner 2026-12-08, `mezo-r36n9.298`)

The owner tried the Kaja page (built in `mezo-r36n9.298`) in the simulator and made it the canon for **every** page:
„színek, timeline stílus, ikonok, shadow, border, gloss … mostantól mindenhova ezek kellenek” (decision
`d-2026-12-08-kaja-minta-kanon`). Where §11 and this section differ (ground colour, card treatment, shadow), **§12
wins**. Executable reference: the iPhone app on main (merged as `278f39187`), files
`ios/Boop/Kaja/KajaGloss.swift`, `KajaPage.swift`, `KajaSubpages.swift`, `ios/Boop/Etel/MealMomentSheet.swift`;
simulator launch `-preview shell -previewRoom etel` (Kaja page), `-previewMealMoment ot|ketto|foto` (reward sheet).

### 12.1 Colours

| Token | Value | Lives in |
|---|---|---|
| ground (page) | `#202125`; Kaja paints it as a vertical gradient `#202125 → #1C1D21 → #202125` | `VK.ground` (kit) · `EtelLook.kaja.ground` (app) |
| card fill (room look) | `#2C2D31 → #26272B` top-to-bottom, edge white 10 % → 4 %, `shine: true` | `EtelLook.kaja.card` (app) |
| head shade | `#15161A` at 70 % | `EtelLook.kaja` |
| ink / ink2 / ink3 | white / white 64 % / white 36 % | `VK.ink*` (kit) |
| track, hairline | white 8 % | `VK.track`, `VK.hairline` (kit) |
| reward sheet ground | `#232428 → #1E1F23` linear + the page's mesh, 380 pt | `MealMomentGround` (app) |

**Accent per area** (`VKHue`, kit — strong / light; a page uses its own hue exactly as Kaja uses `.kaja`):

| Area | strong | light |
|---|---|---|
| Kaja | rgb(0.55, 0.80, 0.22) | rgb(0.84, 0.95, 0.48) |
| Terhelés | `#FA8521` | `#FFC74D` |
| Regeneráció | `#21B880` | `#8CE6A8` |
| Alvás | `#6E5CF2` | `#B39EFF` |

Semantic and data colours (kit, `VK`): better `#21A86B`, worse `#ED5C45`; macros fehérje `#F26185`, szénhidrát
`#FAB833`, zsír `#669EFA`; curve base `#9EBDC7` 85 %; water / "now" line rgb(0.36, 0.70, 0.98) (`KajaHue.water`, app).

### 12.2 Glass: border, gloss, shadow (the card)

Every card, row and tile sits on **glass** — `VKGlass(radius:)` (kit):

| Layer | Value |
|---|---|
| fill | linear white 11 % → 4 %, top → bottom |
| sheen | linear white 10 % at 0 → 0 at 0.45, topLeading → bottomTrailing |
| rim (border) | `strokeBorder` 1.2 pt, gradient white 55 % @0 · 10 % @0.35 · 6 % @0.7 · 28 % @1, topLeading → bottomTrailing |
| halo | shadow `Color(white: 0.85)` 16 %, radius 14 |
| drop shadow | black 45 %, radius 10, y 6 |

- `VKGlassCard(padding: 18)` = content on `VKGlass(radius: VK.cardRadius)`.
- **Tint** `.vkTint(color, at: corner, strength)`: a radial gradient of the colour at `strength` → 0, end radius
  340, clipped to the card shape. Default 22 % from topLeading; list rows 12–14 % from `.leading`, in the row's own
  hue (the factor's or the area's).
- **Radii**: cards 24 (`VK.cardRadius`), factor / list rows 18, timeline items 16, inner tiles 16–20, sheets 34,
  buttons capsules. Gap between cards 14 (`VK.gap`).

### 12.3 Buttons

- Primary: white capsule (white 95 %), label in the ground colour, semibold 15, min height 50–56, SF Symbol leading.
- Secondary: glass capsule (`VKGlass(radius: 28)`) or white 8 % fill with a white 16 % 1 pt stroke.
- A page's bottom action bar floats over content with a gradient clear → ground 90 % under it.

### 12.4 Timeline style (the day grid)

`KVDayGrid` (app, `KajaPage.swift`):
- Hours 6–23, 58 pt per hour, inside a `VKGlassCard(padding: 12)`.
- Hour label: `.caption` monospaced, ink3, 40 pt column. Each hour row: a "+" in a 24 pt circle (white 6 %), 34 pt
  tap target; hairline divider between rows.
- "Now" line: water colour, 1.5 pt.
- Items: start 74 pt from the leading edge; each a `VKGlass(radius: 16)` + `.vkTint(hue.strong, at: .leading,
  0.14)`. Inside: 3D icon size 17 in a 32 frame; name `.subheadline` semibold; a `.caption2` line (value in ink2, then
  the short macro letters coloured — "Zs" zsír, "Sz" szénhidrát, "F" fehérje); a mini score ring on the trailing edge.
- Mini score `VKMiniScore`: 34 pt, track `VK.track` 3.5 pt, arc in the area's strong hue, rounded number at 0.34 × size.

### 12.5 Other settled pieces

- **Score dial** `VKDialRing(value:word:hue:size:)` (kit): 168 pt on a page hero, 156 on the reward sheet; it
  sweeps itself over 1 s on appear. The word under the number: kiváló / erős / rendben / elmegy / rögzítve.
- **Equalizer** `VKTickColumn` (kit, `VKGlass.swift`): 20 ticks, inset 14 % of the width; lit ticks width
  min(step × 0.5, 4), colour mixed with white by 0.08 + 0.4·t, glow shadow 55 % / radius 4 (picked: 90 % / 6); unlit
  white 12 %, width min(step × 0.42, 3); round caps.
- **Factor row** `KVFactorRow`: `VKGlass(radius: 18)`, tint factor hue 12 % from leading, icon 19 in a 34 frame,
  bar 70 × 12, padding 14 / 12.
- **Hero panel** `VKHeroPanel`: bottom corners 40, 3 × 3 MeshGradient, points `[0,0] [.5,0] [1,0] [0,.5] [.6,.45]
  [1,.55] [0,1] [.5,1] [1,1]`; Kaja colours rgb (0.22,0.30,0.08) (0.16,0.26,0.10) (0.08,0.22,0.22) (0.26,0.34,0.10)
  (0.12,0.19,0.11) (0.08,0.16,0.17) (0.10,0.12,0.07) (0.08,0.09,0.08) (0.07,0.09,0.10); stroke clear → white 12 %.
  Another area keeps the geometry and swaps in deep tones of its own hue.

### 12.6 The 3D icon set

- **Look**: one glossy 3D object lit from the top-left; contact-shadow ellipse (radial black 50 % → 0, no blur);
  white gloss 90 % → 0 on the upper-left plus one specular dot; must read at 34 × 34; object spans ~80–96 units of a
  120 viewBox, shadow at y ≈ 104–112; natural colours, or the area/factor colour for abstract ideas.
- **File rules**: root `<svg xmlns viewBox="0 0 120 120" width="120" height="120">`. Allowed: g, path, circle,
  ellipse, rect, polygon, line, linear/radialGradient, stop, transform, opacity, stroke*. Forbidden: filter, mask,
  clipPath, symbol, use, text, image, style/CSS, href, mix-blend-mode, currentColor. Gradient ids prefixed with the
  icon name (asset catalogs share no id space).
- **Where**: sources + brief `docs/design_2.0/prototypes/boop-ios-spike/kaja/ikonok/` (`BRIEF.md`), gallery
  `kaja/ikoncsomag.html`; shipped (31 Kaja today) in `ios/Boop/Assets.xcassets/Kaja/kaja-<name>.imageset/<name>.svg`; Edzés and the other pages see the prefixes below.
- **Adding one**: draw it to the brief → check it in the gallery at 34 pt → create `kaja-<name>.imageset/` with the
  SVG and a `Contents.json` of `{"images":[{"filename":"<name>.svg","idiom":"universal"}],"info":{"author":"xcode","version":1},"properties":{"preserves-vector-representation":true}}`
  → use it as `VKGlossIcon(symbol:hue:size:art: "<name>")` (drawn at size × 1.8). Without an asset the same view
  draws a gloss over the SF Symbol (darker offset copy, light → hue → deep gradient, white top gloss plusLighter
  70 %, hue 32 % shadow r 0.2·size y 0.1·size) — acceptable as a stand-in, never the target.
- **Non-Kaja icons — prefix `ikon-`** (`mezo-r36n9.288.23`, slice B): 33 more in
  `ios/Boop/Assets.xcassets/Ikon/kaja-ikon-<name>.imageset/ikon-<name>.svg` (folder without namespace; the `kaja-`
  in front is only because `VKGlossIcon` prepends it — call `art: "ikon-<name>"`). Sources
  `kaja/ikonok/ikon-*.svg`, gallery `kaja/ikonok/nem-kaja-galeria.html`. Names: sleep, deep-sleep, hrv, heart-rate,
  steps (footprints — the sneaker is `edzes-run`), load (kettlebell), recovery (charging battery), weight, body-fat
  (tape measure), caffeine (bean), supplements (capsule), checkin, journal, morning, evening, photo, text (pencil),
  chat, barcode, mic, cycling, swim, yoga, ball, hike, target, gear, bell, trend; for slice C also bed (bedtime),
  sleep-time (clock + moon, sleep duration), ecg (health monitor screen), question (the „Miért nincs adat?” mark). **Reuse, never redraw:** active
  energy `edzes-bolt`, time `edzes-timer`, run `edzes-run`, strength `edzes-dumbbell`/`edzes-barbell`, calendar
  `edzes-calendar`, done `edzes-check`, alcohol `alcohol`, recipe `search-recipe`, pantry `search-pantry`, drink
  `meal-drink`, water `water`, night eating `late-eating`. Prefixes in use: `kaja-<factor>` (Kaja), `kaja-edzes-*`
  (Edzés), `kaja-ikon-*` (everything else).
- **Energy and macros — one icon each, everywhere** (owner 2026-12-08: every element that repeats looks the same):
  kcal = flame `kaja-macro-kcal`, fehérje = drumstick `kaja-protein`, szénhidrát = loaf `kaja-macro-carbs`, zsír =
  avocado `kaja-macro-fat`. Every place that shows them uses the shared views (kit, `Vilagos/VKMacro.swift`):
  `VKMacroTile` (icon 26 over the number and "g fehérje"; reward sheet, composer totals, meal/recipe/pantry pages),
  `VKMacroChip` (icon 12–16 + "12 g"; plate lines, timeline items, pick/search rows, pending cards),
  `VKMacroIcon` (bare; Makrók card, goals). Never letters ("F / Sz / Zs") or plain "kcal · g fehérje" text again.
  Goals use `KVGoal.art`: the macro icons, the factor icons where one matches (rost, víz, cukor, só, telített zsír),
  `kaja-micros` for the rest.
- **Burned (active) energy = the drawn bolt** `kaja-edzes-bolt` (`burnedEnergyArt` / `burnedEnergySymbol` in
  `KajaMacro.swift`): Kaja net-energy card, workout summary, Ma „Aktív energia”. The flame only ever means eaten kcal
  (owner 2026-12-08, `mezo-r36n9.300`).
- **Food-group drawings** (food rows, pantry rows and page header, recipe parts):
  `ios/Boop/Etel/EtelArt.xcassets/food-<art>.imageset`, picked by `EtelGroup.of(category).art`; shown at 36 in a 38
  frame (search rows `ios/Boop/Kaja/KajaSubpages.swift`, `Row.picture`); the pantry page header shows it large with
  shine.

- **Chat icons** (`mezo-r36n9.18`, 2026-12-09): `ikon-search` (Utánanézett), `ikon-memory` (Emlékek), `ikon-facts`
  (Tudom rólad), `ikon-react-good|neutral|bad` (the three reaction faces, no text), `ikon-gallery`, `ikon-file`
  (attach, slices 1b/1c) — same folder and rules, each with an `ikon-<name>-light.svg` (contact shadow .22) in its
  `Contents.json`; used directly as `Image("kaja-ikon-<name>")` in `ios/Boop/BoopChat/`.

### 12.6a Goal rows (Kaja-célok)

`KVGoalBar` (app, `KajaPage.swift`): icon 18 (`KVGoal.art`), name, value / goal + unit; a 5 pt bar — targets in the
area's strong hue with a glow; limits in ink2, or worse-red when over, with an end tick.

### 12.6b The item page (logged meal = the pattern; recipe and pantry follow it)

Owner-settled order, top to bottom:
1. `NKAreaSubPage` head: crumb (the area) under shine, eyebrow, title, photo or drawing
   (`BoopKit/Sources/BoopDesign/Napkelte/Area.swift`).
2. Facts card: pills + the macro tiles (`VKMacroTile`).
3. Boop's evaluation: `ScoreHeroCard` (`ios/Boop/Etel/ScoreBlocks.swift`) — score, verdict line, rosette, optional
   summary. **No Kaja-specific restyle**: it is the existing card in the room look (Kaja glass under shine). This is
   also the canon for "Boop's written verdict" on other pages.
4. `ScoreTilesCard`: the dimension tiles; a tap opens a real sheet (not an overlay) that keeps the opener's look.
5. Content (e.g. „MIBŐL ÁLLT” ingredients / recipe parts).
6. Floating bottom action bar: white primary capsule + a secondary (`MealDetailPage.swift`, `RecipeDetail.swift`
   „Megeszem 1 adagot”, `PantryItemDetail.swift`), over a gradient clear → ground 90 %.

### 12.6c Sheets

- **Composer-type sheet**: radius 34, `.presentationBackground { EtelGround().environment(\.nkRoomLook, EtelLook.kaja) }`,
  drag indicator visible, detents `[.large]` (wiring `ios/Boop/Shell/ShellView.swift`). Lit colour = the area's light
  hue under shine. Photo drop zone: `VKGlass(24)` with an inset-6 dashed stroke, tint 35 %.
- **Reward sheet** (`ios/Boop/Etel/MealMomentSheet.swift`): fork · `VKDialRing(size 156)` · knife in an HStack
  (spacing 22); the dial word by stars (kiváló / erős / rendben / elmegy / rögzítve); gold stars, then a serif verdict
  line; four `VKMacroTile` on `VKGlass(18)`; footer: glass „Vissza a naphoz” + white „Részletek ›” on a gradient
  into `MealMomentGround.base`; ground per §12.1.

### 12.6d Not settled yet (open — do not treat as canon)

> **Settled since (2026-12-12, `mezo-r36n9.405`):** page head, page transition, loading state, main button and sheet
> style — `docs/superpowers/specs/2026-12-12-boop-egyseges-design.md` is the canon.

Empty states, the search field, segmented / capsule tabs and section heads were not decided by the
owner. What exists today, for reference only: the Kaja search page (mode chips + filter chips, `KajaSubpages.swift`),
the „Makrók” g / % segment (`KajaPage.swift`, `seg()`), card heads `VKCardHead` (`Vilagos/VKCard.swift`), group labels
uppercase caption2 bold, tracking 0.8, ink3 (`KVGoalsCard`).

### 12.7 Where it lives, and how other pages get it

| Piece | Today | Target in the kit (`BoopKit/Sources/BoopDesign/Vilagos/`) |
|---|---|---|
| colours, radii, gap, area hues | **in the kit** (`VKTokens.swift`: `VK`, `VKHue`) | — |
| score dial | **in the kit** (`VKDialRing.swift`) | — |
| glass / glass card / tint | **in the kit** (`VKGlass.swift`: `VKGlass`, `VKGlassCard`, `.vkTint`); `VKCard`/`VKCardBackground` now draw the same glass | — |
| 3D icon view | **in the kit** (`VKGlossIcon`, `art:` = asset name without the `kaja-` prefix; assets stay in the app catalog) | — |
| equalizer, mini score | **in the kit** (`VKTickColumn`, `VKMiniScore(hue:)`) | — |
| hero panel, day grid | hero **in the kit** (`VKHeroPanel(tone: .kaja)`); `KVDayGrid` app | the day grid stays per page |
| room look | app, `EtelLook.kaja` | a shared dark room look for every NK sub-page |
| macro icons / tile / chip | **in the kit** (`VKMacro.swift`: `VKMacro` — the app's `DayMacro` is a typealias —, `VKMacroIcon`, `VKMacroTile`, `VKMacroChip`) | — |

**Done** (`mezo-r36n9.288.22`, 2026-12-08): the shared pieces are in the kit under the `VK*` names above; the app-only
`Kaja*` view types are gone. Production code must not duplicate the views.

## 13. Light mode and the pillow look (owner 2026-12-08, `mezo-r36n9.288.27`)

The owner asked for „egy light mode kapcsoló, ami light modeba rakja az appot” and chose **the whole app at once**
(not main pages first). Round 1 of the simulator spike (dynamic tokens, flat white cards) was „nem tetszik annyira, a
glossy 3D kártya része nem jön át”, with Bevel's light Nutrition / Recovery pages as the reference. Round 2 added the
**pillow card** and the **embossed dial plate with a gloss swoosh** — „tetszik … ezek nagy bombák, ezeket a sötétbe is
át kéne vezetni” — so round 3 carried both into dark, and the owner approved it („Igen, mehet a terv”, decision
`d-2026-12-08-vilagos-mod`). Where §12 and this section differ (card build, dial build), **§13 wins in both looks**.
Executable reference: branch `feat/boop-vilagos-mod` spike commits `5d3f924a5…fcd2ac85c` (kit files
`Vilagos/VKAppearance.swift`, `VKTokens.swift`, `VKGlass.swift` (`VKPillow`, `VKPillowPaint`), `VKDialRing.swift`
(`VKDialPlate`, `VKDialGloss`), `VKHero.swift`; app `Shell/AppearanceCard.swift`); spike switch `-vkDarkClassic YES`
shows the old §12 dark glass for comparison (removed in the build).

### 13.1 The setting

- **Kinézet** card at the top of the Fiók sheet: three tiles, each a tiny drawn page in its look — **Sötét**,
  **Világos**, **Rendszer szerint** (diagonal half-and-half); selected tile = Alvás-violet 2.5 pt ring + check; a
  footnote says what the choice does; selection haptic. VoiceOver: each tile a button with the label and „kijelölve”.
- Stored in `UserDefaults.standard` under `boop.appearance` (`dark` / `light` / `system`); **default `dark`** — nothing
  changes until he picks. Rendszer szerint follows the phone (re-read when the app becomes active).
- Mechanics: `vkAppearanceRoot()` once on the app root applies the scheme and puts the resolved one (never nil) into
  `\.vkScheme`; every sheet / cover / page that used to force `.preferredColorScheme(.dark)` uses `.vkScheme()`; date
  pickers no longer force `.colorScheme(.dark)`. Switching cross-fades 0.25 s.

### 13.2 Colours (each token answers in both looks; `Color.vk(dark, light:)`)

| Token | Dark | Light |
|---|---|---|
| ground `VK.ground` | `#202125` | `#F0F0F5` (0.941, 0.941, 0.961) |
| ink / ink2 / ink3 | white / white 64 % / white 36 % | `#17181C` / `#4A4B52` / `#666770` (ink3 ≥ 4.5 : 1 on the light ground) |
| contrast ink `VK.fg` (every old literal white on glass) | white | `#17181C` |
| track · hairline | white 8 % · white 8 % | black 7 % · black 8 % |
| curve base | `#9EBDC7` 85 % | rgb(0.42, 0.52, 0.57) 85 % |
| Terhelés strong / light / text | `#FA8521` / `#FFC74D` / light | `#FA8521` / `#FFB03D` / `#A84A00` |
| Regeneráció | `#21B880` / `#8CE6A8` / light | `#21B880` / `#4FD399` / `#08734A` |
| Alvás | `#6E5CF2` / `#B39EFF` / light | `#6E5CF2` / `#9485FF` / `#5440D6` |
| Kaja | rgb(0.55,0.80,0.22) / rgb(0.84,0.95,0.48) / light | rgb(0.42,0.70,0.12) / rgb(0.66,0.86,0.30) / `#3D7008` |
| neutral | white 55 % / white 80 % | black 45 % / black 25 % / ink2 |

- **Hue as text** = `VKHue.text` (dark: the light end; light: the deep shade above, WCAG AA on white). A hue's light end
  is never small text in light.
- Semantic (better / worse), macro and water colours keep their values in both looks (used as fills and arcs).
- **Primary button**: `VK.fg` capsule with the label in `VK.ground` (dark: white capsule, dark label; light: ink capsule,
  light label). A filled hue button (Indítás): dark = hue 22 % fill + light-end label; light = solid strong hue + white
  label.
- **Hero mesh** in light: each §11/§12 deep tone lifted to a pastel of the same hue — top row 46 %, middle 32 %, bottom
  row 12 % toward the ground (`VKHeroTone.Tone.pastel`), never an inverted colour; bottom rim black 6 %.

### 13.3 The pillow card (`VKPillow`, both looks — replaces §12.2 glass)

| Layer | Light | Dark |
|---|---|---|
| fill (top → bottom) | white → rgb(0.962, 0.962, 0.976) | rgb(0.205, 0.21, 0.232) → rgb(0.160, 0.165, 0.182) |
| glint (topLeading → 0.4) | white → 0 | white 7 % → 0 |
| underside (inner, 8 pt stroke, blur 5, bottom 45 %) | rgb(0.30, 0.28, 0.45) 10 % | black 35 % |
| top rim 1.5 pt (top → 0.5) | white → 0 | white 24 % → 0 |
| hairline 0.6 pt | rgb(0.30, 0.28, 0.45) 7 % | white 6 % |
| halo | none | `Color(white: 0.85)` 6 %, r 14 |
| shadow | rgb(0.36, 0.33, 0.55) 16 %, r 18, y 10 | black 55 %, r 18, y 10 |
| contact shadow | black 6 %, r 1.5, y 1 | black 45 %, r 1.5, y 1 |

Radii, tints (`.vkTint`) and gaps stay as §12.2. Every `VKGlass` / `VKGlassCard` / `VKCard` draws the pillow.

### 13.4 The embossed dial (`VKDialRing`, both looks)

- **Plate** (`VKDialPlate`, the full dial size): linear topLeading → bottomTrailing, light white → rgb(0.95, 0.95,
  0.97), dark rgb(0.23, 0.235, 0.26) → rgb(0.135, 0.14, 0.155); rim 1.5 pt light white → rgb(0.30, 0.28, 0.45) 10 %,
  dark white 28 % → black 40 %; shadow light rgb(0.36, 0.33, 0.55) 22 % / dark black 60 %, radius 0.11 × size,
  y 0.06 × size; highlight shadow light white / dark white 5 %, radius 0.05 × size, offset −0.03 × size.
- **Face** (r 0.84): light rgb(0.93, 0.93, 0.948) with a rgb(0.30, 0.28, 0.45) 14 % 2 pt edge; dark unchanged
  (rgb(0.13, 0.14, 0.16), black 35 % edge). Unlit ticks `VK.fg` 14 %, bezel ticks `VK.fg` 9 %, band marker `VK.fg`.
- **Gloss swoosh** (`VKDialGloss`): an ellipse 0.95 × 0.26 of the size, rotated −18°, horizontal gradient 0 → white
  95 % (light) / 13 % (dark) → 0, blur 0.02 × size, masked to the face.
- Lit-tick glow: dark hue 90 % r 5 (unchanged), light hue 45 % r 5. The word under the number uses `hue.text`.

### 13.5 Icons, pictures, other pieces

- The 3D icons' baked contact shadow (radial black 50 %) is heavy on light: each `kaja-*` imageset gets a **light
  appearance variant** with the shadow at 22 % (generated from the dark SVG by script; nothing else changes).
- Cutlery beside the Kaja dial: light silver rgb(0.55, 0.57, 0.64) 55 % → 22 %.
- Equalizer unlit tick: dark white 12 %, light black 9 %.
- Glass chrome (tab bar, „+”, Kérdezd Boopot, top buttons) is Liquid Glass and follows the look by itself.
- Painted Napkelte skies / photo heads on the older NK pages keep their pictures; their white type gets the same
  gradient-under-type rule (§ Napkelte) and the ink tokens elsewhere.
