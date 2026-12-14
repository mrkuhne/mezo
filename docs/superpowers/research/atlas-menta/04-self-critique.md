# Atlas — Menta: honest self-critique (§E, §16)

Written by the session that built it, after the five pages, the shared frame and the four redesigned flows were
built and shot. It names what is weak, not only what works.

## 1. What works

- **One recognisable idea everywhere.** Milk-glass slabs on a mint→peach morning ground, one hyperreal object
  climbing out of each hero and tile corner, one green pill per screenful, the „price tag" number (value · struck
  usual value · change chip). Every page reads as the same product within a second.
- **The frame does what the addendum asked.** Five equal tabs in the agreed order, one header row on all of them
  (wordmark · calendar · settings, the owner's rule), one selected day shared by all five pages, a bar that folds
  into the active tab's icon + a long „Kérdezd Atlastól" field with mic and „+", and unfolds on scroll back or tap.
- **Parity was the build rule, not an afterthought.** Every page is a drop-in over the existing stores and
  actions; no backend, contract or schema was touched; every function of the audits has a row in `parity/*.md`.
- **Dark is the same stall after sunset**, not an inversion: pine ground, the same objects, lifted green and peach.
- **The objects carry meaning cheaply.** 56 cut-outs for $0.504 of the $1.00 cap; each area has its own family
  (bowl, dumbbell, notebook, pillow, scale, figure), so the eye finds the area before reading.

## 2. What is weak

| Weakness | Why it matters | What it would take |
|---|---|---|
| **Close to the reference.** The grocery kit's grammar (overflowing produce, „+" coins, price tags) is transposed almost one-to-one | A reviewer may read it as „a shop UI with health data"; uniqueness is lower than coherence | A second pass on the object language (fewer, larger, more editorial objects; a health-specific motif) |
| **Depth breaks the spell.** Only the five main pages, the score page, the energy ledger, the journal sheet and the weight sheet are in the new look; rooms, the meal page, Étel sub-pages, the capture panel, chat and settings keep the old look | Two taps in, the user lands in a different app | The deep pages are the next phase (§25 says not to start them before approval) |
| **Long pages.** Ma, Étel and Test are long scrolls of equal-weight slabs below the hero | Glance works, Explore gets tiring; folds help only on Étel/Test | Merge or fold lower Ma sections; a „more" layer per page |
| **Hero copy is the server's.** Some headlines are long (Test off-state runs 5–6 lines) or clash with the greeting („Jó estét, / Elég jó reggel") | The first thing the eye reads can be awkward | Shorter hero copy rules per page (copy work, not code) |
| **Motion is mostly inherited.** Tokens exist and the bar morph, zoom pushes and appear animations work, but there are no new shared-element transitions between pages | Motion scores lowest | Matched-geometry from tile → detail hero object; a day-change cross-fade |
| **Verification covers the main paths, not every control.** Real taps were walked (and recorded) for the bar fold/unfold, tab switches, week-strip and calendar day picks shared across pages, „vissza mára", score tile → score page → back, Napló „Írok egy sort" → typed → saved, Test Súly fold → Mérés → steppers; the rest was checked by screenshots from launch arguments | Wiring bugs can hide in the controls nobody tapped | One tap-through of every remaining control per page before any build-out |
| **Accessibility half proven.** Dynamic Type was checked at the largest accessibility size on all five pages (and three layout bugs fixed: tile rows, hero word break, Edzés chips); VoiceOver and Reduce Motion are in code (labels on every new control, 19 Reduce Motion branches) but were not walked through with the screen reader or the setting on | The done-checklist is not met for a shipped build | One VoiceOver and Reduce Motion pass per page |
| **Kit gaps solved locally.** Pages built their own trend card, meal card, job card, nudge slab and chip row | Drift starts on day one | Fold them into the kit before the next phase |

## 3. Score against §16 (honest, out of 100)

| Criterion | Weight | Score | Reason |
|---|---|---|---|
| Uniqueness | 15 | 10 | Distinct from today's app; too close to the reference's grammar |
| Coherence | 15 | 12 | One kit, one header, one bar, one day; deep pages still old |
| Usability | 20 | 15 | One primary action per page, shared day, folding bar, large text holds; long pages |
| Hierarchy | 15 | 11 | Hero → tiles → sections is clear; lower sections compete |
| Motion | 10 | 5 | Tokens + bar morph + zoom; no new shared-element work |
| Value communication | 15 | 11 | Price-tag numbers and Atlas notes say „compared with what"; some tiles still bare numbers |
| Technical | 10 | 8 | Drop-in over the existing stores, no backend change, all 1094 app tests pass; old sheets and one room calendar left behind |
| **Total** | **100** | **72** | |

## 4. Bugs found while checking (all fixed on the branch)

| Bug | Where | Fix |
|---|---|---|
| The five main pages showed plain white (dark: black) instead of the mint / pine ground — the navigation stack's root paints an opaque system background over everything behind it; every shot before the fix had it | `MentaShell` | each tab root paints its own `MTGround` |
| Text scrolled under the clock and the island | `MTPage` | a ground-coloured veil sized from the real safe area, shown as soon as the page scrolls |
| A detail page's back button sat mid-screen | `MTDetailPage` | the trailing slot is a fixed 44 × 44 frame |
| A lunch showed a gym weight plate (the „plate" object is a barbell plate) | Étel, Ma timeline | the meal fallback object is the bowl |
| Tile labels truncated to „Regenerá…" | `MTMetricTile` | the object moved to an overflowing corner, the label got the full width |
| At the largest text sizes the tiles truncated („Pont…"), the hero broke a word („tartományb-an") and the Edzés chips cut off | kit + Edzés | `MTTileRow` stacks, the hero object moves above the sentence, the chips stack |
| The weight sheet opened at 80,0 kg („−4,5 kg") on a phone that never typed a weight | Test weight sheet | it starts from the last weigh-in the page knows |

## 5. Known gaps left open (not fixed, by design or for the next phase)

- **Old sheets still say „Boop".** Sheets the new pages open unchanged (for example „Boop a tegnapodról" behind Ma's „Atlas a tegnapodról" row) keep the old name and look; renaming them touches the shared app, so it waits for the deep-page phase.
- **The Edzés room's own calendar** (with the movement-day marks) is no longer reachable; the shared calendar replaced it.
- **Preview data does not change by day.** Picking a past day changes the words („Így telt:", „erre a napra"), but the preview's numbers stay today's; the real app loads the day.
- **Hero copy:** the evening Ma hero can read „Jó estét, / Elég jó reggel" (the server's morning headline), and the Test off-state hero runs long.

## 5a. Follow-up 2026-12-14: show, don't write

The owner asked to cut the needless words on the five main pages and let gauges, bars and colour say a value's
direction, with icons for obvious buttons (design system §9a). Done on all five pages and the two save sheets: tile
captions became band gauges, progress toward goals became bars, state words became marks, „terem · sport" lines became
split bars, explanatory subtitles and the past-day date line went, and save / write / other day / chat / yes-no became
icons. Every removed word is still read by VoiceOver. Checked at normal and at the largest text size (two fixes: the
Edzés calendar icon moved beside „Indítom", and pills may wrap to two lines at accessibility sizes). Not walked with
VoiceOver itself. Hierarchy and value communication read better (less to read before the number); the risk is that a
few icon-only buttons (the weekly-learning „Rendben" check, the Napló catch-up arrow) are less obvious to a new user.

## 6. What I would do next (only after approval)

1. Tap-through of every remaining control, VoiceOver and Reduce Motion pass on the five pages; fix what it finds.
2. Shorter hero copy rules; fold the lower Ma sections.
3. Move the page-local cards into the kit.
4. Deep pages in order of traffic: meal page, Étel sub-pages, capture panel, rooms, chat.
5. One shared-element transition family (tile object → detail hero object).
