import SwiftUI
import BoopCore
import BoopDesign

// Small bridges between the app's own models and the Pára kit.

enum Para {
    private static let shortMonths = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]

    /// „dec. 13." from `yyyy-MM-dd`.
    static func shortDate(_ ymd: String) -> String {
        let p = ymd.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]) else { return ymd }
        return "\(shortMonths[p[1] - 1]) \(p[2])."
    }

    /// The header's day lines for a shown day.
    static func headerDay(_ ymd: String, today: String) -> PRHeaderDay {
        PRHeaderDay(long: EdzesFulBuild.dateLine(ymd), short: ymd == today ? "ma" : shortDate(ymd), isToday: ymd == today)
    }

    /// Napló's week (also Test's and Ma's) as the kit's strip days.
    static func week(_ days: [NaploWeekDay], yes: String, no: String) -> [VKWeekDay] {
        days.map { d in
            VKWeekDay(date: d.id, letter: d.letter, number: d.number, isToday: d.isToday, isSelected: d.isSelected,
                      mark: d.hasEntry ? .done : .none, accessibility: d.accessibility(yes: yes, no: no))
        }
    }
    static func future(_ days: [NaploWeekDay]) -> Set<String> { Set(days.filter(\.isFuture).map(\.id)) }

    /// A legacy status colour, answered in the mist's own inks.
    static func status(_ color: Color) -> Color {
        if color == VK.better { return PR.better }
        if color == VK.worse { return PR.worse }
        return PR.ink3
    }

    static func today() -> String { testDay(Date()) }
}

/// A small status line: glyph and words in one ink.
struct ParaStatus: View {
    let text: String
    let color: Color
    let icon: String
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).accessibilityHidden(true)
            Text(text).font(.prLabel).lineLimit(2)
        }
        .foregroundStyle(color)
    }
}
