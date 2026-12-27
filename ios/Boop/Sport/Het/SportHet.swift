import SwiftUI
import BoopCore
import BoopDesign

/// The Hét tab's sheets, presented by the room.
enum SportHetSheet: Identifiable {
    case slot(SportSlot), newSlot, event(SportEvent), newEvent
    var id: String {
        switch self {
        case .slot(let s): "slot-\(s.listID)"
        case .newSlot: "slot-new"
        case .event(let e): "event-\(e.id)"
        case .newEvent: "event-new"
        }
    }
}

extension SportSlot {
    /// A stable list identity (a slot read from the server always has its id).
    var listID: String { id ?? "\(dayOfWeek)-\(time)-\(sport)" }
}
