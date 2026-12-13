import SwiftUI
import BoopCore
import BoopDesign

/// **The one selected day of the five main pages** (Tengerszem experiment, `mezo-r36n9.432`).
///
/// Before, every page kept its own day (Ma a `Date?`, Napló / Test / Edzés a `String?`, Kaja a `String`). Here the
/// header's day picker writes this model, and each page host follows it with its own existing day-change function
/// (`.onChange(of: TSDay.shared.day, initial: true)`), so the day you look at stays the same when you change tabs.
/// `nil` = the live today; a future day is never selected.
@MainActor @Observable final class TSDay {
    static let shared = TSDay()

    /// The selected past day at its start, or `nil` for today.
    private(set) var day: Date?

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = 2   // Monday
        c.locale = Locale(identifier: "hu_HU")
        return c
    }

    private var now: Date { BoopClock.now() }

    /// The shown day as a date (today when nothing is picked).
    var shown: Date { day ?? calendar.startOfDay(for: now) }
    var isToday: Bool { day == nil }
    /// "yyyy-MM-dd" of the shown day; `nil` for today when a host wants its own "live" value.
    var ymd: String { TSDay.ymd(shown) }
    var pastYmd: String? { day.map(TSDay.ymd) }

    func select(_ date: Date?) {
        guard let date else { day = nil; return }
        let start = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        day = start >= today ? nil : start
    }

    func select(ymd: String) { select(TSDay.date(ymd)) }

    /// The header's week swipe: a week back or forward, never past today.
    func shift(weeks: Int) {
        guard let moved = calendar.date(byAdding: .day, value: 7 * weeks, to: shown) else { return }
        select(moved)
    }

    /// The Monday-first week of the shown day, with the page's marks (keyed "yyyy-MM-dd").
    func week(marks: [String: TSDayMark] = [:]) -> [TSWeekDay] {
        let cal = calendar
        let today = cal.startOfDay(for: now)
        let weekday = cal.component(.weekday, from: shown)
        let back = (weekday + 5) % 7
        guard let monday = cal.date(byAdding: .day, value: -back, to: shown) else { return [] }
        let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
        let spoken = DateFormatter()
        spoken.locale = Locale(identifier: "hu_HU")
        spoken.dateFormat = "MMMM d., EEEE"
        return (0..<7).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: monday) else { return nil }
            let key = TSDay.ymd(d)
            return TSWeekDay(id: key, letter: letters[i], number: cal.component(.day, from: d),
                             isToday: d == today, isFuture: d > today, mark: marks[key] ?? .none,
                             spoken: spoken.string(from: d))
        }
    }

    /// "Ma · december 13., vasárnap" / "december 9., szerda".
    var dateLine: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "MMMM d., EEEE"
        let s = f.string(from: shown)
        return isToday ? "Ma · \(s)" : s
    }

    /// "dec. 13." for the compact header.
    var compact: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = "MMM d."
        return isToday ? "Ma" : f.string(from: shown)
    }

    /// The hour that places the sun on the plate: the clock today, noon on a past day.
    var plateHour: Double {
        guard isToday else { return 12 }
        let c = calendar.dateComponents([.hour, .minute], from: now)
        return Double(c.hour ?? 9) + Double(c.minute ?? 0) / 60
    }

    static func ymd(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }
}

/// The header every main page shares, wired to the shared day. A page passes its marks, what a mark means (for
/// VoiceOver), its calendar opener and its own controls on the right.
struct TSMainHeader<Trailing: View>: View {
    let tab: TSTab
    var marks: [String: TSDayMark] = [:]
    var markHint: String?
    let onCalendar: () -> Void
    @ViewBuilder var trailing: Trailing
    @Environment(\.openAccount) private var openAccount

    var body: some View {
        let day = TSDay.shared
        TSHeader(title: tab.title, dateLine: day.dateLine, onDate: onCalendar,
                 strip: TSWeekStrip(days: day.week(marks: marks), selected: day.ymd, markHint: markHint,
                                    onSelect: { d in withAnimation(TSMotion.component) { day.select(ymd: d.id) } },
                                    onWeek: { n in withAnimation(TSMotion.component) { day.shift(weeks: n) } }),
                 backToToday: day.isToday ? nil : { withAnimation(TSMotion.component) { day.select(nil) } }) {
            HStack(spacing: 8) {
                trailing
                TSIconButton("person.crop.circle", label: "Fiók", action: openAccount)
            }
        }
    }
}

extension TSMainHeader where Trailing == EmptyView {
    init(tab: TSTab, marks: [String: TSDayMark] = [:], markHint: String? = nil, onCalendar: @escaping () -> Void) {
        self.init(tab: tab, marks: marks, markHint: markHint, onCalendar: onCalendar) { EmptyView() }
    }
}
