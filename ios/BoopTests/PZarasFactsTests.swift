import Foundation
import Testing
import BoopCore
@testable import Boop

/// Átépítés 19: what the one-page closing says in the new look.
@MainActor
struct PZarasFactsTests {
    let totals = [WorkoutTotal(value: 14, label: "szett"), WorkoutTotal(value: 141, label: "ismétlés"),
                  WorkoutTotal(value: 4512, label: "kg megmozgatva")]
    let start = Date(timeIntervalSince1970: 1_790_000_000)

    func block(energy: MovementBlock.Energy? = nil, active: Int? = nil) -> MovementBlock {
        var b = MovementBlock(id: "gym:x", kind: .gym, title: nil, startAt: start, endAt: start.addingTimeInterval(3720),
                              minutes: 62, energy: energy, stars: 4.5, verdict: nil, volumeKg: 4512, exercises: [])
        b.activeSeconds = active
        return b
    }

    /// The owner's order: reps, then the moved weight. The sentence has the sets already.
    @Test func repsAndWeightComeFirst() {
        let c = PZarasFacts.numbers(totals: totals, sentenceSaysSets: true, block: block())
        #expect(c.map(\.label) == ["ismétlés", "megmozgatott súly"])
        #expect(c[1].value == ceremonyNumber(4512) + " kg")
        #expect(c[1].count == 4512)
    }

    /// The kcal lands later: the card stays even, filled with the whole time, and what was there does not move.
    @Test func anOddCardIsFilledWithTheWholeTime() {
        let c = PZarasFacts.numbers(totals: totals, sentenceSaysSets: true, block: block(energy: .init(kcal: 380, source: .estimate)))
        #expect(c.map(\.label) == ["ismétlés", "megmozgatott súly", "becslés", "teljes idő"])
        #expect(c[2].value == "kb. 380 kcal")
        let full = PZarasFacts.numbers(totals: totals, sentenceSaysSets: true,
                                       block: block(energy: .init(kcal: 380, source: .watch), active: 3000))
        #expect(full.map(\.label) == ["ismétlés", "megmozgatott súly", "az órád mérte", "aktív idő"])
    }

    /// Every exercise skipped: no planned sets, so the sentence does not name them and the set count stays.
    @Test func withoutPlannedSetsTheSetCellStays() {
        let c = PZarasFacts.numbers(totals: totals, sentenceSaysSets: false, block: block())
        #expect(c.map(\.label) == ["szett", "ismétlés", "megmozgatott súly", "teljes idő"])
    }

    @Test func comparisonSpeaksInWordsNotSigns() {
        let c = PZarasFacts.comparison(.init(date: "2026-12-01", volumePct: 6, repsDelta: -4, minutesDelta: -8))
        #expect(c.map(\.value) == ["6%", "4", "8 perc"])
        #expect(c.map(\.label) == ["több súly", "kevesebb ismétlés", "rövidebb"])
        #expect(c.map(\.tone) == [.better, .worse, .better])
        let same = PZarasFacts.comparison(.init(date: "2026-12-01", volumePct: nil, repsDelta: 0, minutesDelta: 0))
        #expect(same.map(\.value) == ["Ugyanannyi", "Ugyanannyi"])
        #expect(same.map(\.tone) == [.plain, .plain])
    }

    /// The server's records stand in only where the phone has none of its own.
    @Test func serverRecordsOnlyFillAGap() {
        var b = block()
        b.records = [.init(exerciseName: "Evezés", type: "REPS_AT_WEIGHT", value: 12, unit: "REPS")]
        let own = [WorkoutRecord(name: "Guggolás", value: "100 kg × 5", before: nil)]
        #expect(PZarasFacts.records(own, block: b) == own)
        #expect(PZarasFacts.records([], block: b) == [WorkoutRecord(name: "Evezés", value: "12 ismétlés", before: nil)])
    }
}
