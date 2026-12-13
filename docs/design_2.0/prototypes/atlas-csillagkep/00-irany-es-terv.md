# ATLAS — „Csillagkép" (Constellation): creative direction + build plan

Issue `mezo-r36n9.436` · branch `spike/atlas-csillagkep` · baseline `origin/main ebdd02570` · fal.ai cap **1.00 USD**
(owner, 2026-12-13). One of seven parallel look experiments; never merged, never released.
Recon inventories (function source of truth): `audit/01…04-*.md`.

## 1. The reference, read

Dark cosmic productivity dashboard: near-black navy space, one holographic network globe as hero, cyan↔violet light,
glass panels with luminous hairlines, a row of stat tiles with micro charts, donut + weekday bars, an assistant band,
a five-icon bar with a glowing home orb.

- **Works:** one luminous hero object anchors the page · a strict two-pole light palette on near-black makes data read
  as instruments · one hairline language unifies many panels · thin geometric numerals.
- **Does not work (and the brief forbids):** every tile has the same weight, glow on everything, panels in panels,
  decoration without meaning, cramped density.

## 2. The idea

Atlas carries the celestial sphere. A person's days are scattered points; they become a **figure** when somebody draws
the lines. So in this look:

- **A point of light = a measured value.** Brightness and glow are reserved for signal (now, selected, changed).
- **A line = a connection Atlas recognised** (score → its causes, a habit chain, a week, a discovery). No decorative lines.
- **The sphere = today.** An armillary globe with three orbits (Terhelés, Regeneráció, Alvás) — the reference's hero
  made functional. Each page has ONE hero instrument; everything else is quiet.
- **Night and day are two renderings of the same chart:** dark = the sky itself (light on deep navy), light = the
  printed star atlas (indigo ink on cool porcelain, glows become soft tinted shadows). Not an inversion.

Name of the kit: `CK` (Csillagkép Kit). Visible brand: **ATLAS**, assistant: **Atlas** („Kérdezd Atlastól").

## 3. Design system (tokens live in `BoopDesign/Csillag/CKTokens.swift`)

| Token group | Values |
|---|---|
| Ground | night `#04060E → #0A1022`; day `#F3F5FA → #E9EDF6` |
| Ink | night `#F2F5FF / #A9B4D6 / #6C789E`; day `#0E1433 / #4A557E / #8791B3`; hairline = ink @ 10–16 % |
| Light (brand, selection, Atlas) | one gradient only: cyan `#45D9FF` → violet `#8E6BFF` (day: `#0FA3D1` → `#5B3FE0`) |
| Data hues (flat, never mixed) | regeneráció mint · terhelés amber · alvás violet · étel gold · közérzet rose · macro: protein cyan / szénhidrát gold / zsír rose |
| Status | jó mint · figyelj amber · eltér rose · tanulom ink3 |
| Type | display + numerals: Outfit Light/Regular (tabular); text: system (Dynamic Type); label: 11 pt semibold, tracking 1.4, uppercase; wordmark: Outfit Medium, tracking 6 |
| Space | 4-pt grid: 4 · 8 · 12 · 16 · 20 (page margin) · 24 · 32 · 44 |
| Shape | 14 chip · 22 panel · 30 hero · capsule controls · 44 pt minimum hit area |
| Surface | 0 open sky (no card) · 1 panel (tinted fill + hairline + top highlight, **no live blur in scroll content**) · 2 lit panel (gradient hairline + one soft glow; at most one per screen region) · chrome (header, bar: material) |
| Motion | micro 140 ms ease-out · component spring (0.32, 0.86) · navigation spring (0.42, 0.88) · ambient sky drift 90 s · numbers roll (`numericText`) · Reduce Motion: cross-fades only, ambient off |

Data-viz family: `CKOrbit` (thin track, luminous arc, a star at the arc's end, optional target band), `CKSpark` (line +
end star + usual band, dotted gaps), `CKBars`, `CKTicks`, `CKPath` (nodes joined by a line — week strip, habit chain,
timeline, workout). Icons: five drawn constellation glyphs for the tabs + the Atlas star; SF Symbols (thin) for utilities.

## 4. Information architecture (five equal pages)

| Page | Its question | Glance | Explore | Deep (existing pages, kept) |
|---|---|---|---|---|
| **Ma** | Mit kell ma tudnom? | armillary hero with the 3 scores · Atlas' sentence for the day · problem banner · one next step | a mai nap három lencséje (Étel → Étel tab, Mozgás → Edzés tab, Egészség → Test tab) · Szokások · Rutin · Tanulás/A heted · Szakértők | score pages (re-skinned), chat, Rutin page/wizard, Szokások room, A heted, day review sheet, timeline |
| **Étel** | Hogyan táplálkozom? | day score orbit + energy (eaten / burned / net) · analysing jobs · next action (Rögzítés) | macros · quality + glucose · factors · goals · meal timeline · weekly menu + list | score page (re-skinned), factor pages, goals page, search, meal / recipe / pantry pages, composer; **re-homed from the orphaned Étel room:** Receptek, Kamra, Hét, allergén-profil, étrend + ritmus, kiegészítők, kímélő / kihagyás |
| **Napló** | Hogy vagyok, mi történt? | the day's four check-ins as a path · Atlas a napról | day averages · manual marks (víz, koffein, alkohol, kiegészítők, sport) · bejegyzés · automatic numbers | check-in / este covers, catch-up, journal sheet, A heted |
| **Edzés** | Mit edzek, hogy haladok? | today's session (start / continue / result) · week path | mezociklus · week load (kardió, izom, sport) · izmok terhelése · egyedi edzés / sport | briefing → player → ceremony, other day, movement page, mezo pages, builder, sport room, gym sheet |
| **Test** | Mit mondanak a testem adatai? | sleep + weight + daily base as three instruments · Egészségfigyelő verdict | trend groups (testösszetétel, szív és légzés, erőnlét) | Alvás room, Súly room, Testadatok, wizard, connect, metric detail (new presentation of the same series) |

Structural moves (before → after): Kaja page (pushed room from Ma) → **Étel main tab**; Étel-room tabs Receptek /
Kamra / Hét + its settings sheets (unreachable in the 4-tab shell) → doors on Étel; Ma's food slide stays as a summary
that jumps to the Étel tab; five local "selected day" states → one shared day (`CKDay`, future days stay local to Edzés).

## 5. Shell

- **Header (owner decision 2026-12-13, supersedes the first draft):** one pinned short row (`CKTopRow`) — `ATLAS`
  wordmark · „Ma” (only when another day is shown) · calendar (the shown date is its VoiceOver value) · settings (opens
  Fiók) — and directly under it the week strip with per-page marks (`CKHeader`). No page title and no date line, not
  even on scroll; the page name exists only as an invisible VoiceOver heading. On scroll the row stays and gains a
  ground-coloured scrim. The old per-page controls moved: Étel search into the hero, Edzés „Mi van a termemben” under
  Szabadon, Fiók into the gear.
- **Bar (`CKBar`), seven controls in two rows:** above — the Atlas entry („Kérdezd Atlastól" + mic) and `+`; below — the
  five tabs as a five-star constellation (active star lit, labelled). **Scrolling down** folds the tab row into the
  active tab's star on the left; the Atlas entry stretches into the long field; mic and `+` stay. Scroll up or a tap on
  the star restores it. One matched-geometry spring, interruptible. Hidden while a page is pushed.
- Pages keep their own `NavigationStack` (`ShellPage`), zoom ids and the shell's sheet/cover sequencing unchanged.

## 6. How it is built (parity by construction)

New faces bind to the **existing** state, stores and actions; no logic is copied.

| Piece | Where | Binding |
|---|---|---|
| Kit | `ios/BoopKit/Sources/BoopDesign/Csillag/` | tokens, sky, surfaces, type, data-viz, header, bar, glyphs |
| Shell | `ios/Boop/Csillag/CKShell.swift` | replaces `VilagosShell()` in `ShellView` when the look is on |
| Ma | `Csillag/Ma/` | `MaPage` gets a look branch that hands its own state to the new face |
| Étel | `Csillag/Etel/` | `KajaRoot` as a tab root, new face over `KVModel` |
| Napló | `Csillag/Naplo/` | look branch in `NaploPage` |
| Edzés | `Csillag/Edzes/` | `EdzesRoom` face switch → new view over `EdzesFulModel` / `EdzesFulActions` |
| Test | `Csillag/Test/` | new `TestPage`-compatible view from `TestTab` |

Look switch: `@AppStorage("atlas.look")` = `csillag` (launch argument `-atlas.look csillag`); default stays the
shipped look. Run: `-preview shell -atlas.look csillag -boop.appearance dark|light`.

## 7. Order of work

1. Kit (tokens, sky, surfaces, orbit, spark, header, bar, glyphs) · 2. Shell + look switch + shared day ·
3. Ma · 4. Étel · 5. Napló · 6. Edzés · 7. Test · 8. five detail pages + data-entry flow + `+` panel ·
9. motion pass · 10. assets (fal.ai ≤ 1 USD) · 11. light-mode pass · 12. verification (screens, video, parity walk,
tests) · 13. docs (system, motion, assets, audit, critique, score).
