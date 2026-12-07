import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Napló tab's check-in card and day line (`mezo-r36n9.288.5`).
struct NaploPageTests {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }
    private func at(_ h: Int, _ m: Int) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: h, minute: m))! }
    private func checkIn(_ h: Int, _ m: Int, _ values: [String: Int]) -> LedgerCheckIn {
        LedgerCheckIn(id: UUID(), slot: "\(h):\(m)", capturedAt: at(h, m), values: values)
    }

    @Test func noCheckInMeansNoCard() {
        #expect(NaploCheckinSummary([]) == nil)
        #expect(NaploCheckinSummary([checkIn(9, 0, ["craving": 3])]) == nil)
    }

    @Test func eachItemTakesItsNewestAnswer() throws {
        let s = try #require(NaploCheckinSummary([
            checkIn(8, 0, ["energy": 6, "mood": 7, "stress": 3, "body": 6, "mental": 5]),
            checkIn(14, 10, ["energy": 4, "stress": 8]),
        ]))
        #expect(s.time == at(14, 10))
        #expect(s.count == 2)
        #expect(s.items.map(\.value) == [4, 7, 8, 6, 5])
        #expect(s.items.first { $0.id == "stress" }?.higherIsWorse == true)
    }

    @Test func dayLineSaysWhatIsThere() {
        #expect(naploDaySoFar(DayLedger(date: "2026-12-07"), calendar: cal) == "Még nincs mai bejegyzés")
        let day = DayLedger(date: "2026-12-07", checkIns: [checkIn(8, 0, ["energy": 6]), checkIn(14, 10, ["energy": 5])],
                            journal: [LedgerJournal(id: UUID(), capturedAt: at(15, 0), text: "Séta"),
                                      LedgerJournal(id: UUID(), capturedAt: at(15, 5), text: "")])
        #expect(naploDaySoFar(day, calendar: cal) == "2 bejelentkezés · utolsó 14:10 · 1 napló-sor")
    }
}
