import SwiftUI
import BoopCore
import BoopDesign

// Ma's lead card (mezo-r36n9.532): the day's next planned thing with the one action that starts it.

/// The first planned, not yet done entry at or after now ("HH:mm"). One that slipped past its time is still open, so it
/// stands in when nothing later is left; a bedtime that has passed is simply over.
func maNextEntry(_ entries: [TimelineEntry], now: String) -> TimelineEntry? {
    let open = entries.filter { $0.planned && !$0.time.isEmpty }
    return open.first { $0.time >= now } ?? open.last { $0.kind != .bedtime }
}

/// What the hero's button does: each thing opens the door it already has.
enum PMaNextAction: Equatable {
    case train, food, checkin, close

    static func of(_ entry: TimelineEntry, dayClosed: Bool) -> PMaNextAction? {
        switch entry.kind {
        case .workout, .sport: .train
        case .meal: .food
        case .checkin: entry.id == "checkin-evening" ? .close : .checkin
        case .bedtime: dayClosed ? nil : .close
        case .sleep: nil
        }
    }

    var symbol: String {
        switch self {
        case .train: "play.fill"
        // never a „+": the frame's „+" already records; this one only leads to the thing
        case .food, .checkin, .close: "arrow.right"
        }
    }

    var label: String {
        switch self {
        case .train: "Megnyitom az edzést"
        case .food: "Rögzítem az ételt"
        case .checkin: "Kitöltöm a check-int"
        case .close: "Lezárom a napot"
        }
    }
}
