import Foundation
import Observation
import UIKit
import UserNotifications
import BoopCore

/// Watches the captures Boop analyses in the background (mezo-r36n9.303) and says when one is ready: the in-app
/// drawer once per capture, and a local notification when the app went to the background before the answer came.
/// A capture he saved or dropped leaves the queue, so it is never offered again.
@MainActor @Observable
final class MealJobWatcher {
    static let offeredKey = "boop.mealJobs.offered"
    static let notifiedKey = "boop.mealJobs.notified"
    /// The background window iOS grants is about 30 s; keep a margin.
    static let backgroundBudget: Duration = .seconds(25)
    nonisolated static let notificationRoute = "kaja"

    /// The ready capture the drawer is showing, if any.
    var offer: PendingDraft?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// Takes the fresh list of captures: forgets those that left the queue, and offers the first ready one never
    /// offered before (one drawer at a time).
    func observe(_ cards: [PendingDraft]) {
        let live = Set(cards.map(\.id))
        var offered = ids(Self.offeredKey).intersection(live)
        defer { store(offered, Self.offeredKey); store(ids(Self.notifiedKey).intersection(live), Self.notifiedKey) }
        if let shown = offer, !live.contains(shown.id) { offer = nil }
        guard offer == nil else { return }
        if let next = cards.first(where: { Self.isReady($0) && !offered.contains($0.id) }) {
            offered.insert(next.id)
            offer = next
        }
    }

    /// True while a capture is still being analysed — the page keeps refreshing until none is.
    static func anyWaiting(_ cards: [PendingDraft]) -> Bool {
        cards.contains { if case .waiting = $0.state { true } else { false } }
    }

    static func isReady(_ card: PendingDraft) -> Bool {
        if case .ready = card.state { true } else { false }
    }

    /// The app went to the background with captures still running: keep polling inside the background window, then
    /// post one local notification per capture that became ready (never twice for the same one).
    func finishInBackground(box: FoodOutbox) {
        let app = UIApplication.shared
        var task: UIBackgroundTaskIdentifier = .invalid
        task = app.beginBackgroundTask(withName: "meal-jobs") { app.endBackgroundTask(task); task = .invalid }
        Task { @MainActor in
            defer { if task != .invalid { app.endBackgroundTask(task); task = .invalid } }
            guard Self.anyWaiting(await box.pendingDrafts()) else { return }
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await box.flush() }
                group.addTask { try? await Task.sleep(for: Self.backgroundBudget) }
                await group.next()
                group.cancelAll()
            }
            await notifyReady(await box.pendingDrafts())
        }
    }

    /// One local notification per newly ready capture that was neither offered in the app nor notified before.
    func notifyReady(_ cards: [PendingDraft]) async {
        var notified = ids(Self.notifiedKey)
        let offered = ids(Self.offeredKey)
        for card in cards where Self.isReady(card) && !notified.contains(card.id) && !offered.contains(card.id) {
            guard case .ready(let d) = card.state else { continue }
            let content = UNMutableNotificationContent()
            content.title = Self.notificationTitle(slot: d.slot)
            content.body = "\(d.items.count) tétel, \(huInt(Int(d.total.kcal.rounded()))) kcal. Megnézed?"
            content.sound = .default
            content.userInfo = ["route": Self.notificationRoute, "card": card.id.uuidString]
            try? await UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: "meal-job-\(card.id.uuidString)", content: content, trigger: nil))
            notified.insert(card.id)
        }
        store(notified, Self.notifiedKey)
    }

    /// „Kész a reggeli naplózása" / „Kész az ebéd naplózása" — the article follows the slot word's first sound.
    static func notificationTitle(slot: String) -> String {
        let word = etelSlotLabel(slot).lowercased()
        let article = word.first.map { "aáeéiíoóöőuúüű".contains($0) } == true ? "az" : "a"
        return "Kész \(article) \(word) naplózása"
    }

    private func ids(_ key: String) -> Set<UUID> {
        Set((defaults.stringArray(forKey: key) ?? []).compactMap(UUID.init(uuidString:)))
    }

    private func store(_ set: Set<UUID>, _ key: String) {
        defaults.set(set.map(\.uuidString), forKey: key)
    }
}
