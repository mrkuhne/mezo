import Foundation
import Testing
import BoopCore
@testable import Boop

/// The „Kész a naplózás — megnézed?" drawer (mezo-r36n9.303): once per capture, never for one he saved or dropped.
@MainActor
struct MealJobWatcherTests {
    let defaults: UserDefaults
    init() {
        defaults = UserDefaults(suiteName: "MealJobWatcherTests-\(UUID().uuidString)")!
    }

    private func card(_ id: UUID, _ state: PendingDraft.State) -> PendingDraft {
        PendingDraft(id: id, capturedAt: .now, date: "2026-12-08", text: "leves", barcode: nil, photoRef: nil, state: state)
    }
    private let ready = PendingDraft.State.ready(MealDraft(date: "2026-12-08", slot: "lunch", title: "Leves", items: []))

    @Test func watcher_readyInForeground_showsDrawerOnce() {
        let w = MealJobWatcher(defaults: defaults)
        let id = UUID()
        w.observe([card(id, ready)])
        #expect(w.offer?.id == id)
        w.offer = nil                       // „Később"
        w.observe([card(id, ready)])
        #expect(w.offer == nil)
        // ... and not after a relaunch either.
        let again = MealJobWatcher(defaults: defaults)
        again.observe([card(id, ready)])
        #expect(again.offer == nil)
    }

    @Test func watcher_onReturn_offersReadyNotConsumed() {
        let w = MealJobWatcher(defaults: defaults)
        let id = UUID()
        w.observe([card(id, .waiting)])
        #expect(w.offer == nil)
        #expect(MealJobWatcher.anyWaiting([card(id, .waiting)]))
        w.observe([card(id, ready)])        // the app came back and the job was ready
        #expect(w.offer?.id == id)
    }

    @Test func watcher_consumedJob_neverOffered() {
        let w = MealJobWatcher(defaults: defaults)
        let saved = UUID(), failed = UUID()
        w.observe([card(saved, ready)])
        #expect(w.offer?.id == saved)
        w.observe([card(failed, .failed("Nem sikerült"))])   // saved left the queue; a failure is never offered
        #expect(w.offer == nil)
    }

    @Test func notificationTitle_followsTheSlot() {
        #expect(MealJobWatcher.notificationTitle(slot: "breakfast") == "Kész a reggeli naplózása")
        #expect(MealJobWatcher.notificationTitle(slot: "lunch") == "Kész az ebéd naplózása")
    }
}
