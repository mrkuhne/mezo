# Boop Étel — meal page Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (inline, the munkamenet default) to
> implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> **Plan approved by the owner, 2026-11-29** („Igen, jó a terv”). The look was approved earlier (#156, first recorded as #144, then #147). Execute inline,
> in a new al-session started by the fő session.

**Goal:** The logged meal's page gets the recipe page's style, all eight dimensions, and a tappable blood-sugar card.

**Architecture:** iOS only. The web's blood-sugar rule becomes a pure `BoopCore` function, with its tests ported
first. The recipe card's parts move into shared views that both pages use. The meal page is then rebuilt from them,
with one sheet for both kinds of drawer.

**Tech Stack:** SwiftUI iOS 26, Swift Testing, Napkelte kit (`BoopDesign`).

**Spec:** `docs/superpowers/specs/2026-11-29-boop-etkezes-oldal-design.md` · bd `mezo-r36n9.227` · decisions #140,
#143, #156. Visual reference (**never merge**): `git show origin/spike/boop-meal-page:ios/Boop/Etel/<file>` for
`GlucoseSpike.swift`, `MealScoreSpike.swift` and `MealDetailPage.swift`. **The spec wins over the spike.**

## Global Constraints

- Out: meals opened from Napló or Hét, server/API/scoring changes, `.229`'s colour refresh, a card for general tips.
- Napkelte; no emoji; never „Mezo”. „Magas” is lilac `Color(red: 0.73, green: 0.65, blue: 0.96)`, never an error look.
- Never an index value, a glucose number or „glikémiás”. The curve has no value axis.
- Web rule and texts verbatim. The only differences are unknown fibre → „nincs adat” and the close button „Kész”.
- All eight dimensions always, in `etelDimensionOrder`, with the app's Hungarian names, never the server's labels.
- The recipe page changes only in its macro percents.
- Use `NKAreaSubPage`; do not edit kit files (`.230` owns them). Re-read the Owns lists of `.229` and `.230` first.
- `Meal` is ambiguous in the app target: write `BoopCore.Meal` there.

## Review Focus

1. **Known 0 g fibre against unknown fibre** → „0 g” against „nincs adat”. Task 1.
2. **A meal with no items, or a real 0 g of carbs** → no card; a real 0 g gives „alacsony”. Task 1.
3. **A score without an envelope, or no score** → the page still shows eight tiles, no invented verdict. Task 3.
4. **Real percent values (31) in the macro drawer** → „31%” and a 31 % bar, not „3100%”. Task 2.
5. **Dragging either drawer down** → only the drawer closes. Task 3 (hosted test, both kinds).

---

### Task 1 (1/4): The blood-sugar rule in BoopCore

**Files:**
- Create: `ios/BoopKit/Sources/BoopCore/Etel/GlucoseResponse.swift`
- Test: `ios/BoopKit/Tests/BoopCoreTests/GlucoseResponseTests.swift`

**Interfaces — produces:**

```swift
public enum GlucoseLevel: CaseIterable, Equatable, Sendable { case low, mid, high
    public var word: String      // alacsony · közepes · magas
    public var headline: String  // fuel-etkezes.hu.ts glu.headline
    public var shape: String }   // glu.shape
public struct GlucoseFact: Equatable, Sendable { public let label: String, value: String }
public struct GlucoseExpectation: Equatable, Sendable { public let energy: String, back: String, hunger: String }
public struct GlucoseImprove: Equatable, Sendable { public let steps: [GlucoseTip]; public let result: GlucoseLevel }
public struct GlucoseResponse: Equatable, Sendable {   // no stored index
    public let level: GlucoseLevel, sugarEstimated: Bool, facts: [GlucoseFact], tip: GlucoseTip
    public let expect: GlucoseExpectation, improve: GlucoseImprove? }
public enum GlucoseNext: Equatable, Sendable { case coach([GlucoseTip]), computed(GlucoseImprove) }

public func glucoseResponse(c: Double?, sugarG: Double?, fiberG: Double?, p: Double?, f: Double?) -> GlucoseResponse?
public func glucoseResponse(of meal: Meal) -> GlucoseResponse?
public func glucoseNext(_ r: GlucoseResponse, coachTips: [GlucoseTip]?) -> GlucoseNext?
```

- [x] **Step 1: Port every case of `glycemicBand.test.ts`**, with the same numbers and expected texts. Read it with
  `git show 'a88c6327a^:frontend/src/features/fuel/logic/glycemicBand.test.ts'`. It covers the band edges (with
  c 100 and sugar 0, fibre 24.05 → low, 24 → mid, 18.05 → mid, 18 → high), unknown carbs → nil, estimated and known
  sugar, the four facts, every tip, the banned and blaming words (check the `improve` texts too), and `improve`.
- [x] **Step 2: Add the app's own cases:**

```swift
private func fiber(_ r: GlucoseResponse?) -> String? { r?.facts.first { $0.label == "rost" }?.value }

@Test func unknownFibreReadsNoData_butKeepsTheBand() {
    let unknown = glucoseResponse(c: 60, sugarG: 10, fiberG: nil, p: 20, f: 10)
    let zero = glucoseResponse(c: 60, sugarG: 10, fiberG: 0, p: 20, f: 10)
    #expect(fiber(unknown) == "nincs adat" && fiber(zero) == "0 g")
    #expect(unknown?.level == zero?.level && unknown?.improve == zero?.improve)
}
@Test func notFiniteCountsAsUnknown() {
    #expect(glucoseResponse(c: .nan, sugarG: 1, fiberG: 1, p: 1, f: 1) == nil)
    #expect(glucoseResponse(c: 60, sugarG: .infinity, fiberG: .nan, p: 20, f: 10)?.sugarEstimated == true)
}
@Test func zeroCarbsIsKnown() { #expect(glucoseResponse(c: 0, sugarG: 0, fiberG: nil, p: 0, f: 0)?.level == .low) }
private func item(sugar: Double?, fibre: Double?) -> MealItem {
    MealItem(name: "x", source: "estimate", amount: 1, unit: "g", contribution: Macros(kcal: 0, p: 0, c: 0, f: 0), fiberG: fibre, sugarG: sugar)
}
private func meal(_ items: [MealItem]) -> Meal {
    Meal(id: UUID(), slot: "lunch", loggedAt: Date(), mealDate: "2026-11-29", title: nil,
         macros: Macros(kcal: 500, p: 20, c: 60, f: 10), score: nil, items: items)
}
@Test func mealSumsKnownItems_andNoItemsMeansNoCard() {
    #expect(glucoseResponse(of: meal([])) == nil)
    let some = glucoseResponse(of: meal([item(sugar: 8, fibre: nil), item(sugar: nil, fibre: 3)]))
    #expect(some?.sugarEstimated == false && fiber(some) == "3 g")
    let none = glucoseResponse(of: meal([item(sugar: nil, fibre: nil)]))
    #expect(none?.sugarEstimated == true && fiber(none) == "nincs adat")
}
@Test func nextPrefersTheCoach() throws {
    let high = try #require(glucoseResponse(c: 110, sugarG: 48, fiberG: 12, p: 21, f: 6))
    let low = try #require(glucoseResponse(c: 20, sugarG: 2, fiberG: 8, p: 30, f: 20))
    let tip = GlucoseTip(title: "t", body: "b")
    #expect(glucoseNext(high, coachTips: [tip]) == .coach([tip]))
    #expect(glucoseNext(high, coachTips: nil) == high.improve.map(GlucoseNext.computed))
    #expect(glucoseNext(high, coachTips: []) == nil)
    #expect(glucoseNext(low, coachTips: [tip]) == nil && glucoseNext(low, coachTips: nil) == nil)
}
@Test func equalGainsKeepTheWebsOrder() {   // fibre 10; half sweet and smaller side tie at 9 for second place
    let r = glucoseResponse(c: 78, sugarG: 18, fiberG: 0, p: 30, f: 0)
    #expect(r?.improve?.steps.map(\.title) == ["Rost mellé", "Feleannyi édes rész"])
}
```

- [x] **Step 3: Run the BoopKit command** (*Gates*) with `-only-testing:BoopCoreTests/GlucoseResponseTests` added.
  Expected: a compile failure, because the functions do not exist yet.
- [x] **Step 4: Implement.** Port `indexOf`, `levelOf`, `candidates` and `improveFor` in the same order of operations,
  and apply the best two swaps in sequence. Sort by (gain descending, original position), because Swift's `sorted`
  does not promise to be stable. Use half-up rounding in the facts. Keep all texts in this file. No index may be
  public or stored.
- [x] **Step 5: Re-run.** Expected: all pass, and **the number of tests run is above zero**.
- [x] **Step 6: Commit** `feat(boop): blood-sugar response rule ported from the web app (mezo-r36n9.227)`.

### Task 2 (2/4): Shared score blocks and one dimension drawer

**Files:**
- Create: `ios/Boop/Etel/ScoreBlocks.swift`
- Rename: `ios/Boop/Etel/RecipeDimensionDetail.swift` → `ScoreDimensionDetail.swift` (`git mv`)
- Modify: `ios/Boop/Etel/RecipeScoreCard.swift`, `RecipeDetail.swift`, `ios/Boop/Connect/PreviewTransport.swift`
  (macro fixtures), `ios/BoopKit/Tests/BoopCoreTests/FoodRecipeClientTests.swift` (its 0.31/0.42/0.27 fixture)
- Test: `ios/BoopTests/ScoreBlocksTests.swift`; existing `RecipeScoreLogicTests`, `RecipeDetailPageTests`

**Interfaces — consumes** `DimensionEntry`, `dimensionExtremes`, `recipeBreakdownRows`, `dimensionExplanation`.
**Produces:**

```swift
enum ScoreSubject { case recipe, meal }
enum ScoreDimensionLook { static func short(_ e: DimensionEntry) -> String; static func glyph(_ id: String) -> String }
func macroShare(_ percent: Double) -> (text: String, fraction: Double)
func scoreDimensionWhy(_ e: DimensionEntry, subject: ScoreSubject) -> String
struct Rosette: View        // entries: [DimensionEntry], score: Int?, label: String
struct ScoreHeroCard<Extra: View>: View // entries, score: Int?, verdict, confidence: Double?, trailing, rosetteLabel, @ViewBuilder extra
struct ScoreTilesCard: View // entries, weakest: String?, strongest: String?, onOpen: (DimensionEntry) -> Void
struct EtelIngredientRow: View // name: String, amount: String, detail: String? = nil
struct ScoreDimensionDetail: View // entry, subject, isWeak, isStrong, tips: [MealImprove], note: String?, close
```

- [x] **Step 1: Write the failing tests:**

```swift
@Test func macroSharesArriveAsWholePercents() {
    #expect(macroShare(31).text == "31%")
    #expect(abs(macroShare(31).fraction - 0.31) < 0.001)
}
@Test func contextHasItsOwnNameAndGlyph() {
    let e = DimensionEntry(id: "context", name: "Napi helyzet", points: 80, dimension: nil)
    #expect(ScoreDimensionLook.short(e) == "Napi helyzet" && ScoreDimensionLook.glyph("context") == "clock-ink")
}
@Test func degradedMealKeepsTheServersReason_missingOneSaysWhatIsMissing() {
    let d = ScoreDimension(id: "nova", label: "Processing", weight: 0, score: 0, detail: "Nincs NOVA-adat.")
    let degraded = DimensionEntry(id: "nova", name: "Feldolgozottság", points: nil, dimension: d)
    let missing = DimensionEntry(id: "nova", name: "Feldolgozottság", points: nil, dimension: nil)
    #expect(scoreDimensionWhy(degraded, subject: .meal) == "Nincs NOVA-adat.")
    #expect(scoreDimensionWhy(degraded, subject: .recipe).hasPrefix("Még tanulom: ennél a receptnél"))
    #expect(scoreDimensionWhy(missing, subject: .meal).hasPrefix("Ennél az étkezésnél még nincs pontszám"))
}
```

- [x] **Step 2: Run the Boop command** with `-only-testing:BoopTests/ScoreBlocksTests`. Expected: a compile failure.
- [x] **Step 3: Move, do not copy,** `Rosette` with `Petal`, `ScoreBar`, the hero, the tiles and the ingredient row
  into `ScoreBlocks.swift`. `RecipeDimensionLook` becomes `ScoreDimensionLook`.
  - `Rosette`: `score == nil` draws „—”; an entry without points draws the stub petal; `label` is the whole VoiceOver
    text. The recipe passes „A recept pontszáma N”, the meal „Az étkezés pontszáma N” or „Az étkezésnek még nincs
    pontszáma”.
  - Hero: no reliability row when `confidence == nil`. `extra` holds the recipe's fit pills, summary and „Boop most
    írja…” line; for a meal, its summary.
  - Tiles: VoiceOver says `entry.name` with the points or „nincs adat”. The tap area is the whole tile
    (`contentShape`). A missing tile still opens its drawer.
  - The recipe passes `recipeBreakdownRows(b)`; its selected drawer becomes a `DimensionEntry`.
- [x] **Step 4: Generalise the drawer.** The title is `entry.name`. `subject` picks the wording: „a recept” / „az
  étkezés” leggyengébb or legerősebb pontja, and „az adag” / „a tányér” N%-át láttam. MIT MÉR uses
  `recipeDimensionMeasures` for recipes. For meals, move the „what” texts of `dimensionExplanation` into
  `mealDimensionMeasures(_ id: String) -> String`, so a missing dimension has its text too;
  `dimensionExplanation` calls it. Show the macro rows through `macroShare`. Show weight, coverage, numbers and
  sources only when there is a `ScoreDimension`.
- [x] **Step 5: Correct every macro fixture to whole percents** (`"ratioP":28`, test `31`). Before relying on the
  recipe fix, check a real envelope with a read-only `SELECT` or a backend test (a recipe is scored on every read,
  so it may have no stored row). Record which one you used.
- [x] **Step 6: Run** `ScoreBlocksTests`, `RecipeScoreLogicTests` and `RecipeDetailPageTests`. Expected: all pass.
  Compare recipe page screenshots from before and after: only the macro percents may differ.
- [x] **Step 7: Commit** `refactor(boop): share the score blocks and the dimension drawer (mezo-r36n9.227)`.

### Task 3 (3/4): The meal page

**Files:**
- Create: `ios/Boop/Etel/GlucoseViews.swift`, `ios/Boop/Etel/MealScoreLogic.swift`
- Modify: `ios/Boop/Etel/MealDetailPage.swift`, `ios/Boop/Connect/PreviewTransport.swift`, `ios/README.md` (flags),
  `ios/Boop/Etel/MealCard.swift` (delete `MealCard` and `MealDetail` only)
- Test: `ios/BoopTests/MealScoreLogicTests.swift`, `ios/BoopTests/MealDetailPageTests.swift`

**Interfaces — consumes** everything from Tasks 1–2, plus `dimensionRow(meal)`. **Produces:**

```swift
func mealPagePoints(_ meal: BoopCore.Meal) -> Int?                        // mealPoints, else the envelope's value
func mealVerdict(_ meal: BoopCore.Meal, coach: MealCoach?) -> String
func mealSummary(_ meal: BoopCore.Meal, coach: MealCoach?) -> String?
enum MealDrawer: Identifiable { case dimension(DimensionEntry), glucose; var id: String { get } }
struct GlucoseCurve: View  // level: GlucoseLevel
struct GlucoseCard: View   // response: GlucoseResponse, open: () -> Void
struct GlucoseDetail: View // response: GlucoseResponse, coachTips: [GlucoseTip]?, close: () -> Void
```

- [x] **Step 1: Write the failing logic tests:**

```swift
private func meal(score: Double?, breakdown: MealBreakdown? = nil) -> BoopCore.Meal {
    BoopCore.Meal(id: UUID(), slot: "dinner", loggedAt: Date(), mealDate: "2026-11-29", title: "Étel",
                  macros: Macros(kcal: 500, p: 30, c: 50, f: 15), score: score, breakdown: breakdown)
}
private func envelope(tagline: String?) -> MealBreakdown {
    MealBreakdown(value: 0.6, confidence: 1, tagline: tagline, summary: "Az étkezésé", dimensions: [])
}
@Test func verdictAndSummary_takeTheFirstNonBlankText() {
    let m = meal(score: 0.6, breakdown: envelope(tagline: "Az étkezésé"))
    #expect(mealVerdict(m, coach: MealCoach(mealId: m.id, tagline: "Boopé", summary: " ")) == "Boopé")
    #expect(mealVerdict(m, coach: MealCoach(mealId: m.id, tagline: "  ")) == "Az étkezésé")
    #expect(mealSummary(m, coach: MealCoach(mealId: m.id, summary: " ")) == "Az étkezésé")
    #expect(mealSummary(meal(score: 0.6), coach: nil) == nil)
}
@Test func fallbackVerdicts_followTheBands() {
    #expect(mealVerdict(meal(score: 0.80), coach: nil) == "Erős étkezés.")
    #expect(mealVerdict(meal(score: 0.79), coach: nil) == "Jó alap.")
    #expect(mealVerdict(meal(score: 0.60), coach: nil) == "Jó alap.")
    #expect(mealVerdict(meal(score: 0.59), coach: nil) == "Van rajta mit javítani.")
}
@Test func withoutAScore_noVerdictIsInvented_andEightTilesStay() {
    let m = meal(score: nil)
    #expect(mealPagePoints(m) == nil && dimensionRow(m).count == 8)
    #expect(mealVerdict(m, coach: nil) == "Ehhez az étkezéshez még nincs pontszám.")
    #expect(mealPagePoints(meal(score: 0.41)) == 41 && dimensionRow(meal(score: 0.41)).count == 8)
}
```

- [x] **Step 2: Write the failing hosted tests** on the pattern of `RecipeDetailPageTests` (serialized suite,
  `UIWindow` host, `defer` that resets `UserDefaults`). Host `MealDetailPage` in a `fullScreenCover`, with the
  preview meal from `-etelDay photo`:
  `testDimensionDrawer_closesWithoutClosingTheMeal` (`mealDim` = `context`) and
  `testGlucoseDrawer_closesWithoutClosingTheMeal` (`mealDim` = `glucose`). Each checks that the drawer has a
  `sheetPresentationController`, and that after dismissing it `cover.open` is true and the page is still presented.
- [x] **Step 3: Run both suites.** Expected: a compile failure. Add stub signatures, and run again to see the tests
  themselves fail.
- [x] **Step 4: Implement the logic, then `GlucoseViews`,** from `GlucoseSpike.swift`:
  - the exact `GLY_CURVE` paths, fill back to `(232, 78)` and `(8, 78)`; labels „evés · +1 ó · +2 ó · +3 ó” only;
    colours low `EtelPalette.main`, mid `EtelPalette.honey`, high lilac;
  - card: „VÉRCUKOR-VÁLASZ”, the word, a chevron and the curve in one button. VoiceOver says „Vércukor-válasz:
    <word>”, with the hint „Megnyitja a részletes magyarázatot”. The card's drawing is hidden from VoiceOver; in the
    drawer it reads „A várható vércukor-válasz alakja három órán át: <shape>”;
  - drawer, in the spike's order: heading, curve, facts, estimate note when `sugarEstimated`, MIT ÉRZEL MAJD, MOST,
    LEGKÖZELEBB ÍGY LESZ LAPOSABB (from `glucoseNext`), closing note, „Kész”. An 85 % sheet, no curve animation.
- [x] **Step 5: Rebuild `MealDetailPage`** in spec §3's order. `MealScoreLogic` supplies the words, and `dimensionRow`
  always supplies the eight tiles. `dimensionExtremes` gets only the dimensions in `etelDimensionOrder`.
  - One `.sheet(item:)` over `@State private var drawer: MealDrawer?`, with the state read in `body`
    (`Binding(get: { [d = drawer] in d }, …)`); keep the composer's own sheet. Blur 14, animation off with
    reduced motion.
  - The dimension drawer gets envelope tips whose `dimension` matches; the note is the first non-blank of the coach's
    note and the envelope's.
  - Leave out the card when `glucoseResponse(of:)` is nil. Put the ingredient amounts under the name at accessibility
    sizes. Keep Javítás, Törlés, back, the toast and the offline line as they are, with Törlés on `NK.ground`.
  - DEBUG hook, like `receptDim`: `-mealDim <dimension id>|glucose` opens that drawer.
- [x] **Step 6: Add preview data, then delete dead code.** `-mealCase` changes the `-etelDay photo` meal: `low` ·
  `mid` · `sweet` (high, known sugar, coach tips nil) · `nofibre` · `zerocarb` · `noitems` · `noscore` ·
  `noenvelope` · `nocoach` (coach call fails) · `missing` (2 dimensions left out, 2 at weight 0) · `english` ·
  `parts` · `longtitle` · `drink`. Invented data only. Document it and `-mealDim` in `ios/README.md`. Re-check the
  callers with `grep -rnwE 'MealCard|MealDetail' ios/Boop ios/BoopTests`, then delete those two structs.
- [x] **Step 7: Run** `MealScoreLogicTests`, `MealDetailPageTests`, `EtelMaTests`, `ScoreBlocksTests` and
  `RecipeDetailPageTests`. Expected: all pass, and more than zero tests run.
- [x] **Step 8: Commit** `feat(boop): meal page in the recipe page's look with the blood-sugar card (mezo-r36n9.227)`.

### Task 4 (4/4): Check, document, ship

- [ ] **Step 1: Walk through *Kész, ha…*** on a new simulator (`Boop · mezo-r36n9.227`). Fix what fails, with a
  failing test first when it is logic, and re-check. Save screenshots, with invented data only. A failure outside
  the meal page is reported and filed, not fixed here.
- [ ] **Step 2: Run the full gates** in the background and pipe the output through `tail`.
- [ ] **Step 3: Get one fresh review** of the branch on the most capable model. Give it the spec and the diff. Fix
  Critical and Important findings; file minor ones under `mezo-r36n9`.
- [ ] **Step 4: Update the docs:** `docs/features/boop-ios.md`, the feature index row, a dated milestone entry, the
  handbook pages `06-etel/01-etel-szoba-ma.md`, `03-etkezes-ertekelese.md` and (macro percents) `05-receptek.md`,
  plus `_jegyek.json` and `_funkciok.json` if needed. #156 (was #144, then #147) is already in `_dontesek.json`: **resolve the number
  clash with `.229` first**. Run `node scripts/gen-codemap.mjs` and `node scripts/lint-docs.mjs`.
- [ ] **Step 5: Ship:** follow munkamenet *lezárás*: rebase, local `--no-ff` merge, regenerate the codemap,
  re-run the owned tests, push, fast-forward the primary checkout. Say so before the phone install, then install
  from main and walk through it. Add the `_kiadasok.json` row (key = merge sha), close the issue, refresh the
  tracker backup (`bd export -o .beads/issues.jsonl`, because `--fix` misses note-only changes), push, and sync
  Notion once.
- [ ] **Step 6: Clean up:** delete the simulator. Once main is verified, delete the merged build and plan branches,
  `claude/eager-archimedes-823489`, `feat/boop-meal-open` and `spike/boop-meal-page`, locally and on origin. If a
  branch holds commits nobody has accounted for, stop and ask.

## Gates

Set `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. Put **your own** simulator's id in
`-destination 'platform=iOS Simulator,id=<udid>'`, and run both commands in full before the merge:

```bash
(cd ios/BoopKit && xcodebuild test -scheme BoopKit-Package -destination 'platform=iOS Simulator,id=<udid>' -skipPackagePluginValidation -derivedDataPath ../build/kit)
```

```bash
(cd ios && xcodebuild test -project Boop.xcodeproj -scheme Boop -destination 'platform=iOS Simulator,id=<udid>' -skipPackagePluginValidation -derivedDataPath build/app)
```

## Kész, ha…

Tick an item only with evidence. **[NC]** marks a point the issue notes list as NOT CHECKED, untested or
inconclusive.

**What he sees**
- [ ] The page matches spike round 2, with the spec's corrections. The cards run hero → eight tiles → blood sugar.
- [ ] The glucose card opens by tap; dragging down closes only the drawer, and the page keeps its scroll position.
- [ ] [NC] The same for a dimension drawer, by a **real tap** and a drag, not by launch argument.
- [ ] [NC] All eight dimension drawers opened. The macro one shows real percents; `context`'s name, glyph and colour
      are right and readable.
- [ ] [NC] All three bands; known and estimated sugar; coach tips, computed swaps and an empty coach list; low has no
      „Legközelebb”.
- [ ] [NC] Every web rule test is ported and green. No items → no card; a real 0 g of carbs → „alacsony”.
- [ ] Unknown fibre reads „nincs adat”, a known 0 reads „0 g”, and the band is the same.
- [ ] [NC] No score, a score without an envelope, and missing or degraded dimensions: eight tiles every time, each
      opens, nothing invented. A meal with English labels shows Hungarian names.
- [ ] [NC] No coach text and a failed coach load (silent, the page still works). Then coach text arriving later.
- [ ] [NC] Recipe parts, a six-item meal, a long title, and a drink („Ital”).
- [ ] [NC] The head with no photo, a preview photo and a real photo on the phone.
- [ ] No emoji, no „Mezo”, no „glikémiás” or index value, no blaming words.

**Actions and opening the page**
- [ ] [NC] Back; Javítás: cancel changes nothing, saving refreshes the points, tiles and glucose card; Törlés:
      Visszavonás works and a failed delete restores the meal. Test on preview data; do not change real meals.
- [ ] [NC] Offline: loaded content stays, Javítás and Törlés are disabled with their line. Also check empty, loading
      and error on the Ma tab that opens the page.
- [ ] [NC] In a **Release** build (`-D DEBUG` so previews stay) and on the phone, with real taps: a plain row, the
      row's right side under the floating „+”, a swipe or long press and then a tap, a window's own meal, several
      meals in one card, and a long title at large text.
- [ ] [NC] The same taps right after saving, from the composer (text and photo) and from the global „+”, without
      `-etelDay empty`, which always returns an empty day. Saving uses preview data only.
- [ ] [NC] The cases with no meal row to open are checked and noted: the photoWaiting and ready cards (no open action
      today), and the „Kész, a részletei nincsenek itt.” window when its meal is not in the day. The cover still
      presents from the scroll content. Report problems here to the owner; do not fix them without proof.
- [ ] Napló and Hét rows are unchanged: they do **not** open meals.

**UX/UI and performance**
- [ ] [NC] iPhone SE width, and the largest text size on the page **and both drawers**: nothing cut off or
      overlapping, with the last content clear of the action bar.
- [ ] [NC] VoiceOver: the rosette says „étkezés”. Tiles, the card, the curve, facts, rows and every button have
      labels; the card is one button, and focus returns to the page when a drawer closes.
- [ ] [NC] Reduced motion: no blur animation, and the curve is still.
- [ ] Scrolling and drawers are smooth with a photo and six items (Instruments if they are not). Loaded content
      appears at once, and opening the page adds no network calls or launch work.

**Parity and gates**
- [ ] Everything the old page showed is still there: points, label, time, macros, ingredients, recipe parts, words,
      eight dimensions, coach notes, coverage, Javítás, Törlés, toast. One approved exception: glucose tips moved
      to the drawer and follow the web rule, so they do not show on the low band.
- [ ] The recipe page is unchanged except for correct macro percents. The pantry's dimension sheet still works.
- [ ] No duplicate rosette, tile or drawer code, no spike commit in the branch, and no change in `backend/`, `api/`
      or kit files.
- [ ] BoopKit and Boop `xcodebuild test` are green in full; codemap regenerated; `lint-docs` 0 errors / 0 stale;
      fresh review done. No backend change, so no backend gate or server deploy.

**Docs and shipped**
- [ ] `boop-ios.md`, the feature index, the milestone, the handbook, the source rows and the release row are updated;
      the #144 clash is resolved.
- [ ] Merged to main; CI on that commit checked; installed on the phone **from main** and walked through.
- [ ] Issue closed, tracker backup pushed, Notion synced once (`check` exits 0), Hungarian report sent.
