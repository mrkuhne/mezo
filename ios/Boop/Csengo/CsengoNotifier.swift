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

    init(ringer: CsengoRinger = SystemCsengoRinger()) { self.ringer = ringer }

    /// Makes the waiting `csengo-` requests follow `rings`. Without permission it does nothing.
    /// - `unknown`: kinds whose store has not answered yet — their waiting requests are left alone.
    /// - `book`: what was handed to the system before; a ring that already went off is never armed again, and a
    ///   waiting one is re-armed only when its time really moved (not for the „in a minute" catch-up).
    func sync(_ rings: [CsengoRing], unknown: Set<CsengoKind> = [], book: CsengoState? = nil) async {
        guard await ringer.status() == .allowed else { return }
        let now = Date()
        let wanted = Set(rings.map(\.id))
        let pending = Set(await ringer.pendingIds(withPrefix: CsengoRoute.idPrefix))
        let stale = pending.filter { id in
            guard !wanted.contains(id) else { return false }
            let kind = CsengoState.kind(of: String(id.dropFirst(CsengoRoute.idPrefix.count)))
            return kind.map { !unknown.contains($0) } ?? true
        }.sorted()
        if !stale.isEmpty { ringer.cancel(ids: stale); book?.forgetRung(stale) }
        for r in rings {
            let before = book?.rung(r.id)
            if pending.contains(r.id) {
                guard let before, abs(before.timeIntervalSince(r.at)) > 120, r.at > now.addingTimeInterval(120) else { continue }
            } else if before != nil {
                continue   // it went off already
            }
            do { try await ringer.schedule(r); book?.markRung(r.id, at: r.at) } catch {}
        }
    }

    /// Sign-out: none of this account's rings may go off.
    func clearAll() async {
        let ids = await ringer.pendingIds(withPrefix: CsengoRoute.idPrefix)
        if !ids.isEmpty { ringer.cancel(ids: ids) }
    }
}
