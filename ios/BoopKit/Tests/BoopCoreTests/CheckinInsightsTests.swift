import Foundation
import Testing
@testable import BoopCore

struct CheckinInsightsTests {
    private func c(_ v: [String: Int]) -> LedgerCheckIn { LedgerCheckIn(id: UUID(), slot: "10:00", capturedAt: Date(), values: v) }

    @Test func mostMovedNeedsThreeDays() {
        let two = ["2026-11-10": [c(["stress": 7])], "2026-11-11": [c(["stress": 5])]]
        #expect(CheckinInsights.mostMoved(week: two) == nil)
        var three = two
        three["2026-11-09"] = [c(["stress": 8])]
        #expect(CheckinInsights.mostMoved(week: three)?.sentence == "A feszültséged 3 napja csökken.")
    }

    private func pattern(_ title: String, hits: Int, minN: Int = 8, series: String = "checkin-energy",
                         status: String = "monitoring") -> PatternLite {
        PatternLite(id: UUID().uuidString, title: title, status: status, evidenceHits: hits, evidenceMisses: 0,
                    testPlan: .init(seriesA: "sleep-duration-h", seriesB: series, minN: minN))
    }

    @Test func learningPicksClosestToGate() {
        let card = CheckinInsights.learning(from: [pattern("Hat-e az ebéd a délutáni energiádra?", hits: 5),
                                                   pattern("Jobb-e a hangulatod edzésnapon?", hits: 2)])
        #expect(card == LearningCard(title: "Hat-e az ebéd a délutáni energiádra?", done: 5, needed: 8))
    }

    @Test func learningSkipsEnglishTitleAndReachedGate() {
        #expect(CheckinInsights.learning(from: [pattern("Does lunch affect energy?", hits: 5)]) == nil)
        #expect(CheckinInsights.learning(from: [pattern("Hat-e az alvás az energiádra?", hits: 8)]) == nil)
    }

    @Test func learningNoneWhenNoCheckinSeries() {
        #expect(CheckinInsights.learning(from: [pattern("Hat-e a séta az alvásodra?", hits: 3, series: "steps")]) == nil)
        #expect(CheckinInsights.learning(from: [pattern("Hat-e az ebéd?", hits: 3, status: "rejected")]) == nil)
    }

    private func proposal(_ day: String, _ status: String = "open") -> KapacitasProposal {
        KapacitasProposal(id: day, kind: "MOVE_SESSION_DAY", day: day, status: status, title: "Áttenném", move: "x",
                          effectLines: [], why: [], effects: [])
    }

    @Test func suggestionReadinessBeforeCapacity() {
        let r = ReadinessLite(suggest: true, state: "OFFER", reasons: [.init(item: "rested", value: 3)])
        #expect(CheckinInsights.suggestion(readiness: r, proposals: [proposal("2026-11-12")], today: "2026-11-12")
                == .lighten([.init(item: "rested", value: 3)]))
        let chosen = ReadinessLite(suggest: true, state: "KEPT", reasons: [])
        #expect(CheckinInsights.suggestion(readiness: chosen, proposals: [proposal("2026-11-12")], today: "2026-11-12")
                == .capacity(proposal("2026-11-12")))
    }

    @Test func suggestionNilWhenNothingOpen() {
        #expect(CheckinInsights.suggestion(readiness: nil, proposals: [proposal("2026-11-11"), proposal("2026-11-12", "accepted")],
                                           today: "2026-11-12") == nil)
    }
}
