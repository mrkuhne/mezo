# Atlas — Menta: the creative brief (one direction for all five pages)

Issue `mezo-r36n9.437` · branch `spike/atlas-menta` (cut from `origin/main` `ebdd02570`) · never merged, never released.
This file is the single creative direction. Every page is built from it and from the kit in `ios/Boop/Menta/Kit/`.
If a page needs something the kit lacks, it is added as a page-local view **in the kit's voice** and reported — a page
never invents its own colours, fonts, radii, shadows, buttons or motion.

## 1. The concept in six lines

**Menta — „menta és barack, érett tárgyak tejüvegen”.** The reference is a fresh-grocery kit: a luminous mint-to-peach
ground, milky slabs, photoreal produce that climbs out of its card, one bottle-green pill with a white arrow coin.
What makes it work is not the groceries; it is that **the thing itself is the hero and the interface steps back**:
colour lives only in the objects, the UI is ink, milk and one green, and every block ends in one obvious action.
ATLAS takes that as its grammar: **the day is a stall of things you can pick up** — a night's sleep, a meal, a
session, a weight — each shown as its object, its number in the „price-tag” voice, and the one thing to do with it.
Atlas (the AI) is the stall-keeper who says what is ripe today: its words appear on the pages, not only in the chat.

## 2. Reference → Menta (what was understood, not what was copied)

| In the reference | Why it works | In Menta |
|---|---|---|
| Mint → peach wash, lots of white air | calm, appetising, „morning” | `MTGround(tone:)`: mint top-left, milk middle, a warm end that changes per page (Ma peach · Étel apricot · Napló lilac-cream · Edzés sage · Test sky). Dark = the same stall after sunset (pine ground, ember warm end) |
| Milky rounded cards with hairline edges | content floats, nothing is boxed in | `mtMilk()` slabs, radius 28 / 36, one soft drop. No blur behind cards (perf), frost only on floating bars |
| Produce overflowing its card | the object is the subject; breaks the grid, gives depth | `MTObject` (56 generated cut-outs) + `MTHero` / `MTObjectSlab`: one object rises out of the top-right corner of the block that matters most |
| Green pill + white arrow coin | one unmistakable „do it” | `MTPill(.primary)` — **at most one visible per screenful**; `.soft` / `.quiet` for the rest |
| Small green „+” on product cards | add without opening | `MTCoin` — log it / done; flips to a check with the only bouncy spring |
| `$3.45` ~~$4.20~~ `15% OFF` | value, what it was, the difference, at a glance | `MTPriceTag(value, unit, was, delta)` — every important number answers „mennyi?” and „mihez képest?” |
| Category tiles (icon + label) | scannable doors | `MTTile` grids for quick capture and sub-areas |
| Product rails with „See All” | browse without leaving | `MTRail` of `MTProductCard`s under an `MTSectionHead(more:)` — a rail is never inside a slab |
| Cart rows with steppers | edit in place | `MTRow` + `MTStepper` |
| Checkout summary (subtotal / total) | adding up, one bold total | `MTLedger` for balances (energy, volume, week) |
| Two-tone headline | warmth + hierarchy | `MTHero(lead:title:)`: lead in leaf green, verdict in ink |
| Bottom pill bar with a raised green button | thumb-first | `MTNavBar`: five tabs · Atlas coin · green „+”; folds on scroll (see §6) |

Not taken: shop vocabulary (cart, price, order), stock-photo backgrounds, emoji, decorative gradients on cards.

## 3. Hard rules (every page)

1. **Function parity is the entry ticket.** Every datum, action, route, state (loading, empty, error, offline, past
   day, permission) of the existing page stays reachable with the same behaviour — see the page's audit in
   `audit/`. Re-compose freely; remove nothing. Nothing invented: no metric, sentence or AI feature that the
   existing stores do not provide. `nil` is „nincs adat” (a dash), never 0.
2. **Reuse the existing data layer.** Stores, view models, pure builders and environment actions are used as they
   are. No new store instance where one exists in the environment, no copied business logic, no backend or
   contract change, no hard-coded sample data outside `#if DEBUG` design previews (marked „például”).
3. **Three depths.** *Glance* = the hero + at most three metric tiles: readable in three seconds, one primary
   action. *Explore* = rails, slabs, folds on the same page. *Deep* = pushed pages and sheets (existing
   implementations stay as they are unless the brief names them for redesign).
4. **One focus per screenful.** One hero, one primary pill, one object-overflow block near the top; further down at
   most one more `MTObjectSlab`. Slabs are never nested. Small objects (34–46 pt) in tiles and rows are fine.
5. **Colour = meaning.** Leaf = primary / good / done. Peach = load, warmth, secondary emphasis. Sun = caution.
   Berry = error / over. Sky = sleep, water. Plum = evening, reflection. Never a tone as decoration.
6. **Hungarian, plain.** Visible strings in Hungarian, the companion is **Atlas** (never „Boop”, never „Mezo”) in
   every new string. No emoji. SF Symbols only as small UI glyphs (chevrons, plus, calendar…) — pictures are objects.
7. **Presentations at page level.** `.sheet` / `.fullScreenCover` / `navigationDestination` hang on the page root,
   never inside a lazy stack, a rail or a slab; one presentation at a time. Sheets get `.mtSheet()` (or the existing
   `vkSheetStyle` for existing sheets) and existing sheets keep their own look.
8. **Accessibility is not optional.** Every control ≥ 44 × 44 pt with a Hungarian label; Dynamic Type works to
   `accessibility2` on text blocks (numbers may clamp at `xxLarge`); VoiceOver reads a block as one sentence where
   that is the meaning (`accessibilityElement(children: .combine)`); Reduce Motion replaces travel with a fade;
   text contrast AA in light **and** dark (use the `*Text` tokens on tinted grounds).
9. **Cheap to scroll.** No blur, no `TimelineView`, no continuous animation in scrolling content; images are the
   512 px assets; shadows only through `mtMilk`; lists of unknown length are lazy.

## 4. The kit (read the files — they are short)

`MTTokens` (`MT` colours/type/space, `MTTone`, `MTInk`, `MTMotion`, `MTHaptic`) · `MTSurfaces` (`MTGround`, `mtMilk`,
`mtTint`, `mtFrost`, `mtAppear(n)`, `mtPressable`, `MTObject`, `MTArt.all` / `MTArt.figure(sex:)`, `MTTile`,
`MTObjectSlab`) · `MTControls` (`MTPill`, `MTCoin`, `MTRoundButton`, `MTChip`, `MTSectionHead`, `MTStepper`,
`MTSegment`, `MTRow`, `MTRule`, `MTAtlasMark`, `MTWordmark`) · `MTData` (`MTPriceTag`, `MTDelta`, `MTRing`, `MTBar`,
`MTSpark`, `MTColumns`, `MTLedger`, `MTAtlasNote`) · `MTCompose` (`MTHero`, `MTProductCard`, `MTRail`,
`MTMetricTile`, `MTFold`) · `MTPage` (`MTPage`, `MTDetailPage`, `MTSheetFrame`, `mtSheet`, `MTBone`,
`MTSkeletonSlab`, `MTEmpty`, `MTProblem`) · `MTHeader` (shared header, week strip, compact header, calendar) ·
`MTDay` (`MentaDay`, `MentaChrome`, `MTTab`) · `MTNavBar` · `MTGallery` (`-mentaKit YES`: every component in use —
**the reference composition**).

Objects (`MTObject(name:)`): avocado bag ball banana basket basket-empty bell blanket book bottle bowl box breakfast
calendar camera candle clipboard clock coffee cookbook cutlery dinner dumbbell figure-f figure-m figure-n gift glass
heart hourglass jars kettlebell lamp mask mat medal mint notebook notepad pan peach pills pillow plate rope scale
smoothie snack sneakers sprout stopwatch tape thermometer towel watch wine.
A real photo (a meal the user photographed) always wins over an object.

## 5. The frame a page lives in

- A main page's root is `MTPage(tab:marks:allowsFuture:showsWeek:onRefresh:trailing:content:)`. It draws the shared
  header — **one short row** (ATLAS wordmark · the page's own `trailing` controls · „vissza mára” when another day is
  picked · calendar · settings) with the week strip right under it — the frosted copy of that row after scrolling,
  reports the scroll to the bar, and owns the calendar sheet. **Owner rule (2026-12-13): no page title, no date or
  subtitle line anywhere in the header, not even after scrolling** — the strip's selected day is the date. Do not draw
  another header, a page title or another date control; the hero is the first thing under the strip.
- **The selected day is shared**: `@Environment(MentaDay.self) var day` — `day.pickedKey` (`"yyyy-MM-dd"`, nil =
  today), `day.picked` (`Date?`), `day.key`, `day.isToday`. A page feeds its existing loader from it
  (`.onChange(of: day.pickedKey, initial: true)`), and passes `marks` (`[ "yyyy-MM-dd": MTInk ]`) to say what the
  dots under the days mean on that page. Pages that plan ahead pass `allowsFuture: true`. Where the existing rules
  cannot show a day (e.g. a future day on a page without a plan), show the page's own honest empty state.
- **Navigation**: `@Environment(\.mtShell) var shell` — `shell.push(x)` (a `ShellPage` for an existing page:
  `.room(RoomEntry(.alvas))`, `.testadatok(.page)`, `.aHeted`, `.chat`…; `MentaRoute.score(kind)`; or the page's
  own `Hashable & Sendable` route with a `.navigationDestination(for:)` declared on the page root), `shell.pop()`,
  `shell.select(.etel)`, `shell.chat(false)`. Card → page zoom: `.vkZoomSource(route)` on the card and
  `.vkZoomPage(route)` on the destination (same value).
- Pushed Menta pages use `MTDetailPage(title:eyebrow:line:tone:onBack:trailing:content:)`.
- Shell-level actions stay as they are: `\.openCapture`, `\.openPick` (quick sheets and the check-in / evening
  covers), `\.openMeal` (the meal composer), `\.openAccount`, `RitmusRouter`.
- Bottom inset: `MTPage` already adds `MT.barRoom`.

## 6. Motion (tokens in `MTMotion`)

Micro 140 ms (`micro`, `press`) · component ≈ 300 ms (`component`) · navigation ≈ 400 ms (`nav`) · `pop` only for the
coin's „megvan” · `draw` 700 ms for rings, bars and sparks drawing once. Springs, so every transition can be caught
and reversed. Blocks enter with `mtAppear(index)` (45 ms stagger, once). Numbers roll (`.contentTransition(.numericText())`).
State swaps (skeleton → content, empty → filled) cross-fade with `MTMotion.component`. Card → page is the system zoom
(interactive, swipe-back works). The bar folds with one `nav` spring. Nothing loops, nothing moves while the user
reads; under Reduce Motion everything is `calm` (fade). Haptics through `MTHaptic` only (tick · select · thud · done · warn).

## 7. Atlas Intelligence compatibility (see `audit/06-intelligence.md`)

Nothing of the programme exists on this baseline; do **not** wire its endpoints. Leave well-shaped slots:
- Ma builds its blocks from an **ordered list of module ids** (`problem, message, learning, day, habits, routine,
  experts, timeline`) — today the client's own order, later the server's (Adaptive Dashboard: order, ≤ 2 highlights,
  one CTA, a „miért”).
- Any AI sentence is an `MTAtlasNote` (eyebrow = kind, text = server text, „Miért?” door, uncertainty chip when
  given). Generative-UI blocks map onto kit pieces: `metric` → `MTMetricTile`/`MTPriceTag`, `time_series` →
  `MTSpark`, `comparison`/`distribution` → `MTColumns`/`MTBar`, `insight`/`evidence`/`recommendation` →
  `MTAtlasNote`, `data_table` → `MTLedger`, `action_preview`/`confirmation` → slab + `MTPill`, unknown →
  its `fallbackText` in an `MTAtlasNote`.
- Living Interface: `visualMood` maps to `MTTone` (the ground's warm end), `motionIntensity` to the stagger/`draw`
  tokens — both already single points of control.
- A design preview of not-yet-existing intelligence is `#if DEBUG` only, behind a launch flag, marked „például”.

## 8. The five pages — purpose and composition (starting point; the audit is the law for function)

| Page | The question it answers | Hero (Glance) | Explore | Redesigned detail / flow |
|---|---|---|---|---|
| **Ma** | Mit kell ma tudnom, mire figyeljek? | greeting + the day's verdict, object by day type (dumbbell / sneakers / pillow / blanket), pill = the next due thing; three metric tiles Regeneráció · Terhelés · Alvás | problem → Atlas note (the day's message) → „A mai napod” rail (Étel summary → Étel tab, Edzés, Sport) → Szokások rows with coins → Rutin → Heti tanulás / A heted → Szakértők → Idővonal | the score page (`MentaScorePage`, zoom from its tile) |
| **Étel** | Hogyan táplálkozom, hogyan illik ez az életembe? | the day's food verdict (score word + summary), price tag = energy against the day's frame, pill = „Étkezés rögzítése” | macro bars · today's meals rail (photo wins) · capture tiles (fotó, szöveg, vonalkód, recept, kamra, szokásos, ital) · goals · quality factors (fold → factor page) · doors: Receptek, Kamra, Heti menü, Bevásárlólista, Keresés, Beállítások · water | a meal's page or the day ledger in Menta; the composer stays as it is |
| **Napló** | Hogyan vagyok, mi történt velem? | how the day stands (check-in done / due, the day's four numbers), pill = check-in or evening close | the day's numbers vs. own average (price tags) · journal lines + „Írok egy sort” · marks (koffein, alkohol) with steppers · catch-up rows · A heted | the journal entry as a Menta sheet (a full data-entry flow) |
| **Edzés** | Mit edzek, hogy teljesítek, hogy fejlődöm? | today's card (10 kinds) with its object, pill = indítom / folytatom / eredmény | the week plan · block progress · muscle load bars · sport + daily movement · doors: mezociklus, terem, más nap, egyedi edzés | the day's exercise preview / other-day flow in Menta |
| **Test** | Mit mondanak a testem adatai és trendjei? | the body figure (`MTArt.figure(sex:)` from `TDProfile.sex`) + the body's verdict, pill = the due log | Alvás · Súly · Testadatok tiles (zoom to their pages) · Egészségfigyelő · three trend rails (Testösszetétel, Szív és légzés, Erőnlét és hőmérséklet) | the weight entry as a Menta sheet |

Moves decided here (document every one in the page's parity file): Kaja → the **Étel** main page; Ma keeps only the
food summary card with a door to Étel; the per-page calendar buttons and week strips → the shared header; the
check-in / evening-close doors get a visible home in Napló's hero (they were reachable on Ma only through Szakértők).

## 9. What each page hands back

1. The page's code under `ios/Boop/Menta/<Page>/` only (plus nothing else — report anything you needed elsewhere).
2. `docs/superpowers/research/atlas-menta/parity/<page>.md`: before → after map of every function of the audit
   (kept as / moved to / reachable via), the states checked in the Simulator, the states not checked, known gaps.
3. Simulator screenshots in `docs/superpowers/research/atlas-menta/shots/<page>/`: light and dark, top and scrolled,
   the redesigned detail / flow, one special state (empty or past day).
