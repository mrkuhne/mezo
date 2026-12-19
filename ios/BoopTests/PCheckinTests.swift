import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

private actor NullSender: OutboxSender {
    func send(_ item: OutboxItem) async -> OutboxSendResult { .sent(nil) }
}

/// The Porcelán check-in (row 9, mezo-r36n9.421.22): the dial's tap, the progress marker's spoken words, and the note
/// row's logic shared by both faces of the payoff. Invented values.
@MainActor
final class PCheckinTests {
    private static let budapest: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent("pcheckin-\(UUID().uuidString)")
    deinit { try? FileManager.default.removeItem(at: root) }

    private func environment() -> RitmusEnvironment {
        let now = Self.budapest.date(from: DateComponents(year: 2026, month: 11, day: 12, hour: 16, minute: 2))!
        return RitmusEnvironment(ledgerDirectory: root.appendingPathComponent("ledger"), outboxDirectory: root.appendingPathComponent("outbox"),
                                 sender: NullSender(), line: { _, _ in "" }, snapshot: { _ in CheckInSnapshotValue() },
                                 plans: nil, clock: { now }, calendar: Self.budapest)
    }

    // MARK: - The dial

    /// The ring starts at the top and runs clockwise; a tap picks the tenth under the finger, 1…10.
    @Test func dialTapReadsTheRingClockwiseFromTheTop() {
        let side: CGFloat = 200, c = side / 2
        #expect(PCheckinDial.tapValue(CGPoint(x: c + 90, y: c), side: side) == 3)        // right: a quarter (2.5)
        #expect(PCheckinDial.tapValue(CGPoint(x: c, y: c + 90), side: side) == 5)        // bottom: a half
        #expect(PCheckinDial.tapValue(CGPoint(x: c - 90, y: c), side: side) == 8)        // left: three quarters (7.5)
        #expect(PCheckinDial.tapValue(CGPoint(x: c - 10, y: c - 90), side: side) == 10)  // just left of the top: full
        #expect(PCheckinDial.tapValue(CGPoint(x: c, y: c - 90), side: side) == 1)        // the top itself: never 0
        #expect(PCheckinDial.tapValue(CGPoint(x: c + 5, y: c + 5), side: side) == nil)   // the middle: not the ring
    }

    // MARK: - The progress marker

    @Test func stepsSpeakTheQuestionWithTheRightSuffix() {
        #expect(PCheckinSteps.spoken(index: 1, count: 5) == "2. kérdés az 5-ből")
        #expect(PCheckinSteps.spoken(index: 2, count: 6) == "3. kérdés a 6-ból")
        #expect(PCheckinSteps.spoken(index: 0, count: 4) == "1. kérdés a 4-ből")
    }

    // MARK: - The note row (shared by CheckinDone and PCheckinDone)

    @Test func typedSentenceIsKeptOnTheSavedCheckIn() async throws {
        let env = environment()
        let flow = CheckinFlow(env: env)
        flow.setValue(6)
        await flow.next()
        await flow.quickExit()
        #expect(flow.saved != nil)

        let note = CheckinNoteModel(env: env, flow: flow)
        note.typed("  Jól aludtam.  ")
        for _ in 0..<100 where note.voice == .idle { try await Task.sleep(for: .milliseconds(20)) }
        #expect(note.voice == .saved(text: "  Jól aludtam.  ", typed: true))
        #expect(flow.saved?.checkIn.note == "Jól aludtam.")
    }

    @Test func typedSentenceBeforeSavingIsNotShownAsKept() async throws {
        let env = environment()
        let flow = CheckinFlow(env: env)
        let note = CheckinNoteModel(env: env, flow: flow)
        note.typed("Jól aludtam.")
        try await Task.sleep(for: .milliseconds(200))
        #expect(note.voice == .idle)
        note.leave()   // not recording: nothing to stop
        #expect(note.voice == .idle)
    }
}
