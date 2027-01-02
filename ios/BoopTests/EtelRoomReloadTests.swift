import SwiftUI
import Testing
import UIKit
import BoopCore
@testable import Boop

private struct OfflineSender: OutboxSender {
    func send(_ item: OutboxItem) async -> OutboxSendResult { .offline }
}

/// mezo-r36n9.239: a meal saved from the global „+" (the shell's composer, not the room's) must show on the open Étel
/// page without Frissítés. The real room is hosted and its reads of the day are counted. The composer writes past the
/// queue, so the server names the day that changed (`mezo-r36n9.585`).
@MainActor
@Suite(.serialized)
struct EtelRoomReloadTests {
    private let transport = ScriptedTransport(), versions = VersionsScript()
    private let today = evadToday(Date(), calendar: .current)
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("etel-reload-\(UUID().uuidString)")

    private func wait(_ condition: () -> Bool) async {
        for _ in 0..<50 where !condition() { try? await Task.sleep(for: .milliseconds(100)) }
    }

    private func environment() -> RitmusEnvironment {
        let versions = versions
        return RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"),
                          outboxDirectory: root.appendingPathComponent("outbox"),
                          sender: OfflineSender(), line: { _, _ in "" },
                          snapshot: { _ in CheckInSnapshotValue(hrBpm: 78, hrvMs: 38, hrvUsualMs: 50) }, plans: nil,
                          versions: { _, _ in versions.answer() }, settle: .milliseconds(50))
    }

    /// The composer's save went through: the day is not what it was.
    private func saved(_ ritmus: RitmusEnvironment) {
        versions.set(today, ["MEAL": "2"])
        ritmus.days.wroteElsewhere()
    }

    private func scriptDay() {
        transport.on("getFuelDay", 200, #"{"date":"2026-11-13","targets":{"kcal":2400,"p":150,"c":260,"f":70,"water":2500},"consumed":{"kcal":0,"p":0,"c":0,"f":0,"water":0},"meals":[],"skippedKcal":0}"#)
        transport.on("getFuelPlan", 200, #"{"date":"2026-11-13","windows":[],"remaining":{"kcal":2400,"p":150,"c":260,"f":70}}"#)
        transport.on("getMealCoachForDay", 200, #"{"verdicts":[]}"#)
        transport.on("getProtocol", 200, #"{"active":null,"history":[]}"#)
        transport.on("getPantry", 200, #"{"ingredients":[],"imports":[],"suggestions":[],"stash":[]}"#)
    }

    /// The room on screen, once its opening read is in.
    private func open(_ ritmus: RitmusEnvironment) async throws -> UIWindow {
        scriptDay()
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport))
        window.rootViewController = UIHostingController(rootView: EtelRoom().environment(ritmus).environment(\.foodClient, food))
        window.makeKeyAndVisible()
        await wait { transport.count("getFuelDay") > 0 }
        try? await Task.sleep(for: .milliseconds(500))
        return window
    }

    @Test func aMealSavedFromTheGlobalPlusReloadsTheOpenRoomOnce() async throws {
        let ritmus = environment()
        versions.set(today, ["MEAL": "1"]); await ritmus.days.start()
        let window = try await open(ritmus)
        defer { window.isHidden = true; ritmus.retire(); try? FileManager.default.removeItem(at: root) }
        #expect(transport.count("getFuelDay") == 1)   // opening reads once

        var meal: MealStart? = MealStart(), toast: String?
        let moment = MealMomentModel(); moment.onToast = { toast = $0 }
        ShellView.mealDone(.toast("Csirkés rizs rögzítve · 469 kcal"), meal: &meal, moment: moment)
        saved(ritmus)
        #expect(meal == nil && toast == "Csirkés rizs rögzítve · 469 kcal")
        await wait { transport.count("getFuelDay") > 1 }
        try? await Task.sleep(for: .milliseconds(700))   // a second, unwanted read would be in by now
        #expect(transport.count("getFuelDay") == 2)
        #expect(transport.count("getFuelPlan") == 2)
    }

    /// A logged sport raises the day's goal (`mezo-r36n9.581`): the open room reads the day again once the server has it.
    @Test func aSportThatReachedTheServerReloadsTheOpenRoom() async throws {
        let ritmus = environment()
        await ritmus.days.start()
        let window = try await open(ritmus)
        defer { window.isHidden = true; ritmus.retire(); try? FileManager.default.removeItem(at: root) }
        #expect(transport.count("getFuelDay") == 1)
        ritmus.days.changed(today, [.movement])
        await wait { transport.count("getFuelDay") > 1 }
        #expect(transport.count("getFuelDay") == 2)
    }

    @Test func aSaveBeforeTheRoomOpensCostsNoExtraRead() async throws {
        let ritmus = environment()
        versions.set(today, ["MEAL": "1"]); await ritmus.days.start()
        saved(ritmus); await ritmus.days.settled()
        let window = try await open(ritmus)
        defer { window.isHidden = true; ritmus.retire(); try? FileManager.default.removeItem(at: root) }
        #expect(transport.count("getFuelDay") == 1)
    }

    @Test func backingOutOrAChangedCardDoesNotReload() async throws {
        let ritmus = environment()
        await ritmus.days.start()
        let window = try await open(ritmus)
        defer { window.isHidden = true; ritmus.retire(); try? FileManager.default.removeItem(at: root) }
        var meal: MealStart? = MealStart(), toast: String?
        let moment = MealMomentModel(); moment.onToast = { toast = $0 }
        ShellView.mealDone(nil, meal: &meal, moment: moment)
        #expect(meal == nil && toast == nil)
        // Every composer, the room's own too, tells this while it works: it refreshes the cards only. The room's own
        // composer already reloads when it closes, so a reload here would make that two.
        ritmus.days.waits([.meal])
        try? await Task.sleep(for: .milliseconds(1000))
        #expect(transport.count("getFuelDay") == 1)
    }
}
