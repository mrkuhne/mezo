import Foundation
import BoopDesign

/// Horizont's date words, one place for all five headers.
enum HZDates {
    static let hu = Locale(identifier: "hu_HU")

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.locale = hu
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }

    /// „VASÁRNAP · DEC. 13.” — the header's date line (caps are applied by `HZLabel`).
    static func line(_ date: Date) -> String {
        let w = DateFormatter(); w.locale = hu; w.dateFormat = "EEEE"
        let d = DateFormatter(); d.locale = hu; d.dateFormat = "MMM d."
        return "\(w.string(from: date)) · \(d.string(from: date))"
    }

    /// `yyyy-MM-dd` in the device's zone.
    static func ymd(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ ymd: String) -> Date? {
        let f = DateFormatter(); f.locale = hu; f.calendar = calendar; f.timeZone = .current; f.dateFormat = "yyyy-MM-dd"
        return f.date(from: ymd)
    }

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    /// The Monday-based week around `selected`, each day with the page's mark; days after `latest` are marked but the
    /// page decides whether a pick there means anything.
    static func week(selected: Date, today: Date = Date(), mark: (Date) -> VKWeekDay.Mark = { _ in .none },
                     dot: (Date) -> Color? = { _ in nil }) -> [VKWeekDay] {
        let cal = calendar
        let start = cal.dateInterval(of: .weekOfYear, for: selected)?.start ?? selected
        let long = DateFormatter(); long.locale = hu; long.dateFormat = "MMMM d., EEEE"
        return (0..<7).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { return nil }
            let isToday = cal.isDate(d, inSameDayAs: today)
            let sel = cal.isDate(d, inSameDayAs: selected)
            return VKWeekDay(date: ymd(d), letter: letters[i], number: "\(cal.component(.day, from: d))",
                             isToday: isToday, isSelected: sel, mark: mark(d), dot: dot(d),
                             accessibility: (isToday ? "Ma, " : "") + long.string(from: d))
        }
    }
}

import SwiftUI
