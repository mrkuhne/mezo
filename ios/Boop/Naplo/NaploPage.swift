import SwiftUI
import BoopCore
import BoopDesign

/// **Napló** — the second tab (spec §5.5, §8, §11, `mezo-r36n9.288.5`; reshaped on the owner's feedback the same
/// day): the week's days on top to jump between, then the chosen day's check-in, its manual rows (víz, kávé, ital,
/// kiegészítők, sport), its journal lines and its automatic rows (lépés, edzés, kardió, stressz, kaja-pontszám), one
/// line each. The check-in, the evening close and the quick sheets are the existing screens; every presentation
/// hangs at this page's level (boop-ios.md §9). Older days come from the week strip and the top-left calendar (`.288.15`).
enum NaploPage {

    /// „yyyy-MM-dd" of a picked calendar day in the ledger's calendar.
    static func ymd(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The calendar's dots: the days of the last 90 that hold a check-in, an evening close or a journal line (the
    /// week strip's rule).
    @MainActor static func entryMarks(_ env: RitmusEnvironment) -> Set<String> {
        guard let noon = NaploCatchUpModel.noon(env.today, calendar: env.calendar) else { return [] }
        return Set((0..<90).compactMap { back -> String? in
            guard let d = env.calendar.date(byAdding: .day, value: -back, to: noon) else { return nil }
            let key = ymd(d, calendar: env.calendar)
            return NaploWeek.hasEntry(env.ledger.ledger(for: key)) ? key : nil
        })
    }

// MARK: - Sections

    /// The server takes a day marker from seven days back to tomorrow (owner zone); older days only show.
    static func markWritable(_ day: String, today: String) -> Bool {
        day >= NaploDays.range(endingOn: today, count: 8).from && day <= today
    }

}

/// „14:10" in the phone's calendar.
func naploTime(_ date: Date, calendar: Calendar) -> String {
    let c = calendar.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
}

extension Date {
}

/// The „Mai négy" strip's catch-up cover: the shown day and the missed moment's slot.
struct NaploFourCover: Identifiable {
    let date: String
    let slot: String
    var id: String { "\(date)-\(slot)" }
}
