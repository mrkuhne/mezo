import Foundation

// The bell (mezo-r36n9.460, spec 2026-12-14-boop-csengo-ertesitesek): which to-dos wait on him right now. Every one
// is derived from state the app already holds, so a to-do done anywhere leaves the bell at once. Ids carry their
// period, so „Később" or „seen" of one week never touches the next.

public enum CsengoKind: String, Codable, Sendable, CaseIterable {
    case menu, heted, este, meres, lista
}

/// One to-do. `since`: when it opened, if that is known (shown on the card as „ma 18:30").
public struct CsengoTodo: Equatable, Sendable, Identifiable {
    public let id: String
    public let kind: CsengoKind
    public let since: Date?
    public init(id: String, kind: CsengoKind, since: Date? = nil) { self.id = id; self.kind = kind; self.since = since }
}

/// What the rules read. `eveningDone == nil` = the day's ledger is not known: no evening card.
public struct CsengoInputs: Sendable {
    public var menu: EvadMenuStatus?
    public var hetedOpen: Bool
    public var hetedMonday: String?
    public var eveningDone: Bool?
    /// The weigh-in log dates (`yyyy-MM-dd`), any weeks; the rule counts this week's distinct days.
    public var weighInDates: [String]
    public var minWeighInDays: Int
    public init(menu: EvadMenuStatus? = nil, hetedOpen: Bool = false, hetedMonday: String? = nil, eveningDone: Bool? = nil,
                weighInDates: [String] = [], minWeighInDays: Int = 2) {
        self.menu = menu; self.hetedOpen = hetedOpen; self.hetedMonday = hetedMonday; self.eveningDone = eveningDone
        self.weighInDates = weighInDates; self.minWeighInDays = minWeighInDays
    }
}

/// The evening check-in and the weigh-in card open at 18:00 (as the Napló's evening moment, `DayFour.eveningFrom`).
public let csengoEveningFrom = DayFour.eveningFrom

/// The open to-dos, in the sheet's order: menu, A heted, evening, weigh-in.
public func csengoOpen(_ i: CsengoInputs, now: Date, calendar: Calendar) -> [CsengoTodo] {
    var out: [CsengoTodo] = []
    if let m = i.menu, evadMenuDueWeekStart(m, now: now, calendar: calendar) != nil {
        out.append(CsengoTodo(id: "menu-\(m.weekStart)", kind: .menu, since: csengoMenuMoment(m, calendar: calendar)))
    }
    if i.hetedOpen, let monday = i.hetedMonday {
        out.append(CsengoTodo(id: "heted-\(monday)", kind: .heted))
    }
    let today = csengoDay(now, calendar: calendar)
    if i.eveningDone == false, csengoMinutes(now, calendar: calendar) >= csengoEveningFrom {
        out.append(CsengoTodo(id: "este-\(today)", kind: .este, since: csengoAt(now, minutes: csengoEveningFrom, calendar: calendar)))
    }
    if csengoNeedsWeighIn(dates: i.weighInDates, min: i.minWeighInDays, now: now, calendar: calendar) {
        out.append(CsengoTodo(id: "meres-\(today)", kind: .meres))
    }
    return out
}

/// „Kész a bevásárlólista" for „Korábban": next week's menu approved, the week not yet started.
public func csengoListReady(_ menu: EvadMenuStatus?, now: Date, calendar: Calendar) -> CsengoTodo? {
    guard let m = menu, m.status == "approved", let start = evadWeekStartDate(m.weekStart, calendar: calendar),
          calendar.startOfDay(for: now) < start else { return nil }
    return CsengoTodo(id: "lista-\(m.weekStart)", kind: .lista)
}

/// Wednesday to Saturday, from 18:00, while this Monday–Sunday week has fewer distinct weigh-in days than the weekly
/// learning needs: „Holnap reggel mérj". Sunday evening's tomorrow is next week, so it stays quiet.
public func csengoNeedsWeighIn(dates: [String], min: Int, now: Date, calendar: Calendar) -> Bool {
    let weekday = csengoWeekday(now, calendar: calendar)   // 0 = hétfő … 6 = vasárnap
    guard (2...5).contains(weekday), csengoMinutes(now, calendar: calendar) >= csengoEveningFrom else { return false }
    return csengoWeekDays(dates, now: now, calendar: calendar) < min
}

/// This Monday–Sunday week's distinct dates among `dates`.
public func csengoWeekDays(_ dates: [String], now: Date, calendar: Calendar) -> Int {
    let monday = csengoMonday(now, calendar: calendar)
    let week = Set((0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }.map { csengoDay($0, calendar: calendar) })
    return Set(dates).intersection(week).count
}

/// The moment the menu becomes due this week: its menu day at its menu time (nil without a menu day).
public func csengoMenuMoment(_ m: EvadMenuStatus, calendar: Calendar) -> Date? {
    guard let day = m.menuDay, let start = evadWeekStartDate(m.weekStart, calendar: calendar),
          let date = calendar.date(byAdding: .day, value: day - 7, to: start) else { return nil }
    let hm = m.menuTime.split(separator: ":").compactMap { Int($0) }
    return csengoAt(date, minutes: (hm.first ?? 18) * 60 + (hm.count > 1 ? hm[1] : 0), calendar: calendar)
}

// MARK: - calendar helpers

/// 0 = hétfő … 6 = vasárnap, whatever the calendar's first weekday.
func csengoWeekday(_ d: Date, calendar: Calendar) -> Int { (calendar.component(.weekday, from: d) + 5) % 7 }

func csengoMonday(_ d: Date, calendar: Calendar) -> Date {
    calendar.date(byAdding: .day, value: -csengoWeekday(d, calendar: calendar), to: calendar.startOfDay(for: d))!
}

func csengoMinutes(_ d: Date, calendar: Calendar) -> Int {
    let c = calendar.dateComponents([.hour, .minute], from: d)
    return (c.hour ?? 0) * 60 + (c.minute ?? 0)
}

func csengoAt(_ d: Date, minutes: Int, calendar: Calendar) -> Date? {
    calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: d)
}

/// `yyyy-MM-dd` in the calendar's zone.
public func csengoDay(_ d: Date, calendar: Calendar) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
}
