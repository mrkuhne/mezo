import Foundation

// Atlas's messages of the day (`mezo-r36n9.574`): morning, midday, evening. The Ma lead card carries the latest one of
// the day; its sheet holds the whole text, the day's other messages and the way back to earlier days.

/// One message Atlas wrote for a part of a day.
public struct DayMessage: Codable, Equatable, Sendable, Identifiable {
    /// The part of the day, in the order of the clock.
    public enum Part: String, Codable, CaseIterable, Sendable, Comparable {
        case morning, midday, evening
        private var order: Int { Part.allCases.firstIndex(of: self) ?? 0 }
        public static func < (a: Part, b: Part) -> Bool { a.order < b.order }
    }

    public var id: String { "\(date)/\(part.rawValue)" }
    /// `YYYY-MM-DD`
    public let date: String
    public let part: Part
    public let title: String
    /// One short sentence for the card; nil when the message has none (it is never cut out of the text).
    public let lead: String?
    public let body: [String]

    public init(date: String, part: Part, title: String, lead: String? = nil, body: [String]) {
        self.date = date; self.part = part; self.title = title; self.lead = lead; self.body = body
    }
}

/// The messages by day, and the rule of what leads.
public struct DayMessages: Equatable, Sendable {
    private var byDay: [String: [DayMessage]]
    /// Every day the server has a message for: a stop of the way back before its text is read.
    private var days: Set<String>

    public init(_ messages: [DayMessage] = [], days: Set<String> = []) {
        byDay = Dictionary(grouping: messages, by: \.date).mapValues { $0.sorted { $0.part < $1.part } }
        self.days = days
    }

    public func messages(on date: String) -> [DayMessage] { byDay[date] ?? [] }

    /// What the lead card carries: the day's latest message; nil = none yet, the brief's own sentence stays.
    public func lead(on date: String) -> DayMessage? { messages(on: date).last }

    /// The nearest earlier day that has a message: the way back never stops on an empty day. `also`: the days
    /// that have something else to read (the opening day, a day with a review).
    public func day(before date: String, also: Set<String> = []) -> String? { stops(also).filter { $0 < date }.max() }

    /// The nearest later stop; the way forward always ends on today.
    public func day(after date: String, today: String, also: Set<String> = []) -> String? {
        stops(also).filter { $0 > date && $0 <= today }.min() ?? (date < today ? today : nil)
    }

    /// One day's answer takes the place of what was known of that day. The server's list of days is the whole one; the
    /// phone's copy may be an older one, so it only adds.
    mutating func take(_ list: [DayMessage], on date: String, days: Set<String>, fresh: Bool) {
        byDay[date] = list.isEmpty ? nil : list.sorted { $0.part < $1.part }
        self.days = fresh ? days : self.days.union(days)
    }

    private func stops(_ also: Set<String>) -> Set<String> { also.union(byDay.keys).union(days) }
}
