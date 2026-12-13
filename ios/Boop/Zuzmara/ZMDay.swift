import SwiftUI
import BoopCore
import BoopDesign

/// Atlas · Zúzmara (mezo-r36n9.439): the five main pages share ONE selected day. Picking a day on any page moves
/// every page there; each page then applies its own rules (Ma, Napló, Test never go past today; Étel and Edzés may
/// look at the week ahead). `selected == nil` means today.
@MainActor @Observable
final class ZMDay {
    var selected: String?

    static func today() -> String { maDayString(BoopClock.now()) }

    /// The day a page shows: the shared pick, clamped to today when the page cannot look ahead.
    func day(allowFuture: Bool) -> String {
        let t = Self.today()
        guard let s = selected else { return t }
        return (!allowFuture && s > t) ? t : s
    }

    func isToday(allowFuture: Bool) -> Bool { day(allowFuture: allowFuture) == Self.today() }

    func pick(_ d: String?) {
        let t = Self.today()
        selected = (d == nil || d == t) ? nil : d
    }

    func pick(date: Date) { pick(maDayString(date)) }

    /// Moves by whole weeks, same weekday; never past today unless the page allows it.
    func shift(weeks: Int, allowFuture: Bool) {
        let cur = day(allowFuture: allowFuture)
        guard let d = Self.date(cur), let n = Self.cal.date(byAdding: .day, value: weeks * 7, to: d) else { return }
        var next = maDayString(n)
        if !allowFuture, next > Self.today() { next = Self.today() }
        pick(next)
    }

    /// Monday–Sunday around the shown day, each with the page's own mark.
    func week(allowFuture: Bool, mark: (String) -> ZMDayMark, words: (String) -> String = { _ in "" }) -> [ZMWeekDay] {
        let shown = day(allowFuture: allowFuture)
        let t = Self.today()
        let (from, _) = NaploDays.week(containing: shown)
        guard let start = Self.date(from) else { return [] }
        let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
        return (0..<7).compactMap { i in
            guard let d = Self.cal.date(byAdding: .day, value: i, to: start) else { return nil }
            let ymd = maDayString(d)
            let future = ymd > t
            let num = "\(Self.cal.component(.day, from: d))"
            let m: ZMDayMark = future && !allowFuture ? .none : mark(ymd)
            var a11y = "\(Self.weekday(ymd)) \(num)."
            if ymd == t { a11y += " Ma." }
            if future && !allowFuture { a11y += " Még nem jött el." } else if !words(ymd).isEmpty { a11y += " " + words(ymd) }
            return ZMWeekDay(date: ymd, letter: letters[i], number: num, isToday: ymd == t, isSelected: ymd == shown,
                             isLocked: future && !allowFuture, mark: m, accessibility: a11y)
        }
    }

    // MARK: formatting

    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        c.firstWeekday = 2
        c.locale = Locale(identifier: "hu_HU")
        return c
    }()

    static func date(_ ymd: String) -> Date? {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    private static func format(_ ymd: String, _ pattern: String) -> String {
        guard let d = date(ymd) else { return ymd }
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU")
        f.timeZone = .current
        f.dateFormat = pattern
        return f.string(from: d)
    }

    static func weekday(_ ymd: String) -> String { format(ymd, "EEEE").capitalized(with: Locale(identifier: "hu_HU")) }

    /// „Vasárnap, december 13." — with „Ma" / „Tegnap" / „Holnap" in front when it is one of those.
    static func dateLine(_ ymd: String) -> String {
        let t = today()
        let base = format(ymd, "MMMM d.")
        let rel: String? = {
            guard let a = date(ymd), let b = date(t) else { return nil }
            let diff = cal.dateComponents([.day], from: b, to: a).day ?? 99
            return switch diff { case 0: "Ma"; case -1: "Tegnap"; case 1: "Holnap"; default: nil }
        }()
        return [rel ?? weekday(ymd), base].joined(separator: ", ")
    }

    /// „dec. 13." for the compact bar.
    static func short(_ ymd: String) -> String { format(ymd, "MMM d.") }
}
