import SwiftUI
import Testing
import UIKit
import BoopCore
@testable import Boop

private struct NoSender: OutboxSender {
    func send(_ item: OutboxItem) async -> OutboxSendResult { .offline }
}

private final class AskedLines: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var asked: Int { lock.withLock { count } }
    func next() -> String { lock.withLock { count += 1; return "\(count). mondat" } }
}

/// A page that is open when its day changes reads the day again by itself, and only then (`mezo-r36n9.585`): the real
/// page is hosted, its reads are counted. The Étel room has its own (`EtelRoomReloadTests`).
@MainActor
@Suite(.serialized)
struct OpenPageReloadTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("open-page-\(UUID().uuidString)")
    private let today = evadToday(Date(), calendar: .current)

    private func wait(_ condition: () -> Bool) async {
        for _ in 0..<50 where !condition() { try? await Task.sleep(for: .milliseconds(100)) }
    }

    private func environment(_ lines: AskedLines) -> RitmusEnvironment {
        RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"),
                          outboxDirectory: root.appendingPathComponent("outbox"),
                          sender: NoSender(), line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue() }, plans: nil,
                          closeLine: { _ in lines.next() }, versions: { _, _ in [:] }, settle: .milliseconds(50))
    }

    private func show(_ page: some View) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: page)
        window.makeKeyAndVisible()
        return window
    }

    /// A sport logged while the closed day's page is open: its sentence is about the whole day.
    @Test func theOpenEveningCloseAsksForItsSentenceAgain() async throws {
        let lines = AskedLines(), env = environment(lines)
        // before four in the morning the evening is still yesterday's
        let day = EsteFlow.eveningDay(at: Date(), env: env)
        await env.days.start()
        try env.ledger.setClose(LedgerClose(id: UUID(), capturedAt: Date(), eveningEnergy: 3, dayRating: 4), date: day)
        let window = try show(EsteView(env: env, brief: nil, onClose: {}).environment(env))
        defer { window.isHidden = true; env.retire(); try? FileManager.default.removeItem(at: root) }
        await wait { lines.asked > 0 }
        try? await Task.sleep(for: .milliseconds(500))
        #expect(lines.asked == 1)

        env.days.changed(day, [.movement])
        await wait { lines.asked > 1 }
        try? await Task.sleep(for: .milliseconds(500))
        #expect(lines.asked == 2)
        #expect(env.closeLines[day] == "2. mondat")
    }

    /// A meal from a chat card, or a sport that raised the day's goal: the open food page follows.
    @Test func theOpenFoodPageReadsItsDayAgainOnce() async throws {
        let env = environment(AskedLines()), transport = ScriptedTransport()
        transport.on("getFuelDay", 200, #"{"date":"2026-11-13","targets":{"kcal":2400,"p":150,"c":260,"f":70,"water":2500},"consumed":{"kcal":0,"p":0,"c":0,"f":0,"water":0},"meals":[],"skippedKcal":0}"#)
        transport.on("getFuelPlan", 200, #"{"date":"2026-11-13","windows":[],"remaining":{"kcal":2400,"p":150,"c":260,"f":70}}"#)
        transport.on("getMealCoachForDay", 200, #"{"verdicts":[]}"#)
        transport.on("getProtocol", 200, #"{"active":null,"history":[]}"#)
        transport.on("getPantry", 200, #"{"ingredients":[],"imports":[],"suggestions":[],"stash":[]}"#)
        await env.days.start()
        let food = FoodClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: transport))
        let window = try show(KajaRoot(onClose: {}, start: nil).environment(env).environment(\.foodClient, food))
        defer { window.isHidden = true; env.retire(); try? FileManager.default.removeItem(at: root) }
        await wait { transport.count("getFuelDay") > 0 }
        try? await Task.sleep(for: .milliseconds(900))
        let opened = transport.count("getFuelDay")

        env.days.changed(today, [.meal])
        await wait { transport.count("getFuelDay") > opened }
        try? await Task.sleep(for: .milliseconds(900))
        let once = transport.count("getFuelDay") - opened
        #expect(once > 0, "the open page did not read its day again")

        env.days.changed(evadToday(Date().addingTimeInterval(-3 * 86_400), calendar: .current), [.meal])
        try? await Task.sleep(for: .milliseconds(900))
        #expect(transport.count("getFuelDay") - opened == once, "another day's meal is not this page's")
    }
}
