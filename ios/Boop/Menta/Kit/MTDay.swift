import SwiftUI

/// **The one selected day of the five main pages** (addendum §20: „a kiválasztott nap legyen szinkronizált a
/// főoldalak között”). `picked == nil` means today — the convention every existing page already uses — so a page
/// can hand `pickedKey` / `picked` straight to its own loader. The header, the week strip and the calendar sheet
/// write here; pages read and react with `.onChange(of: day.pickedKey)`.
@MainActor @Observable final class MentaDay {
    /// The picked past (or, where a page allows it, future) day at local noon; nil = today.
    private(set) var picked: Date?
    /// Which way the last change went (−1 back, +1 forward): the week strip slides that way.
    private(set) var direction = 0

    @ObservationIgnored var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "hu_HU")
        c.firstWeekday = 2
        return c
    }()

    var today: Date { calendar.startOfDay(for: BoopClock.now()) }
    var date: Date { picked ?? today }
    var isToday: Bool { picked == nil }
    /// "yyyy-MM-dd" of the shown day.
    var key: String { Self.key(date, calendar) }
    /// "yyyy-MM-dd" of the picked day; nil = today.
    var pickedKey: String? { picked.map { Self.key($0, calendar) } }

    /// Picks a day; today (or nil) clears the pick. A future day is kept only when `allowsFuture`.
    func pick(_ day: Date?, allowsFuture: Bool = false) {
        let old = date
        guard let day else { picked = nil; direction = today >= old ? 1 : -1; return }
        let start = calendar.startOfDay(for: day)
        if start == today || (start > today && !allowsFuture) { picked = nil }
        else { picked = start }
        direction = date >= old ? 1 : -1
    }

    func pick(key: String, allowsFuture: Bool = false) {
        guard let d = Self.date(key, calendar) else { return }
        pick(d, allowsFuture: allowsFuture)
    }

    /// Moves a whole week, keeping the weekday; never past today unless the page allows the future.
    func shiftWeek(_ by: Int, allowsFuture: Bool = false) {
        guard let moved = calendar.date(byAdding: .day, value: 7 * by, to: date) else { return }
        pick(moved > today && !allowsFuture ? today : moved, allowsFuture: allowsFuture)
    }

    /// Monday…Sunday of the shown day's week.
    var week: [Date] {
        let weekday = calendar.component(.weekday, from: date)
        let back = (weekday + 5) % 7   // Monday = 0
        guard let monday = calendar.date(byAdding: .day, value: -back, to: date) else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }
    }

    /// „december 13., vasárnap”
    var longLine: String { Self.format("MMMM d., EEEE", date) }
    /// „dec. 13.”
    var shortLine: String { Self.format("MMM d.", date) }

    static func key(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ key: String, _ calendar: Calendar) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    static func format(_ pattern: String, _ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.dateFormat = pattern
        return f.string(from: date)
    }
}

/// **The frame's state**: whether the bottom bar is folded. Pages report their scrolling through `MTPage`; the bar
/// reads `collapsed`. Scrolling down folds it, scrolling up (or reaching the top, or a tap on the folded tab)
/// opens it.
@MainActor @Observable final class MentaChrome {
    private(set) var collapsed = false
    @ObservationIgnored var reduceMotion = false

    struct Scroll: Equatable {
        var y: CGFloat
        var max: CGFloat
    }

    func scrolled(from old: Scroll, to new: Scroll) {
        // the rubber band at either end is not a direction
        guard new.y <= new.max + 1 else { return }
        if new.y < 24 { set(false); return }
        let delta = new.y - old.y
        if delta > 3, new.y > 72 { set(true) }
        else if delta < -10 { set(false) }
    }

    func expand() { set(false) }

    private func set(_ value: Bool) {
        guard collapsed != value else { return }
        withAnimation(MTMotion.pick(MTMotion.nav, reduce: reduceMotion)) { collapsed = value }
    }
}

/// The five main pages, in the bar's order.
enum MTTab: String, CaseIterable, Identifiable, Sendable {
    case ma, etel, naplo, edzes, test

    var id: String { rawValue }
    var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    var symbol: String {
        switch self {
        case .ma: "sun.max"; case .etel: "fork.knife"; case .naplo: "book.closed"
        case .edzes: "dumbbell"; case .test: "figure.stand"
        }
    }
    var tone: MTTone {
        switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
}
