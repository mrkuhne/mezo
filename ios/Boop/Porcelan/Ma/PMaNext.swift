import SwiftUI
import BoopCore
import BoopDesign

// Ma's lead card (mezo-r36n9.532): the day's next planned thing with the one action that starts it.

/// The check-in moment a timeline check-in belongs to. The evening one is the day's close, which has its own door.
func maCheckInMoment(_ entry: TimelineEntry) -> CheckInMoment? {
    switch entry.id {
    case "checkin-morning": .reggel
    case "checkin-midday": .delben
    case "checkin-afternoon": .delutan
    default: nil
    }
}

/// The first planned, not yet done entry at or after now ("HH:mm"). One that slipped past its time is still open, so it
/// stands in when nothing later is left. Over, and never standing in: a bedtime that has passed, and a check-in whose
/// moment has passed (the check-in door fills the moment of the clock, `moment`). A closed day has no close left,
/// even while the brief still lists the evening close as planned (a close does not reload the brief).
func maNextEntry(_ entries: [TimelineEntry], now: String, moment: CheckInMoment, dayClosed: Bool) -> TimelineEntry? {
    let open = entries.filter { $0.planned && !$0.time.isEmpty && !(dayClosed && $0.id == "checkin-evening") }
    return open.first { $0.time >= now } ?? open.last { e in
        e.kind != .bedtime && (maCheckInMoment(e).map { $0 == moment } ?? true)
    }
}

/// What the hero's button does: each thing opens the door it already has.
enum PMaNextAction: Equatable {
    case train, food, checkin, close

    static func of(_ entry: TimelineEntry, dayClosed: Bool, moment: CheckInMoment) -> PMaNextAction? {
        switch entry.kind {
        case .workout, .sport: return .train
        case .meal: return .food
        case .checkin:
            if entry.id == "checkin-evening" { return dayClosed ? nil : .close }
            // the door opens the check-in of the clock's moment: another moment's check-in gets no button
            return maCheckInMoment(entry) == moment ? .checkin : nil
        case .bedtime: return dayClosed ? nil : .close
        case .sleep: return nil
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
        case .food: "Megnyitom az Étel oldalt"
        case .checkin: "Kitöltöm a check-int"
        case .close: "Lezárom a napot"
        }
    }
}
