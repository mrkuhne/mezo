# ATLAS Rosé — creative direction and build brief

> Design experiment `mezo-r36n9.429`, branch `spike/atlas-rose`, baseline `origin/main` `ebdd02570`.
> One of four parallel experiments; never merged to main. Reference: [`referencia/ref-1.png`](referencia/ref-1.png).
> This file is the single creative direction every page follows. The kit is `ios/BoopKit/Sources/BoopDesign/Rose/`.

## 1. The concept: *gyöngyház és réz* (pearl and copper)

**Reading of the reference.** Three frosted-glass phones on a blush ground. What makes it work is not the pink:

1. **One material** — pearl glass: translucent panes with a bright top rim, floating over a soft warm wash.
2. **One metal** — copper, used sparingly: a line-drawn emblem, round medallions that hold icons, a coin-like avatar.
3. **One list pattern** — full-capsule rows: medallion left, name and one line, a round control right.
4. **Light as a material** — a diagonal reflection crossing the glass.
5. **One cool counterweight** — a deep teal tile against all the warmth.
6. **Air** — few elements per screen, large radii, calm type.

**ATLAS's own identity built from it** (recognisable with the logo covered):

- **The medallion (érme).** Every icon that matters sits on a small struck coin; every key number is a *gauge
  medallion* — a value struck on a pearl coin with a copper-rimmed arc and a bright bead. Coins are the app's jewellery.
- **The meridian mark.** Atlas = a small tilted globe of meridians in copper line (`RZEmblem`), not the reference's rhombus.
- **The dawn ground.** A still blush wash with a cool silver corner; each page tints it like a different hour of the
  same morning (`RZTone`: Ma rose-copper · Étel apricot · Napló lilac · Edzés ember · Test silver-teal).
- **The light arc.** One diagonal sheen, only on the page's hero pane.
- **Dark = the same room at night**: warm umber, smoked glass with a copper edge, brighter copper — not an inversion.

**Restraint rules.** Copper is an accent (rims, medallions, the one primary action, the selected state) — never a
large fill behind text. One hero pane and one copper primary button per page. Never a pane inside a pane: grouping
inside a pane uses a quiet well (`.rzWell`). Glass on content is *painted* (no blur); real material only on the dock
and the compact bar. No decorative animation loops.

## 2. Tokens (see `RZTokens.swift`)

| Group | Tokens |
|---|---|
| Ground | `RZ.groundTop/Mid/Low`, `RZ.cool`, `RZTone.bloom` |
| Ink | `RZ.ink` (#2E211D / ivory), `RZ.ink2`, `RZ.ink3` (AA on blush), `RZ.onMetal` |
| Copper | `RZ.copper`, `RZ.copperText` (text-grade), `RZ.copperLight`, `RZ.copperShade`, `RZ.metal`, `RZ.metalLine` |
| Counter-accent | `RZ.teal`, `RZ.tealSoft` |
| Glass | `RZ.glassTop/Low/Rim/Edge/Shadow`, `RZ.well`, `RZ.hairline` |
| Meaning | `RZ.good`, `RZ.watch`, `RZ.alert`; measured hues stay `VK.terheles / regen / alvas`, macros `VK.protein / carbs / fat` |
| Shape | `RZ.Radius.tile 18 · pane 28 · hero 36`, capsule for rows and buttons |
| Space | 4-pt grid `RZ.Space.xs…xxl`, page margin 18, dock room 132 |
| Type | `RZType.page 34 · hero 26 · title 20` (Outfit), `rowTitle`, body = system; numbers `RZType.number(size)`; labels `.rzLabel()` |
| Motion | `RZMotion.micro 0.16 s · component 0.28 s · nav 0.38 s · gauge 0.9 s`, stagger 0.05 s; all springs |

## 3. Components

`RZPage` (scaffold: ground + shared header in the scroll + compact bar + dock folding) · `RZHeaderSpec` ·
`RZWeekStrip` / `RZWeekDay` · `RZSectionHead` · `.rzPane()` · `.rzHeroPane()` · `.rzWell()` · `RZPillRow` ·
`RZPillButton` (primary / secondary / quiet) · `RZCircleButton` · `RZChip` · `RZTag` · `RZValue` · `RZMedal` ·
`RZGaugeMedal` · `RZMeter` · `RZDisclosure` · `RZLinkButton` · `RZEmblem` · `RZDock` · `.rzEnter(i)` ·
`.rzAnimation(_:value:)` · `RZPress`.

## 4. Information architecture — five equal places

Each page has one job, one hero, and three depths: **glance** (hero + the one action), **explore** (the sections
under it, all visible without hidden swipes), **deep dive** (pushed pages and sheets, unchanged functions).

| Place | Its question | Hero (glance) | Explore | Deep dive |
|---|---|---|---|---|
| **Ma** | Mit kell ma tudnom? | Three gauge medallions (Terhelés · **Regeneráció** large · Alvás) + Atlas's message | A mai napod as three tiles (Étel · Mozgás · Egészség) · A heted / Heti tanulás · Szokások · Rutin · Szakértők · Idővonal | score pages, chat, tegnapi értékelés, Szokások, Rutin, Szakértők, A heted |
| **Étel** | Hogyan táplálkozom? | Day score medallion + kcal left + three macro meters | Rögzítés (six doors) · étkezések idővonala · Minőség / Vércukor · Makrók · Nettó energia · görbe · célok · tényezők (opens) · keresés · heti menü | score page, factor page, meal detail, recipe, pantry, composer, goals |
| **Napló** | Hogy vagyok, mi történt velem? | The day's four check-ins as four coins + „Most kitöltöm" | A napod átlaga (2×2 tiles) · Kézi rögzítés (pearl rows) · Bejegyzések · A heted · Automatikus | check-in, catch-up, evening close, quick-log sheets, A heted |
| **Edzés** | Mit edzek, hogy haladok? | Today's workout poster + „Indítás" | Mezociklus · Szabad edzések (two tiles) · heti terhelés (two gauge medallions + sport) · Izmok terhelése | briefing + player, result, other day, mesocycles, own workouts, sport |
| **Test** | Mit mond a testem? | Egészségfigyelő verdict medallion | Alvás (wide) · Súly + Testadatok (two tiles) · three metric groups as rows that open into their chart | Alvás, Súly, Testadatok, quick logs, Health connect |

### What moved (before → after)

| Function | Before | After |
|---|---|---|
| Étel (Kaja) | a room pushed from Ma | its own place in the dock; Ma keeps a summary tile that opens it |
| „A mai napod" on Ma | a three-page carousel (two pages hidden) | three tiles, all visible |
| „A napod átlaga" on Napló | a four-page carousel | a 2×2 grid, all visible |
| Free workout cards on Edzés | a two-page carousel | two tiles side by side |
| Weekly load on Edzés | a three-page carousel | two gauge medallions + a sport pane |
| Test's big carousel (Alvás · Súly · Testadatok) | three 450-pt pages, two hidden | one wide pane + two tiles |
| Test's three metric carousels | 8 cards on 3 swipes | 8 rows in 3 groups, each opens its chart in place |
| Day picking on Ma | calendar only | calendar + the shared week strip |
| Meal capture doors | only in the „+" panel | also on the Étel page |
| Minőségi tényezők on Étel | 24 rows always open | an opening section with a summary |
| Chat entry | a bar above the tab bar | the Atlas medallion in the dock; the long field when folded |

## 5. Rules for every page build

1. **Re-compose in place.** Keep every store, model, action, sheet, cover, navigation destination, zoom id, DEBUG
   flag and visibility rule. Change view bodies and layout only. No business logic is copied or re-derived.
2. **No function is lost.** Every block, value, unit, button, state (loading, empty, offline, failed, past day) of
   the baseline page stays reachable. A parity table (before → after) is part of the hand-back.
3. Root = `RZPage`. The old per-page header and hero panel are replaced by the shared header.
4. Sections are open compositions: `RZSectionHead` on the ground, then panes, tiles or pearl rows.
5. Hungarian texts stay; the companion's visible name is **Atlas** (Atlastól, Atlasszal, Atlast). Never emoji.
6. Every new control: VoiceOver label, ≥ 44 pt target; layouts survive the largest Dynamic Type (stack instead of
   side-by-side at accessibility sizes); Reduce Motion and Reduce Transparency are honoured by the kit.
7. The shared day: read `AtlasDay` from the environment, adopt `picked` on appear when the page's rules allow that
   day, and write it when the page's day changes.
8. Intelligence slots are reserved, not invented: see `02-intelligencia-helyek.md`.
