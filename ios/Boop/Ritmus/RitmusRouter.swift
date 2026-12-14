import Foundation
import Observation
import BoopDesign

/// The daily loop's full-screen moments.
enum RitmusCover: String, Identifiable, Sendable {
    /// The check-in (`boop://checkin` as the notifications' internal route name).
    case checkin
    /// The evening close (`boop://este`).
    case este
    var id: String { rawValue }

    /// The internal route name a notification carries (`boop://checkin` / `boop://este`); no URL scheme is registered.
    init?(route: String) {
        switch route {
        case "boop://checkin": self = .checkin
        case "boop://este": self = .este
        default: return nil
        }
    }
}

/// Which daily-loop cover is asked for (B3 ruling: no URL scheme). Ma's rows, the lens pill, *Kitöltöm*, the "+" sheet —
/// and Task 14's notification delegate — set `cover`; the shell presents it at page level (boop-ios.md §9) and clears it
/// on close. One app-wide instance, so code outside the view tree (the notification delegate) can reach it.
@MainActor @Observable
final class RitmusRouter {
    static let shared = RitmusRouter()

    var cover: RitmusCover?

    func open(_ cover: RitmusCover) { self.cover = cover }
    func close() { cover = nil }

    /// The Emlékeztetők page (a notification's body tap, Ma's „Mind”) or a new reminder's edit sheet (the "+" door);
    /// the shell presents it at page level and clears it on close.
    var reminders: ReminderRoute?
    func openReminders() { reminders = .page }
    func openNewReminder() { reminders = .new }

    /// Where something outside the ring asks to go (the "+" sheet's "Edzés indítása", a „Kérdezd meg Boopot" row, the
    /// Ma wall's Évad card, a restored old place — `mezo-r36n9.196`): the home screen opens it once it is up.
    var destination: BoopDestination?
    func go(_ d: BoopDestination) { destination = d }
    /// Takes the destination asked for and clears it (the home screen, once it is up).
    func takeDestination() -> BoopDestination? {
        defer { destination = nil }
        return destination
    }

    /// A chain reminder's tap: the Ma page opens the Szokások room (it takes and clears it once it is up).
    var szokasokChain: String?
    func openSzokasok(_ chainKey: String) { szokasokChain = chainKey; go(.nap(.ma)) }

    /// The Sunday weekly review (`mezo-r36n9.196`): asked for by its notification, the Ma wall card, Évad › Most and
    /// Évad › Hét; the shell presents it at page level and clears it on close.
    var review = false
    func openReview() { review = true }
    /// Bumped when a review is marked done, so the Ma wall (which reads the done log from UserDefaults) redraws.
    var reviewDoneTick = 0

    /// „Back to the workout" (`mezo-r36n9.233`): the rest-over notification and the Lock Screen card ask for it. The
    /// Edzés room takes it once its saved session is read and nothing of the shell's is in the way.
    private(set) var workoutAsked = false
    /// The shell has a sheet or cover up; the player waits until it closes, so nothing half-typed is lost.
    var shellCovered = false
    var workoutReady: Bool { workoutAsked && !shellCovered }
    private var workoutRooms = 0
    /// Boop's chat button for an own workout (mezo-r36n9.447): the Edzés room opens its Saját edzés page and clears it.
    var ownWorkoutAsked = false
    /// A saved own workout to start now (*Indítom* on Boop's card, mezo-r36n9.449); the Edzés tab takes it.
    var ownWorkoutStart: String?
    func workoutRoomAppeared() { workoutRooms += 1 }
    func workoutRoomDisappeared() { workoutRooms = max(0, workoutRooms - 1) }
    func openWorkout() {
        workoutAsked = true
        // A room already on screen opens its own player: going there again would close and reopen it.
        if workoutRooms == 0 { go(.room(RoomEntry(.mozgas))) }
    }
    /// Opens the workout when `route` is its route; false for every other one.
    @discardableResult func openWorkout(route: String) -> Bool {
        guard route == RestEndSignal.route else { return false }
        openWorkout()
        return true
    }
    func takeWorkout() -> Bool {
        defer { workoutAsked = false }
        return workoutAsked
    }

    /// Takes the cover that is asked for but not shown yet (a notification tap that landed before the shell was up, or
    /// while a sheet was open) and clears it, so the shell can present it once nothing else is in the way.
    func takePending() -> RitmusCover? {
        defer { cover = nil }
        return cover
    }
}
