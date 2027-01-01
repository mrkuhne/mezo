import Foundation
import BoopCore

/// The weeks read for the calendar's marks, and which of them must be asked again.
struct KajaMarkWeeks {
    private(set) var weeks: [String: [KajaDay.WeekDay]] = [:]
    private var old: Set<String> = []

    /// A saved or deleted meal can change a past day's score: every week is asked again, its marks stay until then.
    mutating func outdated() { old = Set(weeks.keys) }

    /// Of these weeks the ones to ask: a past week once, the current one each time.
    func wanted(_ mondays: [String], current: String?) -> [String] {
        mondays.filter { weeks[$0] == nil || old.contains($0) || $0 == current }
    }

    /// The weeks that were read; one that could not be keeps its old marks.
    mutating func take(_ got: [String: [KajaDay.WeekDay]]) {
        weeks.merge(got) { _, new in new }
        old.subtract(got.keys)
    }
}

/// The Étel calendar's marks in Porcelán (mezo-r36n9.421.5): the days that have a food score. Since the week strip is
/// gone (#267) the calendar is where the scored days show. One server read returns a whole Monday-to-Sunday week, so
/// the month the calendar opens on needs one read per week of it.
enum KajaCalendarMarks {
    /// Every day of the given weeks that has a score.
    static func scored(_ weeks: [[KajaDay.WeekDay]]) -> Set<String> {
        Set(weeks.flatMap { $0 }.filter { $0.score != nil }.map(\.date))
    }

    /// One `yyyy-MM-dd` day per Monday-to-Sunday week that touches the month of `selected`, none after `today`:
    /// the Monday of each week (the Monday of the month's first week can fall in the month before).
    static func weekReads(selected: String, today: String, calendar base: Calendar) -> [String] {
        var cal = base
        cal.firstWeekday = 2
        guard let day = date(selected, cal), let last = date(today, cal),
              let month = cal.dateInterval(of: .month, for: day) else { return [] }
        var out: [String] = []
        var cursor = month.start
        while cursor < month.end, cursor <= last {
            if let week = cal.dateInterval(of: .weekOfYear, for: cursor) {
                let monday = ymd(week.start, cal)
                if !out.contains(monday) { out.append(monday) }
                cursor = week.end
            } else { break }
        }
        return out
    }

    private static func date(_ s: String, _ cal: Calendar) -> Date? {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    private static func ymd(_ d: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
