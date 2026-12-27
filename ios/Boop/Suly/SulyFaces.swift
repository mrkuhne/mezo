import SwiftUI
import BoopCore
import BoopDesign

/// The room's information sheet („Honnan tudom, hogy pályán vagy?").
struct SulyInfo: Identifiable, Equatable {
    let title: String
    let body: String
    var id: String { title }
}

/// Today in the phone's own calendar, `yyyy-MM-dd` (the weigh-ins carry server days, which are his days).
func sulyTodayString(_ calendar: Calendar = .current, now: Date = Date()) -> String {
    let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone; f.dateFormat = "yyyy-MM-dd"
    return f.string(from: now)
}

/// The phone's calendar with the week starting on Monday, as his weeks run.
func sulyCalendar() -> Calendar {
    var c = Calendar.current; c.firstWeekday = 2; return c
}

/// A season's weeks count for a curve's trailing label, else the trend's eight weeks.
func sulyCurveTrailing(_ season: EvadOverview?) -> String {
    season.map { "\($0.head.weeks) hét" } ?? "8 hét"
}

