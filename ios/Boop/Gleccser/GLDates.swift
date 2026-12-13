import SwiftUI
import BoopDesign

/// Day words and the week core's days, the same on all five main pages (Gleccser, mezo-r36n9.430).
enum GLDates {
    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "hu_HU"); f.timeZone = GLDay.zone; f.calendar = GLDay.calendar
        f.dateFormat = format
        return f
    }

    /// „December 13., szombat”.
    static func long(_ ymd: String) -> String {
        guard let d = GLDay.date(ymd) else { return ymd }
        let s = formatter("MMMM d., EEEE").string(from: d)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    /// The header's line: today and yesterday are named.
    static func headLine(_ ymd: String) -> String {
        let today = GLDay.today()
        if ymd == today { return "Ma · \(long(ymd))" }
        if ymd == shift(today, days: -1) { return "Tegnap · \(long(ymd))" }
        if ymd == shift(today, days: 1) { return "Holnap · \(long(ymd))" }
        return long(ymd)
    }

    /// „dec. 13.”
    static func short(_ ymd: String) -> String {
        guard let d = GLDay.date(ymd) else { return ymd }
        return formatter("MMM d.").string(from: d)
    }

    static func shift(_ ymd: String, days: Int) -> String {
        guard let d = GLDay.date(ymd), let n = GLDay.calendar.date(byAdding: .day, value: days, to: d) else { return ymd }
        return GLDay.ymd(n)
    }

    /// Monday of the week `ymd` is in.
    static func monday(of ymd: String) -> String {
        guard let d = GLDay.date(ymd) else { return ymd }
        let weekday = GLDay.calendar.component(.weekday, from: d)   // 1 = Sunday
        return shift(ymd, days: -((weekday + 5) % 7))
    }

    private static let letters = ["H", "K", "Sze", "Cs", "P", "Szo", "V"]

    /// The seven days of the week `selected` is in, as the core's bands.
    /// - `lockFuture`: days after today cannot be opened (a page with no future).
    /// - `level`: the band's fill for a day (0…1), `dot`: the bead over the number, `note`: a few words for VoiceOver.
    static func week(selected: String, lockFuture: Bool, level: (String) -> Double? = { _ in nil },
                     dot: (String) -> Bool = { _ in false }, note: (String) -> String? = { _ in nil }) -> [GLCoreDay] {
        let today = GLDay.today()
        let start = monday(of: selected)
        return (0..<7).map { i in
            let day = shift(start, days: i)
            let number = day.split(separator: "-").last.flatMap { Int($0) }.map(String.init) ?? ""
            var words = [long(day)]
            if day == today { words.append("ma") }
            if let n = note(day) { words.append(n) }
            return GLCoreDay(id: day, letter: letters[i], number: number, isToday: day == today, isSelected: day == selected,
                             isLocked: lockFuture && day > today, level: level(day), dot: dot(day),
                             accessibility: words.joined(separator: ", "))
        }
    }

    /// A swipe along the core: the same weekday a week earlier or later; with `lockFuture` never past today.
    static func swipe(from ymd: String, by weeks: Int, lockFuture: Bool) -> String {
        let target = shift(ymd, days: 7 * weeks)
        let today = GLDay.today()
        return lockFuture && target > today ? today : target
    }
}

extension VKHue {
    /// The Gleccser controls' hue for the old kit's pieces the new pages still use (the calendar sheet).
    static let glacier = VKHue(strong: GL.azure, light: GL.cyan, textOnLight: GL.azure)
}
