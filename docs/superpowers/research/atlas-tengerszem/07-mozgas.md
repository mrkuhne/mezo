# ATLAS · Tengerszem — motion review

> 2026-12-13. Tokens in `TSMotion` (02-designrendszer §4): micro 0.14 s ease-out · component spring 0.30/0.86 ·
> nav spring 0.40/0.88 · fog 0.45 s · draw 0.80 s · follow spring 0.15/0.95 · fill spring 0.70/0.82 · ripple 0.90 s.
> Every animation is a SwiftUI spring or transaction, so a new state change interrupts and retargets it from where it is.
> Reduce Motion: offsets, drifts, ripples, breathing and the parallax stop; changes become cross-fades.

**Recording:** [showcase/atlas-tour-light.mp4](showcase/atlas-tour-light.mp4) — the DEBUG demo tour (`-tsTour 1
-tsTourStep 8`) drives the real transitions with the same calls a tap makes: five pages, Ma scrolled down and back
(header compacts, bar folds), the week changed and brought back, the Regeneráció tarn zoomed into its page and back, the
chat opened. **Caveat:** recorded while the machine's load average was 650–860 (six other sessions building), so the
frame rate in the video is far below the device's; it shows *what* moves, not how smooth it is. Finger gestures (drag,
edge swipe back, scrub) could not be driven: the simulator panel was not granted to this session. They are listed as
"not recorded" below.

| # | Required experience (§27) | What Tengerszem does | State |
|---|---|---|---|
| 1 | Switching main pages | The old page thins out, the new one drifts 16 pt in from its side (nav spring); each tab keeps its own stack and scroll; the bar's active pebble glides | built, recorded |
| 2 | Bar folding into the chat field | Scroll-driven: the five tabs slide left into the active tab's icon, the Atlas entry stretches into „Kérdezd Atlastól" with the mic, „+" stays; it follows the scroll offset (so it is as interruptible as the finger) and settles with the nav spring; at the top or on a tap it opens | built, recorded |
| 3 | Date and week change | Week strip follows the finger at 35 % with a selection haptic, settles with the component spring; the page's numbers roll (`numericText`) instead of jumping | built, recorded (day change); swipe not recorded |
| 4 | Scroll-dependent header | The plate photo parallaxes and fogs out; past 124 pt a compact glass capsule (wordmark + calendar) snaps in over a mist veil that covers the status bar | built, recorded |
| 5 | Shared element: gauge → detail | Ma's three tarns are zoom sources; the score page opens as a zoom from the tarn (iOS navigation zoom), and the big tarn on the page fills with the fill spring | built, recorded |
| 6 | Opening cards and embedded pages | The same zoom for Alvás, Súly, Testadatok, A heted, Szakértők; plain pushes elsewhere; the bar steps aside on every pushed page | built (zoom recorded for the score page) |
| 7 | Interactive swipe back | System edge swipe of the navigation stack and the zoom's drag-down dismiss | inherited, **not recorded** |
| 8 | Bottom sheets and modals | System sheets with detents (calendar, capture, info); the capture panel rises above the bar | inherited |
| 9 | Charts and metrics changing | Depth gauges fill like water (fill spring, follow spring under a finger); ridges draw in (0.8 s); bars grow staggered (20 ms per bar); numbers roll | built |
| 10 | Habit completion feedback | Szokások cards from the old kit, recoloured | inherited |
| 11 | Meal logged | Étel job cards: waiting line → ready drawer; a meal saved from „+" refreshes the tab | built (Étel face), not recorded |
| 12 | Workout start / pause / finish | The workout player is the shipped full-screen player, recoloured by the old-kit mapping | inherited, not redesigned |
| 13 | AI answers and generative UI | Atlas's face breathes; while thinking a ripple spreads from the pebble; answers and action cards are the shipped chat | partly built |
| 14 | Skeleton → content | Fog bones shimmer, content rises in with a 45 ms stagger (`.tsRise`) | built |
| 15 | Save success / error feedback | Press tick haptic on every TS button; `TSProblem` with Újra; ripple on tap | built |
| 16 | Expandable sections | `TSFold`: chevron turns, content opens with the component spring; Reduce Motion: opacity only | built |
| 17 | Pull to refresh | System refresh on Étel and Napló (Ma and Test never had one) | built |
| 18 | Empty ↔ active | `TSEmpty` → content through the same rise | built |
| 19 | Keyboard | Napló journal: interactive keyboard dismissal on scroll, keyboard-bar Mentés/Kész kept | inherited |
| 20 | Pagers, charts, interactive data viz | Carousels removed on the main pages; ridges scrub with a callout and step with VoiceOver's adjustable action | built, scrub not recorded |

**Deliberately still:** page titles (gone from the header), cards at rest, the plate except while scrolling, list rows.
Nothing loops while the screen is idle except Atlas's breathing face in the chat and the skeleton shimmer.

**Performance:** not measured. Instruments was not run (the machine was saturated by other sessions; any number would
have measured the load, not the app). Heavy elements to profile first on a device: the plate photos (550 KB in total,
decoded once per page), the depth gauges' contour canvas, the scroll-driven bar fold (one observable value per frame).
