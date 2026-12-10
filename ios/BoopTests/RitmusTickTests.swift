import Foundation
import Testing
import BoopCore
@testable import Boop

/// A sender that keeps everything it is given.
private actor KeepingSender: OutboxSender {
    private(set) var sent: [OutboxItem] = []
    func send(_ item: OutboxItem) async -> OutboxSendResult { sent.append(item); return .sent(nil) }
}

/// The Súly orb and room re-read after a weigh-in (`mezo-r36n9.158`): the capture bumps the tick at once, and the
/// server's acceptance bumps it again.
struct RitmusTickTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("ritmus-tick-\(UUID().uuidString)")

    @MainActor @Test func captureWeightBumpsTheTick() async throws {
        let sender = KeepingSender()
        let env = RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"),
                                    outboxDirectory: root.appendingPathComponent("outbox"),
                                    sender: sender, line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue(hrBpm: 78, hrvMs: 38, hrvUsualMs: 50) }, plans: nil,
                                    clock: { Date(timeIntervalSince1970: 1_795_089_600) }, calendar: .current)
        #expect(env.weightTick == 0)
        try await env.captureWeight(kg: 84.63, at: Date(timeIntervalSince1970: 1_795_089_600))
        #expect(env.weightTick >= 1)
        let before = env.weightTick
        // The outbox sends "soon": wait for the delivery, up to three seconds, instead of guessing a delay.
        for _ in 0..<30 where env.weightTick == before { try await Task.sleep(for: .milliseconds(100)) }
        let items = await sender.sent
        #expect(items.map(\.kind) == [.weightLog])
        #expect(env.weightTick > before)
        env.retire()
        try? FileManager.default.removeItem(at: root)
    }

    /// A night typed by hand shows on Ma and Test once the server has it (`mezo-r36n9.334`): its delivery bumps the
    /// sleep tick, and the brief re-reads on that tick.
    @MainActor @Test func deliveredSleepLogBumpsTheSleepTick() async throws {
        let sender = KeepingSender()
        let env = RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"),
                                    outboxDirectory: root.appendingPathComponent("outbox"),
                                    sender: sender, line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue(hrBpm: 78, hrvMs: 38, hrvUsualMs: 50) }, plans: nil,
                                    clock: { Date(timeIntervalSince1970: 1_795_089_600) }, calendar: .current)
        #expect(env.sleepTick == 0)
        try await env.captureSleep(SleepLogPayload(date: "2026-11-18", bedtime: "23:00", wakeup: "07:00", durationH: 8, quality: nil))
        for _ in 0..<30 where env.sleepTick == 0 { try await Task.sleep(for: .milliseconds(100)) }
        let items = await sender.sent
        #expect(items.map(\.kind) == [.sleepLog])
        #expect(env.sleepTick >= 1)
        env.retire()
        try? FileManager.default.removeItem(at: root)
    }
}
