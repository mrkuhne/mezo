import Foundation

// „Mire alapozom" as a page of its own: everything behind one pattern of „Igaz ez rád?" — how sure Atlas is, the days
// one by one, the two kinds of day side by side, example days, how the belief moved, what an „Igaz" changes, and the
// reasoning behind doors. The server already keeps all of it (`PatternPairDetailResponse`: aligned days, nightly
// evidence events, the critique); this is the read model the page draws.

/// One day behind a pattern: did its cause happen, and did the claimed effect show. `nil` = nothing recorded that day.
public struct AHetedObsDay: Codable, Equatable, Hashable, Identifiable, Sendable {
    /// `yyyy-MM-dd`.
    public let date: String
    public let cause: Bool?
    public let effect: Bool?
    public var id: String { date }
    public init(date: String, cause: Bool? = nil, effect: Bool? = nil) { self.date = date; self.cause = cause; self.effect = effect }
    /// Both sides are known, so the day counts on one side of the comparison.
    public var counts: Bool { cause != nil && effect != nil }
}

/// One side of „A különbség": the cause days or the other days, as one bar.
public struct AHetedObsCompare: Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let value: String
    /// 0…1, the bar's length.
    public let fraction: Double
    public init(id: String, label: String, value: String, fraction: Double) {
        self.id = id; self.label = label; self.value = value; self.fraction = min(1, max(0, fraction))
    }
}

/// A day he can remember: what happened, and whether it speaks for the pattern or against it.
public struct AHetedObsExample: Equatable, Hashable, Identifiable, Sendable {
    public struct Line: Equatable, Hashable, Sendable {
        public let symbol: String
        public let text: String
        public init(symbol: String, text: String) { self.symbol = symbol; self.text = text }
    }
    /// `yyyy-MM-dd`.
    public let date: String
    public let supports: Bool
    public let lines: [Line]
    public var id: String { date }
    public init(date: String, supports: Bool, lines: [Line]) { self.date = date; self.supports = supports; self.lines = lines }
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
    /// Checked occasions needed before Atlas says more than „sejtés".
    public static let defaultNeed = 6

    public let hits: Int
    public let misses: Int
    public let need: Int
    /// Atlas's own certainty, 0…1, when the server has one.
    public let belief: Double?
    /// The two things the pattern ties together, as he would say them: „edzésnap", „hosszabb alvás".
    public let causeWord: String
    public let effectWord: String
    public let days: [AHetedObsDay]
    public let compare: [AHetedObsCompare]
    public let examples: [AHetedObsExample]
    /// `yyyy-MM-dd`: the first day Atlas noticed it.
    public let since: String?
    /// The belief week by week, oldest first.
    public let trend: [Double?]
    /// What Atlas does differently once he marks it true.
    public let ifTrue: String?
    public let reasoning: String?
    public let alternative: String?
    public let origin: String?
    public let method: [String]
    public let missing: String?

    public init(hits: Int = 0, misses: Int = 0, need: Int = AHetedObservation.defaultNeed, belief: Double? = nil,
                causeWord: String = "", effectWord: String = "", days: [AHetedObsDay] = [], compare: [AHetedObsCompare] = [],
                examples: [AHetedObsExample] = [], since: String? = nil, trend: [Double?] = [], ifTrue: String? = nil,
                reasoning: String? = nil, alternative: String? = nil, origin: String? = nil, method: [String] = [],
                missing: String? = nil) {
        self.hits = max(0, hits); self.misses = max(0, misses); self.need = max(1, need); self.belief = belief
        self.causeWord = causeWord; self.effectWord = effectWord; self.days = days; self.compare = compare
        self.examples = examples; self.since = since; self.trend = trend; self.ifTrue = ifTrue
        self.reasoning = reasoning; self.alternative = alternative; self.origin = origin; self.method = method
        self.missing = missing
    }

    /// What the card alone knows: the counts and nothing drawn. The page still opens on it, with its counter.
    public init(ask: AHetedAsk) {
        self.init(hits: ask.hits, misses: ask.misses, reasoning: ask.evidence.isEmpty ? nil : ask.evidence.joined(separator: "\n"))
    }

    public var tested: Int { hits + misses }
    /// Too few checked occasions to say more than a guess.
    public var collecting: Bool { tested < need }

    public var stage: AHetedObsStage {
        if collecting { return .guess }
        let sure = belief ?? (Double(hits) / Double(max(1, tested)))
        return sure >= 0.7 ? .reliable : .forming
    }

    public var hasDoors: Bool { reasoning != nil || alternative != nil || origin != nil || !method.isEmpty || missing != nil }
}

// MARK: The days as weeks

/// Monday first, 0…6.
func aHetedObsWeekday(_ date: Date, calendar: Calendar) -> Int {
    (calendar.component(.weekday, from: date) + 5) % 7
}

/// The days as Monday–Sunday rows, oldest week first; a day with no entry is `nil`. At most `last` weeks.
public func aHetedObsWeeks(_ days: [AHetedObsDay], last: Int = 6, calendar: Calendar = .current) -> [[AHetedObsDay?]] {
    var rows: [String: [AHetedObsDay?]] = [:]
    for d in days {
        guard let date = aHetedDate(d.date, calendar: calendar) else { continue }
        let i = aHetedObsWeekday(date, calendar: calendar)
        guard let monday = calendar.date(byAdding: .day, value: -i, to: date) else { continue }
        let key = aHetedKey(monday, calendar: calendar)
        var row = rows[key] ?? Array(repeating: nil, count: 7)
        row[i] = d
        rows[key] = row
    }
    return rows.keys.sorted().suffix(max(1, last)).compactMap { rows[$0] }
}

/// How often the effect showed on cause days and on the other days; only days where both sides are known.
public func aHetedObsCounts(_ days: [AHetedObsDay]) -> (causeHit: Int, causeAll: Int, otherHit: Int, otherAll: Int) {
    var r = (causeHit: 0, causeAll: 0, otherHit: 0, otherAll: 0)
    for d in days {
        guard let c = d.cause, let e = d.effect else { continue }
        if c { r.causeAll += 1; if e { r.causeHit += 1 } } else { r.otherAll += 1; if e { r.otherHit += 1 } }
    }
    return r
}

/// „A különbség" from yes / no days: „Edzésnapon 5 / 6", „Más napokon 6 / 20". Empty until both kinds of day exist.
public func aHetedObsCompare(_ days: [AHetedObsDay], causeLabel: String, otherLabel: String = "Más napokon") -> [AHetedObsCompare] {
    let c = aHetedObsCounts(days)
    guard c.causeAll > 0, c.otherAll > 0 else { return [] }
    return [
        AHetedObsCompare(id: "cause", label: causeLabel, value: "\(c.causeHit) / \(c.causeAll)",
                         fraction: Double(c.causeHit) / Double(c.causeAll)),
        AHetedObsCompare(id: "other", label: otherLabel, value: "\(c.otherHit) / \(c.otherAll)",
                         fraction: Double(c.otherHit) / Double(c.otherAll)),
    ]
}

// MARK: Words

private let aHetedObsMonths = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
private let aHetedObsWeekdays = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

/// „dec. 16." — or with the weekday: „dec. 16., kedd".
public func aHetedObsDayLabel(_ iso: String, weekday: Bool = false, calendar: Calendar = .current) -> String {
    guard let d = aHetedDate(iso, calendar: calendar) else { return iso }
    let m = calendar.component(.month, from: d), day = calendar.component(.day, from: d)
    let short = "\(aHetedObsMonths[(m - 1) % 12]) \(day)."
    return weekday ? "\(short), \(aHetedObsWeekdays[aHetedObsWeekday(d, calendar: calendar)])" : short
}

/// Which way the belief moved between its first and last known week; `nil` with fewer than two.
public func aHetedObsTrendWord(_ trend: [Double?]) -> String? {
    let known = trend.compactMap { $0 }
    guard known.count > 1, let first = known.first, let last = known.last else { return nil }
    if last - first > 0.08 { return "erősödik" }
    if first - last > 0.08 { return "gyengül" }
    return "nem változik"
}
