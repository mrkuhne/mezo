import Foundation
import Testing
import BoopCore
@testable import Boop

private actor NullSender: OutboxSender {
    func send(_ item: OutboxItem) async -> OutboxSendResult { .sent(nil) }
}

private final class Choices: @unchecked Sendable {
    private let lock = NSLock()
    private var list: [String] = []
    func add(_ c: String) { lock.withLock { list.append(c) } }
    var all: [String] { lock.withLock { list } }
}

/// The check-in summary's view model (mezo-r36n9.340 spec §5.4, §5.7). Invented values.
@MainActor
final class CheckinDoneModelTests {
    nonisolated private static let budapest: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()
    nonisolated private static func at(_ day: Int, _ h: Int) -> Date {
        budapest.date(from: DateComponents(year: 2026, month: 11, day: day, hour: h))!
    }

    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("checkin-done-\(UUID().uuidString)")
    deinit { try? FileManager.default.removeItem(at: root) }

    private func environment() -> RitmusEnvironment {
        RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"), outboxDirectory: root.appendingPathComponent("outbox"),
                          sender: NullSender(), line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue() },
                          plans: nil, clock: { Self.at(12, 13) }, calendar: Self.budapest)
    }

    private func saved(_ env: RitmusEnvironment, slot: String, h: Int, _ v: [String: Int]) throws -> LedgerCheckIn {
        let c = LedgerCheckIn(id: UUID(), slot: slot, capturedAt: Self.at(12, h), values: v)
        try env.ledger.saveCheckIn(c, date: "2026-11-12")
        return c
    }

    @Test func noHistoryStillHasMoodAndWhy() throws {
        let env = environment()
        let c = try saved(env, slot: "10:00", h: 12, ["energy": 5, "mood": 6, "stress": 8])
        let m = CheckinSummaryModel(env: env, checkIn: c, date: "2026-11-12", brief: nil)
        #expect(m.mood == .feszult)
        #expect(m.why == "8-as feszültség.")
        #expect(m.overline == "DÉLBEN · 12:00")
        #expect(m.series.map(\.key) == CheckinSeries.pagerOrder)
    }

    @Test func emptyInfoPagerHidden() throws {
        let env = environment()
        let c = try saved(env, slot: "10:00", h: 12, ["energy": 5])
        let m = CheckinSummaryModel(env: env, checkIn: c, date: "2026-11-12", brief: nil)
        #expect(m.infoCards.isEmpty)
    }

    @Test func suggestionAcceptSendsLighten() async throws {
        let env = environment()
        let choices = Choices()
        env.readinessSource = { ReadinessLite(suggest: true, state: "OFFER", reasons: [.init(item: "rested", value: 3)]) }
        env.readinessChoice = { choice in choices.add(choice); return ReadinessLite(suggest: true, state: "LIGHTENED", reasons: []) }
        let c = try saved(env, slot: "06:30", h: 7, ["energy": 5, "rested": 3])
        let m = CheckinSummaryModel(env: env, checkIn: c, date: "2026-11-12", brief: nil)
        await m.load()
        #expect(m.infoCards.contains(.suggestion(.lighten([.init(item: "rested", value: 3)]))))
        await m.choose(lighter: true)
        #expect(choices.all == ["LIGHTEN"])
        #expect(!m.infoCards.contains { if case .suggestion = $0 { true } else { false } })   // chosen: the card goes
    }

    @Test func allFourDoneTriggersCelebrate() throws {
        let env = environment()
        _ = try saved(env, slot: "06:30", h: 7, ["energy": 5])
        _ = try saved(env, slot: "10:00", h: 11, ["energy": 6])
        try env.ledger.setClose(LedgerClose(id: UUID(), capturedAt: Self.at(11, 21), eveningEnergy: 4, dayRating: 3), date: "2026-11-12")
        let first = CheckinSummaryModel(env: env, checkIn: try saved(env, slot: "06:30", h: 8, ["energy": 6]), date: "2026-11-12", brief: nil)
        #expect(first.fourDone == [true, true, false, true] && !first.celebrate)
        let last = try saved(env, slot: "14:00", h: 15, ["energy": 6])
        let m = CheckinSummaryModel(env: env, checkIn: last, date: "2026-11-12", brief: nil)
        #expect(m.fourDone == [true, true, true, true])
        #expect(m.celebrate)
    }

    @Test func lightenWhyNamesTheMorningAnswers() {
        #expect(CheckinInfoPager.lightenWhy([.init(item: "rested", value: 3), .init(item: "soreness", value: 6)])
                == "Reggel 3-as kipihentséget és 6-os izomlázat jeleztél: ma könnyebbre venném az edzést.")
    }
}
