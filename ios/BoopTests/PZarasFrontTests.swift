import Testing
@testable import Boop

/// Átépítés 19: what the closing's first step shows in the new look. Variant B says each fact once; A is today's page.
@MainActor
struct PZarasFrontTests {
    let totals = [WorkoutTotal(value: 14, label: "szett"), WorkoutTotal(value: 141, label: "ismétlés"),
                  WorkoutTotal(value: 4512, label: "kg megmozgatva")]

    @Test func todayKeepsEverything() {
        let f = PZarasFront(totals: totals, subtitle: "14 szett a 16-ból, és 2 új rekord.", records: 2, stars: 4.5,
                            planned: 16, today: true)
        #expect(f.totals == totals)
        #expect(f.recordCountInHead)
        #expect(f.ring)
    }

    @Test func sentenceCountsTheSetsAndRecordsOnce() {
        let f = PZarasFront(totals: totals, subtitle: "14 szett a 16-ból, és 2 új rekord.", records: 2, stars: 4.5,
                            planned: 16, today: false)
        #expect(f.totals.map(\.label) == ["ismétlés", "kg megmozgatva"])
        #expect(!f.recordCountInHead)
        #expect(!f.ring)
    }

    /// Every exercise skipped: no planned sets, so the sentence names only the records and the set count stays.
    @Test func withoutPlannedSetsTheSetCellStays() {
        let f = PZarasFront(totals: totals, subtitle: "1 új rekord.", records: 1, stars: nil, planned: 0, today: false)
        #expect(f.totals == totals)
        #expect(!f.recordCountInHead)
    }

    /// No sentence at all: nothing is said elsewhere, nothing is dropped.
    @Test func noSentenceDropsNothing() {
        let f = PZarasFront(totals: totals, subtitle: nil, records: 0, stars: nil, planned: 0, today: false)
        #expect(f.totals == totals)
        #expect(f.recordCountInHead)
    }
}
