import SwiftUI
import BoopDesign

/// The shared week of the five main pages (mezo-r36n9.429): the seven `RZWeekDay`s, Monday first, of the week that
/// holds a date. A page only says which day is chosen, which days it cannot open, and what a mark means there.
enum AtlasWeek {
    static let letters = ["H", "K", "Sz", "Cs", "P", "Sz", "V"]

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.timeZone = .current
        c.locale = Locale(identifier: "hu_HU")
        return c
    }

    static func monday(of date: Date) -> Date {
        let c = calendar, start = c.startOfDay(for: date)
        let weekday = c.component(.weekday, from: start)   // 1 = Sunday
        return c.date(byAdding: .day, value: -((weekday + 5) % 7), to: start) ?? start
    }

    /// "yyyy-MM-dd" in the device's zone.
    static func ymd(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    /// „december 13., szombat"
    static func long(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "MMMM d., EEEE"
        return f.string(from: date)
    }

    /// The header's date line: „Ma · december 13., szombat", „Tegnap · …", or the date alone.
    static func dateLine(_ date: Date, today: Date = Date()) -> String {
        let c = calendar
        if c.isDate(date, inSameDayAs: today) { return "Ma · \(long(date))" }
        if let y = c.date(byAdding: .day, value: -1, to: today), c.isDate(date, inSameDayAs: y) { return "Tegnap · \(long(date))" }
        if let t = c.date(byAdding: .day, value: 1, to: today), c.isDate(date, inSameDayAs: t) { return "Holnap · \(long(date))" }
        return long(date)
    }

    /// The seven days of the week that holds `anchor`.
    static func days(weekOf anchor: Date, selected: Date?, today: Date = Date(), earliest: Date? = nil, latest: Date? = nil,
                     mark: (Date) -> RZWeekDay.Mark = { _ in .none }, second: (Date) -> Color? = { _ in nil },
                     note: (Date) -> String? = { _ in nil }) -> [RZWeekDay] {
        let c = calendar, start = monday(of: anchor)
        return (0..<7).compactMap { i in
            guard let d = c.date(byAdding: .day, value: i, to: start) else { return nil }
            let isToday = c.isDate(d, inSameDayAs: today)
            let off = (latest.map { d > c.startOfDay(for: $0) } ?? false) || (earliest.map { d < c.startOfDay(for: $0) } ?? false)
            var spoken = (isToday ? "Ma, " : "") + long(d)
            if let n = note(d) { spoken += ", \(n)" }
            return RZWeekDay(id: ymd(d), letter: letters[i], number: "\(c.component(.day, from: d))", isToday: isToday,
                             isSelected: selected.map { c.isDate(d, inSameDayAs: $0) } ?? false, isDisabled: off,
                             mark: mark(d), secondDot: second(d), accessibility: spoken)
        }
    }

    /// The same weekday one week earlier or later, kept inside the allowed range.
    static func shifted(_ anchor: Date, by weeks: Int, earliest: Date? = nil, latest: Date? = nil) -> Date? {
        let c = calendar
        guard let moved = c.date(byAdding: .day, value: 7 * weeks, to: anchor) else { return nil }
        if let latest, monday(of: moved) > c.startOfDay(for: latest) { return nil }
        if let earliest, let sunday = c.date(byAdding: .day, value: 6, to: monday(of: moved)), sunday < c.startOfDay(for: earliest) { return nil }
        return moved
    }
}
