# Harmat — creative direction and build frame (working source of truth)

Issue `mezo-r36n9.433` · branch `spike/atlas-harmat` · baseline `origin/main ebdd02570` · reference `kepek/referencia.webp`.
Owner decisions (2026-12-13): image generation **≤ 1 USD**; human figures **soft, sculptural, matte, faceless 3D**, male +
female pairs. "Ask now, then work until the demo is done" — no check-ins before the prototype is ready.
Hard limits: no merge to main, no release, no phone install, no production write, no backend/contract change.

## 1. What the reference does (and why it works)

Light mint → peach diagonal ground · one material (milky white panels, big radii, hairline light edge, very soft shadow) ·
two accents only (emerald = go / done / progress, coral = energy / kcal / heat) · a hero per screen (a human figure
breaking the card edge, or one big number) · two-tone headline with the meaning word tinted · soft data viz with exactly
one saturated element (one bar of seven, one ring, one line with a pin) · pill chips for filters · a floating white tab pill.
It works because of restraint: one material, two colours, one hero, lots of air. Its weakness: it is a generic fitness
template — the Atlas version must carry meaning in each of those devices.

## 2. Concept — "Harmat" (dew): morning light on milk glass

1. **Thermal ground.** Mint = cool (recovery, calm), peach = warm (load, energy). The ground is one diagonal gradient; on
   Ma its warm share follows today's real Terhelés vs Regeneráció (Living Interface hook, no new metric), elsewhere a
   fixed bias per page (Étel warm, Napló even, Edzés warm, Test cool). Dark = the same idea at night: pine-black ground,
   a peach ember in the lower corner.
2. **Milk glass.** One surface: translucent white, 1 px light inner edge, tinted soft shadow. Radius 28 panel / 20 tile /
   capsule controls. Nesting depth ≤ 1 (panel → tile). No live blur on scrolling cards (the ground is smooth, blur buys
   nothing); real blur only on the floating dock and the condensed header.
3. **Verdict line.** Every page opens card-less with one editorial sentence (Outfit), the meaning word tinted (emerald =
   good/go, coral = attention/warm). Built only from values the app already computes.
4. **Two accents.** Emerald: primary action, done, recovery. Coral: energy, load, kcal, attention. Quiet extras only where
   a meaning already exists: indigo = sleep, sky = water, amber = carbs. Macros keep three distinct soft hues.
5. **One-highlight charts.** Pale capsule tracks, one saturated mark (today / selected); thin rings with round caps; area
   lines with a gradient fill and a pin.
6. **Sculpted figures** as heroes on Edzés and Test (variant by profile sex `TDProfile.sex`, neutral fallback = no figure
   → drawn arch). Never data: the muscle-load map stays the verified vector map.
7. **Arch** as the signature shape: hero figures and hero dials stand in a soft arch (the reference's onboarding arch);
   it is also the shape of the active tab and of sheet grabbers' glow.

## 3. Tokens (first values)

Light — ground `#DDF2E8 → #F4F6EE → #FCE2D2`; panel white 72 % + stroke white 90 %; ink `#12312A`, ink2 `#4B625B`, ink3
`#7A8D87`; emerald `#1FA57A` (text `#0F7D5B`), mint-soft `#BFE9D8`; coral `#F0785A` (text `#C24E2E`), peach-soft `#FAD3C0`;
indigo `#6E6AD8`; sky `#5FA8D8`; amber `#E9A23B`.
Dark — ground `#0D1916 → #13211D → #2A1C18`; panel white 7 % + stroke white 11 %; ink `#F1F7F4`, ink2 70 %, ink3 46 %;
emerald `#5FD6A9`; coral `#FF9A7B`; indigo `#A29EFF`.
Type — Outfit (bundled) for display and numbers, system font for body and labels. Display 34 sb · title 22 sb · number-xl
44 md · number-l 28 md · body 16 · label 13 md · wordmark 11 sb, tracking 3.
Spacing 4-pt grid: 4 8 12 16 20 28 40. Page margin 20.
Motion — micro 0.14 s easeOut · component spring(response 0.32, damping 0.86) · navigation spring(response 0.42, damping
0.88) · numbers `contentTransition(.numericText)` · reduce motion → cross-fades, no travel.

## 4. Shared frame

- **Header (one component, five pages):** row 1 `ATLAS` wordmark left, context controls + calendar right; row 2 page name
  (display) + selected date line; row 3 the shared week strip with per-page marks. On scroll it condenses to a blurred bar:
  `ATLAS · page · date chip`.
- **Dock (seven controls, one row):** milk pill with five tab icons (own drawn icons, active = emerald in an arch with a
  10-pt label) · Atlas orb button · `+`. On scroll down: the pill folds left into the active icon, the orb grows into the
  long „Kérdezd Atlastól" field with the mic, `+` stays. Scroll up or tap on the icon restores. One interruptible spring.
- **Selected day** shared across the five pages (one observable in the shell; each container mirrors it) where the
  page's own rules allow.
- **Look switch:** `atlas.look` default `harmat` on this branch; `-atlas.look eredeti` opens the old shell for comparison.

## 5. Architecture — containers keep the logic, faces are swapped (from the audits in `audit/`)

| Page | Keep (state, loading, routes, sheets) | Replace with a Harmat face |
|---|---|---|
| Ma | `MaPage` stores + `maSections()` + pure `dailyScores` / `dayTimeline` / `maiCopy` | page body, cards, slides |
| Étel | `KajaRoot` (`KajaStore`, `EtelStore`, routes) — becomes a tab root | `KajaPage(model: KVModel, closures)` |
| Napló | `NaploPage` state + `DayFour.build` + check-in covers | page body, rows |
| Edzés | `EdzesRoom` (all logic, covers) | `EdzesFulView(model:actions:)` |
| Test | `TestTab` (stores, day, presentations) | `TestPage(state: TestState)` + carousels |

Deep sub-pages keep their existing implementation; under Harmat the old kit's ground/accent tokens are re-tinted so
they sit closer to the new look.

## 6. Information architecture (roles; moves are logged in `03-funkcioterkep.md`)

- **Ma** — verdict + three score rings (→ score detail, shared element) · Atlas's line (+ „a napról", ask) · learning slot
  (A heted / Heti tanulás) · today's three: food summary → Étel tab, movement → Edzés tab, health → Test tab · habit
  chains · Rutin · Szakértők · timeline.
- **Étel** (new main tab, was a pushed room) — verdict + kcal budget bar + macro rings + score · today's meals by hour
  with `+` (moved up) · job cards · quality and blood-sugar tiles · goals · net energy · glucose curve · 23 factors
  (collapsed) · menu / list / search doors.
- **Napló** — verdict + the four check-ins with the open one's action · day averages · manual rows (water, caffeine,
  alcohol, supplements, sport) · journal · A heted · automatic rows · „Atlas a napról" on past days.
- **Edzés** — figure hero + today's session and start · week · mezociklus · „A heted" dials · muscle load · own
  workout / own sport.
- **Test** — figure hero with three callouts (Alvás, Súly, Testadatok — the Digital Twin slot) · Egészségfigyelő · trend
  groups with sparklines (weight series already computed, now drawn).

Representative details in the Harmat look: Ma → score detail · Étel → quality score / factor page · Napló → check-in
detail · Edzés → today's session sheet · Test → weight. Data-entry flow: quick log (weight / water) in Harmat sheets.

## 7. Assets (≤ 1 USD)

fal.ai through the existing runner (`creative-lab/scripts/fal.mjs` on `spike/boop-atlas-ma`, ledger + cap), key from the
adforge `.env` (never printed). Trial 4–6 images → pick model → family: Edzés hero m/f, Test figure m/f, Étel bowl, Napló
still life, Ma dawn form. Subject lifted to transparent PNG locally (Vision foreground mask — free). Manifest and cost
log in `assets/`. Icons are native vector (own tab icons as `Path`s; SF Symbols rounded for the rest).

## 8. Build order

kit (tokens, surfaces, type, charts, motion) → shell (header, dock, day, look switch) → Ma (reference page) → Étel, Napló,
Edzés, Test → five details + entry flow → dark pass → assets → motion review + recordings → tests → docs
(concept, system, IA map, audit, self-critique, score).
