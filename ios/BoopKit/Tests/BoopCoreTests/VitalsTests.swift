import Foundation
import Testing
@testable import BoopCore

/// Personal baselines and the Egészségfigyelő (`mezo-r36n9.288.3`).
struct VitalsTests {
    /// `n` days ending on 2026-12-07; `value(i)` for day i (0 = oldest), nil = gap.
    static func days(_ n: Int, end: Int = 7, _ value: (Int) -> Double?, kind: VitalKind = .restingHr) -> [DayTotals] {
        (0..<n).map { i in
            let dayNo = end - (n - 1 - i)
            let date = dayNo >= 1 ? String(format: "2026-12-%02d", dayNo) : String(format: "2026-11-%02d", 30 + dayNo)
            var d = DayTotals(date: date)
            let v = value(i)
            switch kind {
            case .restingHr: d.restingHr = v.map { Int($0) }
            case .hrv: d.hrvMs = v
            case .respRate: d.respRate = v
            case .spo2: d.spo2Pct = v
            case .wristTemp: d.wristTempC = v
            case .steps: d.steps = v.map { Int($0) }
            case .activeKcal: d.activeKcal = v.map { Int($0) }
            }
            return d
        }
    }

    @Test func calibratingUnderSevenDays() {
        let r = vitalReadings(Self.days(6) { _ in 55 }, today: "2026-12-07")[.restingHr]!
        #expect(r.normal == nil)
        #expect(r.calibrating == .init(have: 5, need: 7))
        #expect(r.status == .calibrating)
    }

    @Test func normalIsP20toP80OfEarlierDays() {
        // earlier days 50…59 (10 days), today 55
        let d = Self.days(11) { i in i < 10 ? Double(50 + i) : 55 }
        let r = vitalReadings(d, today: "2026-12-07")[.restingHr]!
        #expect(r.today == 55)
        #expect(abs(r.normal!.lowerBound - 51.8) < 0.001)
        #expect(abs(r.normal!.upperBound - 57.2) < 0.001)
        #expect(r.status == .inRange)
        #expect(r.series.count == 11)
    }

    @Test func restingHrAboveNormalIsWorse() {
        let r = vitalReadings(Self.days(11) { i in i < 10 ? 55 : 64 }, today: "2026-12-07")[.restingHr]!
        #expect(r.status == .worse)
    }

    @Test func hrvAboveNormalIsBetter() {
        let r = vitalReadings(Self.days(11, { i in i < 10 ? 50 : 70 }, kind: .hrv), today: "2026-12-07")[.hrv]!
        #expect(r.status == .better)
    }

    @Test func overnightFallsBackToLastNight() {
        // today's row has no HRV yet; yesterday's (index 9) counts as today
        let r = vitalReadings(Self.days(11, { i in i == 10 ? nil : (i == 9 ? 48 : 50) }, kind: .hrv), today: "2026-12-07")[.hrv]!
        #expect(r.today == 48)
    }

    @Test func missingTodayIsMissing() {
        let r = vitalReadings(Self.days(11, { i in i == 10 ? nil : 5000 }, kind: .steps), today: "2026-12-07")[.steps]!
        #expect(r.today == nil)
        #expect(r.status == .missing)
    }

    @Test func summaryCountsFive() {
        var d = Self.days(11) { _ in 55 }
        for i in d.indices { d[i].hrvMs = 50; d[i].respRate = 14; d[i].spo2Pct = 97; d[i].wristTempC = 36.1 }
        let s = bodySummary(vitals: vitalReadings(d, today: "2026-12-07"), sleep: nil, sparse: [:])
        #expect(s?.checked == 5)
        #expect(s?.normal == 5)
        #expect(s?.off == [])
    }

    @Test func summaryListsOff() {
        var d = Self.days(11) { i in i < 10 ? 55 : 66 }
        for i in d.indices { d[i].respRate = 14 }
        let s = bodySummary(vitals: vitalReadings(d, today: "2026-12-07"), sleep: nil, sparse: [:])
        #expect(s?.checked == 2)
        #expect(s?.off == [BodyFlag(item: .vital(.restingHr), direction: .higher)])
    }

    @Test func summaryNilWithoutData() {
        #expect(bodySummary(vitals: vitalReadings([], today: "2026-12-07"), sleep: nil, sparse: [:]) == nil)
    }

    @Test func windowDropsOlderDays() {
        let d = Self.days(31) { i in i == 0 ? 99 : 55 }   // the oldest row is 30 days back: outside a 30-day window
        let r = vitalReadings(d, today: "2026-12-07")[.restingHr]!
        #expect(r.series.count == 30)
        #expect(!r.series.contains(99))
    }

    @MainActor @Test func storeKeepsReadingsOnError() async {
        let reader = DayTotalsReader()
        reader.rows = Self.days(11) { _ in 55 }
        let store = VitalsStore(reader: reader, calendar: Calendar(identifier: .gregorian),
                                clock: { Date(timeIntervalSince1970: 1_796_644_800) })   // 2026-12-07 12:00 UTC
        await store.load()
        #expect(store.readings[.restingHr]?.today != nil || store.readings[.restingHr] != nil)
        reader.fail = true
        await store.load(force: true)
        #expect(store.readings[.restingHr] != nil)
        #expect(!store.unavailable)
    }

    @MainActor @Test func storeWithoutReaderIsUnavailable() async {
        let store = VitalsStore(reader: nil)
        await store.load()
        #expect(store.unavailable)
    }
}

final class DayTotalsReader: HealthReader, @unchecked Sendable {
    var rows: [DayTotals] = []
    var fail = false
    struct Boom: Error {}
    func sleepSamples(from: Date, to: Date) async throws -> [SleepSample] { [] }
    func sleepChanges(anchor: Data?, from: Date) async throws -> HealthChange<SleepSample> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func dayTotals(from: Date, to: Date, calendar: Calendar) async throws -> [DayTotals] { if fail { throw Boom() }; return rows }
    func workoutChanges(anchor: Data?, from: Date) async throws -> HealthChange<WorkoutSample> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func sampleChanges(_ metric: HealthMetric, anchor: Data?, from: Date) async throws -> HealthChange<HealthSampleValue> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func heartRateBuckets(from: Date, to: Date) async throws -> [HeartRateBucket] { [] }
    func heartRate(during intervals: [DateInterval]) async throws -> HeartRateStats? { nil }
    func readSamples(_ metric: HealthMetric, from: Date, to: Date) async throws -> [HealthSampleValue] { [] }
}
