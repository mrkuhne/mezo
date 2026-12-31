import Foundation

// MARK: - The Rekordok sheet (spec 2026-11-30 §5.8)

/// The all-time records request. A failure is never shown as „no history".
public enum RecordsLoad: Equatable, Sendable { case loading, failed, loaded([ExerciseRecord]) }

/// What the sheet shows for one exercise of the running workout. The hero, the all-time row and the days come from
/// the stored baseline and today's own sets, so they work offline; only `totals` needs the records request.
public struct RecordsSheetModel: Equatable, Sendable {
    public enum Hero: Equatable, Sendable {
        case best(title: String, set: RecordSet)
        /// The day has no record yet: no number is made up for it.
        case firstTime(title: String)
        case none
    }

    public struct DayRow: Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var best: RecordSet?
        public var isCurrent: Bool
        /// „82,5 kg × 8" or „még nincs".
        public var text: String { best.map(recordText) ?? "még nincs" }
    }

    public enum Totals: Equatable, Sendable { case loading, failed, empty, rows(ExerciseRecord) }

    public private(set) var hero = Hero.none
    /// Only with per-day records: there it is the second card. With one shared history the hero is the all-time best.
    public private(set) var allTime: RecordSet?
    /// The block's days, in block order; empty with one shared history.
    public private(set) var days: [DayRow] = []
    public private(set) var totals: Totals
    /// No baseline (an older server or saved plan): the sheet stays as it was and doesn't guess at a day.
    public private(set) var legacy = false

    /// The ends of the weight scale the days share, 5 kg beyond the lowest and the highest record.
    public var scale: (low: Double, high: Double)? {
        let kgs = days.compactMap { $0.best?.weightKg }
        guard let low = kgs.min(), let high = kgs.max() else { return nil }
        return (low - 5, high + 5)
    }

    /// Nothing at all is known about the exercise.
    public var isEmpty: Bool { hero == .none && totals == .empty }

    public init(exercise: SessionExercise, records: RecordsLoad, today: String) {
        totals = switch records {
        case .loading: .loading
        case .failed: .failed
        case .loaded(let all): Self.match(exercise, in: all).map(Totals.rows) ?? .empty
        }
        guard let baseline = exercise.recordBaseline?.usable else {
            legacy = true
            return
        }
        let todaysBest = exercise.logged
            .filter { $0.kind == .working && $0.carriedFrom == nil && $0.kg != nil }
            .reduce(RecordSet?.none) { Self.better($0, RecordSet(weightKg: $1.kg, reps: $1.reps, date: today)) }
        // A bodyweight-only or brand-new exercise has no weighted best anywhere: no hero and no empty day list.
        guard let allTimeBest = Self.better(baseline.allTimeBest, todaysBest) else { return }
        guard baseline.scope == .day, let current = baseline.currentDay else {
            hero = .best(title: recordTitle(level: .allTime), set: allTimeBest)
            return
        }
        let title = recordTitle(level: .day, dayLabel: current.dayLabel, workout: current.workout)
        hero = Self.better(current.best, todaysBest).map { .best(title: title, set: $0) } ?? .firstTime(title: title)
        allTime = allTimeBest
        days = baseline.days.map {
            DayRow(id: $0.templateSessionId, name: $0.workout ?? Self.name($0.dayLabel),
                   best: $0.isCurrent ? Self.better($0.best, todaysBest) : $0.best, isCurrent: $0.isCurrent)
        }
    }

    /// Heavier wins, then more reps. A tie keeps the first, so its date stays too; a set with no weight never counts.
    private static func better(_ a: RecordSet?, _ b: RecordSet?) -> RecordSet? {
        guard let b, let bKg = b.weightKg else { return a?.weightKg == nil ? nil : a }
        guard let a, let aKg = a.weightKg else { return b }
        return (bKg, b.reps) > (aKg, a.reps) ? b : a
    }

    /// By catalog id when both sides have one, even if the names agree; otherwise by name.
    private static func match(_ e: SessionExercise, in records: [ExerciseRecord]) -> ExerciseRecord? {
        if let id = e.catalogId, let hit = records.first(where: { $0.catalogId == id }) { return hit }
        return records.first {
            (e.catalogId == nil || $0.catalogId == nil) && $0.name.caseInsensitiveCompare(e.name) == .orderedSame
        }
    }

    /// „Hétfő", or the day's own label when it names no weekday.
    private static func name(_ label: String?) -> String {
        guard let label, !label.isEmpty else { return "Edzésnap" }
        return TrainWeekdays.index(of: label).map(TrainWeekdays.name) ?? label
    }
}

/// „82,5 kg × 8"; only the reps when the set has no weight.
public func recordText(_ set: RecordSet) -> String {
    [set.weightKg.map(formatKg), "\(set.reps)"].compactMap { $0 }.joined(separator: " × ")
}
