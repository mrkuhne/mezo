import Foundation
import BoopCore

// The Éves terv's words and dates (mezo-r36n9.113, screens 5–6b of the approved spike `spike/boop-eves-terv`). Every
// number and date here is read from the server's plan (`WireYearPlan`); this file only turns them into Hungarian.
// Muscle names are the shared `SubMuscles.groupName` („Hát", „Comb", „Far").

// MARK: - Dates

private let evesMonths = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]

/// `yyyy-MM-dd` → its parts; nil when it is not a date.
func evesParts(_ ymd: String) -> (year: Int, month: Int, day: Int)? {
    let p = ymd.prefix(10).split(separator: "-").compactMap { Int($0) }
    guard p.count == 3, (1...12).contains(p[1]), (1...31).contains(p[2]) else { return nil }
    return (p[0], p[1], p[2])
}

/// „szept. 21." — a plan date the way he reads it.
func evesDate(_ ymd: String) -> String {
    guard let p = evesParts(ymd) else { return ymd }
    return "\(evesMonths[p.month - 1]) \(p.day)."
}

/// „-tól" or „-től" after a day number, by how the number ends when said aloud (egy-től, három-tól, tíz-től, húsz-tól).
func evesTolTol(_ n: Int) -> String {
    let ones = n % 10
    if n > 0 && n % 100 == 0 { return "tól" } // száz
    if ones == 0 {
        switch (n / 10) % 10 {
        case 2, 3, 6, 8: return "tól" // húsz, harminc, hatvan, nyolcvan
        default: return "től"         // tíz, negyven, ötven, hetven, kilencven
        }
    }
    switch ones {
    case 3, 6, 8: return "tól" // három, hat, nyolc
    default: return "től"      // egy, kettő, négy, öt, hét, kilenc
    }
}

/// „a" or „az" before a number said aloud (az egy, az öt, az ötvenkettő; a nyolc, a tíz).
func evesNumArticle(_ n: Int) -> String {
    let s = String(n)
    return n == 1 || s.hasPrefix("5") ? "az" : "a"
}

/// „52-ből" / „53-ból" — „-ból / -ből" follows the same sound as „-tól / -től".
func evesBolBol(_ n: Int) -> String { evesTolTol(n) == "tól" ? "ból" : "ből" }

private let evesCalendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

private func evesDay(_ ymd: String) -> Date? {
    guard let p = evesParts(ymd) else { return nil }
    return evesCalendar.date(from: DateComponents(year: p.year, month: p.month, day: p.day))
}

private func evesString(_ d: Date) -> String {
    let c = evesCalendar.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

/// Days from `from` to `to` (both `yyyy-MM-dd`).
func evesDays(from: String, to: String) -> Int? {
    guard let a = evesDay(from), let b = evesDay(to) else { return nil }
    return evesCalendar.dateComponents([.day], from: a, to: b).day
}

/// The plan week a day falls in (1 = the plan's first week).
func evesWeek(of ymd: String, start: String) -> Int? {
    guard let d = evesDays(from: start, to: ymd) else { return nil }
    return Int((Double(d) / 7).rounded(.down)) + 1
}

/// `ymd` moved by whole days.
func evesAdding(days: Int, to ymd: String) -> String? {
    guard let d = evesDay(ymd), let moved = evesCalendar.date(byAdding: .day, value: days, to: d) else { return nil }
    return evesString(moved)
}

/// The Monday on/after today, `yyyy-MM-dd` (the earliest start a new plan may have).
func evesTodayMonday(_ today: Date, calendar: Calendar = .current) -> String {
    let start = calendar.startOfDay(for: today)
    let weekday = calendar.component(.weekday, from: start) // 1 = Sunday, 2 = Monday
    let monday = calendar.date(byAdding: .day, value: (2 - weekday + 7) % 7, to: start) ?? start
    let c = calendar.dateComponents([.year, .month, .day], from: monday)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}

// MARK: - The strip

/// One week of the strip.
struct EvesStripWeek: Equatable {
    enum Kind: Equatable { case upper, lower, consolidation, empty }
    let kind: Kind
    /// Its height as a share of the half strip (0 for an empty week).
    let load: Double
    /// The block's last, light week: drawn hollow.
    let light: Bool
    /// Inside the running block.
    let running: Bool
}

/// The year as `52 + overrunWeeks` weeks [RF 4]: each week placed from the server's dates. A loading block climbs to
/// its last week, which is light; the consolidation is short marks; the buffer and anything unplaced are dots. Skipped
/// blocks take no weeks.
func evesStripWeeks(_ plan: WireYearPlan) -> [EvesStripWeek] {
    let total = max(1, 52 + max(0, plan.overrunWeeks))
    var weeks = [EvesStripWeek](repeating: EvesStripWeek(kind: .empty, load: 0, light: false, running: false), count: total)
    for b in plan.blocks where b.status != "skipped" {
        guard let first = evesWeek(of: b.plannedStart, start: plan.startDate), b.weeks > 0 else { continue }
        let kind: EvesStripWeek.Kind = b.isConsolidation ? .consolidation : (b.kind == "lower" ? .lower : .upper)
        for i in 1...b.weeks {
            let w = first + i - 1
            guard w >= 1, w <= total else { continue }
            let light = !b.isConsolidation && i == b.weeks && b.weeks > 1
            let load: Double
            if b.isConsolidation { load = 0.28 }
            else if light { load = 0.42 }
            else {
                let ramp = max(1, b.weeks - 2)
                load = 0.5 + 0.45 * Double(i - 1) / Double(ramp)
            }
            weeks[w - 1] = EvesStripWeek(kind: kind, load: min(load, 0.95), light: light, running: b.status == "running")
        }
    }
    return weeks
}
