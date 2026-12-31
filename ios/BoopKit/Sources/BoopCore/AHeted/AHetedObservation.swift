import Foundation

// „Mire alapozom" as a page of its own: everything behind one pattern of „Igaz ez rád?". Every number on it counts
// days: a day speaks for the pattern or against it, and the dial, the grid, the comparison and the example days are
// all drawn from the same days, so they can never disagree. The server's nightly re-tests are not days and are never
// shown (mezo-r36n9.599).

/// One day behind a pattern: did its cause happen, and did the claimed effect show. `nil` = nothing recorded that day.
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

/// A day he can remember: what happened, and whether it speaks for the pattern. `supports` stays `nil` while there are
/// too few days to say, and on a day that is only the note the pattern was read from.
public struct AHetedObsExample: Equatable, Hashable, Identifiable, Sendable {
    public struct Line: Equatable, Hashable, Sendable {
        public let symbol: String
        public let text: String
        public init(symbol: String, text: String) { self.symbol = symbol; self.text = text }
    }
    /// `yyyy-MM-dd`.
    public let date: String
    public let supports: Bool?
    public let lines: [Line]
    public var id: String { date }
    public init(date: String, supports: Bool? = nil, lines: [Line]) { self.date = date; self.supports = supports; self.lines = lines }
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
    public let days: [AHetedObsDay]
    public let compare: [AHetedObsCompare]
    public let examples: [AHetedObsExample]
    /// `yyyy-MM-dd`: the first day Atlas noticed it.
    public let since: String?
    /// How strong the link was week by week, oldest first.
    public let trend: [Double?]
    /// What Atlas does differently once he marks it true.
    public let ifTrue: String?
    public let reasoning: String?
    public let alternative: String?
    public let method: [String]
    public let missing: String?

    public init(basis: Basis = .days, need: Int = 8, strong: Bool = false, effectWord: String = "", days: [AHetedObsDay] = [],
                compare: [AHetedObsCompare] = [], examples: [AHetedObsExample] = [], since: String? = nil, trend: [Double?] = [],
                ifTrue: String? = nil, reasoning: String? = nil, alternative: String? = nil, method: [String] = [],
                missing: String? = nil) {
        self.basis = basis; self.need = max(1, need); self.strong = strong; self.effectWord = effectWord; self.days = days
        self.compare = compare; self.examples = examples; self.since = since; self.trend = trend; self.ifTrue = ifTrue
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

    public var stage: AHetedObsStage {
        guard weighed else { return .guess }
        return strong ? .reliable : .forming
    }

    public var hasDoors: Bool { reasoning != nil || alternative != nil || !method.isEmpty || missing != nil }
}

// MARK: The days as weeks

/// Monday first, 0…6.
func aHetedObsWeekday(_ date: Date, calendar: Calendar) -> Int {
    (calendar.component(.weekday, from: date) + 5) % 7
}

/// The days as Monday–Sunday rows, oldest week first; a day with no entry is `nil`. Every week between the first and
/// the last day has a row, so a week without data shows as a gap instead of disappearing.
public func aHetedObsWeeks(_ days: [AHetedObsDay], calendar: Calendar = .current) -> [[AHetedObsDay?]] {
    var rows: [String: [AHetedObsDay?]] = [:]
    var mondays: [Date] = []
    for d in days {
        guard let date = aHetedDate(d.date, calendar: calendar) else { continue }
        let i = aHetedObsWeekday(date, calendar: calendar)
        guard let monday = calendar.date(byAdding: .day, value: -i, to: date) else { continue }
        let key = aHetedKey(monday, calendar: calendar)
        if rows[key] == nil { mondays.append(monday) }
        rows[key, default: Array(repeating: nil, count: 7)][i] = d
    }
    guard var at = mondays.min(), let last = mondays.max() else { return [] }
    var out: [[AHetedObsDay?]] = []
    while at <= last {
        out.append(rows[aHetedKey(at, calendar: calendar)] ?? Array(repeating: nil, count: 7))
        guard let next = calendar.date(byAdding: .day, value: 7, to: at) else { break }
        at = next
    }
    return out
}

/// „A különbség": how often the effect showed on the cause days and on the other days. Empty until both kinds exist.
public func aHetedObsCompare(_ days: [AHetedObsDay], causeLabel: String, otherLabel: String) -> [AHetedObsCompare] {
    let known = days.filter { $0.supports != nil }
    let cause = known.filter { $0.cause == true }, other = known.filter { $0.cause == false }
    guard !cause.isEmpty, !other.isEmpty else { return [] }
    return [
        AHetedObsCompare(id: "cause", label: causeLabel, hit: cause.filter { $0.effect == true }.count, all: cause.count),
        AHetedObsCompare(id: "other", label: otherLabel, hit: other.filter { $0.effect == true }.count, all: other.count),
    ]
}

// MARK: Words

private let aHetedObsMonths = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
private let aHetedObsWeekdays = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

/// „dec. 16." — or with the weekday: „dec. 16., szerda".
public func aHetedObsDayLabel(_ iso: String, weekday: Bool = false, calendar: Calendar = .current) -> String {
    guard let d = aHetedDate(iso, calendar: calendar) else { return iso }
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
    guard let since = obs.since, aHetedDate(since, calendar: calendar) != nil else { return nil }
    let day = aHetedObsDayLabel(since, calendar: calendar)
    let start = day.prefix(1).uppercased() + day.dropFirst() + " óta figyelem"
    guard obs.weighed, let word = aHetedObsTrendWord(obs.trend) else { return start + "." }
    return start + (word == "nem változik" ? ", és nem változik." : ", és \(word).")
}
