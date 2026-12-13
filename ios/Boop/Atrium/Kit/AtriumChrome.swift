import SwiftUI
import Observation

// The shell's shared state: which room is up, the one selected day all five pages share, and the two scroll-driven
// states (header compact, bar collapsed). Only leaf views read the scroll states, so a scrolling page never
// re-renders the pages around it.

/// What a day of the shared week strip carries for the visible page.
enum ATDayMark: Equatable, Sendable {
    case none
    /// Something is recorded / done on that day.
    case done
    /// Something is planned.
    case planned
    /// A share of the day's goal, 0…1.
    case part(Double)
}

/// One extra control a page puts into the shared header (for example Edzés: „Mi van a termemben").
@MainActor @Observable
final class AtriumChrome {
    var room: ATRoom = .ma
    /// The selected day (start of day, device calendar). All five pages follow it as far as they really can.
    var day: Date = Calendar.current.startOfDay(for: Date())
    /// Scroll-driven, per room.
    private(set) var compact: [ATRoom: Bool] = [:]
    private(set) var collapsed = false
    /// The visible tab has a pushed page: its own bar takes over, ours steps aside.
    var pushed = false
    /// Whether each tab's root page is the one on screen: a page pushed from inside a page (Étel's search, Ma's
    /// Rutin page, Edzés's layers) covers it, and the shared header and bar step aside with it.
    var rootShown: [ATRoom: Bool] = [:]
    /// Page-provided header content.
    var marks: [ATRoom: [String: ATDayMark]] = [:]
    /// Whether a room can show days after today (only Edzés plans ahead).
    var allowsFuture: [ATRoom: Bool] = [.edzes: true]
    /// Asked by the header's calendar button; the shell presents the one calendar sheet.
    var calendarAsk = 0
    var topInset: CGFloat = 59

    @ObservationIgnored private var lastY: [ATRoom: CGFloat] = [:]
    @ObservationIgnored private var travel: CGFloat = 0

    var isCompact: Bool { compact[room] ?? false }
    var isToday: Bool { Calendar.current.isDateInToday(day) }
    var ymd: String { Self.ymd(day) }

    static func ymd(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    static func date(ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    /// The screen's width, set by the shell.
    var width: CGFloat = 393
    var metrics: ATSceneMetrics { ATSceneMetrics(width: width, topInset: topInset) }

    /// A page's scroll moved. Thresholds with hysteresis; direction with a little travel, so a jitter never flips it.
    func scrolled(_ r: ATRoom, to y: CGFloat) {
        let old = lastY[r] ?? 0
        lastY[r] = y
        let wasCompact = compact[r] ?? false
        if !wasCompact, y > 30 { compact[r] = true } else if wasCompact, y < 10 { compact[r] = false }
        guard r == room else { return }
        let dy = y - old
        if (dy > 0) != (travel > 0) { travel = 0 }
        travel += dy
        if y < 24 { if collapsed { collapsed = false }; travel = 0; return }
        if !collapsed, travel > 28, y > 70 { collapsed = true; travel = 0 }
        if collapsed, travel < -36 { collapsed = false; travel = 0 }
    }

    func expandBar() { collapsed = false; travel = 0 }

    /// Round 2: Ma picks its day on the month calendar tile (the reference's calendar), so the strip stays away there.
    func stripShown(_ r: ATRoom) -> Bool { r != .ma }

    #if DEBUG
    /// Simulator review only: asks the visible page to scroll to `y` (the demo autopilot and `-atriumScroll`).
    var demoScroll: (room: ATRoom, y: CGFloat, tick: Int) = (.ma, 0, 0)
    func askScroll(_ y: CGFloat) { demoScroll = (room, y, demoScroll.tick + 1) }
    #endif

    func select(_ r: ATRoom) {
        guard r != room else { return }
        room = r
        collapsed = false; travel = 0
        // a room that cannot show the picked day goes back to today rather than pretending
        if day > Calendar.current.startOfDay(for: Date()), allowsFuture[r] != true { goToday() }
    }

    func pick(_ d: Date) { day = Calendar.current.startOfDay(for: d) }
    func goToday() { day = Calendar.current.startOfDay(for: Date()) }

    /// 0…1 along the day's arc for the scene's light: 06:00 at the left foot, 20:00 at the right.
    static func sunPosition(at now: Date = Date()) -> Double {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        let h = Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
        return max(0.04, min(0.96, (h - 6) / 14))
    }

    // MARK: The week around the selected day

    struct WeekDay: Identifiable, Equatable {
        let date: Date
        let ymd: String
        let letter: String
        let number: String
        let isToday: Bool
        let isSelected: Bool
        let isFuture: Bool
        var id: String { ymd }
    }

    /// Monday-first week holding the selected day.
    var week: [WeekDay] {
        var cal = Calendar.current
        cal.firstWeekday = 2
        let today = cal.startOfDay(for: Date())
        let weekday = (cal.component(.weekday, from: day) + 5) % 7      // Monday = 0
        let monday = cal.date(byAdding: .day, value: -weekday, to: day) ?? day
        let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
        return (0..<7).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: monday) else { return nil }
            return WeekDay(date: d, ymd: Self.ymd(d), letter: letters[i], number: String(cal.component(.day, from: d)),
                           isToday: d == today, isSelected: d == day, isFuture: d > today)
        }
    }

    func shiftWeek(_ by: Int) {
        guard let d = Calendar.current.date(byAdding: .day, value: 7 * by, to: day) else { return }
        let today = Calendar.current.startOfDay(for: Date())
        if d > today, allowsFuture[room] != true { day = today } else { day = d }
    }

    /// „Ma" for today, otherwise „dec. 12." — the chip's text.
    var dayChip: String {
        if isToday { return "Ma" }
        if Calendar.current.isDateInYesterday(day) { return "Tegnap" }
        return Self.short.string(from: day)
    }
    /// „december 13., vasárnap".
    var dayLine: String { Self.long.string(from: day) }

    private static let short: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMM d."; return f
    }()
    private static let long: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "hu_HU"); f.dateFormat = "MMMM d., EEEE"; return f
    }()
}
