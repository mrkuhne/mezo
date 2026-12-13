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

`RZPage` (scaffold: ground + the one-line header held at the top + dock folding) · `RZHeaderSpec` · `RZHeader` ·
`RZCalendarButton` (a small calendar page with the chosen day's number) ·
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

## 6. Kit quick reference (read the sources in `ios/BoopKit/Sources/BoopDesign/Rose/` for the exact signatures)

```swift
// Page scaffold — the root of every main page. Content is laid out in a VStack(alignment: .leading, spacing: 24)
// with 18 pt page margins and room for the dock; do NOT add your own ScrollView, ground or bottom padding.
RZPage(tone: .naplo, header: RZHeaderSpec(title: "Napló", dateLine: AtlasWeek.dateLine(day), isToday: isToday,
                                           onCalendar: { calendarOpen = true }, onToday: { pick(nil) }, onAccount: openAccount),
       week: RZWeekStrip(days: AtlasWeek.days(weekOf: anchor, selected: day, latest: Date(), mark: { d in .dot }),
                         accent: RZTone.naplo.accent, onPick: { id in … }, onShift: { dir in … }),
       refresh: { await reload() }) {
    hero            // one pane with .rzHeroPane()
    section blocks  // RZSectionHead("Cím") then panes / tiles / pearl rows
}
// The header is ONE short line (owner 2026-12-13): ATLAS · [„Ma" pill on another day] · calendar · settings. The title
// and date line are spoken by VoiceOver, never drawn; a page's own extra control goes into its content, not the header.
// A ScrollViewReader may wrap RZPage (proxy.scrollTo works) — keep the page's DEBUG scroll flags that way.

RZSectionHead("A napod átlaga", eyebrow: "MA") { RZLinkButton("Mind") { … } }
view.rzPane()                    // pearl glass pane, radius 28, padding 18 (padding:, radius:, lift: .flat/.raised/.floating, tint:)
view.rzHeroPane()                // the page's ONE hero pane (radius 36, light arc)
view.rzWell()                    // quiet inset group INSIDE a pane (never a pane in a pane)
RZPillRow(symbol: "drop", medal: .pearl, title: "Víz", detail: "1,2 l", action: { … }) { RZValue("1,2", unit: "l") }
RZPillButton("Indítás", symbol: "play.fill", style: .primary /* .secondary .quiet */, fill: true) { … }   // ONE primary per page
RZCircleButton("plus", label: "Hozzáadás") { … }      // 44 pt round control; metal: true = copper
RZChip("Hét", on: selected) { … }
RZMedal("fork.knife", size: 40, style: .copper /* .pearl .teal .hue(color) */)
RZGaugeMedal(value: 0.72 /* nil = no data */, text: "72", unit: "pont", hue: VK.regen, hue2: VK.regen2, band: nil, size: 104)
RZMeter(value: 0.6, hue: VK.protein)                  // thin progress line
RZValue("82,4", unit: "kg") · RZTag("új", color: RZ.copperText)
RZDisclosure("Minőségi tényezők", summary: "9 pozitív, 3 negatív", open: $open) { rows }   // progressive disclosure
Text("ALVÁS").rzLabel(RZTone.test.accent)             // small-caps label
view.rzAnimation(RZMotion.component, value: x)        // Reduce-Motion-aware animation
view.rzEnter(index)                                   // staggered first appearance (sections only, not rows)
```

Colours: `RZ.ink / ink2 / ink3` text, `RZ.copperText` accent text, `RZ.good / watch / alert` meaning, `RZTone.<page>.accent`,
measured hues `VK.terheles / regen / alvas` (+`…2` light ends) and macros `VK.protein / carbs / fat`. Fonts:
`RZType.hero` (26) for the hero's headline, `RZType.title` (20) section/pane titles, `RZType.rowTitle`, `RZType.number(size)`
for figures, system `.subheadline/.footnote` for running text. Old kit views (`VKCard`, `VKGlassCard`, `VKTrendCard`,
`VKButton`…) already wear the Rosé paint — reuse them inside deep content where re-composing adds nothing.

The shared day and week: `AtlasWeek` (`ios/Boop/Shell/AtlasWeek.swift`) builds the strip's days and the date line;
`@Environment(AtlasDay.self) private var atlasDay: AtlasDay?` holds the day picked on any page (`picked: String?`,
"yyyy-MM-dd", nil = today): write it when the page's day changes, adopt it `.onChange(of: atlasDay?.picked, initial: true)`
when the page can show that day.

## 7. The exemplar — Ma

`ios/Boop/Ma/MaPage.swift` (body, `hero`, `headerSpec`, `weekStrip`, `adopt`, `refresh`, `emptyCard`, `problemCard`,
`MaDialScore`), `ios/Boop/Ma/MaScenes.swift` (`MaBoopScene` — Atlas's landscape pane), `ios/Boop/Ma/MaNapCarousel.swift`
(the three tiles). It shows the pattern: same stores and actions, same type names, new bodies on `RZPage`.

## 8. The header lesson (owner, 2026-12-13, relayed from the Horizont experiment)

His words: „Nekem nem tetszik hogy a headerben ki van írva szöveg meg subtitle. … A header legyen nagyon rövid egy sor
kb app név naptár ikon és beállítások és egybol jöjjön alatta a tartalom vagy nap választó."

What Rosé does since then:

- **One line, held at the top:** the ATLAS mark and name on the left; on the right the calendar and the settings
  (gear, opens the account and settings sheet). While another day is open a small copper **„Ma"** pill sits before
  the calendar and the calendar itself turns copper.
- **No page name, no date line, not even on scroll.** The dock names the page; the week strip right under the header
  marks the chosen day; the calendar's little page carries the day's number. VoiceOver hears „Atlas, Napló,
  Ma · december 13., szombat" on the mark, and the calendar's label names the full date.
- **Directly under it** comes the week strip (Ma, Étel, Napló, Edzés, Test), then the hero.
- Once the page moves under the line it turns to frosted glass with a hairline (the control layer — real material
  is allowed there), and clears again at the top.
- Edzés's „Mi van a termemben" left the header for a pill row on the page.
- Deeper pages keep their back control and their own title — the title is the content's heading there, not a header
  subtitle; the compact ATLAS mark above it stays.

## 9. Második kör: bátrabban (2026-12-13)

A tulajdonos az első körre azt mondta: túl óvatos, és ugyanaz a vonal, mint az eredeti appban. Szabad kezet adott
azzal, hogy egyetlen funkció se vesszen el, és a referenciakép hangulata legyen mindenhol. A második kör ezért nem
átszínez, hanem a referencia saját elemeiből építkezik:

- **Egy üveglap az egész képernyő:** egyszínű rózsás-gyöngyház, nagy átlós fénysávokkal és vékony
  ablakkeret-tükröződéssel. Este meleg, sötétbarna.
- **Talpas betű** (New York) a nevekhez, kijelentésekhez és minden számhoz. Ritkított, réz kiskapitális a
  címkékhez. Csokoládébarna tinta, soha fekete.
- **Címer a lap tetején:** középen egy rózsaarany ékszer-érme (a lap fő értéke), alatta talpas kijelentés és egy
  csendes alcím. Nincs mögötte kártya.
- **Csokoládé ékszer-érmék** fehér vonalikonnal a vastag gyöngyház kapszulasorokban, a végükön áttetsző körgomb.
- **Tájképes kártya** fehér gombbal a képen (hat saját generált pasztell tájkép, 06-os dokumentum).
- **Díszcsempék:** üvegcsempék rézikonnal, és három kiemelő kő: mélyzöld, réz, barack.
- **A hét napjai** külön gyöngyház érmék. A kiválasztott nap csokoládé érme rézkeretben.
- **A fejléc** továbbra is egy sor, de középen az ATLAS szómárka áll, balra a naptár, jobbra a beállítások.
- **Lent egy rózsaszín alaplap**, rajta külön fehér gombok: a fülek, Atlas rézgyűrűvel és a „+".
