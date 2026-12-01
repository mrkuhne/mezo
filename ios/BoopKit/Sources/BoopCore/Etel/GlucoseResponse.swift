import Foundation

// The blood-sugar response of a plate, ported from the web app's `glycemicBand.ts` (mezo-r36n9.227; rule and
// texts: `git show 'a88c6327a^:frontend/src/features/fuel/logic/glycemicBand.ts'`). The owner approved the numbers and
// the sentences, so do not retune or rewrite them. Three things a later change must not "fix":
//  1. The index stays private: the screen shows one of three bands, never a number.
//  2. "Magas" is not a failure, and no text blames.
//  3. Unknown sugar counts as 30 % of the carbs, and `sugarEstimated` says so. Unknown carbs mean no band at all.
// Two differences from the web, both deliberate:
//  - unknown fibre reads "nincs adat", not "0 g" (the calculation still uses 0);
//  - the low tip credits the protein and the fibre only when both are known and enough (owner, 2026-12-01, decision #165).

public enum GlucoseLevel: CaseIterable, Equatable, Sendable {
    case low, mid, high

    public var word: String {
        switch self { case .low: "alacsony"; case .mid: "közepes"; case .high: "magas" }
    }

    public var headline: String {
        switch self { case .low: "Szépen simít."; case .mid: "Egy szelídebb domb."; case .high: "Ez most megdobja." }
    }

    /// The expected curve's shape in words (its label, also for VoiceOver).
    public var shape: String {
        switch self { case .low: "lapos domb"; case .mid: "enyhe emelkedés"; case .high: "csúcs" }
    }
}

public struct GlucoseFact: Equatable, Sendable { public let label: String, value: String }

/// What he will feel: energy, the way back to the baseline, hunger.
public struct GlucoseExpectation: Equatable, Sendable { public let energy: String, back: String, hunger: String }

/// The two swaps that flatten the next such plate the most, and the band they reach together.
public struct GlucoseImprove: Equatable, Sendable {
    public let steps: [GlucoseTip]
    public let result: GlucoseLevel
}

public struct GlucoseResponse: Equatable, Sendable {
    public let level: GlucoseLevel
    /// True when the sugar was unknown and 30 % of the carbs stood in for it; the screen must say so.
    public let sugarEstimated: Bool
    public let facts: [GlucoseFact]
    /// For now (a walk, the order); `improve` is for next time.
    public let tip: GlucoseTip
    public let expect: GlucoseExpectation
    /// Nil on the low band, where there is nothing to flatten.
    public let improve: GlucoseImprove?
}

/// What "Legközelebb" shows.
public enum GlucoseNext: Equatable, Sendable { case coach([GlucoseTip]), computed(GlucoseImprove) }

/// The band of a plate; nil when its carbs are unknown. A value that is not finite counts as unknown.
public func glucoseResponse(c: Double?, sugarG: Double?, fiberG: Double?, p: Double?, f: Double?) -> GlucoseResponse? {
    guard let carbs = known(c) else { return nil }
    let knownSugar = known(sugarG), knownFiber = known(fiberG)
    let plate = Plate(carbs: carbs, sugar: knownSugar ?? carbs * assumedSugarShare, fiber: knownFiber ?? 0,
                      protein: known(p) ?? 0, fat: known(f) ?? 0)
    let level = plate.level
    return GlucoseResponse(
        level: level, sugarEstimated: knownSugar == nil,
        facts: [
            GlucoseFact(label: "szénhidrát", value: grams(carbs)),
            GlucoseFact(label: "ebből cukor", value: knownSugar.map(grams) ?? "becsült"),
            GlucoseFact(label: "rost", value: knownFiber.map(grams) ?? "nincs adat"),
            GlucoseFact(label: "fehérje", value: grams(plate.protein)),
        ],
        tip: tip(for: plate, level: level), expect: expectation(level),
        improve: improve(plate, level: level, sugarEstimated: knownSugar == nil))
}

/// A logged meal's band. The wire always carries a carbs number, so "unknown" is a meal with no items (its 0 is an
/// empty sum); a real 0 g is known. Sugar and fibre add up the known items and are unknown only when all of them are.
public func glucoseResponse(of meal: Meal) -> GlucoseResponse? {
    guard !meal.items.isEmpty else { return nil }
    func sum(_ value: (MealItem) -> Double?) -> Double? {
        let values = meal.items.compactMap(value)
        return values.isEmpty ? nil : values.reduce(0, +)
    }
    return glucoseResponse(c: meal.macros.c, sugarG: sum(\.sugarG), fiberG: sum(\.fiberG), p: meal.macros.p, f: meal.macros.f)
}

/// The source of "Legközelebb": the coach's tips, or the computed swaps when it wrote none (nil). An empty list, or the
/// low band, means no section.
public func glucoseNext(_ r: GlucoseResponse, coachTips: [GlucoseTip]?) -> GlucoseNext? {
    guard let improve = r.improve else { return nil }
    guard let coachTips else { return .computed(improve) }
    return coachTips.isEmpty ? nil : .coach(coachTips)
}

// MARK: - The rule

private let assumedSugarShare = 0.3

private func known(_ value: Double?) -> Double? { value.flatMap { $0.isFinite ? $0 : nil } }

/// Rounds a half up, like the web's `Math.round`.
private func grams(_ value: Double) -> String { "\(Int((value + 0.5).rounded(.down))) g" }

private struct Plate {
    var carbs, sugar, fiber, protein, fat: Double

    /// The band's inner measure. It never reaches the screen.
    var index: Double {
        let load = carbs * (0.6 + 0.4 * min(1, sugar / max(1, carbs)))
        let brake = fiber * 2 + protein * 0.25 + fat * 0.2
        return load - brake
    }

    var level: GlucoseLevel { index < 12 ? .low : index < 24 ? .mid : .high }
}

private struct Swap {
    let tip: GlucoseTip
    let apply: (Plate) -> Plate
}

/// The everyday swaps this plate allows, in the web's order. Less sweet needs known sugar: an estimate cannot tell
/// whether there is anything sweet on the plate.
private func swaps(_ plate: Plate, sugarEstimated: Bool) -> [Swap] {
    var list: [Swap] = []
    if !sugarEstimated && plate.sugar >= 10 {
        list.append(Swap(tip: GlucoseTip(
            title: "Feleannyi édes rész",
            body: "Az édes összetevőből (méz, lekvár, gyümölcslé, cukros öntet) elég a fele: ez a leggyorsabban felszívódó rész.")) {
                var p = $0; p.carbs -= p.sugar / 2; p.sugar /= 2; return p
            })
    }
    if plate.carbs - plate.sugar >= 40 {
        list.append(Swap(tip: GlucoseTip(
            title: "Negyeddel kisebb köret",
            body: "A kenyérből, tésztából, rizsből vagy krumpliból negyeddel kevesebb; a helyére jöhet zöldség.")) {
                var p = $0; p.carbs -= (p.carbs - p.sugar) * 0.25; return p
            })
    }
    list.append(Swap(tip: GlucoseTip(
        title: "Rost mellé",
        body: "Egy marék zöldség, saláta vagy egy evőkanál chiamag a tányér mellé: a rost fékezi a felszívódást.")) {
            var p = $0; p.fiber += 5; return p
        })
    if plate.protein < 30 {
        list.append(Swap(tip: GlucoseTip(
            title: "Fehérje mellé",
            body: "150 g túró, görög joghurt vagy két tojás mellé: a fehérje lassítja a csúcsot.")) {
                var p = $0; p.protein += 18; return p
            })
    }
    return list
}

/// The two swaps with the biggest gain, applied one after the other. `sorted` does not promise to be stable, so the
/// original position breaks a tie.
private func improve(_ plate: Plate, level: GlucoseLevel, sugarEstimated: Bool) -> GlucoseImprove? {
    guard level != .low else { return nil }
    let base = plate.index
    let best = swaps(plate, sugarEstimated: sugarEstimated).enumerated()
        .map { (position: $0.offset, swap: $0.element, gain: base - $0.element.apply(plate).index) }
        .sorted { $0.gain != $1.gain ? $0.gain > $1.gain : $0.position < $1.position }
        .prefix(2).map(\.swap)
    return GlucoseImprove(steps: best.map(\.tip), result: best.reduce(plate) { $1.apply($0) }.level)
}

// MARK: - The texts

private func tip(for plate: Plate, level: GlucoseLevel) -> GlucoseTip {
    /// The sugar is most of the carbs, and a lot on its own too.
    let sugary = plate.sugar >= plate.carbs * 0.45 && plate.sugar >= 12
    /// Enough to slow it down. An unknown value is 0 on the plate, so it is never enough.
    let enoughFiber = plate.fiber >= 4, enoughProtein = plate.protein >= 15
    /// Neither fibre nor much protein beside it to slow it down.
    let bare = !enoughFiber && !enoughProtein
    switch level {
    case .low where enoughFiber && enoughProtein:
        return GlucoseTip(title: "Szép egyensúly",
                          body: "A fehérje és a rost lassan engedi fel a vércukrot: ez a tányér magától simít.")
    case .low:
        return GlucoseTip(title: "Enyhe válasz",
                          body: "Ez az étel várhatóan csak kicsit emeli meg a vércukrodat.")
    case .mid where bare:
        return GlucoseTip(title: "Rost előre",
                          body: "Pár falat zöldség vagy saláta a szénhidrát előtt lassítja a felszívódást, a domb így laposabb.")
    case .mid:
        return GlucoseTip(title: "Jó irány, egy aprósággal",
                          body: "Ha teheted, a zöldséget és a fehérjét edd előre, a szénhidrátot utoljára: a sorrend önmagában simít a görbén.")
    case .high where sugary:
        return GlucoseTip(title: "Öltöztesd fel a szénhidrátot",
                          body: "Az édes rész magában gyorsan felszívódik. Egy kis fehérje vagy zsír mellé (joghurt, dió) sokat lapít a csúcson.")
    case .high:
        return GlucoseTip(title: "Egy séta most sokat ér",
                          body: "10–15 perc mozgás evés után: az izmok azonnal elhasználják a glükóz egy részét, a csúcs láthatóan kisebb lesz.")
    }
}

private func expectation(_ level: GlucoseLevel) -> GlucoseExpectation {
    switch level {
    case .low:
        GlucoseExpectation(energy: "Egyenletes energia 3–4 órára",
                           back: "Kb. 2 óra múlva ér vissza az alapszintre, finoman",
                           hunger: "Az éhség későn, fokozatosan tér vissza")
    case .mid:
        GlucoseExpectation(energy: "Stabil energia 2–3 órára",
                           back: "Kb. 2 óra múlva újra alapszinten",
                           hunger: "Az éhség 2–3 óra múlva jelentkezik")
    case .high:
        GlucoseExpectation(energy: "Gyors löket, majd visszaesés",
                           back: "Kb. 1,5 óra múlva zuhan, az alapszint alá is eshet",
                           hunger: "A visszaesés után korán, akár 1–1,5 óra múlva újra megéhezhetsz")
    }
}
