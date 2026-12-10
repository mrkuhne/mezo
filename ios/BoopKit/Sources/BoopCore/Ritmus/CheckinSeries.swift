import Foundation

/// One item's page in the summary's chart pager (mezo-r36n9.340 spec §5.7): today's answers over the day, the week
/// average when there is enough history, and a neutral trend phrase.
public struct ItemSeries: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        /// Minutes since local midnight.
        public let minute: Int
        public let value: Int
        public init(minute: Int, value: Int) { self.minute = minute; self.value = value }
    }

    public let key: String
    public let todayPoints: [Point]
    /// nil below `CheckinSeries.weekMinDays` days with an answer.
    public let weekAverage: Double?
    public let trend: String
    /// Today's latest answer.
    public var latest: Int? { todayPoints.last?.value }
}

public enum CheckinSeries {
    /// The pager's pages; it opens on `start`.
    public static let pagerOrder = ["mood", "stress", "energy", "mental", "body", "motivation", "hunger", "craving"]
    public static let start = "energy"
    /// Days with an answer an item needs before a week average is shown.
    public static let weekMinDays = 3

    /// `today` = the day's check-ins (any order); `week` = the 7 days before, by date.
    public static func build(key: String, today: [LedgerCheckIn], week: [String: [LedgerCheckIn]],
                             calendar: Calendar) -> ItemSeries {
        let points = today.sorted { $0.capturedAt < $1.capturedAt }.compactMap { c -> ItemSeries.Point? in
            guard let v = value(key, c) else { return nil }
            let parts = calendar.dateComponents([.hour, .minute], from: c.capturedAt)
            return .init(minute: (parts.hour ?? 0) * 60 + (parts.minute ?? 0), value: v)
        }
        let avg = weekAverage(key, week: week)
        return ItemSeries(key: key, todayPoints: points, weekAverage: avg, trend: trend(latest: points.last?.value, avg: avg))
    }

    /// Mean of every answer of the item in `week`, when it was answered on at least `weekMinDays` days.
    public static func weekAverage(_ key: String, week: [String: [LedgerCheckIn]]) -> Double? {
        var days = 0
        var all: [Int] = []
        for (_, checkIns) in week {
            let vs = checkIns.compactMap { value(key, $0) }
            if !vs.isEmpty { days += 1; all += vs }
        }
        guard days >= weekMinDays, !all.isEmpty else { return nil }
        return Double(all.reduce(0, +)) / Double(all.count)
    }

    /// Same words for every item — a higher stress is said the same way as a higher energy (no judgement).
    static func trend(latest: Int?, avg: Double?) -> String {
        guard let latest else { return "ma még nincs válasz" }
        guard let avg else { return "ma ez az első" }
        let d = Double(latest) - avg
        if d > 0.5 { return "a heti átlagod felett" }
        if d < -0.5 { return "a heti átlagod alatt" }
        return "a heti átlagodon"
    }

    static func value(_ key: String, _ c: LedgerCheckIn) -> Int? {
        key == "pain" ? (c.pain == true ? c.painIntensity : nil) : c.values[key]
    }
}
