import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// The Test tab's builder (`mezo-r36n9.288.7`): words, colours and states from the readings.
@MainActor
struct TestTabTests {
    static func reading(_ k: VitalKind, today: Double?, normal: ClosedRange<Double>?, series: [Double?] = [1, 2]) -> VitalReading {
        VitalReading(kind: k, today: today, series: series, normal: normal,
                     calibrating: normal == nil ? .init(have: 3, need: 7) : nil,
                     baseline: normal.map { ($0.lowerBound + $0.upperBound) / 2 })
    }

    static func inputs(vitals: [VitalKind: VitalReading] = [:], sparse: [SparseKind: SparseReading] = [:],
                       weight: WeightReading? = nil) -> BodyInputs {
        BodyInputs(vitals: vitals, sleep: nil, sparse: sparse, weight: weight ?? weightReading(nil, today: "2026-12-07"))
    }

    static func metric(_ s: TestState, _ id: String) -> TestState.Metric? {
        s.groups.flatMap(\.metrics).first { $0.id == id }
    }

    @Test func wristTempShownAsDeviation() {
        let i = Self.inputs(vitals: [.wristTemp: Self.reading(.wristTemp, today: 36.3, normal: 35.9...36.1)])
        let s = testState(i, load: .ready, brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil)
        let m = Self.metric(s, "wristTemp")!
        #expect(m.value == "+0,3")
        #expect(m.unit == "°C")
        #expect(m.status?.text == "Magasabb a szokásosnál")
    }

    @Test func staleSparseIsGreyWithAge() {
        let fat = SparseReading(kind: .bodyFat, latest: 22, ageDays: 9, series: [23, 22], normal: 21...23, calibrating: nil)
        let s = testState(Self.inputs(sparse: [.bodyFat: fat]), load: .ready, brief: nil, today: "2026-12-07",
                          sulyProblem: false, sulyAge: nil)
        let m = Self.metric(s, "bodyFat")!
        #expect(m.value == "22,0")
        #expect(m.status?.text == "9 napja mérve")
        #expect(m.status?.color == VK.ink3)
    }

    @Test func missingIsNeverZero() {
        let s = testState(Self.inputs(vitals: [.hrv: Self.reading(.hrv, today: nil, normal: 40...50)]), load: .ready,
                          brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil)
        let m = Self.metric(s, "hrv")!
        #expect(m.value == nil)
        #expect(m.status?.text == "Ma nincs mérés")
        #expect(s.weight.kg == nil)
        #expect(s.sleep.lastNight == nil)
    }

    @Test func groupWithNothingMeasuredIsEmpty() {
        let s = testState(Self.inputs(), load: .ready, brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil)
        #expect(s.groups.allSatisfy { g in !g.metrics.contains(where: \.measured) })
    }

    @Test func heroOffersConnectWithoutHealth() {
        let s = testState(Self.inputs(), load: .unavailable, brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil)
        #expect(s.hero.connect)
        #expect(s.hero.dial == nil)
    }

    @Test func connectWinsOverAnOldScalePicture() {
        let fat = SparseReading(kind: .bodyFat, latest: 22, ageDays: 1, series: [22, 22, 22, 22, 22, 22], normal: 21...23, calibrating: nil)
        let s = testState(Self.inputs(sparse: [.bodyFat: fat]), load: .unavailable, brief: nil, today: "2026-12-07",
                          sulyProblem: false, sulyAge: nil)
        #expect(s.hero.connect)
    }

    @Test func heroNamesWhatIsOff() {
        let i = Self.inputs(vitals: [.restingHr: Self.reading(.restingHr, today: 63, normal: 52...56),
                                     .hrv: Self.reading(.hrv, today: 52, normal: 48...57)])
        let s = testState(i, load: .ready, brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil)
        #expect(s.hero.headline == "Nyugalmi pulzus magasabb a szokásosnál")
        #expect(s.hero.off == ["Nyugalmi pulzus"])
        #expect(s.hero.dial?.normal == 1)
        #expect(s.hero.dial?.checked == 2)
    }

    @Test func weightPaceColouredByCourse() {
        let w = WeightReading(trendKg: 82.44, kgPerWeek: -0.42, verdict: .better, course: .cut, hasSeason: true, targetKg: 78,
                              series: [83, 82.4], lastWeighInDaysAgo: 0)
        let s = testState(Self.inputs(weight: w), load: .ready, brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil)
        #expect(s.weight.kg == "82,4")
        #expect(s.weight.pace == "−0,4 kg / hét")
        #expect(s.weight.paceColor == VK.better)
        #expect(s.weight.goal == "Cél: 78 kg · fogyás")
        #expect(s.weight.lastWeighIn == "ma")
    }

    @Test func maCardWaitsForHealthBeforeSayingAllIsNormal() {
        let fat = SparseReading(kind: .bodyFat, latest: 22, ageDays: 1, series: [22, 22, 22, 22, 22, 22], normal: 21...23, calibrating: nil)
        let i = Self.inputs(sparse: [.bodyFat: fat])
        #expect(maHealthSummary(i, load: .unavailable) == nil)
        #expect(maHealthSummary(i, load: .loading) == nil)
        let s = maHealthSummary(i, load: .ready)!
        #expect(maHealthSub(s) == "1 mért érték, mind a szokásos sávodban")
    }
}
