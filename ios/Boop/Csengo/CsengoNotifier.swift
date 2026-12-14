import Foundation
import UserNotifications
import BoopCore

// The bell's phone notifications (mezo-r36n9.460): the set `csengoRings` says should be waiting replaces the waiting
// `csengo-` requests on every sync. It never asks for permission itself — the app's other reminders do that.

/// The few things the bell's notifier needs from the notification centre (tests use a fake).
protocol CsengoRinger: Sendable {
    func status() async -> ReminderPermission
    func schedule(_ ring: CsengoRing) async throws
    func pendingIds(withPrefix prefix: String) async -> [String]
    func cancel(ids: [String])
}

struct SystemCsengoRinger: CsengoRinger {
    func status() async -> ReminderPermission { await SystemReminderCenter().status() }

    func schedule(_ ring: CsengoRing) async throws {
        let content = UNMutableNotificationContent()
        content.title = ring.title
        content.body = ring.body
        content.sound = .default
        content.userInfo = ["route": ring.route]
        let request = UNNotificationRequest(
            identifier: ring.id, content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, ring.at.timeIntervalSinceNow), repeats: false))
        try await UNUserNotificationCenter.current().add(request)
    }

    func pendingIds(withPrefix prefix: String) async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
    }

    func cancel(ids: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}

@MainActor
final class CsengoNotifier {
    private let ringer: CsengoRinger
    /// The last set handed to the centre: an unchanged set is not rescheduled.
    private var last: [CsengoRing]?

    init(ringer: CsengoRinger = SystemCsengoRinger()) { self.ringer = ringer }

    /// Makes the waiting `csengo-` requests exactly `rings`. Without permission it does nothing.
    func sync(_ rings: [CsengoRing]) async {
        guard rings != last else { return }
        guard await ringer.status() == .allowed else { return }
        let wanted = Set(rings.map(\.id))
        let pending = await ringer.pendingIds(withPrefix: CsengoRoute.idPrefix)
        let stale = pending.filter { !wanted.contains($0) }
        if !stale.isEmpty { ringer.cancel(ids: stale) }
        for r in rings { try? await ringer.schedule(r) }
        last = rings
    }
}
