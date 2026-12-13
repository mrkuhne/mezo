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
| **Verification is shallow.** Most flows were checked by screenshots from launch arguments; taps were exercised only in the recorded flows | Wiring bugs can hide behind good pictures | One tap-through per page with the simulator tool before any build-out |
| **Accessibility not proven.** Labels exist on the new controls and layouts stack at accessibility sizes in code, but Dynamic Type, VoiceOver and Reduce Motion were not walked through | The done-checklist is not met for a shipped build | One accessibility pass per page (it is a prototype gate, not a ship gate) |
| **Kit gaps solved locally.** Pages built their own trend card, meal card, job card, nudge slab and chip row | Drift starts on day one | Fold them into the kit before the next phase |

## 3. Score against §16 (honest, out of 100)

| Criterion | Weight | Score | Reason |
|---|---|---|---|
| Uniqueness | 15 | 10 | Distinct from today's app; too close to the reference's grammar |
| Coherence | 15 | 12 | One kit, one header, one bar, one day; deep pages still old |
| Usability | 20 | 14 | One primary action per page, shared day, folding bar; long pages, flows little exercised |
| Hierarchy | 15 | 11 | Hero → tiles → sections is clear; lower sections compete |
| Motion | 10 | 5 | Tokens + bar morph + zoom; no new shared-element work |
| Value communication | 15 | 11 | Price-tag numbers and Atlas notes say „compared with what"; some tiles still bare numbers |
| Technical | 10 | 7 | Drop-in, builds, no backend change; see tests and known bugs in the README |
| **Total** | **100** | **70** | |

## 4. What I would do next (only after approval)

1. Tap-through and accessibility pass on the five pages; fix what it finds.
2. Shorter hero copy rules; fold the lower Ma sections.
3. Move the page-local cards into the kit.
4. Deep pages in order of traffic: meal page, Étel sub-pages, capture panel, rooms, chat.
5. One shared-element transition family (tile object → detail hero object).
