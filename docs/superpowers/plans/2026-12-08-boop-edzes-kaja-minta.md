# Edzés in the Kaja-minta look — Implementation Plan

> **For agentic workers:** executed inline (`superpowers:executing-plans`, munkamenet frame), one final most-capable
> review. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Every Edzés screen (tab, briefing, player, rest, technique steps, ceremony, summary, Mezociklus build /
start pages, block builder) wears the app-wide Kaja-minta look, with the owner's three spike rounds of player changes.

**Architecture:** App-only change. Edzés files switch from the kit's `VKCard` / `VKCardBackground` / `VKGlyphDisc`
to the Kaja types already on main (`KajaCard`, `KajaGlass`, `.kajaTint`, `KajaGlossIcon`, merged with
`mezo-r36n9.298`). 17 drawn icons go into the app catalog as `kaja-edzes-<name>`. The kit gets one change: `VKScale`
(used only by the player). The kit's glass move (`VKGlass`…) is not ours (§12.7).

**Tech Stack:** SwiftUI, iOS 26+, BoopKit (BoopDesign), xcodebuild tests.

**Spec:** `docs/superpowers/specs/2026-12-07-boop-vilagos-ujrahuzas-design.md` §12 (look canon) + the owner's spike
rounds 1–3 of 2026-12-08 (branch `spike/boop-edzes-minta`, commits `e969462ac`…`960607366`, simulator
„Boop · Edzés minta”) — the spike is the executable reference.

## Global Constraints

- Ground `VK.ground` #202125; glass per §12.2 (use `KajaGlass`, never re-declare its layers); training hue
  `VK.terheles` #FA8521 / `VK.terheles2` #FFC74D; special-set violet rgb(0.62, 0.52, 0.98).
- Drawn icons: `KajaGlossIcon(symbol:hue:size:art: "edzes-<name>")` → asset `kaja-edzes-<name>`; SF-symbol gloss
  only as a fallback.
- No production view duplicated from `Kaja*` / `KV*`; no edit to `ios/BoopKit/**` except `VKScale.swift`.
- Never emoji, never „Mezo” in a visible string; logic, data, saves, routes and texts unchanged except the three
  owner-changed controls below.
- Dynamic Type at the largest sizes, VoiceOver labels and adjustable actions kept, 44 pt targets, reduced motion =
  no slide animations.

## Review Focus

1. Largest Dynamic Type: the scale's neighbour numbers must not squeeze the main number — neighbours hidden from
   `.accessibility1` up (test in Task 2).
2. Range edges: 0 kg / 1 rep / 60 reps — a neighbour outside the range is blank and not tappable (Task 2 test).
3. The half-rep wheel inside the player's scroll view: a vertical drag on the wheel moves the count, not the page
   (checked in the simulator, Task 3).
4. Haptics only on his own change (drag, neighbour tap, wheel), never when the page prefills a value (Task 2 test via
   the pure commit function returning whether it changed).
5. A technique set with no technique steps (plain challenge / partials only) still logs; the removed pre-start step
   card must not hide the „Különleges szett jön” head (simulator check, Task 3).

---

### Task 1: Drawn icons and the Kaja glass on every Edzés screen

**Files:**
- Create: `ios/Boop/Assets.xcassets/Edzes/**` (17 `kaja-edzes-<name>.imageset`, from the spike commit `4bd5f5ef9`),
  `docs/design_2.0/prototypes/boop-ios-spike/edzes/ikonok/*.svg` (sources)
- Create: `ios/Boop/Edzes/EdzesArt.swift`
- Modify: every file under `ios/Boop/EdzesFul/`, `ios/Boop/Edzes/`, `ios/Boop/EdzesTerv/` that uses `VKCard`,
  `VKCardBackground`, `VKGlyphDisc`, `VKWGlyph`, `EdzesFulGlyphOrb` or a tinted icon circle
- Test: `ios/BoopTests/EdzesArtTests.swift`

**Interfaces:**
- Produces: `enum EdzesArt { static func name(for symbol: String) -> String? }` (SF Symbol → `edzes-<name>`, the
  spike's map: dumbbell(.fill)→dumbbell, figure.strengthtraining.traditional→barbell, calendar(.badge.plus)→calendar,
  figure.run / shoe.fill / figure.volleyball→run, timer / stopwatch.fill→timer, arrow.left.arrow.right /
  arrow.triangle.2.circlepath→swap, forward.fill / forward.end.fill→skip, medal(.fill)→medal, trophy.fill→trophy,
  flame.fill→flame, bolt.fill→bolt, star.fill→star, sparkles→spark, note.text→note, chart.bar.fill→blocks,
  checkmark.circle.fill→check, play.fill→play); `func edzesIcon(_ symbol: String, hue: Color, size: CGFloat) -> KajaGlossIcon`;
  `struct EdzesCardHead` (same parameters as `VKCardHead`, drawn icon 24 pt).

- [ ] Test `EdzesArtTests.mapsKnownSymbols`: `name(for: "dumbbell.fill") == "edzes-dumbbell"`, `"sparkles" → "edzes-spark"`,
  `"xmark" → nil`; `everyMappedArtHasAnAsset`: `UIImage(named: "kaja-" + name)` non-nil for every mapped name.
- [ ] Run → FAIL; implement `EdzesArt.swift`; run → PASS.
- [ ] Replace in the three folders: `VKCard {` → `KajaCard {` (padding kept), `VKCardBackground(radius: r)` →
  `KajaGlass(radius: r)`, `VKGlyphDisc(icon:hue:size:)` → `edzesIcon(icon, hue:, size: size * 0.6)` in a `size` frame,
  `VKWGlyph` body → `edzesIcon(vkWSymbol(name), hue: color, size: size * 0.92)`, `EdzesFulGlyphOrb` and the
  week-plan buttons → `edzesIcon` (spike sizes: orb icon `size * 0.62`, button icon 17 in a 30 frame), Edzés
  `VKCardHead` call sites → `EdzesCardHead` (Mezociklus head uses `chart.bar.fill`).
- [ ] Build; walk the Edzés tab, briefing, Mezociklus page, block builder in the simulator against the spike.
- [ ] Commit `feat(ios): Edzés in the Kaja-minta look — glass and drawn icons (mezo-r36n9.288.17)`.

### Task 2: The scale — equalizer strip, two faint neighbours a side, a tick per step

**Files:** Modify `ios/BoopKit/Sources/BoopDesign/Vilagos/VKScale.swift`; Test
`ios/BoopKit/Tests/BoopDesignTests/VKScaleTests.swift`

**Interfaces:**
- Produces: `static func VKScale.neighbours(of value: Double, step: Double, range: ClosedRange<Double>, count: Int) -> [Double?]`
  (2·count entries, below then above, `nil` outside the range);
  `static func VKScale.snap(_ raw: Double, step: Double, range: ClosedRange<Double>) -> Double`.

- [ ] Tests: `neighbours(of: 12.5, step: 0.5, range: 0...300, count: 2) == [11.5, 12, 13, 13.5]`;
  `neighbours(of: 0, step: 0.5, range: 0...300, count: 2) == [nil, nil, 0.5, 1]`;
  `neighbours(of: 60, step: 1, range: 1...60, count: 1) == [59, nil]`; `snap(12.74, step: 0.5, range: 0...300) == 12.5`;
  `snap(-3, step: 1, range: 1...60) == 1`.
- [ ] Run → FAIL; implement; run → PASS.
- [ ] Body as the spike (`960607366`): number row = neighbours (2 a side when the row is ≥ 190 pt wide, else 1; none
  at `.accessibility1`+), far ones 32 % / 16 % opacity, near 42 % / 30 %, plan dot under the near one toward the
  plan; strip 22 pt Canvas in `VKTickBar` style (current tick hue + glow 0.9/r5, plan→value ticks hue 55 % + glow,
  others white 12 % / major 22 %, ends faded); `UISelectionFeedbackGenerator().selectionChanged()` inside the commit
  path only when the value changed; the old `sensoryFeedback` line removed.
- [ ] Run `BoopDesignTests`; commit `feat(ios): scale with neighbours, equalizer strip and a tick per step (mezo-r36n9.288.17)`.

### Task 3: Player — plan head, set rows, rest equalizer, half-rep wheel, no pre-start step list

**Files:** Modify `ios/Boop/Edzes/WorkoutPlayer.swift`, `VKWorkoutParts.swift`, `PlayerTechnique.swift`; Test
`ios/BoopTests/PartialsWheelTests.swift`

**Interfaces:**
- Produces: `static func PartialsWheel.count(start: Int, dragHeight: CGFloat, rowHeight: CGFloat) -> Int`
  (drag up = more, never below 0); `VKSetRow(…, special: Bool = false, …)`.

- [ ] Tests: `count(start: 3, dragHeight: -92, rowHeight: 46) == 5`; `count(start: 1, dragHeight: 200, rowHeight: 46) == 0`.
- [ ] Run → FAIL; implement `PartialsWheel` (spike); run → PASS.
- [ ] Port from the spike: `planLine` → the lit plan head (icon blocks / spark, „A terv erre a szettre” /
  „Különleges szett jön”, set n / total, „csúcsod” in gold, three glass chips, per-set progress capsules);
  `VKSetRow` glass + leading wash (now 30 %, done 16 %: terheles / better / gold / worse; special violet + dashed
  border while waiting) and drawn verdict icons (medal, spark, check); `VKRestBar` and `TechniqueStepCard`
  countdown → `VKTickBar` (30 / 24 pt); `PartialsCounter` ring and ± → `PartialsWheel` with the caption and
  „görgesd felfelé minden ismétlésnél”, `.sensoryFeedback(.selection, trigger: count)`; delete the pre-start
  `TechniqueStepCard` block on the lift screen.
- [ ] Simulator: one exercise to the technique set (no step list before it, steps once it runs), a rest, the
  challenge exercise's half reps (wheel drags, page does not scroll), finish → ceremony → summary.
- [ ] Commit `feat(ios): player plan head, set rows, rest equalizer, half-rep wheel (mezo-r36n9.288.17)`.

### Task 4: Gates, docs, merge, phone, Notion

- [ ] `xcodebuild test` for BoopKit and Boop (README commands); only the known date-fixture reds of
  `mezo-r36n9.290/.291` may fail.
- [ ] `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` → 0 errors / 0 stale.
- [ ] Docs: `docs/features/boop-ios.md` (Edzés look + the three controls), handbook
  `docs/boop-handbook/07-edzes/03-edzeslejatszo.md` and `21-edzes-ful.md`, `_jegyek.json` row, `_dontesek.json`
  rows (scale neighbours + equalizer, half-rep wheel, no pre-start step list, drawn Edzés icons), `_kiadasok.json`
  row after the merge.
- [ ] Final most-capable fresh review of the branch; fix Critical/Important.
- [ ] `git fetch && git rebase origin/main` → detached `--no-ff` merge → `git push origin HEAD:main`; regenerate
  CODEMAP after the merge; fast-forward the primary checkout.
- [ ] `ios/scripts/install-on-phone.sh`; walk Edzés on the phone (feel the scale ticks).
- [ ] One Notion sync (`boop-notion-sync` worker), `check-beads-backup --fix`, push, close the issue, delete the
  spike simulator and the spike branch stays unmerged; Hungarian report.

## Kész, ha…

- [ ] Every Edzés screen (tab, Eligazítás, player, rest, technique steps, ceremony, summary, Mezociklus építése /
  indítása, block builder) shows Kaja glass cards and drawn icons, side by side matching the approved spike.
- [ ] Scale: two faint numbers a side (one on narrow cards, none at the largest text), equalizer strip, a tick per
  step on the phone; half reps scroll up/down with faint numbers and a tick; rest countdown is the equalizer; no step
  list before a special set; the special set shows violet in the list.
- [ ] Every control and data field of the touched screens still there; VoiceOver adjusts the scale and the wheel;
  largest Dynamic Type and the smallest iPhone width do not clip; reduced motion respected.
- [ ] Tests green (except the tracked date-fixture reds), CODEMAP, lint-docs 0/0, docs + handbook + Notion synced.
- [ ] Merged to main, installed on the phone and walked through.

## Amire most adsz engedélyt

- Merge to main and push (no server change, no deploy).
- One shared kit file changes: the scale (`VKScale`), used only by the workout player; no other session owns it.
- Install on your phone at the end (the phone must be unlocked; if it is locked, everything else finishes and the
  install is the one thing left).
- No production data change, no cost.
