import BoopCore
import Foundation
import UIKit
import UserNotifications

/// The few things the movement notifier needs from the notification centre (tests use a fake).
protocol MovementRinger: Sendable {
    func allowed() async -> Bool
    func post(title: String, body: String) async throws
    /// Takes the shown notification away.
    func clear()
}

struct SystemMovementRinger: MovementRinger {
    func allowed() async -> Bool { await SystemReminderCenter().status() == .allowed }

    func post(title: String, body: String) async throws {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["route": MovementNotifier.route]
        // one identifier: a newer one takes the older one's place
        try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: MovementNotifier.id, content: content, trigger: nil))
    }

    func clear() { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [MovementNotifier.id]) }
}

/// „Mozgást észleltem" on the lock screen (`mezo-r36n9.587`): after a Health wake with the app closed it looks at the
/// movements with the same rule as Ma and says so once. It never asks for permission and never logs anything.
@MainActor
struct MovementNotifier {
    nonisolated static let id = "mozgas-eszleles", route = "boop://mozgas-eszleles"
    /// The switch on the account sheet; on until he turns it off.
    nonisolated static let switchKey = "mozgas.eszleles"

    let userId: UUID
    var ringer: any MovementRinger = SystemMovementRinger()
    var defaults: UserDefaults = .standard
    var clock: () -> Date = Date.init
    var calendar: Calendar = .current

    private var told: MovementAnswers { MovementAnswers(store: defaults, userId: userId, kind: .told) }

    /// Ma looked and shows the question: he has seen it, the phone need not say it.
    func seen(_ waiting: [DetectedMovement]) {
        told.add(waiting, now: clock())
        ringer.clear()
    }

    /// `busy`: sessions the server does not know yet. Reads nothing when it could not speak anyway.
    func check(store: MovementStore, busy: () async -> [DateInterval]) async {
        let start = clock()
        guard defaults.object(forKey: Self.switchKey) as? Bool ?? true, MovementNotice.mayRing(at: start, calendar: calendar),
              let body = MovementBasis.read(userId, from: defaults)?.body(now: start), await ringer.allowed() else { return }
        guard await store.refresh(.init(body: body, busy: await busy())) else { return }
        guard !store.waiting.isEmpty else { return ringer.clear() }   // logged or answered meanwhile
        // the system may have frozen this check for hours, and another look may have told or shown it meanwhile
        let now = clock()
        guard let notice = MovementNotice.make(waiting: store.waiting, told: told.intervals(now: now), now: now, calendar: calendar) else { return }
        let new = told.add(store.waiting, now: now)
        do { try await ringer.post(title: MovementNotice.title, body: notice.body) } catch { told.forget(new) }
    }

    /// The Health wake's check, as the signed-in user; with the app on screen Ma looks by itself.
    static func checkInBackground() async {
        guard UIApplication.shared.applicationState != .active, KeychainTokenStore().read() != nil,
              let userId = BackgroundSyncHost.lastUserId else { return }
        let train = TrainClient(client: makeClient(tokens: KeychainTokenStore()))
        let store = MovementStore(health: HealthKitReader(), answers: MovementAnswers(userId: userId)) { try await train.dayMovement(date: $0).blocks }
        await MovementNotifier(userId: userId).check(store: store) {
            let queue = await (BackgroundSyncHost.ritmus?.outbox ?? HeadlessContext.outbox())?.queue ?? []
            return MovementStore.Context.queued(queue) + EdzesStore.workoutSpans(in: RitmusEnvironment.directories(for: userId).outbox)
        }
    }
}
