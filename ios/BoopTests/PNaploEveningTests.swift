import Foundation
import Testing
import BoopCore
@testable import Boop

/// Row 11 (`mezo-r36n9.421.11`): the closed past day's evening on the Porcelán Napló — the old day sheet's rows with
/// their icons, Atlas's name, and the evening's line only when the writing well does not already show it.
@MainActor
struct PNaploEveningTests {
    private let at = Date(timeIntervalSince1970: 1_766_000_000)

    @Test func rowsFollowTheOldSummaryWithIconsAndAtlasName() {
        let close = LedgerClose(id: UUID(), capturedAt: at, eveningEnergy: 6, dayRating: nil, goalOutcome: "partial",
                                planGoals: [PlanGoalPayload(id: "a", title: "Séta", result: "ok", met: true),
                                            PlanGoalPayload(id: "b", title: "Víz", result: "nem", met: false)],
                                dayBalance: 7)
        let rows = PNaploEvening.rows(for: close)
        #expect(rows.map(\.label) == ["A nap mérlege", "A nap célja", "Energia este", "Atlas céljai"])
        #expect(rows.map(\.value) == ["7 / 10", "Részben", "6", "1 / 2"])
        #expect(rows.map(\.symbol) == ["star.fill", "target", "bolt.fill", "checklist"])
    }

    @Test func noPlanGoalsMeansThreeRowsAndDashesForMissingValues() {
        let close = LedgerClose(id: UUID(), capturedAt: at, eveningEnergy: nil, dayRating: nil)
        let rows = PNaploEvening.rows(for: close)
        #expect(rows.count == 3)
        #expect(rows.map(\.value) == ["–", "–", "–"])
    }

    @Test func theEveningLineIsDroppedWhenTheWellShowsTheSameWords() {
        let line = LedgerJournal(id: UUID(), capturedAt: at, text: "Jó nap volt a hegyen.")
        let close = LedgerClose(id: UUID(), capturedAt: at, eveningEnergy: 5, dayRating: 4, journalId: line.id)
        let day = DayLedger(date: "2026-12-17", close: close, journal: [line])
        #expect(PNaploEvening.quote(for: close, in: day) == nil)
    }

    @Test func theServersEveningTextShowsWhenTheWellDoesNotHaveIt() {
        let close = LedgerClose(id: UUID(), capturedAt: at, eveningEnergy: 5, dayRating: 4, journalText: "Fáradt, de elégedett.")
        let day = DayLedger(date: "2026-12-17", close: close)
        #expect(PNaploEvening.quote(for: close, in: day) == .text("Fáradt, de elégedett."))
    }

    @Test func aBlankEveningTextShowsNoEmptyQuote() {
        let close = LedgerClose(id: UUID(), capturedAt: at, eveningEnergy: 5, dayRating: 4, journalText: "   ")
        let day = DayLedger(date: "2026-12-17", close: close)
        #expect(PNaploEvening.quote(for: close, in: day) == nil)
    }

    @Test func aRecordingWaitingForItsTranscriptStillSaysSo() {
        let line = LedgerJournal(id: UUID(), capturedAt: at, text: nil)
        let close = LedgerClose(id: UUID(), capturedAt: at, eveningEnergy: 5, dayRating: 4, journalId: line.id)
        let day = DayLedger(date: "2026-12-17", close: close, journal: [line])
        #expect(PNaploEvening.quote(for: close, in: day) == .waitingForTranscript)
    }
}
