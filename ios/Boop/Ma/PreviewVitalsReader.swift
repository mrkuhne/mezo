#if DEBUG
import Foundation
import BoopCore

/// Simulator review (`mezo-r36n9.288.3`): Apple Health in the simulator is empty, so thirty invented days of the
/// overnight values, steps and active energy. `-previewVitals none|calibrating|off` (default: all in range).
struct PreviewVitalsReader: HealthReader {
    func sleepSamples(from: Date, to: Date) async throws -> [SleepSample] { [] }
    func sleepChanges(anchor: Data?, from: Date) async throws -> HealthChange<SleepSample> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func workoutChanges(anchor: Data?, from: Date) async throws -> HealthChange<WorkoutSample> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func sampleChanges(_ metric: HealthMetric, anchor: Data?, from: Date) async throws -> HealthChange<HealthSampleValue> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func heartRateBuckets(from: Date, to: Date) async throws -> [HeartRateBucket] { [] }
    func heartRate(during intervals: [DateInterval]) async throws -> HeartRateStats? { nil }
    func readSamples(_ metric: HealthMetric, from: Date, to: Date) async throws -> [HealthSampleValue] { [] }

    struct Denied: Error {}

    func dayTotals(from: Date, to: Date, calendar: Calendar) async throws -> [DayTotals] {
        let mode = UserDefaults.standard.string(forKey: "previewVitals")
        if mode == "none" { throw Denied() }
        let count = mode == "calibrating" ? 4 : 31
        return (0..<count).map { i in
            let back = count - 1 - i
            let day = calendar.date(byAdding: .day, value: -back, to: to) ?? to
            let c = calendar.dateComponents([.year, .month, .day], from: day)
            let date = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            let w = sin(Double(i) * 0.9) + 0.6 * sin(Double(i) * 0.37)
            let isToday = back == 0
            var d = DayTotals(date: date)
            d.restingHr = Int((54 + w * 2.2 + (isToday && mode == "off" ? 9 : 0)).rounded())
            d.hrvMs = 52 + w * 5 + (isToday ? 6 : 0)
            d.respRate = 14.2 + w * 0.4
            d.spo2Pct = 97 + w * 0.5
            d.wristTempC = 36.1 + w * 0.12
            d.steps = isToday ? 6240 : Int(8200 + w * 2400)
            d.activeKcal = isToday ? 310 : Int(520 + w * 160)
            return d
        }
    }
}
#endif
