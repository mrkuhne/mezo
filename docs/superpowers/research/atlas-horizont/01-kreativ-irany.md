# ATLAS · Horizont — creative direction, system and build plan (canon; READ FIRST after a compaction)

Ticket `mezo-r36n9.440` · branch `spike/atlas-horizont` (worktree `youthful-swirles-66de3d`) · baseline `ebdd02570`
(origin/main) · own simulator `Atlas · Horizont` `11618ECE-8DE0-4096-BCBC-9B0DCECA1420` · build
`scratchpad/build/b.sh <tag>` (xcodebuild, derived data `ios/build/app`) · launch `io.mrkuhne.boop -preview shell
-appearance light|dark`. Brief verbatim: `00-megbizas.md`; reference `kepek/referencia.webp`; audits `audit/01–05`.
Owner answers: image generation max **1.00 USD**; theme **„Minél hűbben a képhez”** (sci-fi cities, planets,
spaceship mood; no level/XP/badges without real data — no invented metric). Hard limits: no merge to main, no
release, no phone install, no prod write, no backend/API change, Intelligence only as flagged + marked preview mock.

## 1. Reading the reference

| Axis | What it does | What Atlas takes |
|---|---|---|
| Composition | bento mosaic; tall painted hero beside dense instrument tiles; light and dark tiles side by side | each page = one painted **horizon** hero + a bento of *day* (reading) and *night* (instrument) panels |
| Hierarchy | one headline per board, one word burning in orange; numbers large, labels tiny caps | `HZHeadline` (condensed heavy caps, last word amber); one hero number per panel |
| Colour | lavender-white ground, deep navy panels, violet → pink → amber energy, 4 series hues (violet/amber/blue/green) | `HZ.arc` only for progress / primary action / active tab / the headline word; series hues = data meaning |
| Type | tracked caps labels, bold condensed headlines, plain tabular numbers | `HZLabel`, `HZFont.display`, `HZNumber` (all on text styles → Dynamic Type) |
| Shape | 16–20 pt radius tiles, pills, circles, hex badges, orbits | panel 24, inner 16, pill; orbit = Atlas mark; hex = a real record only |
| Graphics | painted other-world landscapes (crystal city, glass dome tree, planets) as heroes and as vignettes on quote cards | one painted world per main page + small vignettes on observation cards + empty states |
| Interaction | play button in gradient circle, prompt pill with arrow, chip filters, checklist ticks | `HZPromptPill` → Atlas chat, `HZPlayButton`, `HZChips`, `HZCheck` |
| Character | aspirational, cinematic, calm mission control | **„küldetésirányító az életedhez”** |

Not taken: the avatar's level, XP and invented scores (no data behind them); generic SaaS sidebar; the busy
three-column density (a phone gets one column with a 2-up row at most).

## 2. Concept — Horizont

Atlas is mission control for a life lived across five worlds. Every main page is a world painted at its horizon, with
the instruments in front of it: **Ma = Kristályváros** (dawn crystal city, the hub), **Étel = Kertkupola** (biodome
garden), **Napló = Csillagvizsgáló** (observatory by a still lake, ringed planet), **Edzés = Gerinc** (ridge at
sunrise, a launch tower), **Test = Köd** (nebula, a translucent body). The world hue tints only small accents.

Grammar (the rules every screen keeps):
1. Two surfaces. **Day panel** for reading/lists/inputs; **night panel** for the one instrument of a section (gauges,
   charts, timers). A night panel forces the dark scheme on its content (`.hzPanel(.night)`), so tokens and embedded
   old views resolve dark there by themselves.
2. One energy: the arc gradient. Never decoration.
3. Paintings live only at the horizon: page hero, insight vignettes, empty states. Never under a number or a chart.
4. Every screen answers the brief's four questions top-down: headline (what matters) → instrument (what it means) →
   next action → details (Explore / Deep Dive behind „Mind ›” and taps).
5. Cards are a tool: lists sit open on the ground under a caps head where possible; panels group one idea.

## 3. Design system (code: `ios/BoopKit/Sources/BoopDesign/Horizont/`)

- **Tokens** `HZTokens.swift`: `HZ.ground/panel/well/night/ink/ink2/ink3/hairline/track`, series `violet rose amber
  blue green coral` (+ `*Text` AA shades), `HZ.arc`; `HZWorld.ma/etel/naplo/edzes/test`; `HZSpace` (4/8/12/16/24/32,
  page 16, gap 12, dock clearance 120); `HZRadius` (24/16/12); `HZMotion` (micro ≈150 ms, component ≈250 ms,
  navigation ≈350 ms springs, reveal 0.45 s smooth, number roll, `stagger(i)` capped 0.27 s, `or(_, reduce:)`);
  `HZFont` (display/pageTitle/title condensed heavy, label caps tracked, numbers tabular); `HZLabel`, `HZNumber`,
  `HZHeadline`; `HZLook.isOn` (`-atlasLook horizont|eredeti`, default horizont on this branch).
- **Surfaces** `HZSurfaces.swift`: `.hzPanel(.day|.night|.well|.bare)`, `HZSectionHead`, `HZWorldHero` (painting +
  veil + parallax, drawn-sky fallback `HZDrawnSky`), `HZInsightCard` (quote mark + vignette), `HZHexSeal`.
- Charts `HZCharts.swift`, controls `HZControls.swift`, glyphs `HZGlyphs.swift`, chrome `HZChrome.swift` (header,
  week strip, page scroll, dock), states `HZStates.swift` — see the files.
- **Old sub-pages inherit the palette**: the VK tokens (`VKTokens.swift`) answer Horizont values when `HZLook.isOn`
  (ground, ink, hairline, track), so rooms, sheets and covers that are not redesigned still read as Atlas.

## 4. Information architecture (five tabs) — see `02-ia-terkep.md` for the before → after map

| Page | Primary question | Glance | Explore | Deep dive (existing pages) |
|---|---|---|---|---|
| Ma | Mit kell ma tudnom? | headline from the brief + the three states (Terhelés/Regeneráció/Alvás) | day timeline, habits, routine, food summary → Étel, observations | score pages, rooms, A heted, Rutin, Szakértők |
| Étel | Hogyan táplálkozom? | kcal ring + macros + score | meals timeline, goals, net energy, factors, week | Kaja sub-pages, meal/recipe/pantry, composer |
| Napló | Hogyan vagyok? | the day's four (check-in) + mood | rows, averages carousel, journal, catch-up | day detail, A heted, check-in / este covers |
| Edzés | Mit edzek, hogyan fejlődöm? | today's session + start | week marks, loads (Kardió/Izom), muscles, mesocycle, sport | player, builder, year plan, sport log |
| Test | Mit mond a testem? | body hero + status | sleep, weight, metric groups with bands | Alvás/Súly rooms, Testadatok |

Étel moves from a room pushed from Ma to its own tab; Ma keeps a food summary that switches to the Étel tab.

## 5. Implementation seams (from the audits)

- Shell: `ShellView.swift:137` → `HZLook.isOn ? HorizontShell() : VilagosShell()`. `HorizontShell` copies
  `VilagosShell`'s routing (`ShellPage`, `shellPlace`, per-tab `paths`, `openScreen`, previews) with tab enum
  `HZTab { ma, etel, naplo, edzes, test }` and the custom `HZDock`; tabs stay mounted once visited (the Edzés player
  lives there). Ma's own pushes bypass `paths`: the dock hides on `paths` only, Ma's own push covers it anyway.
- Ma: new `HZMaPage` on the same env stores + pure builders (`maSections`, `dailyScores`, `dayTimeline`, `maiCopy`);
  the private actions of `MaPage` are lifted to internal where the Horizont file needs them (no logic copied).
- Étel: `KajaRoot` stays the host; `KajaRoot.page` (KajaPage.swift:216-236) builds `HZKajaPage` (same init) when
  Horizont is on; the tab hosts `KajaRoot(onClose: nil)`.
- Napló: `NaploPage` stays the host; private state/funcs → internal; `HZ` body in an extension file.
- Edzés: `EdzesRoom.swift:506` builds `HZEdzesView(model:actions:)` instead of `EdzesFulView` when Horizont is on.
- Test: `TestTab` builds `HZTestPage(state:…)` instead of `TestPage` (keep the `testadatok` param).
- Shared day: `HZDayStore` (shell env) — each page writes it on its own pick and adopts it on appear.

## 6. Build plan

1 audit ✓ · 2 kit · 3 shell + dock + header · 4 Ma · 5 Étel · 6 Napló · 7 Edzés · 8 Test · 9 details + data-entry
flow (text meal capture restyle) · 10 assets (fal.ai ≤ 1 USD: 5 worlds + 2 figures + ~6 vignettes, sample first) ·
11 motion pass · 12 screenshots/recordings · 13 docs (IA map, audit table, asset manifest, self-critique + score).

## 7. Implementation notes (append while building)

- Night panels use `.environment(\.colorScheme, .dark)`; never hard-code white text in components.
- **Owner rule 2026-12-13 — the header is one short row:** „A headed legyen nagyon rövid egy sor kb app név naptár ikon és beállítások és egybol jöjjön alatta a tartalom vagy nap választó.” No page name, no date/subtitle line, not even on scroll; the page name and date live only in the VoiceOver label. Sent to every other ATLAS experiment session the same day.
