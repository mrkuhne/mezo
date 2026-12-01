import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.227 — the blood-sugar response: every case of the web app's `glycemicBand.test.ts`
/// (`git show 'a88c6327a^:frontend/src/features/fuel/logic/glycemicBand.test.ts'`), then the app's own cases.
/// They pin the owner's rules: three bands and never an index value, "magas" never blames, an estimated sugar is said,
/// unknown carbs mean no band.
struct GlucoseResponseTests {
    /// 100 g carbs without sugar: the load is always 60, so fibre × 2 sets the brake exactly.
    private func withFibre(_ fiberG: Double) throws -> GlucoseResponse {
        try #require(glucoseResponse(c: 100, sugarG: 0, fiberG: fiberG, p: 0, f: 0))
    }

    private func fact(_ r: GlucoseResponse?, _ label: String) -> String? { r?.facts.first { $0.label == label }?.value }
    private func fiber(_ r: GlucoseResponse?) -> String? { fact(r, "rost") }

    // MARK: - Ported: the band edges

    @Test func index11_9IsStillLow() throws { #expect(try withFibre(24.05).level == .low) }
    @Test func index12IsAlreadyMid() throws { #expect(try withFibre(24).level == .mid) }
    @Test func index23_9IsStillMid() throws { #expect(try withFibre(18.05).level == .mid) }
    @Test func index24IsAlreadyHigh() throws { #expect(try withFibre(18).level == .high) }

    @Test func theHungarianWordGoesWithTheLevel() throws {
        #expect(try withFibre(24.05).level.word == "alacsony")
        #expect(try withFibre(24).level.word == "közepes")
        #expect(try withFibre(18).level.word == "magas")
    }

    @Test func proteinAndFatAlsoBrake_andMissingOnesBrakeAsZero() {
        #expect(glucoseResponse(c: 100, sugarG: 0, fiberG: 0, p: 0, f: 0)?.level == .high)
        #expect(glucoseResponse(c: 100, sugarG: 0, fiberG: 0, p: 60, f: 40)?.level == .high)   // 60 − 23 = 37
        #expect(glucoseResponse(c: 100, sugarG: 0, fiberG: nil, p: nil, f: nil)?.level == .high)
    }

    // MARK: - Ported: honest gaps

    @Test func unknownCarbsMeanNoBand() { #expect(glucoseResponse(c: nil, sugarG: 20, fiberG: 4, p: 20, f: 10) == nil) }

    @Test func unknownSugarIsSaidToBeEstimated() throws {
        let r = try #require(glucoseResponse(c: 60, sugarG: nil, fiberG: 6, p: 20, f: 10))
        #expect(r.sugarEstimated)
        #expect(fact(r, "ebből cukor") == "becsült")
    }

    @Test func knownSugarShowsTheMeasuredValue() throws {
        let r = try #require(glucoseResponse(c: 60, sugarG: 11.4, fiberG: 6, p: 20, f: 10))
        #expect(!r.sugarEstimated)
        #expect(fact(r, "ebből cukor") == "11 g")
    }

    @Test func theFourFactsInGrams() {
        #expect(glucoseResponse(c: 64.4, sugarG: 11.2, fiberG: 7, p: 22, f: 9)?.facts == [
            GlucoseFact(label: "szénhidrát", value: "64 g"),
            GlucoseFact(label: "ebből cukor", value: "11 g"),
            GlucoseFact(label: "rost", value: "7 g"),
            GlucoseFact(label: "fehérje", value: "22 g"),
        ])
    }

    // MARK: - Ported: the approved texts

    @Test func lowBandTexts() throws {
        let r = try withFibre(24.05)
        #expect(r.tip.title == "Enyhe válasz")   // the web said "Szép egyensúly"; without protein it no longer fits (#165)
        #expect(r.expect.energy == "Egyenletes energia 3–4 órára")
        #expect(r.expect.back == "Kb. 2 óra múlva ér vissza az alapszintre, finoman")
        #expect(r.expect.hunger == "Az éhség későn, fokozatosan tér vissza")
    }

    @Test func midBandWithoutFibreAndProteinSaysFibreFirst() throws {
        // 36 − (4 + 2.5 + 2.4) = 27.1 is still high, so the mid case has fewer carbs.
        #expect(glucoseResponse(c: 60, sugarG: 0, fiberG: 2, p: 10, f: 12)?.level == .high)
        let mid = try #require(glucoseResponse(c: 50, sugarG: 0, fiberG: 2, p: 10, f: 12))
        #expect(mid.level == .mid)
        #expect(mid.tip.title == "Rost előre")
        #expect(mid.expect.energy == "Stabil energia 2–3 órára")
    }

    @Test func midBandWithFibreSaysGoodDirection() throws {
        #expect(try withFibre(24).tip.title == "Jó irány, egy aprósággal")
    }

    @Test func highBandWithSweetCarbsSaysDressIt() throws {
        let r = try #require(glucoseResponse(c: 100, sugarG: 60, fiberG: 0, p: 0, f: 0))
        #expect(r.level == .high)
        #expect(r.tip.title == "Öltöztesd fel a szénhidrátot")
    }

    @Test func highBandWithoutSweetCarbsSaysWalk() throws {
        let r = try #require(glucoseResponse(c: 100, sugarG: 0, fiberG: 0, p: 0, f: 0))
        #expect(r.level == .high)
        #expect(r.tip.title == "Egy séta most sokat ér")
        #expect(r.expect.energy == "Gyors löket, majd visszaesés")
    }

    @Test func estimatedSugarNeverReachesTheSweetBranch() throws {
        let r = try #require(glucoseResponse(c: 200, sugarG: nil, fiberG: 0, p: 0, f: 0))
        #expect(r.sugarEstimated)
        #expect(r.tip.title == "Egy séta most sokat ér")
    }

    // MARK: - Ported: the owner's two fixed decisions (here with the swaps', the headline's and the shape's texts too)

    private func all() throws -> [GlucoseResponse] {
        [
            try #require(glucoseResponse(c: 100, sugarG: 60, fiberG: 0, p: 0, f: 0)),
            try #require(glucoseResponse(c: 50, sugarG: 0, fiberG: 2, p: 10, f: 12)),
            try #require(glucoseResponse(c: 20, sugarG: 2, fiberG: 8, p: 30, f: 20)),
            try #require(glucoseResponse(c: 64, sugarG: nil, fiberG: 7, p: 22, f: 9)),
            // The last three bring in the swaps and tips the web's four plates never reach.
            try #require(glucoseResponse(c: 200, sugarG: 0, fiberG: 0, p: 10, f: 0)),
            try #require(glucoseResponse(c: 30, sugarG: 0, fiberG: 0, p: 0, f: 0)),
            try #require(glucoseResponse(c: 10, sugarG: 0, fiberG: 0, p: 0, f: 0)),
        ]
    }

    private func copy(_ r: GlucoseResponse) -> String {
        var parts = [r.level.word, r.level.headline, r.level.shape, r.tip.title, r.tip.body,
                     r.expect.energy, r.expect.back, r.expect.hunger]
        parts += r.facts.map { "\($0.label) \($0.value)" }
        parts += (r.improve?.steps ?? []).flatMap { [$0.title, $0.body] }
        return parts.joined(separator: " | ").lowercased()
    }

    @Test func neverAnIndex_neitherTheWordNorANumber() throws {
        for r in try all() {
            let copy = copy(r)
            for word in ["glikémiás", "glikemias", "index", "gi "] { #expect(!copy.contains(word), "\(word): \(copy)") }
            #expect(!Mirror(reflecting: r).children.contains { $0.label == "index" })
            let wordHasDigit = r.level.word.contains { $0.isNumber }
            #expect(!wordHasDigit)
        }
    }

    @Test func noTextEverBlames() throws {
        let shame = ["elrontott", "elrontod", "elrontottad", "hiba", "hibás", "rossz", "túlléptél", "túlléptem", "bűn",
                     "kudarc", "szégyen", "vétek", "tilos", "ne egyél"]
        for r in try all() {
            let copy = copy(r)
            for word in shame { #expect(!copy.contains(word), "\(word): \(copy)") }
        }
    }

    // MARK: - Ported: "Legközelebb így lesz laposabb"

    @Test func lowBandHasNothingToSmooth() throws { #expect(try withFibre(24.05).improve == nil) }

    @Test func bananaHoneyRyeBread_halfTheSweetPartAndFibre_togetherMid() throws {
        let r = try #require(glucoseResponse(c: 110, sugarG: 48, fiberG: 12, p: 21, f: 6))
        #expect(r.level == .high)
        #expect(r.improve?.steps.map(\.title) == ["Feleannyi édes rész", "Rost mellé"])
        #expect(r.improve?.result == .mid)
    }

    @Test func estimatedSugarNeverSuggestsLessSweet() throws {
        let r = try #require(glucoseResponse(c: 78, sugarG: nil, fiberG: 8, p: 42, f: 10))
        let improve = try #require(r.improve)
        #expect(!improve.steps.map(\.title).contains("Feleannyi édes rész"))
    }

    @Test func alwaysTwoSteps_andNeverAWorseBand() throws {
        let r = try #require(glucoseResponse(c: 200, sugarG: 90, fiberG: 2, p: 10, f: 5))
        #expect(r.improve?.steps.count == 2)
        #expect(r.improve?.result == .high)
    }

    // MARK: - The app's own cases

    @Test func unknownFibreReadsNoData_butKeepsTheBand() {
        let unknown = glucoseResponse(c: 60, sugarG: 10, fiberG: nil, p: 20, f: 10)
        let zero = glucoseResponse(c: 60, sugarG: 10, fiberG: 0, p: 20, f: 10)
        #expect(fiber(unknown) == "nincs adat" && fiber(zero) == "0 g")
        #expect(unknown?.level == zero?.level && unknown?.improve == zero?.improve)
    }

    @Test func notFiniteCountsAsUnknown() {
        #expect(glucoseResponse(c: .nan, sugarG: 1, fiberG: 1, p: 1, f: 1) == nil)
        let r = glucoseResponse(c: 60, sugarG: .infinity, fiberG: .nan, p: 20, f: 10)
        #expect(r?.sugarEstimated == true && fiber(r) == "nincs adat")
    }

    @Test func zeroCarbsIsKnown() { #expect(glucoseResponse(c: 0, sugarG: 0, fiberG: nil, p: 0, f: 0)?.level == .low) }

    // MARK: - The low tip fits the plate (owner, 2026-12-01: „Igazodjon az ételhez", decision #165)

    private let balanced = GlucoseTip(
        title: "Szép egyensúly", body: "A fehérje és a rost lassan engedi fel a vércukrot: ez a tányér magától simít.")
    private let mild = GlucoseTip(title: "Enyhe válasz", body: "Ez az étel várhatóan csak kicsit emeli meg a vércukrodat.")

    /// 10 g carbs without sugar or fat: at most a load of 6, so the plate is low whatever its known fibre and protein.
    private func lowTip(fibre: Double?, protein: Double?) throws -> GlucoseTip {
        let r = try #require(glucoseResponse(c: 10, sugarG: 0, fiberG: fibre, p: protein, f: 0))
        try #require(r.level == .low)
        return r.tip
    }

    @Test func lowWithFibreAndProteinBothAtTheirLimit_saysBalance() throws {
        #expect(try lowTip(fibre: 4, protein: 15) == balanced)
    }

    @Test func lowWithFibreJustBelow_saysMild() throws { #expect(try lowTip(fibre: 3.99, protein: 15) == mild) }
    @Test func lowWithProteinJustBelow_saysMild() throws { #expect(try lowTip(fibre: 4, protein: 14.99) == mild) }
    @Test func lowWithoutFibreButMuchProtein_saysMild() throws { #expect(try lowTip(fibre: 0, protein: 56) == mild) }
    @Test func lowWithFibreButLittleProtein_saysMild() throws { #expect(try lowTip(fibre: 8, protein: 2) == mild) }
    @Test func lowWithUnknownFibre_saysMild() throws { #expect(try lowTip(fibre: nil, protein: 56) == mild) }
    @Test func lowWithUnknownProtein_saysMild() throws { #expect(try lowTip(fibre: 8, protein: nil) == mild) }

    @Test(arguments: [Double.nan, .infinity, -1])
    func lowWithANotFiniteOrNegativeValue_saysMild(_ value: Double) throws {
        #expect(try lowTip(fibre: value, protein: 56) == mild)
        #expect(try lowTip(fibre: 8, protein: value) == mild)
    }

    /// Above the low band one value at its limit is still enough, and the texts stay.
    @Test func midAndHighTipsDoNotFollowTheLowRule() throws {
        let one = try #require(glucoseResponse(c: 50, sugarG: 0, fiberG: 3.99, p: 15, f: 0))
        #expect(one.level == .mid)
        #expect(one.tip == GlucoseTip(
            title: "Jó irány, egy aprósággal",
            body: "Ha teheted, a zöldséget és a fehérjét edd előre, a szénhidrátot utoljára: a sorrend önmagában simít a görbén."))
        let neither = try #require(glucoseResponse(c: 50, sugarG: 0, fiberG: 3.99, p: 14.99, f: 0))
        #expect(neither.level == .mid)
        #expect(neither.tip == GlucoseTip(
            title: "Rost előre",
            body: "Pár falat zöldség vagy saláta a szénhidrát előtt lassítja a felszívódást, a domb így laposabb."))
        let high = try #require(glucoseResponse(c: 100, sugarG: 0, fiberG: 4, p: 15, f: 0))
        #expect(high.level == .high)
        #expect(high.tip == GlucoseTip(
            title: "Egy séta most sokat ér",
            body: "10–15 perc mozgás evés után: az izmok azonnal elhasználják a glükóz egy részét, a csúcs láthatóan kisebb lesz."))
    }

    /// JavaScript's `Math.round`: a half goes up, also from an even number (64.5 → 65).
    @Test func factsRoundHalvesUp() {
        let r = glucoseResponse(c: 64.5, sugarG: 10.5, fiberG: 2.5, p: 20.5, f: 0)
        #expect(r?.facts.map(\.value) == ["65 g", "11 g", "3 g", "21 g"])
    }

    private func item(sugar: Double?, fibre: Double?) -> MealItem {
        MealItem(name: "x", source: "estimate", amount: 1, unit: "g", contribution: Macros(kcal: 0, p: 0, c: 0, f: 0),
                 fiberG: fibre, sugarG: sugar)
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

    @Test func mealAddsUpItsItems_andUsesTheMealsOwnMacros() {
        let r = glucoseResponse(of: meal([item(sugar: 8, fibre: 3), item(sugar: 5, fibre: 3)]))
        #expect(r?.facts.map(\.value) == ["60 g", "13 g", "6 g", "20 g"])
        // 60 × 0.6 + 13 × 0.4 − (12 + 5 + fat 2) = 22.2 is mid; without the fat (24.2) or the protein (27.2) it is high.
        #expect(r?.level == .mid)
    }

    @Test func nextPrefersTheCoach() throws {
        let high = try #require(glucoseResponse(c: 110, sugarG: 48, fiberG: 12, p: 21, f: 6))
        let low = try #require(glucoseResponse(c: 20, sugarG: 2, fiberG: 8, p: 30, f: 20))
        let tip = GlucoseTip(title: "t", body: "b")
        #expect(glucoseNext(high, coachTips: [tip]) == .coach([tip]))
        #expect(high.improve != nil && glucoseNext(high, coachTips: nil) == high.improve.map(GlucoseNext.computed))
        #expect(glucoseNext(high, coachTips: []) == nil)
        #expect(glucoseNext(low, coachTips: [tip]) == nil && glucoseNext(low, coachTips: nil) == nil)
    }

    @Test func equalGainsKeepTheWebsOrder() {   // fibre 10; half sweet and smaller side tie at 9 for second place
        let r = glucoseResponse(c: 78, sugarG: 18, fiberG: 0, p: 30, f: 0)
        #expect(r?.improve?.steps.map(\.title) == ["Rost mellé", "Feleannyi édes rész"])
    }
}
