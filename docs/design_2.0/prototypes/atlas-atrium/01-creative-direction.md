# ATLAS · Atrium — creative direction and build decisions

Working document of the design experiment (issue `mezo-r36n9.428`, branch `spike/atlas-atrium`, baseline
`origin/main ebdd02570`). It is the single brief every page is built from. Owner answers (2026-12-13): image budget
1 USD; likes all four of glass / colour world / space and plants / fine details; **glass only on the protagonists**.

## 1. The reference, read

A sunlit atrium (arches, pale stone, a round pool, olive trees) seen out of focus; in front of it a phone on a marble
plinth, held by a champagne ring, with thick clear glass slabs floating around it. Each slab is one instrument: weather,
clock, calendar, chart + ring gauge, checklist, player, search pill with a mic.

Why it works: (1) one calm **place** instead of a list; (2) the sharp things are few and precise — instruments with
thin numerals; (3) one accent (sage) on a neutral ivory/stone ground, gold only as hairline; (4) depth from real
material — bevelled glass, soft contact shadows — not from colour; (5) round and arched geometry everywhere
(arch, pool, clock, gauge, pebble, ring).

## 2. Concept

**"A sunlit room for your data."** ATLAS is one room; the five main pages are five views of it. The day's essential
instruments float on real glass in front of the room's arched window; everything else rests below on a quiet stone
floor with hairlines and open type. Calm space + precise instruments — an observatory in daylight, not a spa.

Signature (recognisable with the logo covered):
1. **The arch** — the hero window, the half-dial gauges, the arcade charts, the selected-day marker.
2. **Thick glass instruments** — real Liquid Glass (`glassEffect`), bevel rim + sage thickness + contact shadow;
   at most 3 per page, plus the navigation. Nothing below the hero is glass.
3. **The champagne orbit** — a thin gold arc around the arch; on Ma the sun travels on it with the time of day.
4. **One accent, mineral data palette** — sage; data hues are muted pigments (clay, sand, jade, dusk, stone).
5. **Two voices in type** — Outfit Light numerals for measurements; a serif line whenever *Atlas* speaks.

## 3. Tokens

| Token | Light | Dark ("night atrium", not an inversion) |
|---|---|---|
| wall (behind the hero) | `#F4EFE6` | `#101513` |
| floor (content panel) | `#FBF8F2` | `#161C19` |
| plate (quiet card fill) | `#FFFFFF` 72 % | `#1F2622` |
| ink / ink2 / ink3 | `#1F2A24` / `#4D5A52` / `#66716A` | `#F2EEE4` / 70 % / 48 % |
| hairline | ink 10 % | ivory 11 % |
| sage / sageDeep / sageSoft | `#6F8466` / `#4C6247` / `#D3DBCA` | `#9DB38F` / `#B7CBAA` / `#2B372C` |
| gold / goldDeep | `#C2A56B` / `#8A6F3B` | `#D9BE86` / `#E3CB98` |
| jade (water, fat, sleep-light) | `#5F9488` | `#8FC0B3` |
| dusk (sleep) | `#6F8CA0` | `#9DB8CB` |
| sand (carbs, energy) | `#C9A24F` | `#DDBB72` |
| clay (load, protein, warning) | `#B9674A` | `#D98C6F` |
| stone (neutral data) | `#9A9C93` | `#8C9189` |

Semantic mapping of the existing hues: Terhelés → clay, Regeneráció → sage, Alvás → dusk, Kaja → sage/olive,
protein → clay, carbs → sand, fat → jade, better → sageDeep, worse → clay. Colour never carries a state alone.

Type: numerals Outfit Light (64 / 44 / 30 / 22, tabular), wordmark Outfit Medium 12 tracked +4, page title Outfit
Light 34, UI text SF (Dynamic Type), small labels caption2 semibold uppercase tracked +1.2, Atlas's voice
`.serif` (New York) title3 / body. Spacing 4-pt grid: 4 8 12 16 20 28 40. Radius: slab 28, plate 22, chip = capsule,
arch = half-width top / 28 bottom. Touch targets ≥ 44 pt.

Motion: micro `.snappy(0.14)`; component `.smooth(0.26)`; navigation / bar morph
`.spring(response 0.42, dampingFraction 0.86)` (interruptible); page change `.smooth(0.30)`; reveal stagger 40 ms;
numbers `contentTransition(.numericText)`. Reduce Motion: cross-fades only, the sun does not travel, no parallax.
Nothing animates while the page scrolls except GPU-only `visualEffect` transforms.

## 4. Architecture of the build

- Lives **inside the real app**, new folder `ios/Boop/Atrium/**` (kit in `Atrium/Kit`, app target, internal access).
  Switch: `AtriumLook.isOn` (UserDefaults `atrium`, default ON on this branch; `-atrium NO` = the baseline look).
  `ShellView` picks `AtriumShell` or `VilagosShell`.
- `AtriumShell` re-implements `VilagosShell`'s routing with five tabs (`ATab`: ma, etel, naplo, edzes, test).
  It is a real `TabView` with the system bar hidden (pages keep `onAppear` refresh semantics and state), per-tab
  `NavigationStack(path:)`, `MorningTriggers` kept on the shell, the old `ShellPage` cases reused. A fuel room request
  selects the Étel tab instead of pushing Kaja.
- **Shell-level, persistent:** the atrium backdrop (`AtriumScene`, procedural SwiftUI vector, static +
  `drawingGroup`), the shared header (`AtriumHeader`) and the bottom bar (`AtriumBar`). Pages are transparent scroll
  content: a hero zone with the glass instruments, then the opaque floor panel. Switching tabs changes the scene's
  variant and the title in place — the room stays.
- Scroll: each page root reports its offset to a shared `@Observable AtriumChrome` (read only by leaf views):
  header compact/expanded and bar collapsed/expanded are discrete states with thresholds + direction.
- Shared selected day: `AtriumChrome.day` at shell level; each page maps it to what it can really show (never
  invented data; pages with no past data say so and offer the Napló day).
- Existing deeper pages keep their implementation. For coherence the VK core tokens get an Atrium answer
  (ground, inks, track, hairline, hues) when the look is on — one switch in `VKTokens.swift`.
- Page hosts are **forks of the existing glue** (same stores, flags, tasks, builders) with a new composition:
  Ma ← `MaPage`; Étel ← `KajaRoot` (parity with the live Kaja incl. search door modes Receptek / Kamra / Szokásos);
  Napló ← `NaploPage`; Edzés ← `EdzesRoom` stays the host, a new face next to `EdzesFulView` via an environment
  switch; Test ← `TestTab` / `TestState`.
- Art: native vector scenes first (also the fallback). fal.ai images are a drop-in upgrade for the arch windows and
  the figure, cap 1 USD, ledger in `creative-lab/manifest`.

## 5. Navigation

Bottom row, three glass objects: **[Ma Étel Napló Edzés Test] dock · Atlas orb · "+"**.
Scroll down: the dock shrinks leftwards into the active tab's icon; the orb grows into the long
**„Kérdezd Atlastól"** field with the mic; "+" stays. Scroll up, or a tap on the icon, restores the dock.
Tap on the orb / field opens the chat (existing `BoopTabView`); "+" opens the existing capture panel.
Pushed pages hide the bar (as today). Custom thin-stroke tab glyphs drawn as `Path`s.

Header (all five pages, one component): ATLAS wordmark · page name · date chip (opens the shared calendar) ·
account button; the shared week strip under it with page-specific marks. Compact on scroll: one glass row
"ATLAS · page · date".

## 6. The five pages (glance → explore → deep)

| Page | Its question | Hero instrument (glass) | Floor |
|---|---|---|---|
| Ma | What do I need to know today? | day orbit with the sun + the three scores as arch dials; Atlas's sentence; one next step | the day's path (food · movement · health), habits, routine, experts, timeline |
| Étel | How do I eat and how does it fit my life? | energy arch (eaten / budget / burned) + macro arcade; score | meals timeline with capture, quality + glucose, goals, search doors (Receptek · Kamra · Szokásos), menu + list |
| Napló | How am I and what happened? | the four moments of the day as a ring of four + mood | day averages, manual logs, journal, automatic rows, A heted |
| Edzés | What do I train, how do I perform, how do I grow? | today's session slab with start; week strip of sessions | block card, free workouts, the week (cardio · muscle · sport), muscle load figure |
| Test | What do my body's data and trends say? | sleep · weight · body data trio; health monitor dial | composition, heart and breath, fitness and temperature groups, figure (male / female / neutral) |
