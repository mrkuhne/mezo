import SwiftUI
import BoopCore
import BoopDesign

// The Napló tab's week strip and one-line rows (owner feedback 2026-12-07 on S3, `mezo-r36n9.288.5`): the week's days
// on top to jump between, then the day's manual entries and the automatic numbers, one row each.

// MARK: - Week

/// One day of the Napló's week strip.
struct NaploWeekDay: Equatable, Identifiable {
    let id: String          // yyyy-MM-dd
    let letter: String      // „H", „K", „Sze" …
    let number: String      // „7"
    let isToday: Bool
    let isSelected: Bool
    let isFuture: Bool
    /// Something was written that day (a check-in, a journal line or the day's close).
    let hasEntry: Bool

    var accessibility: String { accessibility(yes: "Van bejegyzés.", no: "Nincs bejegyzés.") }

    /// The day read aloud with the strip's own words for a marked / unmarked day (Test: a weigh-in, `.349`).
    func accessibility(yes: String, no: String) -> String {
        var parts = ["\(letter) \(number)."]
        if isToday { parts.append("Ma.") }
        parts.append(isFuture ? "Még nem jött el." : (hasEntry ? yes : no))
        return parts.joined(separator: " ")
    }
}

enum NaploWeek {
    static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    /// The Mon–Sun week of `selected` (today's week by default), with each day's mark.
    static func days(today: String, selected: String, hasEntry: (String) -> Bool) -> [NaploWeekDay] {
        let week = NaploDays.week(containing: selected)
        return NaploDays.days(from: week.from, to: week.to).enumerated().map { i, day in
            NaploWeekDay(id: day, letter: letters[min(i, 6)], number: String(Int(day.suffix(2)) ?? 0),
                         isToday: day == today, isSelected: day == selected, isFuture: day > today,
                         hasEntry: day <= today && hasEntry(day))
        }
    }

    /// The same weekday `weeks` weeks away, never past today (a later week lands on today).
    static func shift(_ day: String, weeks: Int, today: String) -> String {
        guard let moved = shiftDays(day, by: weeks * 7) else { return day }
        return min(moved, today)
    }

    private static func shiftDays(_ day: String, by: Int) -> String? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2])),
              let s = cal.date(byAdding: .day, value: by, to: d) else { return nil }
        let c = cal.dateComponents([.year, .month, .day], from: s)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// A day has an entry when the phone's ledger holds a check-in, a non-empty journal line or the close.
    static func hasEntry(_ ledger: DayLedger) -> Bool {
        !ledger.checkIns.isEmpty || ledger.close != nil
            || ledger.journal.contains { !($0.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

// MARK: - Rows

/// „1,2 l" / „600 ml".
func naploWater(_ ml: Int) -> String {
    ml >= 1000 ? String(format: "%.1f l", Double(ml) / 1000).replacingOccurrences(of: ".", with: ",") : "\(ml) ml"
}

/// „8 000" in Hungarian grouping.
func naploGrouped(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "hu_HU"))) }
