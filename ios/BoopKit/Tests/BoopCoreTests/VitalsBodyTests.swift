import Foundation
import Testing
@testable import BoopCore

/// The Test tab's readings (`mezo-r36n9.288.7`): sparse measurements, sleep length, weight, the shared summary.
struct VitalsBodyTests {
    static func day(_ back: Int, from today: String = "2026-12-07") -> String { vitalsDay(vitalsDayNumber(today)! - back) }

    // MARK: day arithmetic

    @Test func dayNumbersRoundTrip() {
        #expect(vitalsDay(vitalsDayNumber("2026-12-01")!) == "2026-12-01")
        #expect(vitalsDayNumber("2026-12-01")! - vitalsDayNumber("2026-11-30")! == 1)
        #expect(Self.day(7) == "2026-11-30")
    }

    // MARK: sparse

    @Test func sparseMissingWithoutMeasurements() {
        let r = sparseReading(.bodyFat, [], today: "2026-12-07")
        #expect(r.latest == nil)
        #expect(r.status == .missing)
        #expect(!r.fresh)
    }

    @Test func sparseLearnsUntilFiveEarlierMeasurements() {
        let ms = (0..<5).map { BodyMeasurement(date: Self.day(10 - $0 * 2), value: 22) }
        let r = sparseReading(.bodyFat, ms, today: "2026-12-07")
        #expect(r.latest == 22)
        #expect(r.normal == nil)
        #expect(r.calibrating == .init(have: 4, need: 5))
        #expect(r.status == .calibrating)
    }

    @Test func sparseLowerFatIsBetter() {
        var ms = (0..<8).map { BodyMeasurement(date: Self.day(30 - $0 * 3), value: 23 + Double($0 % 3) * 0.2) }
        ms.append(BodyMeasurement(date: Self.day(1), value: 21.5))
        let r = sparseReading(.bodyFat, ms, today: "2026-12-07")
        #expect(r.ageDays == 1)
        #expect(r.fresh)
        #expect(r.status == .better)
    }

    @Test func sparseHigherLeanIsBetterAndVo2StaleAfter21Days() {
        let lean = (0..<6).map { BodyMeasurement(date: Self.day(40 - $0 * 5), value: 60) } + [BodyMeasurement(date: Self.day(0), value: 62)]
        #expect(sparseReading(.leanMass, lean, today: "2026-12-07").status == .better)
        let vo2 = (0..<6).map { BodyMeasurement(date: Self.day(80 - $0 * 10), value: 44) }
        let r = sparseReading(.vo2max, vo2, today: "2026-12-07")
        #expect(r.ageDays == 30)
        #expect(!r.fresh)
    }

    @Test func sparseIgnoresOutsideWindowAndAveragesSameDay() {
        let ms = [BodyMeasurement(date: Self.day(120), value: 30), BodyMeasurement(date: Self.day(2), value: 21),
                  BodyMeasurement(date: Self.day(2), value: 23)]
        let r = sparseReading(.bodyFat, ms, today: "2026-12-07")
        #expect(r.series == [22])
        #expect(r.latest == 22)
    }

    @Test func vo2MeasurementsFromDayRows() {
        var a = DayTotals(date: Self.day(3)); a.vo2max = 44
        let b = DayTotals(date: Self.day(2))
        #expect(vo2Measurements([a, b]) == [BodyMeasurement(date: Self.day(3), value: 44)])
    }

    // MARK: sleep

    static func nights(_ minutes: [Int?], today: String = "2026-12-07") -> [NightMinutes] {
        minutes.enumerated().compactMap { i, m in m.map { NightMinutes(date: day(minutes.count - 1 - i, from: today), minutes: $0) } }
    }

    @Test func sleepLastNightAndGaps() {
        let r = sleepReading(nights: Self.nights([420, nil, 430]), serverLastNight: nil, today: "2026-12-07")
        #expect(r.lastNight == 430)
        #expect(r.nights.suffix(3) == [420, nil, 430])
        #expect(r.nights.count == 14)
        #expect(r.status == .calibrating)
    }

    @Test func sleepServerNightWins() {
        let r = sleepReading(nights: Self.nights([420, 430]), serverLastNight: 380, today: "2026-12-07")
        #expect(r.lastNight == 380)
        #expect(r.nights.last == 380)
    }

    @Test func sleepShorterIsWorseLongerIsNeutral() {
        let base: [Int?] = (0..<10).map { 410 + ($0 % 5) * 5 }
        let short = sleepReading(nights: Self.nights(base + [330]), serverLastNight: nil, today: "2026-12-07")
        #expect(short.status == .shorter)
        let long = sleepReading(nights: Self.nights(base + [520]), serverLastNight: nil, today: "2026-12-07")
        #expect(long.status == .longer)
        let ok = sleepReading(nights: Self.nights(base + [420]), serverLastNight: nil, today: "2026-12-07")
        #expect(ok.status == .inRange)
    }

    @Test func sleepMissingWithoutLastNight() {
        let r = sleepReading(nights: Self.nights(Array(repeating: 420, count: 10) + [nil]), serverLastNight: nil, today: "2026-12-07")
        #expect(r.lastNight == nil)
        #expect(r.status == .missing)
    }

    // MARK: weight

    @Test func weightVerdictFollowsCourse() {
        #expect(weightVerdict(course: .cut, kgPerWeek: -0.4) == .better)
        #expect(weightVerdict(course: .cut, kgPerWeek: 0.3) == .worse)
        #expect(weightVerdict(course: .cut, kgPerWeek: 0.02) == .neutral)
        #expect(weightVerdict(course: .bulk, kgPerWeek: 0.2) == .better)
        #expect(weightVerdict(course: .bulk, kgPerWeek: -0.2) == .worse)
        #expect(weightVerdict(course: .maintain, kgPerWeek: -0.6) == .neutral)
        #expect(weightVerdict(course: .cut, kgPerWeek: nil) == .neutral)
    }

    @Test func weightReadingFromSnapshot() {
        let trend = SulyTrend(ewmaSeries: (0..<40).map { SulyTrendPoint(date: Self.day(39 - $0), trendKg: 84 - Double($0) * 0.05) },
                              latestTrendKg: 82.05, weeklyRateKgPerWeek: -0.35, weeklyRatePctPerWeek: nil,
                              last4wRateKgPerWeek: -0.4, dataSufficiency: "full")
        let snap = SulySnapshot(season: nil, trend: trend, logs: [SulyLog(id: "a", date: Self.day(3), kg: 82.1)],
                                fatPct: [], leanKg: [], fetchedAt: Date())
        let r = weightReading(snap, today: "2026-12-07")
        #expect(r.trendKg == 82.05)
        #expect(r.kgPerWeek == -0.4)
        #expect(r.series.count == 30)
        #expect(r.lastWeighInDaysAgo == 3)
        #expect(r.verdict == .neutral)   // no season = holding
    }

    @Test func weightReadingLatestIsTheDayMean_whenTwoWeighInsSameDay() {
        let logs = [SulyLog(id: "a", date: Self.day(5), kg: 78.0), SulyLog(id: "b", date: Self.day(0), kg: 81.0),
                    SulyLog(id: "c", date: Self.day(0), kg: 82.0)]
        let snap = SulySnapshot(season: nil, trend: nil, logs: logs, fatPct: [], leanKg: [], fetchedAt: Date())
        let r = weightReading(snap, today: "2026-12-07")
        #expect(r.latestKg == 81.5)
        #expect(r.lastWeighInDaysAgo == 0)
    }

    @Test func weightReadingLatestIsThreeDaysBack_whenNoNewerWeighIn() {
        let snap = SulySnapshot(season: nil, trend: nil, logs: [SulyLog(id: "a", date: Self.day(3), kg: 82.1)],
                                fatPct: [], leanKg: [], fetchedAt: Date())
        let r = weightReading(snap, today: "2026-12-07")
        #expect(r.latestKg == 82.1)
        #expect(r.lastWeighInDaysAgo == 3)
    }

    @Test func weightReadingLatestIsNil_whenNoLogs() {
        let snap = SulySnapshot(season: nil, trend: nil, logs: [], fatPct: [], leanKg: [], fetchedAt: Date())
        #expect(weightReading(snap, today: "2026-12-07").latestKg == nil)
        #expect(weightReading(nil, today: "2026-12-07").latestKg == nil)
    }

    // MARK: summary

    static func reading(_ kind: VitalKind, today: Double?, normal: ClosedRange<Double>?) -> VitalReading {
        VitalReading(kind: kind, today: today, series: [], normal: normal, calibrating: normal == nil ? .init(have: 3, need: 7) : nil,
                     baseline: normal.map { ($0.lowerBound + $0.upperBound) / 2 })
    }

    @Test func summaryCountsFreshVerdictsAndNamesDirections() {
        let v: [VitalKind: VitalReading] = [
            .restingHr: Self.reading(.restingHr, today: 63, normal: 52...56),
            .hrv: Self.reading(.hrv, today: 38, normal: 48...57),
            .respRate: Self.reading(.respRate, today: 14.2, normal: 13.9...14.6),
            .spo2: Self.reading(.spo2, today: nil, normal: 96...98),
            .wristTemp: Self.reading(.wristTemp, today: 36.1, normal: nil),
        ]
        let sleep = SleepReading(lastNight: 420, nights: [], normal: 400...450, calibrating: nil)
        let staleFat = SparseReading(kind: .bodyFat, latest: 30, ageDays: 20, series: [], normal: 20...22, calibrating: nil)
        let s = bodySummary(vitals: v, sleep: sleep, sparse: [.bodyFat: staleFat])!
        #expect(s.checked == 4)
        #expect(s.normal == 2)
        #expect(s.off == [BodyFlag(item: .vital(.restingHr), direction: .higher), BodyFlag(item: .vital(.hrv), direction: .lower)])
        #expect(s.meaningful)
        let t = bodySummaryText(s)
        #expect(t.headline == "Nyugalmi pulzus magasabb, HRV alacsonyabb a szokásosnál")
        #expect(t.sentence.contains("készülő betegség"))
    }

    @Test func slightlyOffSignalsAreNotMeaningful() {
        // both just past the band (less than half its width): named as off, but no fatigue / illness sentence
        let v: [VitalKind: VitalReading] = [
            .restingHr: Self.reading(.restingHr, today: 57, normal: 52...56),
            .hrv: Self.reading(.hrv, today: 46, normal: 48...57),
        ]
        let s = bodySummary(vitals: v, sleep: nil, sparse: [:])!
        #expect(s.off.count == 2)
        #expect(!s.meaningful)
        #expect(!bodySummaryText(s).sentence.contains("betegség"))
    }

    @Test func summaryAllNormalAndNilWhenNothingChecked() {
        let v: [VitalKind: VitalReading] = [.hrv: Self.reading(.hrv, today: 52, normal: 48...57)]
        let s = bodySummary(vitals: v, sleep: nil, sparse: [:])!
        #expect(s.off.isEmpty)
        #expect(!s.meaningful)
        #expect(bodySummaryText(s).headline == "Minden a megszokott tartományban")
        #expect(bodySummary(vitals: [:], sleep: nil, sparse: [:]) == nil)
    }

    @Test func oneSignalIsNotMeaningful() {
        let v: [VitalKind: VitalReading] = [.restingHr: Self.reading(.restingHr, today: 63, normal: 52...56)]
        let s = bodySummary(vitals: v, sleep: nil, sparse: [:])!
        #expect(!s.meaningful)
        #expect(bodySummaryText(s).headline == "Nyugalmi pulzus magasabb a szokásosnál")
    }

    @Test func wristTempDeviationUsesBaseline() {
        let r = Self.reading(.wristTemp, today: 36.3, normal: 35.9...36.1)
        #expect(abs((r.deviation ?? 0) - 0.3) < 0.0001)
    }
}
