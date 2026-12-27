import SwiftUI
import BoopCore
import BoopDesign

/// How full the day is, 0–100, from the calendar's own busy slots — the day's orb shows this rather than a score
/// nobody computes. nil when there is no calendar day yet (never a fake 0).
func dayFullness(_ brief: Brief?) -> Int? {
    guard let slots = brief?.day.calendar.busySlots, !slots.isEmpty else { return nil }
    return Int(round(Double(slots.filter { $0 }.count) / Double(slots.count) * 100))
}

/// Boop's line in the middle of the ring: the day's verdict in a few words, or an honest stand-in while there is
/// nothing to say yet.
func kezdolapLine(_ brief: Brief?) -> String {
    guard let brief else { return "Még gyűjtöm a mai képet" }
    let headline = maiCopy(brief, .forma).headline
    return headline.isEmpty ? "Még gyűjtöm a mai képet" : headline
}
