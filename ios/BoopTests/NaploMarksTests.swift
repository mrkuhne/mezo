import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Napló tab's quick marks on the phone (`mezo-r36n9.288.5`): quick taps and a late server read.
@MainActor
struct NaploMarksTests {
    private final class OKSender: OutboxSender {
        func send(_ item: OutboxItem) async -> OutboxSendResult { .sent(nil) }
    }

    private func env() -> RitmusEnvironment {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("naplo-marks-\(UUID().uuidString)")
        let now = Date()
        return RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"),
                                 outboxDirectory: root.appendingPathComponent("outbox"),
                                 sender: OKSender(), line: { _, _ in "" },
                                 snapshot: { _ in CheckInSnapshotValue(hrBpm: nil, hrvMs: nil, hrvUsualMs: nil) },
                                 plans: nil, clock: { now }, calendar: .current)
    }

    @Test func twoQuickTapsBothCount() async throws {
        let env = env()
        try await env.setDayMark(.caffeine, count: 2)
        async let a = env.stepDayMark(.caffeine, by: 1)
        async let b = env.stepDayMark(.caffeine, by: 1)
        _ = try await (a, b)
        #expect(env.dayMarks.counts(day: env.today)[.caffeine] == 4)
    }

    @Test func stepStaysInsideTheRange() async throws {
        let env = env()
        #expect(try await env.stepDayMark(.alcohol, by: -1) == nil)
        #expect(env.dayMarks.counts(day: env.today)[.alcohol] == nil)
    }

    @Test func aServerReadStartedBeforeATapDoesNotUndoIt() async throws {
        let env = env()
        let day = env.today
        try await env.setDayMark(.caffeine, count: 2)
        await env.outbox.flush()
        env.dayMarkersSource = { [env] _, _ in
            // the owner taps while the read is on its way, and the tap is delivered before the read lands
            try await env.stepDayMark(.caffeine, by: 1)
            await env.outbox.flush()
            return [DayMarkerPayload(day: day, kind: .caffeine, count: 2)]
        }
        await env.refreshDayMarks()
        #expect(await env.outbox.queue.isEmpty)
        #expect(env.dayMarks.counts(day: day)[.caffeine] == 3)
    }
}
