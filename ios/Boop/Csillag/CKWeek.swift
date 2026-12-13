import SwiftUI
import BoopDesign

/// The shared week strip's days and the shared date wording, so all five pages count days the same way
/// (Monday first, Hungarian names, the device's zone — the same day arithmetic the shipped pages use).
enum CKWeek {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.locale = Locale(identifier: "hu_HU")
        c.timeZone = .current
        return c
    }

    static func ymd(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    /// „Ma · december 13., vasárnap" / „Tegnap · …" / „december 9., szerda".
    static func dateLine(_ date: Date, today: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "MMMM d., EEEE"
        let text = f.string(from: date)
        let cal = calendar
        if cal.isDate(date, inSameDayAs: today) { return "Ma · \(text)" }
        if let y = cal.date(byAdding: .day, value: -1, to: today), cal.isDate(date, inSameDayAs: y) { return "Tegnap · \(text)" }
        if let t = cal.date(byAdding: .day, value: 1, to: today), cal.isDate(date, inSameDayAs: t) { return "Holnap · \(text)" }
        return text
    }

    /// „dec. 13." — the compact header's date.
    static func shortLine(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "MMM d."
        return f.string(from: date)
    }

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    /// The Monday-first week that holds `selected`. `mark` and `ring` say what each day carries on this page;
    /// days after today are disabled unless `future` (Edzés plans ahead).
    static func days(selected: Date, today: Date = Date(), future: Bool = false,
                     mark: (String) -> CKNode.State = { _ in .none }, dot: (String) -> Bool = { _ in false },
                     ring: (String) -> Double? = { _ in nil }, word: (String) -> String? = { _ in nil }) -> [CKWeekDay] {
        let cal = calendar
        guard let monday = cal.dateInterval(of: .weekOfYear, for: selected)?.start else { return [] }
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "MMMM d., EEEE"
        let todayYmd = ymd(today), selectedYmd = ymd(selected)
        return (0..<7).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: monday) else { return nil }
            let key = ymd(d), isToday = key == todayYmd, isSelected = key == selectedYmd
            var spoken = f.string(from: d)
            if isToday { spoken += ", ma" }
            if let w = word(key) { spoken += ", \(w)" }
            return CKWeekDay(date: key, letter: letters[i], number: "\(cal.component(.day, from: d))", isToday: isToday,
                             isSelected: isSelected, enabled: future || key <= todayYmd, mark: mark(key), dot: dot(key),
                             ring: ring(key), accessibility: spoken)
        }
    }

    /// The same weekday `weeks` weeks away, never after today unless `future`.
    static func shifted(_ selected: Date, weeks: Int, today: Date = Date(), future: Bool = false) -> Date {
        let moved = calendar.date(byAdding: .day, value: weeks * 7, to: selected) ?? selected
        return !future && moved > today ? today : moved
    }
}
