import Foundation
import Testing
import BoopCore
@testable import Boop

/// A sender that keeps everything it is given.
private actor KeepingSender: OutboxSender {
    private(set) var sent: [OutboxItem] = []
    private var offline = false
    func set(offline: Bool) { self.offline = offline }
    func send(_ item: OutboxItem) async -> OutboxSendResult {
        guard !offline else { return .offline }
        sent.append(item); return .sent(nil)
    }
}

/// What the server says about the days, and how often it was asked.
final class VersionsScript: @unchecked Sendable {
    private let lock = NSLock()
    private var current: [String: [String: String]] = [:], count = 0
    var asked: Int { lock.withLock { count } }
    func set(_ day: String, _ kinds: [String: String]) { lock.withLock { current[day] = kinds } }
    func answer() -> [String: [String: String]] { lock.withLock { count += 1; return current } }
}

/// Every route of a write tells the one hub which day changed (`mezo-r36n9.585`; before that one signal per kind of log:
/// `.158`, `.334`, `.288.21`, `.581`). Only what the server took counts: a write still on the phone changes no page.
@MainActor
struct RitmusTickTests {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("ritmus-tick-\(UUID().uuidString)")
    private let sender = KeepingSender(), versions = VersionsScript()
    /// 2026-11-18, midday.
    private nonisolated static let now = Date(timeIntervalSince1970: 1_795_003_200)
    private let day = "2026-11-18"

    private func environment(closeLine: (@Sendable (String) async throws -> String)? = nil,
                             day server: (@Sendable (String) async throws -> ServerDay)? = nil) -> RitmusEnvironment {
        let versions = versions
        return RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"),
                                 outboxDirectory: root.appendingPathComponent("outbox"),
                                 sender: sender, line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue() }, plans: nil,
                                 day: server, closeLine: closeLine, versions: { _, _ in versions.answer() },
                                 settle: .milliseconds(20), clock: { Self.now }, calendar: .current)
    }

    private func wait(_ condition: () -> Bool) async {
        for _ in 0..<60 where !condition() { try? await Task.sleep(for: .milliseconds(50)) }
    }

    /// Puts one log on the phone without the net (nothing may move), then lets it go out: its kinds move on its day.
    private func check(_ kinds: Set<DayKind>, others: Set<DayKind>, _ kind: OutboxKind,
                       _ log: (RitmusEnvironment) async throws -> Void) async throws {
        let env = environment()
        defer { env.retire(); try? FileManager.default.removeItem(at: root) }
        await env.days.start()
        await sender.set(offline: true)
        try await log(env)
        try await Task.sleep(for: .milliseconds(120))
        #expect(env.days.stamp(day) == 0, "only on the phone yet")
        await sender.set(offline: false)
        await env.outbox.flush(ignoringBackoff: true)
        await env.days.settled()
        #expect(await sender.sent.map(\.kind) == [kind])
        for k in kinds {
            #expect(env.days.stamp(day, only: [k]) > 0)
            #expect(env.days.stamp(anyDay: [k]) > 0)
        }
        #expect(env.days.stamp(day, only: others) == 0)
        #expect(env.days.stamp("2026-11-17") == 0)
    }

    /// The Súly orb, the Test page and the bell re-read after a weigh-in (`mezo-r36n9.158`).
    @Test func aDeliveredWeighInMovesItsDay() async throws {
        try await check([.weight], others: [.sleep, .movement, .meal], .weightLog) { try await $0.captureWeight(kg: 84.63, at: Self.now) }
    }

    /// A night typed by hand shows on Ma and Test once the server has it (`mezo-r36n9.334`).
    @Test func aDeliveredNightMovesItsDay() async throws {
        try await check([.sleep], others: [.weight, .movement, .meal], .sleepLog) {
            try await $0.captureSleep(SleepLogPayload(date: "2026-11-18", bedtime: "23:00", wakeup: "07:00", durationH: 8, quality: nil))
        }
    }

    /// The morning answers move Regeneráció (`mezo-r36n9.288.21`).
    @Test func aDeliveredCheckInMovesItsDay() async throws {
        try await check([.checkIn], others: [.sleep, .movement, .meal], .checkIn) {
            let c = LedgerCheckIn(id: UUID(), slot: "06:30", capturedAt: Self.now, values: ["rested": 3])
            try await $0.capture(c, payload: CheckInPayload(slot: c.slot, values: c.values), date: "2026-11-18")
        }
    }

    /// A logged sport shows on Ma, Napló, Edzés and Étel (`mezo-r36n9.581`).
    @Test func aDeliveredSportMovesItsDay() async throws {
        try await check([.movement], others: [.weight, .sleep], .sportSession) {
            try await $0.captureSport(SportSessionPayload(sport: "skiing", date: "2026-11-18", time: "12:25", durationMinutes: 70, rpe: 6))
        }
    }

    /// A day booked as trained as planned (`mezo-r36n9.582`): it told nobody when the server took it.
    @Test func deliveredAsPlannedMovesItsDay() async throws {
        try await check([.movement], others: [.weight, .sleep], .workoutAsPlanned) {
            try await $0.captureWorkoutAsPlanned(WorkoutAsPlannedPayload(templateSessionId: UUID(), date: "2026-11-18", startedAt: Self.now, overrides: []))
        }
    }

    /// Ma asks no more about a movement once its log is on the phone, sent or not.
    @Test func aSportStillOnThePhoneIsKnownToWait() async throws {
        let env = environment()
        defer { env.retire(); try? FileManager.default.removeItem(at: root) }
        await sender.set(offline: true)
        try await env.captureSport(SportSessionPayload(sport: "skiing", date: "2026-11-18", time: "12:25", durationMinutes: 70, rpe: 6))
        #expect(env.days.waiting([.movement]) == 1)
    }

    /// The cards of one answer are one write: each day's pages re-read once, with every kind.
    @Test func chatSportMealWaterMoveTheirDayTogether() async throws {
        let env = environment()
        defer { env.retire(); try? FileManager.default.removeItem(at: root) }
        await env.days.start()
        func card(_ type: String, _ date: String?) -> ChatAction {
            ChatAction(id: type, type: type, status: "done", payload: date.map { ["date": .string($0)] } ?? [:])
        }
        env.cardsWritten([card("sport", "2026-11-17"), card("meal", "2026-11-17"), card("water", nil)])
        await env.days.settled()
        #expect(env.days.stamp("2026-11-17", only: [.movement]) == 1 && env.days.stamp("2026-11-17", only: [.meal]) == 1)
        #expect(env.days.stamp(day, only: [.water]) == 1 && env.days.stamp(day, ignoring: [.water]) == 0)
        #expect(env.days.rounds == 1)
    }

    /// Anything written past the queue (an edit, a delete, a Health sync): the server says which day moved.
    @Test func aWriteThatSkippedTheQueueMovesTheDayTheServerNames() async throws {
        let env = environment()
        defer { env.retire(); try? FileManager.default.removeItem(at: root) }
        await env.days.start()
        versions.set("2026-11-16", ["MEAL": "2"])
        env.days.wroteElsewhere()
        await env.days.settled()
        #expect(env.days.stamp("2026-11-16", only: [.meal]) == 1)
        #expect(env.days.stamp(day) == 0)
    }

    /// The net is back: what was written in the night (a text, the watch) is asked about.
    @Test func theNetComingBackAsksTheServer() async throws {
        let env = environment()
        defer { env.retire(); try? FileManager.default.removeItem(at: root) }
        await env.days.start()
        env.networkChanged(up: false)
        versions.set("2026-11-17", ["TEXT": "1"])
        env.networkChanged(up: true)
        await wait { env.days.stamp("2026-11-17", only: [.texts]) == 1 }
        #expect(env.days.stamp("2026-11-17", only: [.texts]) == 1)
    }

    // MARK: Atlas's sentence about a closed day

    private final class Lines: @unchecked Sendable {
        private let lock = NSLock()
        private var line: String? = "Jó nap volt.", count = 0
        var asked: Int { lock.withLock { count } }
        func set(_ l: String?) { lock.withLock { line = l } }
        func next() throws -> String { try lock.withLock { count += 1; guard let line else { throw RitmusFetchError.offline }; return line } }
    }

    private func closed(_ env: RitmusEnvironment) throws {
        try env.ledger.setClose(LedgerClose(id: UUID(), capturedAt: Self.now, eveningEnergy: 3, dayRating: 4), date: day)
    }

    /// A log that arrives after the close: the sentence is asked for again, and the old one stays until the new is here.
    @Test func dayCloseLineRereadsWhenItsDayChanged() async throws {
        let lines = Lines()
        let env = environment(closeLine: { _ in try lines.next() })
        defer { env.retire(); try? FileManager.default.removeItem(at: root) }
        try closed(env)
        await env.refreshCloseLine(day)
        #expect(env.closeLines[day] == "Jó nap volt.")
        await env.refreshCloseLine(day)
        #expect(lines.asked == 1, "nothing changed: nothing to ask")

        env.days.changed(day, [.movement])
        await env.days.settled()
        lines.set(nil)
        await env.refreshCloseLine(day)
        #expect(env.closeLines[day] == "Jó nap volt.", "no answer: the old sentence stays")
        lines.set("Jó nap volt, este síeltél is.")
        await env.refreshCloseLine(day)
        #expect(env.closeLines[day] == "Jó nap volt, este síeltél is.")
    }
}
