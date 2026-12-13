# ATLAS · Kavics — motion system

> Part of the Kavics experiment (`design/atlas-kavics`, issue `mezo-r36n9.435`). Tokens live in
> `ios/Boop/Kavics/Kit/KVTokens.swift` (`KVMotion`); this file says what moves, how, and — just as important —
> what deliberately does not.

## 1. Character

A pebble in water: things **settle**, they do not bounce or fly. Motion is short, soft and physical: a pressed
control sinks into the paper, a value fills its groove, the bar folds like a hand closing. No glow, no particles,
no looping decoration. Every movement either says where something came from, confirms a touch, or shows a value
changing; anything else stays still.

## 2. Tokens

| Token | Curve | Duration | Used for |
|---|---|---|---|
| `KVMotion.micro` | snappy | 0.16 s | press-in of a raised control, a toggle, a stepper value |
| `KVMotion.component` | smooth | 0.26 s | expander, chip, the selected tab's well, the header hairline, state swaps |
| `KVMotion.nav` | spring, response 0.38, damping 0.86 | ≈ 0.38 s | the bar's fold / unfold, the week slide, sheets |
| `KVMotion.settle` | spring, response 0.55, damping 0.82 | ≈ 0.55 s | gauges filling their groove, numbers arriving |
| `KVMotion.calm` | easeInOut | 0.20 s | **every** move under Reduce Motion (a cross-fade instead of travel) |
| `KVMotion.stagger` | — | 0.04 s per item, first 6 only | section entrance (`.kvArrive(i)`: 8 pt rise + fade) |

`KVMotion.pick(_:reduce:)` is the single gate: with Reduce Motion on it returns `calm`, so travel becomes a
fade and springs become a short ease. Every Kavics animation goes through it or is a native system transition
(push, sheet) that iOS already adapts.

Haptics: `selection` on a tab or day change (`sensoryFeedback`), a light tick on the press of raised controls
(`KVPressStyle`, off for the tab buttons so tab changes give exactly one tick), `success` on a saved entry.

## 3. The twenty motion experiences (brief §27)

| # | Experience | How Kavics answers |
|---|---|---|
| 1 | Switching main pages | The system tab view keeps every page alive (no reload, scroll position kept); the bar's sage well slides from the previous tab to the new one (`matchedGeometryEffect` "well", `component`), one selection haptic. |
| 2 | Bar folds into the chat field | One `nav` spring: the five tabs collapse into the active tab's icon (matched "icon" + "tabs" capsule), the Atlas pebble travels into the growing „Kérdezd Atlastól” capsule (matched "mark" + "ask"), mic fades in, „+” never moves. Starts after 28 pt of real downward scroll, reverses after 28 pt up or on a tap of the icon; a bounce at either end does nothing. Interruptible: the state flips mid-spring and the spring retargets. |
| 3 | Date and week change | The selected day's disc slides between days (matched "day", `component`); a new week slides in from the side it came from (`nav`, direction from the date order); horizontal drag on the strip pages weeks. Content keeps its place and only values cross-fade (`contentTransition(.numericText())` / `.opacity`). |
| 4 | Scroll-dependent header | The header is one short sticky row by the owner's wish; scrolling only fades in a hairline under it (`component`). No title appears, nothing resizes per frame. |
| 5 | Gauge → detail shared element | The three Ma dials are zoom sources for their score pages (`vkZoomSource(ShellPage.score)` → the native zoom transition); the detail page's big ring sits where the dial lands. |
| 6 | Opening cards and embedded pages | Raised cards push their page with the native zoom transition where the old screen had one, the standard push elsewhere; the press sinks the card first (`micro`). Napló's done check-in opens its details in place (the pebble lifts, a well grows under it). |
| 7 | Interactive swipe back | Native `NavigationStack` edge swipe on every pushed page (the zoom transition keeps its interactive dismiss). The header and bar are drawn inside each tab's root, so a pushed page covers them natively and the back swipe reveals them in step with the finger. |
| 8 | Sheets and modals | Native sheets with Kavics detents and ground (`kvSheetStyle`); the calendar slides between months inside the sheet. |
| 9 | Charts and numbers changing | `KVRing` / `KVTrack` fill their groove with `settle` on appear and on every value change; numbers use `.numericText()`. |
| 10 | Habit done | The ring of the chain fills (`settle`), „Megvan” gives the success haptic; the „Most jön” card swaps to the next step with `component`. |
| 11 | Meal saved | The existing capture flow's confirmation stays (it is shared with every look); the Étel day score and energy track re-fill with `settle` when the day reloads. |
| 12 | Workout start / pause / end | The existing full-screen player and its covers stay (shared, already tuned with its own timing guards); the Edzés hero swaps variant (start → running → done) with `component`. |
| 13 | AI answers / generative UI | The chat is the existing one (shared with every look). Kavics leaves slots, not motion, for the generative blocks (see `04-funkcio-audit.md` §Intelligence). |
| 14 | Skeleton → content | `KVBone` breathes slowly (opacity, no shimmer sweep, off under Reduce Motion); real content replaces it with a cross-fade and the section entrance. |
| 15 | Saved / failed feedback | Success haptic + the new row arriving (move + fade); failures as a quiet `KVNotice` line with „Újra”, never a modal. |
| 16 | Expandable sections | `KVExpander`: the chevron rotates, the content opens with `component` from the top edge; VoiceOver hears expanded / collapsed. |
| 17 | Pull to refresh | Kept where the old page had it (Étel); not added where it had none; data refreshes behind cached content (cached first, fresh behind it) — a pull gesture would promise something the store does not do. |
| 18 | Empty ↔ active | `KVEmpty` and the first real block cross-fade; no layout jump because both sit in the same section slot. |
| 19 | Keyboard | Napló's journal field moves with the system keyboard avoidance; the bar stays in the tab root, under the keyboard. |
| 20 | Carousels and interactive charts | Kavics replaces the in-card carousels with bentos and grids (fewer hidden things, no swipe-to-discover); the week strip is the one horizontal gesture of every page. |

## 4. What deliberately does not move

- No parallax, no background drift, no animated sky: the ground is paper.
- No count-up on numbers that did not change; no re-animation when returning to a tab.
- No per-frame layout from scroll: the only scroll-driven things are two booleans (hairline, fold), each flipped
  once per threshold crossing.
- Entrance stagger only on the first six sections and only on first appearance.

## 5. Performance notes

- All gauges are `Shape`s with trimmed strokes (no images, no blur per frame); the relief is two static shadows
  per surface, not animated.
- `onScrollGeometryChange` maps the geometry to a small `Equatable` sample, so the action runs only when the
  offset changes and touches state only when a threshold is crossed.
- Still lifes are pre-cut PNGs ≤ 350 KB from the asset catalog, drawn once at a fixed height.

## 6. What was actually seen

The hands-free tour (`-kvDemo YES`, recordings in `kepek/felvetel/`, light and dark) shows the tab switch with the
sliding well, the fold into „Kérdezd Atlastól” on the way down and the unfold on the way up on all five pages, the
hairline under the header and the section entrance. Not seen by hand (no touch input in this run): the zoom from a
dial into its score page, the in-place check-in details, the expanders, sheets, keyboard and Reduce Motion; they are
built as described above and checked from the code.
