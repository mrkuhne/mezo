import SwiftUI
import BoopCore
import BoopDesign

// Small shared pieces of the Mezociklusaim home, its sheets and the detail page (mezo-r36n9.288.28, spec
// 2026-12-08 §7.1): Hungarian dates, the hero's pills, the weeks as bars, the library cards. Look: the approved
// spike `MezoEletutSpike`, with the colour-scheme-aware kit tokens (never a literal white / black).

// MARK: - Dates

private let mezoHuMonths = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]
private let mezoHuWeekdays = ["hétfő", "kedd", "szerda", "csütörtök", "péntek", "szombat", "vasárnap"]

private var mezoCalendar: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
    cal.firstWeekday = 2
    return cal
}

private func mezoDate(_ iso: String?) -> Date? {
    guard let iso else { return nil }
    let p = iso.prefix(10).split(separator: "-").compactMap { Int($0) }
    guard p.count == 3 else { return nil }
    return mezoCalendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
}

/// „jan. 19." — empty when the date is unknown.
func mezoShortDate(_ iso: String?) -> String {
    guard let d = mezoDate(iso) else { return "" }
    let c = mezoCalendar.dateComponents([.month, .day], from: d)
    return "\(mezoHuMonths[(c.month ?? 1) - 1]) \(c.day ?? 1)."
}

/// „jan. 19., hétfő".
func mezoLongDate(_ iso: String?) -> String {
    guard let d = mezoDate(iso) else { return "" }
    let weekday = (mezoCalendar.component(.weekday, from: d) + 5) % 7
    return "\(mezoShortDate(iso)), \(mezoHuWeekdays[weekday])"
}

/// Whole days from `today` to `iso`; 0 when it is today or past, or unknown.
func mezoDaysUntil(_ iso: String?, today: Date) -> Int {
    guard let d = mezoDate(iso) else { return 0 }
    return max(0, mezoCalendar.dateComponents([.day], from: mezoCalendar.startOfDay(for: today), to: d).day ?? 0)
}

/// „2 hete" / „6 napja".
func mezoPausedAgo(_ days: Int) -> String {
    if days == 0 { return "ma állt le" }
    if days >= 14 { return "\(days / 7) hete" }
    return "\(days) napja"
}

/// The closed run's one-line report: records first, else the sessions done.
func mezoReportLine(_ r: WireReport?) -> String {
    guard let r else { return "" }
    if let medals = r.records?.medalCount, medals > 0 { return "\(medals) új rekord" }
    if let a = r.adherence, let c = a.completedSessions, let p = a.plannedSessions, p > 0 { return "\(c) / \(p) edzés kész" }
    return ""
}

