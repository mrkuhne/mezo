# Atlas — „Gleccser”: creative direction (working document)

> Independent design experiment, issue `mezo-r36n9.430`, branch `spike/atlas-gleccser`, baseline `origin/main ebdd02570`.
> One of seven parallel experiments on the owner's master prompt (2026-12-13); each has its own reference.
> Never merged to main, never released. Image budget: **0.50 USD** (owner, 2026-12-13, verbatim „legfeljebb 0.5 dollár”).

## 1. The reference and what makes it work

The reference is a four-screen dental-app board (splash, home, treatment detail, booking):

| Aspect | What the reference does | Why it works |
|---|---|---|
| Colour | One hue (ice blue → azure), many depths; cyan only for the selected / primary thing | Hierarchy comes from depth and saturation, not from many colours |
| Surfaces | Frosted panels with a bright 1 px edge, large radii (24–28), panel inside panel | Translucency reads as layering: what is higher is brighter and more solid |
| Focus | One glossy porcelain object per screen (the tooth) with an orbit ring and sparkles | An emotional anchor; the screen is recognisable from the object alone |
| Controls | Pill CTA with arrow, chip selectors (date, time), 4-up glass icon tiles | Selected = filled; everything tappable has the same pill / rounded-square geometry |
| Type | Geometric sans, medium weights, small quiet labels, two-tone wordmark | Calm, clinical trust |
| Mood | Clean, fresh, light, trustworthy | "Hygienic" clarity |

What must NOT be copied: the tooth, the wordmark split, the everything-is-a-glass-card density (the master prompt
bans excessive glassmorphism, random gradients, meaningless glow, all-identical cards).

## 2. The concept: Gleccser — „tiszta mélység” (clear depth)

A glacier is layered ice: light passes through it, and its layers record time. That is Atlas: it sees through the
data and keeps the layers of a life.

- **Depth = information depth.** Glance layer: open canvas, no card, one instrument. Explore layer: frosted panes.
  Deep-dive layer: pushed pages and sheets (deeper = more solid).
- **Glass has a job.** Only things that float above content (navigation, controls, the header when scrolled, sheets)
  and Explore panes are glass. The Glance layer is drawn directly on the atmosphere.
- **One hue, with warmth only as a signal.** Ice blue family; a single warm accent (amber) marks attention /
  out-of-range. Semantic green for done.
- **One sculptural object per main page** (the porcelain "főtárgy"), top right of the header, small, calm:
  Ma = globe (Atlas), Étel = pear, Napló = feather, Edzés = kettlebell, Test = torso (male / female by
  `TestadatokStore.profile?.sex`, nil → neutral/male). Opaque glossy white-blue porcelain so it cuts out cleanly and
  works on light and dark.
- **Own data-viz motif: the ice core (fúrómag).** The week strip is a banded core — each day a band whose fill shows
  that page's mark (Ma: day fullness, Étel: logged meals, Napló: check-ins, Edzés: done/planned, Test: weigh-in).
  Gauges are "lenses": thin ring + inner frosted disc + number.
- **Light and dark are two places, not an inversion.** Light = on the ice in daylight (pale ground, white frost,
  deep-blue ink). Dark = under the ice at night (abyss blue ground, glass lit from above, pale-ice ink).

## 3. Design system (kit `ios/BoopKit/Sources/BoopDesign/Gleccser/`, prefix `GL`)

- Tokens: `GL` colours (ground, atmosphere stops, frost fills, ink 1–3, azure primary, cyan select, amber signal,
  green done, hairline), type (`GLType`: rounded geometric — SF Pro Rounded for numbers/titles, SF Pro text for
  body, small caps labels), spacing 4-pt scale, radii (12 chip · 20 tile · 28 pane · capsule), elevation (3 levels),
  motion (`GLMotion`: micro 0.14 s, component 0.24 s spring, navigation 0.34 s spring; reduce-motion → fades).
- Surfaces: `GLAtmosphere` (page ground with soft light blooms, static, cheap), `GLPane` (frosted Explore pane),
  `GLTile`, `GLChip`, `GLPill` (primary/secondary/quiet), `GLLens` (gauge), `GLCore` (week core), `GLSection`
  (bare section head), `GLRow`, `GLSkeleton`, `GLEmpty`, `GLProblem`, `GLSheet` style, `GLSparkline`, `GLBars`.
- Native iOS 26 Liquid Glass (`glassEffect`, `GlassEffectContainer`) for the floating layer; material fallbacks.
- Header `GLHeader`: ATLAS wordmark (always visible) · page name · date line · calendar button · page controls ·
  the porcelain object · `GLCore` week strip. Collapses on scroll to a compact glass bar (wordmark + page + date).
- Shared selected day: one `GLDay` observable in the shell environment; pages that support past days follow it.

## 4. Information architecture (five equal tabs)

Ma · Étel · Napló · Edzés · Test + Atlas AI entry + global „+”. Native `TabView` keeps the existing scroll
behaviour (tabs fold into the active tab's icon, the AI accessory becomes the long „Kérdezd Atlastól” field,
mic and „+” stay). Étel = today's Kaja page promoted to a tab root. Ma keeps a short nutrition summary that links
to the Étel tab. Every not-redesigned sub-page keeps working from the old implementation.

## 5. Implementation approach (view-layer swap, no logic duplicated)

- Switch `GleccserLook.enabled` (default ON on this branch; `-look eredeti` shows the old app for comparison).
- New shell `GleccserShell` (copy of `VilagosShell` routing + fifth tab + shared day + new accessory).
- Ma: new `GLMaPage` with the same init as `MaPage(onScore:onTab:onRoom:onChat:onHeti:onHeted:)`, sections from
  the pure `maSections()` builder; the brief stays loaded by the shell's `MorningTriggers`.
- Napló: new `GLNaploPage(onTab:onHeted:)` on the same `RitmusEnvironment` + builders (`DayFour.build`, …).
- Edzés: only the `EdzesFulView(model:actions:)` call in `EdzesRoom.vilagosFace` is swapped for `GLEdzesView` with
  the same `EdzesFulModel` + `EdzesFulActions` (covers, player, outbox stay in `EdzesRoom`).
- Test: `TestTab` keeps reading the data; the pure `TestPage(state:…)` is swapped for `GLTestPage` (same params).
- Étel: `KajaRoot` + `KajaViewModel` reused; new `GLEtelPage` as tab root (details: audit 02).
- Detail pages in the new look: score detail (Ma), meal / day detail (Étel), check-in flow (Napló, the data-entry
  flow), workout briefing or Mezociklus card (Edzés), Alvás (Test) — decided per audit.
- Intelligence program (`feat/atlas-intelligence`) is read only; slots for its content sit behind a flag with
  clearly marked mock data in previews only.

## 6. Audits

`audit/00-keret.md` (shell, kit, tooling), `01-ma.md`, `02-etel.md`, `03-naplo.md`, `04-edzes.md`, `05-test.md`.
