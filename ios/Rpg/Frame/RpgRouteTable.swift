import Foundation

/// Where a notification's or the Lock Screen card's route lands in the RPG frame (spec §4.4, Review focus 5). Boop's
/// route strings are kept (`boop://…`, internal names only — no URL scheme is registered).
enum RpgRouteTarget: Equatable {
    case cover(RitmusCover)
    case workout
    case reminders
    case area(BoopDestination)
    case inBoop(BoopDestination)
    case home
}

@MainActor enum RpgRouteTable {
    /// Every route string the copied app can put on a notification or a link.
    static let knownRoutes: [String] = [
        RestEndSignal.route, "boop://checkin", "boop://este", ReminderScheduler.route, ReminderScheduler.route + "?k=x",
        WeeklyReviewReminder.route, "boop://sleep", "boop://heart", "boop://day",
    ]

    static func target(for route: String) -> RpgRouteTarget {
        if route == RestEndSignal.route { return .workout }
        if ReminderRoute(route: route) != nil { return .reminders }
        switch route {
        case "boop://checkin": return .cover(.checkin)                  // Energia's check-in
        case "boop://este": return .inBoop(.inBoop("Az esti zárás"))     // outside the six areas (#182)
        case WeeklyReviewReminder.route: return .inBoop(.inBoop("A heti átnézés"))
        case "boop://sleep": return .area(.room(RoomEntry(.alvas)))
        case "boop://heart": return .area(.room(RoomEntry(.pulzus)))
        default: return .home
        }
    }
}
