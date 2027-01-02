#if DEBUG
import Foundation
import BoopCore

/// Simulator review (`mezo-r36n9.288.3`): Apple Health in the simulator is empty, so thirty invented days of the
/// overnight values, steps and active energy. `-previewVitals none|calibrating|off|ring|ringnew` (default: all in range).
struct PreviewVitalsReader: HealthReader {
    /// Thirty invented nights for the Test tab's sleep card (`mezo-r36n9.288.7`): ~7 hours, one night missing.
    func sleepSamples(from: Date, to: Date) async throws -> [SleepSample] {
        if UserDefaults.standard.string(forKey: "previewVitals") == "none" { return [] }
        let cal = Calendar.current
        let today = cal.startOfDay(for: to)
        return (0..<30).compactMap { back -> SleepSample? in
            guard back != 9 else { return nil }
            let wakeDay = cal.date(byAdding: .day, value: -back, to: today) ?? today
            let minutes = 420 + Int(25 * sin(Double(back) * 1.3))
            let wake = wakeDay.addingTimeInterval(6.4 * 3600)
            return SleepSample(start: wake.addingTimeInterval(-Double(minutes) * 60), end: wake, stage: .core,
                               source: "Preview", bundle: "com.apple.health.preview", device: "Watch7,1")
        }
    }
    func sleepChanges(anchor: Data?, from: Date) async throws -> HealthChange<SleepSample> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func workoutChanges(anchor: Data?, from: Date) async throws -> HealthChange<WorkoutSample> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func sampleChanges(_ metric: HealthMetric, anchor: Data?, from: Date) async throws -> HealthChange<HealthSampleValue> { HealthChange(added: [], deletedIds: [], anchor: Data()) }
    func heartRateBuckets(from: Date, to: Date) async throws -> [HeartRateBucket] { PAlvasPreview.pulse(from: from, to: to) }
    /// A ring's nights: `-previewVitals ring` (all month) or `ringnew` (five nights since he wears it).
    func heartRate(during intervals: [DateInterval]) async throws -> HeartRateStats? {
        guard let wake = intervals.last?.end, let mode = UserDefaults.standard.string(forKey: "previewVitals"), mode.hasPrefix("ring") else { return nil }
        let back = Int(BoopClock.now().timeIntervalSince(wake) / 86_400)
        return mode == "ringnew" && back > 4 ? nil : HeartRateStats(avg: 51 + 2 * sin(Double(back) * 0.9), max: 80)
    }
    func readSamples(_ metric: HealthMetric, from: Date, to: Date) async throws -> [HealthSampleValue] { [] }

    struct Denied: Error {}

    func dayTotals(from: Date, to: Date, calendar: Calendar) async throws -> [DayTotals] {
        let mode = UserDefaults.standard.string(forKey: "previewVitals")
        if mode == "none" { throw Denied() }
        let count = mode == "calibrating" ? 4 : 90
        return (0..<count).map { i in
            let back = count - 1 - i
            let day = calendar.date(byAdding: .day, value: -back, to: to) ?? to
            let c = calendar.dateComponents([.year, .month, .day], from: day)
            let date = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            let w = sin(Double(i) * 0.9) + 0.6 * sin(Double(i) * 0.37)
            let isToday = back == 0
            var d = DayTotals(date: date)
            if mode?.hasPrefix("ring") != true { d.restingHr = Int((54 + w * 2.2 + (isToday && mode == "off" ? 9 : 0)).rounded()) }
            d.hrvMs = 52 + w * 5 + (isToday ? 6 : 0)
            d.respRate = 14.2 + w * 0.4
            d.spo2Pct = 97 + w * 0.5
            d.wristTempC = 36.1 + w * 0.12
            d.steps = isToday ? 6240 : Int(8200 + w * 2400)
            d.activeKcal = isToday ? 310 : Int(520 + w * 160)
            if back % 9 == 3 { d.vo2max = 43.5 + w * 0.5 }
            return d
        }
    }
}
#endif
