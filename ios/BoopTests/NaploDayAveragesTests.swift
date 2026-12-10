import Foundation
import Testing
import BoopCore
@testable import Boop

struct NaploDayAveragesTests {
    private func c(_ slot: String, _ minute: Int, _ v: [String: Int]) -> LedgerCheckIn {
        LedgerCheckIn(id: UUID(), slot: slot, capturedAt: Date(timeIntervalSince1970: 1_800_000_000 + Double(minute) * 60), values: v)
    }

    @Test func dayAverageAndMomentsBySlot() {
        let a = NaploDayAverages.build(day: [c("06:30", 0, ["energy": 6]), c("10:00", 300, ["energy": 7])], previous: [])
        #expect(a.map(\.id) == ["energy"])
        #expect(a[0].moments == [6, 7, nil, nil])
        #expect(a[0].day == 6.5)
        #expect(a[0].week == nil)
        #expect(a[0].versusWeek == nil)
    }

    @Test func newestAnswerInASlotWins() {
        let a = NaploDayAverages.build(day: [c("06:30", 0, ["mood": 4]), c("06:30", 20, ["mood": 8])], previous: [])
        #expect(a[0].moments == [8, nil, nil, nil])
    }

    @Test func weekComparisonRespectsDirection() {
        let prev = [[c("06:30", 0, ["energy": 5, "stress": 3])], [c("06:30", 0, ["energy": 6, "stress": 5])]]
        let a = NaploDayAverages.build(day: [c("06:30", 0, ["energy": 7, "stress": 6])], previous: prev)
        let energy = a.first { $0.id == "energy" }!, stress = a.first { $0.id == "stress" }!
        #expect(energy.versusWeek?.good == true)
        #expect(energy.versusWeek?.text == "magasabb a heti 5,5\u{2011}es átlagodnál")
        #expect(stress.versusWeek?.good == false)
    }

    @Test func closeToTheWeekSaysSo() {
        let a = NaploDayAverages.build(day: [c("06:30", 0, ["energy": 6])], previous: [[c("06:30", 0, ["energy": 6])]])
        #expect(a[0].versusWeek?.text == "mint a heti 6,0\u{2011}es átlagod")
    }
}
