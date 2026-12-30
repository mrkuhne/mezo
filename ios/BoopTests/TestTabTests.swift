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

    /// A ring's pulse stands under its own name everywhere on the page (`mezo-r36n9.529`).
    @Test func aRingsPulseIsCalledTheNights() {
        let pulse = VitalReading(kind: .restingHr, today: 60, series: [50, 60], normal: 49...53, calibrating: nil, baseline: 51, night: true)
        let s = testState(Self.inputs(vitals: [.restingHr: pulse]), load: .ready, brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil)
        let m = Self.metric(s, "restingHr")!
        #expect(m.value == "60" && m.name == "Éjszakai pulzus" && m.title == "Éjszakai pulzus · 30 nap")
        #expect(m.accessibility.hasPrefix("Éjszakai pulzus, 60 /perc"))
        #expect(s.hero.off == ["Éjszakai pulzus"])
        #expect(s.hero.headline.contains("Éjszakai pulzus"))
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

    static func state(_ w: WeightReading) -> TestState {
        testState(inputs(weight: w), load: .ready, brief: nil, today: "2026-12-07", sulyProblem: false, sulyAge: nil)
    }

    @Test func weightCardShowsTheLatestWeighInAgainstTheTrend() {
        let w = WeightReading(trendKg: 80.25, kgPerWeek: 0.5, verdict: .worse, course: .cut, hasSeason: true, targetKg: 75,
                              series: [], lastWeighInDaysAgo: 0, latestKg: 81.55)
        let s = Self.state(w)
        #expect(s.weight.latestWhen == "Ma mérve")
        #expect(s.weight.latestKg == "81,6")
        #expect(s.weight.latestDelta == "+1,3 kg a trendhez")
        #expect(s.weight.toGoal == "Még 5,3 kg a célig")
        #expect(s.weight.paceUp == true)
    }

    @Test func weightCardSaysReached_whenTheTrendIsPastTheGoal() {
        let cut = WeightReading(trendKg: 76.6, kgPerWeek: -0.3, verdict: .better, course: .cut, hasSeason: true, targetKg: 78,
                                series: [], lastWeighInDaysAgo: 3, latestKg: 76.6)
        #expect(Self.state(cut).weight.toGoal == "Elérted a célt")
        #expect(Self.state(cut).weight.latestWhen == "3 napja mérve")
        #expect(Self.state(cut).weight.latestDelta == "pont a trenden")
        let bulk = WeightReading(trendKg: 76.0, kgPerWeek: 0.2, verdict: .better, course: .bulk, hasSeason: true, targetKg: 75,
                                 series: [], lastWeighInDaysAgo: 1, latestKg: 75.5)
        #expect(Self.state(bulk).weight.toGoal == "Elérted a célt")
        #expect(Self.state(bulk).weight.latestWhen == "Tegnap mérve")
        #expect(Self.state(bulk).weight.latestDelta == "−0,5 kg a trendhez")
    }

    @Test func weightCardHasNoGoalLines_withoutASeason() {
        let w = WeightReading(trendKg: 84.0, kgPerWeek: nil, verdict: .neutral, course: .maintain, hasSeason: false, targetKg: nil,
                              series: [], lastWeighInDaysAgo: 0, latestKg: 84.2)
        let s = Self.state(w)
        #expect(s.weight.goal == nil)
        #expect(s.weight.toGoal == nil)
        #expect(s.weight.latestKg == "84,2")
        #expect(s.weight.paceUp == nil)
    }

    @Test func maCardWaitsForHealthBeforeSayingAllIsNormal() {
        let fat = SparseReading(kind: .bodyFat, latest: 22, ageDays: 1, series: [22, 22, 22, 22, 22, 22], normal: 21...23, calibrating: nil)
        let i = Self.inputs(sparse: [.bodyFat: fat])
        #expect(maHealthSummary(i, load: .unavailable) == nil)
        #expect(maHealthSummary(i, load: .loading) == nil)
        let s = maHealthSummary(i, load: .ready)!
        #expect(maHealthSub(s) == "1 mért érték, mind a szokásos sávodban")
    }

    /// A past day (`.288.15`): the Súly picture stops at that day and its rate comes from the trend 28 days back.
    @Test func sulyAsOfCutsAtThePickedDay() {
        func d(_ n: Int) -> String {
            let base = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 12))!
            return testDay(Calendar.current.date(byAdding: .day, value: -n, to: base)!)
        }
        let series = (0...40).map { SulyTrendPoint(date: d(40 - $0), trendKg: 80 + Double($0) * 0.1) }  // rising 0,1 kg a day
        let trend = SulyTrend(ewmaSeries: series, latestTrendKg: 84, weeklyRateKgPerWeek: 0.7, weeklyRatePctPerWeek: nil,
                              last4wRateKgPerWeek: 0.7, dataSufficiency: "full")
        let snap = SulySnapshot(season: nil, trend: trend,
                                logs: [SulyLog(id: "a", date: d(10), kg: 83), SulyLog(id: "b", date: d(1), kg: 84)],
                                fatPct: [], leanKg: [], fetchedAt: Date())
        let past = sulyAsOf(snap, day: d(5))
        #expect(past.trend?.ewmaSeries.last?.date == d(5))
        #expect(abs((past.trend?.latestTrendKg ?? 0) - 83.5) < 0.0001)
        #expect(abs((past.trend?.last4wRateKgPerWeek ?? 0) - 0.7) < 0.0001)
        #expect(past.logs.map(\.id) == ["a"])
        // too early for a month of trend: no rate rather than an invented one
        #expect(sulyAsOf(snap, day: d(20)).trend?.last4wRateKgPerWeek == nil)
    }
}
