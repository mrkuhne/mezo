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

## 3. Functional audit

Method: every shipping main page was audited first (`audit/*.md`: every control, data field, state, route and trap);
each Porcelán page keeps the shipping page's root (stores, sheets, covers, destinations, tasks) and swaps only the
face, behind `PorcelanLook.on` (`-porcelan NO` gives the shipping face back). The old → new mapping of every section
and control is in `03-ia-terkep.md` §2.

**Code footprint.** New: kit `BoopDesign/Porcelan/` (4 files), `ios/Boop/Porcelan/` (shell + 5 page folders, ~4 600
lines), `Assets.xcassets/Porcelan/` (9 images). Shipping files touched only by a face switch and the shared-day sync:
`ShellView` (one line), `KajaPage.swift` (`KajaRoot`), `EdzesRoom.swift`, `NapView.swift` (Edzés wait screens),
`TestPage.swift` (`TestTab`). No backend, API, data model, store, AI contract or project-file change.

| Area | Verified in the simulator (stills in `screens/`) | Not verified / limits |
|---|---|---|
| Frame | One-row header on all five pages, light + dark; week strip under it; bottom bar open and folded („Kérdezd Atlastól"); sub-page header (back · wordmark · action) | The fold driven by a real finger scroll (only the state was forced); 44-pt targets checked in code, not with Accessibility Inspector |
| Shared day | `-pcDay 2026-12-10`: Ma and Napló both on Thursday, „Ma" chip shown; past score tiles pressed-in | Étel / Edzés / Test following a pick made on another page by hand (code path reviewed, the demo recording exercises it) |
| Ma | Today (scores, Atlas note, day doors, legacy cards), past day, loading skeleton | The problem banner and the no-brief empty tile (shown only for a moment during load) |
| Étel | Today; locked day (`-etelDay empty`: „Még zárva", unlock sentence, „Még hátra mára") | Score page face, glucose bead → meal, hour „+" → composer, offline line |
| Napló | Today (moments, Atlas note, manual rows), past day (2 / 4, check-in times) | Journal sheet (`PNaploJournalSheet`) save, keyboard bar, steppers |
| Edzés | Today's session hero, Indítás, Mezociklus bars | Rest / done / running variants, wait screens, week-plan tray, sport sheets |
| Test | Body figure (neutral — the preview profile has no sex), key readings, Egészségfigyelő | Female / male figure on a real profile (selection code reviewed), `-previewTest off/empty/nohealth` |
| Details | Score detail (Regeneráció) light + dark; weight trend page light + dark | Terhelés / Alvás detail variants; Étel score page |
| Accessibility | Dynamic Type relative fonts everywhere, accessibility-size layouts (stacks) in code, VoiceOver labels on icon-only controls | Not walked through with VoiceOver or at AX5 text size in this run |
| Small iPhone | — | Not run on the smallest width (only iPhone 17 Pro Max); layouts use flexible widths and stack at large text |
| Motion | Implemented per §2; Reduce Motion paths in code | See §4: the overloaded Mac gave the simulator almost no frames, so live motion could be judged only from the self-playing demo recording, if it rendered |

**Tests.** See §5 (run results are recorded there).

**Known bugs / limits.**
- The two weekly Ma cards (Heti tanulás, A heted) were redrawn in porcelain (`PMaWeekCards.swift`, same data, doors
  and dismiss). Rutin, Szakértők and Szokások still keep their shipping glass face inside the porcelain page.
- Sub-pages not in phase 1 keep the shipping face: Étel search / goals / factor pages and the ready drawer (which
  still says „Boop"), Napló's other log sheets, the meal composer, the chat, the capture „+" panel, the calendar sheet.
- The Étel strip: a tap on a future day now means today (the shared day is never in the future); before, it asked
  the server for that day.
- Score-scene zoom ids on the Test page were dropped (those pushes slide instead of zooming).
- The week strips of Étel show partial rings for every day of the preview week (preview data); on real data the
  rings follow the day scores.

## 4. Environment note (honest)

The Mac ran ~22 simulators and ten parallel design experiments (load average 400–750). The simulator delivered almost
no frames to the app: every SwiftUI animation froze on its first frame (app CPU 0 %). Stills were therefore taken
with a DEBUG switch `-pcStill YES` that applies state changes without animation; motion was checked in code and with
the self-playing `-pcDemo YES` sequence. None of this changes the app — both switches are DEBUG-only.

## 5. Tests and gates

| Gate | Result |
|---|---|
| `xcodebuild build` (Boop, iOS Simulator) | BUILD SUCCEEDED on the final code |
| BoopKit tests (`BoopKit-Package`) | 2090 tests / 221 suites: 2086 passed, 4 failed in `ChatStoreTests`, `LearningPauseTests`, `MorningClientTests` — all in-flight / timed-pause races in BoopCore, which this branch does not touch (its kit change is four new files in `BoopDesign/Porcelan/`). Rerun of those three suites alone: **39 / 39 passed** — load-induced flakes (load average ~900 during the full run) |
| Boop app tests (`Boop` scheme) | **1094 tests in 135 suites passed** (TEST SUCCEEDED) |
| Visible strings | No „Boop" / „Mezo" in new strings (one shipping sub-page, the Étel ready drawer, still says „Boop"); no emoji |
| Artwork budget | 0.144 USD of the approved 2 USD (16 generations, 9 shipped) |

## 6. Self-critique (honest)

What works:
- **One material, one grammar.** Raised = tap, pressed-in = read, one hero on a plinth: every page reads the same
  way in light and dark, and the generated objects (nine, one style, 14 cents) sit in that grammar instead of
  decorating it.
- **The frame is calmer than the shipping one.** One short header row, the day picker right under it, one selected
  day for the whole app, a bar that folds into „Kérdezd Atlastól".
- **Parity by construction.** Each page keeps its shipping root and swaps only its face; no business logic was
  copied or rewritten, and `-porcelan NO` gives the old face back for comparison.

What does not work yet:
- **Some legacy Ma cards still break the look.** The purple weekly cards were redrawn; Rutin, Szakértők and
  Szokások still wear their glass face on the first page the user sees. They are the first thing for phase 2.
- **Month context is gone.** With no date line in the header, a day picked far back in the calendar shows only day
  numbers in the strip. A small month label inside the selected bead (or above the strip on past weeks only) would fix
  it without breaking the one-row rule.
- **Teal vs recovery green.** The action teal and the Regeneráció green sit close; on Ma the big recovery dial and the
  teal buttons compete. The recovery hue should move greener or the action deeper.
- **Wells can read as disabled**, especially in dark mode, where pressed-in means darker. Read-only content needs a
  touch more contrast in the dark wells.
- **The plinth** still reads a little like a white disc under wide objects; and the Étel hero puts the bowl tight
  against the dial.
- **Étel's week rings** (a partial ring per day score, the shipping meaning) read like loading spinners at a glance;
  a filled bead with the score inside would read better.
- **Motion was not judged live.** It is implemented with tokens and Reduce Motion paths, and the recorded demo shows
  tab changes, skeleton → content and day changes, but the overloaded Mac starved the simulator of frames, so the bar
  morph and the zoom transitions were only seen as end states.
- **Not checked:** a VoiceOver walk, the largest accessibility text size, the smallest iPhone width, a real female /
  male profile, and the not-redesigned sub-pages.

## 7. Weighted score (self-assessed, 0–10)

| Criterion | Weight | Score | Why |
|---|---|---|---|
| Uniqueness | 15 | 7.5 | The porcelain material grammar is distinctive; soft-3D itself is a known trend |
| Coherence | 15 | 7.0 | One system across five pages and both modes; legacy Ma cards and untouched sub-pages break it |
| Usability | 20 | 7.5 | Shorter header, shared day, folding bar, parity kept; month context lost |
| Visual hierarchy | 15 | 8.0 | One hero per page, clear raised / pressed split |
| Motion | 10 | 6.0 | Complete token set and Reduce Motion paths; not reviewed live |
| Value communication | 15 | 7.5 | Atlas notes, „Még hátra mára", drawn trends; some pages still dense |
| Technical quality | 10 | 8.0 | Face switch over the shipping roots, no duplicated logic, builds; tests below |
| **Weighted total** | 100 | **7.4** | |
