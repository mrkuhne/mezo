import Foundation

/// Mindful minutes of one day (mezo-r36n9.526): a ring app and a meditation app can write the same quiet
/// time, so overlapping sessions count once.
public enum MindfulMinutes {
    /// Total minutes covered by the union of the intervals (overlapping or touching ones merge), rounded once.
    public static func unionMinutes(_ intervals: [DateInterval]) -> Int {
        var seconds: TimeInterval = 0
        var covered = Date.distantPast
        for i in intervals.sorted(by: { $0.start < $1.start }) where i.end > covered {
            seconds += i.end.timeIntervalSince(max(i.start, covered))
            covered = i.end
        }
        return Int((seconds / 60).rounded())
    }
}
