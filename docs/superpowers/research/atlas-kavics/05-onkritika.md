# ATLAS · Kavics — honest self-critique and scoring

> Part of the Kavics experiment (`design/atlas-kavics`, issue `mezo-r36n9.435`). Written by the experiment itself,
> so read it as a self-assessment, not a jury verdict.

## 1. What works

- **One rule a newcomer can learn in a minute:** raised = you can press it, flat = read it, pressed-in = it holds a
  value. It is applied on all five pages and their detail pages, so the interface explains itself.
- **Calm at the top, depth on request.** Every page opens with one hero and its single most important action; the
  rest follows in numbered sections; the deepest material (timeline, glucose curve, factors) sits in expanders.
- **A family, not five apps.** Same header row, same week strip, same section rhythm, five quiet hues of equal
  weight. Switching tabs feels like turning pages of one book.
- **The bar behaves as briefed:** the five tabs fold into the active tab's icon and the Atlas pebble grows into the
  „Kérdezd Atlastól” field in one interruptible spring, and come back on the way up.
- **Real data paths only.** Every view reads the stores and closures the old page used; nothing is mocked outside
  DEBUG fixtures; no AI contract or backend code changed.
- **Light and dark from one token set**, both checked on every page.
- **Cheap, coherent artwork:** seven matte still lifes for 0.43 USD, with a vector fallback.

## 2. What is weak or unfinished

- **Taps were never exercised.** The simulator could not be driven by touch in this run; navigation was verified by
  code reading and DEBUG flags. A hands-on walk-through (every button, every sheet, back swipes) is the first thing
  to do before any adoption.
- **Accessibility only partly checked:** labels were carried over and layouts switch at accessibility sizes in code,
  but VoiceOver, Reduce Motion and the largest Dynamic Type sizes were not walked through (Étel AX XL top only).
- **Deep sub-pages keep the Világos look** (Szokások room, Rutin, Alvás, Súly, meal page, workout player, most
  sheets). Inside the approved scope (stop at the approval point), but the jump from ivory Kavics to the grey
  Világos sub-pages is visible.
- **Density on Ma and Étel.** Both are long; the bento helps, but Étel's eight sections still ask for a lot of
  scrolling. A real user test should decide which sections earn a place above the fold.
- **Some gauges lost a nuance:** Terhelés's target band and the Edzés load dials' optimal band are text only, not
  drawn on the ring (a band arc for `KVRing` is the obvious next kit piece).
- **Three still lifes are not clean** (extra pebbles, slight gloss on the kettlebell); a second 0.10–0.20 USD round
  would fix them.
- **Small parity deviations** (listed in `04-funkcio-audit.md`): Étel's g / % toggle merged into one line; Ma's
  meal macro chips in the timeline dropped; Napló's missed pebble not itself tappable; Edzés fact icons dropped.
- **Machine load** (ten experiments building at once) meant one build could take over an hour, so the polish round
  was shorter than planned.

### After the text diet (2026-12-14)

- Fewer words make some blocks lean on icons alone: Étel's Minőség tiles (rosette / pulse), Napló's caffeine and
  alcohol steppers (cup / glass), Edzés's low-load arrow (neutral grey). A hands-on check should decide whether one
  word returns there.
- Test's off-state arrow direction is derived from the status words the data already carries (Magasabb / Rövidebb
  …); with no matching word a „!” shows. A direction field from the data would be cleaner.
- Ma ended at −33 % (target ~40 %): Atlas's morning message is content and stayed whole.
- VoiceOver output of the new labels, the largest Dynamic Type sizes and several states (offline, error, past day,
  missed check-in, pending meal jobs) were not looked at after the diet.

## 3. Tests

Run on the final code (2026-12-13, simulator iPhone 17 Pro Max, iOS 26):

- **Boop app tests:** `** TEST SUCCEEDED **`.
- **BoopKit package tests:** 2090 tests in 221 suites; on the first run 4 timing-sensitive checks in three
  `BoopCore` suites failed (`MorningClientTests`, `LearningPauseTests`, `SportStoreTests`) while the machine ran at a
  load average of ~600 (ten experiments building). Re-run alone at normal load: all 31 pass. None of them touch
  code this experiment changed.
- `node scripts/gen-codemap.mjs`: current; `node scripts/lint-docs.mjs`: PASS. Changed tests: `VilagosKitTests.tabsInOrder` (five tabs with Étel) and
`HiddenAreasTests.coreRoomsLandOnTheirTab` (food lands on the Étel tab, a deeper food page opens over it).

## 4. Scoring against the brief (§16), self-assessed

| Criterion | Weight | Score (0–10) | Why |
|---|---|---|---|
| Visual quality and originality | 15 % | 8 | A distinct, calm, tactile identity with its own signatures; the reference is translated, not copied |
| Information architecture and clarity | 15 % | 7.5 | Clear Glance → Explore → Deep on every page and one header for all; Ma and Étel remain long |
| Functional parity | 20 % | 7.5 | Every block mapped and fed from the same sources; a few small deviations; taps unverified |
| Design system consistency | 15 % | 8.5 | One token set, one relief rule, one section rhythm across five pages and detail pages |
| Motion and interaction | 10 % | 7 | The bar morph, week slide, gauge fills, staggered entrance, in-place details; not motion-reviewed by hand |
| Accessibility and light / dark | 15 % | 6.5 | Both looks done; labels kept; large type, VoiceOver, Reduce Motion not walked through |
| Artwork and assets | 10 % | 7 | Coherent, cheap, with fallback; three pictures need a cleaner round |
| **Weighted total** | | **≈ 7.5 / 10** | |

## 5. If this direction is chosen — the next steps, in order

1. A hands-on walk-through on a phone: every control, every sheet, back swipes, keyboard, VoiceOver, AX sizes.
2. The band arc for `KVRing` (Terhelés target, load optimal band).
3. Re-tint the Világos tokens to the Kavics ground so untouched sub-pages stop jumping, then redesign the deep
   pages one area at a time.
4. A cleaner second round of three still lifes.
5. Cut Étel to five sections above the fold after a short user test.
