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

    /// The morning answers move Regeneráció (`mezo-r36n9.288.21`): the brief re-reads once the server has them.
    @MainActor @Test func deliveredCheckInBumpsTheCheckInTick() async throws {
        let sender = KeepingSender()
        let at = Date(timeIntervalSince1970: 1_795_089_600)
        let env = RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"),
                                    outboxDirectory: root.appendingPathComponent("outbox"),
                                    sender: sender, line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue() }, plans: nil,
                                    clock: { at }, calendar: .current)
        let c = LedgerCheckIn(id: UUID(), slot: "06:30", capturedAt: at, values: ["rested": 3])
        try await env.capture(c, payload: CheckInPayload(slot: c.slot, values: c.values), date: "2026-11-18")
        #expect(env.checkInTick == 0) // kept on the phone, not yet on the server
        #expect(await env.deliver(c.id))
        #expect(await sender.sent.map(\.kind) == [.checkIn])
        #expect(env.checkInTick == 1)
        env.retire()
        try? FileManager.default.removeItem(at: root)
    }

    /// A logged sport shows on Ma, Napló, Edzés and Étel once the server has it (`mezo-r36n9.581`): only the delivery
    /// bumps the tick those pages re-read on, never the queueing.
    @MainActor @Test func deliveredSportLogBumpsTheSportSavedTick() async throws {
        let sender = KeepingSender()
        let at = Date(timeIntervalSince1970: 1_795_089_600)
        let env = RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"),
                                    outboxDirectory: root.appendingPathComponent("outbox"),
                                    sender: sender, line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue() }, plans: nil,
                                    clock: { at }, calendar: .current)
        #expect(env.sportSavedTick == 0)
        try await env.captureSport(SportSessionPayload(sport: "skiing", date: "2026-11-18", time: "12:25", durationMinutes: 70, rpe: 6))
        for _ in 0..<30 where env.sportSavedTick == 0 { try await Task.sleep(for: .milliseconds(100)) }
        #expect(await sender.sent.map(\.kind) == [.sportSession])
        #expect(env.sportSavedTick == 1)
        env.retire()
        try? FileManager.default.removeItem(at: root)
    }
}
