# ATLAS · Porcelán — design system, motion, components, functional audit, self-critique

Concept: **Porcelán** — „your body's data as cared-for objects on a calm porcelain table". The reference (soft-3D
healthcare kit: mint + peach, milky tiles, one teal action colour, an object in a ring on a plinth) is read as a
*material*, not as a layout to copy: everything you can touch is a raised porcelain tile, everything you only read is
pressed into the table, and each page has exactly one hero object or dial standing on a plinth. Tokens, type and the
page roles are in `01-kreativ-irany.md` §3–§5; the frame and the IA moves in `03-ia-terkep.md`.

## 1. Design system (kit `ios/BoopKit/Sources/BoopDesign/Porcelan/`)

**One system for light and dark.** Every colour is a dynamic pair (`PC.*`, `Color.vk(dark, light:)`); dark is „night
porcelain" — deep teal ink grounds, never black, washes and shadows re-tuned rather than inverted. `-boop.appearance
light|dark|system` switches it (the shipping key).

| Layer | Pieces |
|---|---|
| Tokens | `PC` colours (ground, two washes, tile, well, three inks, action + glow, warm/cool, data hues, better/worse), radii 28 / 20 / 14, 4-pt spacing, margin 20, group gap 28; `PCHue` (strong · soft · text) per data domain; `PCLean` (which way a page's ground leans: balanced, warm, cool, pale, live by the day's scores); `PCFont` (Outfit display/numbers, SF rounded text, all `relativeTo:` Dynamic Type) |
| Surfaces | `PCGround` (two radial washes, no blur), `PCRaised` (teal-grey ambient + contact shadow, rim light), `PCPressed` (inner shade), `PCTile`, `PCWell`, `PCTray`, `PCRule` |
| Controls | `PCPress` (0.97 press + haptic), `PCPrimaryButton` (the one teal action), `PCSecondaryButton`, `PCRoundButton` (drawn 40, target 44), `PCChip`, `PCGlyphSeat`, `PCStatusPill` |
| Structure | `PCGroupHead` (title · line · door), `PCShelfRow`, `PCAtlasNote` (Atlas speaking: pearl, stamp, door), `PCAtlasMark` (the pearl), `PCWordmark`, `PCBone` (skeleton) |
| Data | `PCDial` (groove, glazed arc, bead, target band, nil → „–"), `PCBar`, `PCSpark` (with usual-band target), `PCStat`, `PCDots`, `PCCarousel` (free carousel + dots, stacks at accessibility sizes, never inside a card), `PCObject` (artwork on a plinth, SF Symbol seat as fallback) |
| Frame | `PCHeader` (one row), `PCWeekStrip` (+ `PCWeekMark`), `PCPage` (pinned header, shelf on scroll, bar folding), `PCNavBar`, `PCBarFloor`, `PCChromeState` (folded bar, the one selected day) |

**Grammar** (binding): raised = tappable · pressed-in = read-only · flat = text; one hero per page on the plinth;
teal only for action and selection; warm = load / energy / need, cool = rest / done; Atlas speaks only through
`PCAtlasNote`; carousels are free under a bare head with dots; no emoji; no invented numbers.

**Icons:** SF Symbols, rounded, semibold, inside round porcelain seats (`PCGlyphSeat`). **Illustration:** nine
soft-3D porcelain objects (`assets/MANIFEST.md`), always on a plinth, never behind text, never a data source.
**Data visualisation:** native vector only — dials, bars, sparks with the usual band, the glucose curve, the muscle
crops — so numbers stay exact and accessible.

**States:** skeleton (`PCBone`s in the final layout, cross-fade to content), empty (a calm tile with one sentence and
one primary action), error / offline (a pressed-in well, the cause in one sentence, „Újra"), past day (scores
pressed-in and read-only, „Ma" chip in the header), locked (Étel: unlock sentence instead of a score).

## 2. Motion system

Tokens (`PCMotion`): **micro** 0.14 s snappy (press, toggle, chip) · **component** 0.26 s smooth (value change,
section open, header shelf) · **navigate** spring 0.38 / 0.84 (tab change, bar morph, week bead, page push) ·
**settle** interpolating spring (gesture release, keeps velocity) · **fade** 0.18 s (the Reduce Motion answer to all
of the above) · **stagger(i)** 0.34 s + 40 ms per line (a page's lines arriving).

| # | Experience | How | Reduce Motion |
|---|---|---|---|
| 1 | Tab switch | Outgoing page slides 32 pt toward its side and fades, incoming from the other side; pages stay mounted (scroll place kept) | Cross-fade |
| 2 | Bottom bar morph | One spring on `folded`: tabs collapse into the active icon (matched geometry „seat"), the pearl stretches into „Kérdezd Atlastól" + mic; interruptible mid-way | Cross-fade between the two bars |
| 3 | Date / week change | The raised bead slides to the picked day (matched geometry); horizontal drag on the strip shifts a week; selection haptic | Bead jumps |
| 4 | Scroll header | The pinned row's porcelain shelf fades in as content runs under it; never a title | Same (opacity only) |
| 5 | Metric → detail | Score tiles are zoom sources (`vkZoomSource`) into their detail page (iOS zoom transition), swipe back follows the finger | System fade |
| 6 | Cards opening | Raised tiles press to 0.97 with a light haptic, then push / zoom | Press without scale |
| 7 | Swipe back | Kept on every pushed page (`vkPage` + `VKSwipeBack`) | — |
| 8 | Sheets | System sheets with porcelain content | — |
| 9 | Charts | Dials draw in along the groove (spring 0.9 s), the bead rides the arc head; numbers roll (`numericText`) | Drawn at once |
| 10 | Habit / mark completion | Week marks fill; steppers tick with haptics | — |
| 11 | Meal logged | Shipping reward sheet and toast with undo, unchanged | — |
| 12 | Workout start / pause / finish | Shipping player covers, unchanged; the hero's primary button changes Indítás → Folytatom → Megnézem | — |
| 13 | AI responses | Shipping chat (Atlas entry opens it) | — |
| 14 | Skeleton → content | Bones sit in the final layout and cross-fade (`component`) | Same |
| 15 | Save / error feedback | Toasts (`vkToast`) and haptics; error wells | — |
| 16 | Expandable sections | Edzés „A heti terv", Napló check-in detail open with `component` | Fade |
| 17 | Pull to refresh | Kept on Étel, Test, the weight page | — |
| 18 | Empty ↔ active | Empty tile cross-fades into the loaded page | — |
| 19 | Keyboard | Napló journal keeps its Mentés / Kész bar above the keyboard | — |
| 20 | Pagers | `PCCarousel` with free scroll and dots, snapping per page | Stacks at accessibility sizes |
