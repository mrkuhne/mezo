import Foundation

// MARK: - Gold (spec 2026-11-30 §5.5)

public enum RecordLevel: String, Codable, Equatable, Sendable { case day, allTime }

/// Frozen on the gold set when it is judged: what it beat, and the day's label. A moving bar, a swap or a fresh
/// plan never changes it; only re-judging the set after an edit replaces it.
public struct RecordMark: Codable, Equatable, Sendable {
    public var level: RecordLevel
    public var previousKg: Double
    public var previousReps: Int
    /// The template day's label („Hét"); only a day record has one.
    public var dayLabel: String?
    /// The workout the record belongs to, where one stands on many days (`RecordDay.workout`).
    public var workout: String?
    public init(level: RecordLevel, previousKg: Double, previousReps: Int, dayLabel: String? = nil, workout: String? = nil) {
        self.level = level; self.previousKg = previousKg; self.previousReps = previousReps; self.dayLabel = dayLabel
        self.workout = workout
    }
}

public enum RecordJudge {
    /// The mark of a gold set, or nil when the set isn't gold. `before` is this exercise's earlier sets in the order
    /// they were logged; the ones a swap carried over never count.
    ///
    /// Each bar is the larger of the baseline's value and those sets. With a day record, gold means beating the
    /// day's bar, and the level is all-time when it beats that one too. Without one, only the all-time bar counts.
    public static func mark(kg: Double?, reps: Int, kind: SetKind, before: [SessionSet],
                            baseline: RecordBaseline?) -> RecordMark? {
        guard kind == .working, let kg, let baseline = baseline?.usable,
              let allTimeBest = bar(baseline.allTimeBest) else { return nil }
        let new = Bar(kg: kg, reps: reps)
        let own = before.filter { $0.kind == .working && $0.carriedFrom == nil }
            .compactMap { set in set.kg.map { Bar(kg: $0, reps: set.reps) } }
        let allTime = own.reduce(allTimeBest, max)
        if baseline.scope == .day, let day = baseline.currentDay, let dayBest = bar(day.best) {
            let dayBar = own.reduce(dayBest, max)
            guard new > dayBar else { return nil }
            guard new > allTime else {
                return RecordMark(level: .day, previousKg: dayBar.kg, previousReps: dayBar.reps, dayLabel: day.dayLabel,
                                  workout: day.workout)
            }
        }
        guard new > allTime else { return nil }
        return RecordMark(level: .allTime, previousKg: allTime.kg, previousReps: allTime.reps)
    }

    /// Heavier wins, then more reps.
    private struct Bar: Comparable {
        var kg: Double
        var reps: Int
        static func < (a: Bar, b: Bar) -> Bool { (a.kg, a.reps) < (b.kg, b.reps) }
    }

    /// A best without a weight is no bar.
    private static func bar(_ best: RecordSet?) -> Bar? {
        best.flatMap { set in set.weightKg.map { Bar(kg: $0, reps: set.reps) } }
    }
}

/// „Hétfői rekord", „Összesített csúcs"; „Napi rekord" when the day's label names no weekday, „Edzésrekord" where a
/// workout stands on many days.
public func recordTitle(_ mark: RecordMark) -> String { recordTitle(level: mark.level, dayLabel: mark.dayLabel, workout: mark.workout) }

/// The same title without a mark, for the Rekordok sheet.
func recordTitle(level: RecordLevel, dayLabel: String? = nil, workout: String? = nil) -> String {
    guard level == .day else { return "Összesített csúcs" }
    if workout != nil { return "Edzésrekord" }
    let day = dayAdjective(dayLabel)
    return day.prefix(1).uppercased() + day.dropFirst() + " rekord"
}

/// „Az eddigi hétfői legjobb 80 × 8 volt."
public func recordLine(_ mark: RecordMark) -> String {
    let byWorkout = mark.level == .day && mark.workout != nil
    let day = mark.level == .day && !byWorkout ? dayAdjective(mark.dayLabel) + " " : ""
    // „80 × 8": the same number as everywhere, without its unit.
    let kg = formatKg(mark.previousKg).replacingOccurrences(of: " kg", with: "")
    return "Az eddigi \(day)legjobb \(byWorkout ? "ezen az edzésen " : "")\(kg) × \(mark.previousReps) volt."
}

private func dayAdjective(_ label: String?) -> String {
    label.flatMap(TrainWeekdays.index(of:)).map(TrainWeekdays.adjective) ?? "napi"
}
