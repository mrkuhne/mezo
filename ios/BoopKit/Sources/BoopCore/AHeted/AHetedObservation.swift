import Foundation

// „Mire alapozom" as a page of its own: everything behind one pattern of „Igaz ez rád?". Every number on it counts
// days: a day speaks for the pattern or against it, and the dial, the grid, the comparison and the example days are
// all counted from the one list of days this type keeps, so they can never disagree. The server's nightly re-tests are not days and are never
// shown (mezo-r36n9.599).

/// One day behind a pattern: did its cause happen, and did the **claimed** effect show. `effect` follows the claim, not
/// the raw value: for „késői vacsora után kevesebbet alszol" a short night is `true`. `nil` = nothing recorded that day.
public struct AHetedObsDay: Codable, Equatable, Hashable, Identifiable, Sendable {
    /// `yyyy-MM-dd`.
    public let date: String
    public let cause: Bool?
    public let effect: Bool?
    public var id: String { date }
    public init(date: String, cause: Bool? = nil, effect: Bool? = nil) { self.date = date; self.cause = cause; self.effect = effect }
    /// Whether the day speaks for the pattern (both happened, or neither did) or against it; `nil` when a side is missing.
    public var supports: Bool? {
        guard let cause, let effect else { return nil }
        return cause == effect
    }
}

/// One side of „A különbség": the cause days or the other days, as one bar.
public struct AHetedObsCompare: Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let hit: Int
    public let all: Int
    public init(id: String, label: String, hit: Int, all: Int) { self.id = id; self.label = label; self.hit = hit; self.all = all }
    public var fraction: Double { all > 0 ? min(1, max(0, Double(hit) / Double(all))) : 0 }
}

/// A day he can remember: what happened. Whether it speaks for the pattern is the day's own mark (`AHetedObservation.mark`).
public struct AHetedObsExample: Equatable, Hashable, Identifiable, Sendable {
    public struct Line: Equatable, Hashable, Sendable {
        public let symbol: String
        public let text: String
        public init(symbol: String, text: String) { self.symbol = symbol; self.text = text }
    }
    /// `yyyy-MM-dd`.
    public let date: String
    public let lines: [Line]
    public var id: String { date }
    public init(date: String, lines: [Line]) { self.date = date; self.lines = lines }
}

/// How sure Atlas is, in three words he can weigh.
public enum AHetedObsStage: Int, CaseIterable, Sendable {
    case guess, forming, reliable
    public var word: String {
        switch self {
        case .guess: "Sejtés"
        case .forming: "Alakul"
        case .reliable: "Megbízható"
        }
    }
}

public struct AHetedObservation: Equatable, Sendable {
    /// What the pattern rests on.
    public enum Basis: Sendable {
        /// Read from his entries; there is nothing to count day by day.
        case notes
        /// Two things followed day by day.
        case days
    }

    public let basis: Basis
    /// Days with both sides known that the rule asks for before Atlas says more than „sejtés".
    public let need: Int
    /// The server's own test held: enough days, a clear link, the claimed direction. The share of days alone never
    /// makes a pattern reliable: 6 days of 8 is still easily chance.
    public let strong: Bool
    /// What the effect is called on the page: „hosszabb alvás".
    public let effectWord: String
    /// The two kinds of day in „A különbség": „Edzésnap után" and „Pihenőnap után".
    public let causeLabel: String
    public let otherLabel: String
    /// A date once (the first one sent), and only real dates.
    public let days: [AHetedObsDay]
    public let examples: [AHetedObsExample]
    /// `yyyy-MM-dd`: the first day Atlas noticed it.
    public let since: String?
    /// How strong the link was week by week, oldest first.
    public let trend: [Double?]
    public let reasoning: String?
    public let alternative: String?
    public let method: [String]
    public let missing: String?

    public init(basis: Basis = .days, need: Int = 8, strong: Bool = false, effectWord: String = "", causeLabel: String = "",
                otherLabel: String = "", days: [AHetedObsDay] = [], examples: [AHetedObsExample] = [], since: String? = nil,
                trend: [Double?] = [], reasoning: String? = nil, alternative: String? = nil, method: [String] = [],
                missing: String? = nil) {
        var seen: Set<String> = [], shown: Set<String> = []
        self.basis = basis; self.need = max(1, need); self.strong = strong; self.effectWord = effectWord
        self.causeLabel = causeLabel; self.otherLabel = otherLabel
        self.days = days.filter { aHetedObsDate($0.date, calendar: .current) != nil && seen.insert($0.date).inserted }
        self.examples = examples.filter { shown.insert($0.date).inserted }
        self.since = since; self.trend = trend
        self.reasoning = reasoning; self.alternative = alternative; self.method = method; self.missing = missing
    }

    /// Days where both sides are known.
    public var counted: Int { days.filter { $0.supports != nil }.count }
    /// Of those, the days that speak for the pattern.
    public var supporting: Int { days.filter { $0.supports == true }.count }
    /// Too few days yet to weigh them for or against.
    public var collecting: Bool { basis == .days && counted < need }
    /// Enough days: the grid, the comparison and the example marks may speak.
    public var weighed: Bool { basis == .days && counted >= need }

    /// Whether an example day speaks for the pattern; `nil` while there are too few days to say, and on a day that is not
    /// one of the counted ones.
    public func mark(_ example: AHetedObsExample) -> Bool? {
        weighed ? days.first { $0.date == example.date }?.supports : nil
    }

    /// „A különbség": how often the claimed effect showed on the cause days and on the other days. Empty until there are
    /// enough days and both kinds exist.
    public var compare: [AHetedObsCompare] {
        let known = days.filter { $0.supports != nil }
        let cause = known.filter { $0.cause == true }, other = known.filter { $0.cause == false }
        guard weighed, !cause.isEmpty, !other.isEmpty else { return [] }
        return [
            AHetedObsCompare(id: "cause", label: causeLabel, hit: cause.filter { $0.effect == true }.count, all: cause.count),
            AHetedObsCompare(id: "other", label: otherLabel, hit: other.filter { $0.effect == true }.count, all: other.count),
        ]
    }

    public var stage: AHetedObsStage {
        guard weighed else { return .guess }
        return strong ? .reliable : .forming
    }

    public var hasDoors: Bool { reasoning != nil || alternative != nil || !method.isEmpty || missing != nil }
}

// MARK: The days as weeks

/// Midnight of a `yyyy-MM-dd` day, `nil` for anything that is not a real date. Plain numbers, no formatter: the page
/// asks for every day it draws.
func aHetedObsDate(_ iso: String, calendar: Calendar) -> Date? {
    let n = iso.split(separator: "-", omittingEmptySubsequences: false).map { Int($0) }
    guard n.count == 3, let y = n[0], let m = n[1], let d = n[2],
          let date = calendar.date(from: DateComponents(year: y, month: m, day: d)) else { return nil }
    let back = calendar.dateComponents([.year, .month, .day], from: date)
    return back.year == y && back.month == m && back.day == d ? date : nil
}

/// Monday first, 0…6.
func aHetedObsWeekday(_ date: Date, calendar: Calendar) -> Int {
    (calendar.component(.weekday, from: date) + 5) % 7
}

/// The days as Monday–Sunday rows, oldest week first; a day with no entry is `nil`. Every week between the first and
/// the last day has a row, so a week without data shows as a gap instead of disappearing.
public func aHetedObsWeeks(_ days: [AHetedObsDay], calendar: Calendar = .current) -> [[AHetedObsDay?]] {
    var rows: [Date: [AHetedObsDay?]] = [:]
    for d in days {
        guard let date = aHetedObsDate(d.date, calendar: calendar) else { continue }
        let i = aHetedObsWeekday(date, calendar: calendar)
        guard let monday = calendar.date(byAdding: .day, value: -i, to: date) else { continue }
        rows[monday, default: Array(repeating: nil, count: 7)][i] = d
    }
    guard var at = rows.keys.min(), let last = rows.keys.max() else { return [] }
    var out: [[AHetedObsDay?]] = []
    while at <= last {
        out.append(rows[at] ?? Array(repeating: nil, count: 7))
        guard let next = calendar.date(byAdding: .day, value: 7, to: at) else { break }
        at = next
    }
    return out
}

// MARK: Words

private let aHetedObsMonths = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
private let aHetedObsWeekdays = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

/// „dec. 16." — or with the weekday: „dec. 16., szerda".
public func aHetedObsDayLabel(_ iso: String, weekday: Bool = false, calendar: Calendar = .current) -> String {
    guard let d = aHetedObsDate(iso, calendar: calendar) else { return iso }
    let m = calendar.component(.month, from: d), day = calendar.component(.day, from: d)
    let short = "\(aHetedObsMonths[(m - 1) % 12]) \(day)."
    return weekday ? "\(short), \(aHetedObsWeekdays[aHetedObsWeekday(d, calendar: calendar)])" : short
}

/// Which way the link moved between its first and last known week; `nil` with fewer than two.
public func aHetedObsTrendWord(_ trend: [Double?]) -> String? {
    let known = trend.compactMap { $0 }
    guard known.count > 1, let first = known.first, let last = known.last else { return nil }
    if last - first > 0.08 { return "erősödik" }
    if first - last > 0.08 { return "gyengül" }
    return "nem változik"
}

/// „Nov. 4. óta figyelem, és erősödik." — since when and which way, in one sentence.
public func aHetedObsSinceLine(_ obs: AHetedObservation, calendar: Calendar = .current) -> String? {
    guard let since = obs.since, aHetedObsDate(since, calendar: calendar) != nil else { return nil }
    let day = aHetedObsDayLabel(since, calendar: calendar)
    let start = day.prefix(1).uppercased() + day.dropFirst() + " óta figyelem"
    guard obs.weighed, let word = aHetedObsTrendWord(obs.trend) else { return start + "." }
    return start + ", és \(word)."
}
