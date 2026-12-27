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

}

/// The Napló's week strip (`mezo-r36n9.288.9`): the week of the chosen day, marks, and moving by weeks.
struct NaploWeekTests {
    @Test func weekOfTheChosenDayWithMarksAndNoFuture() {
        let days = NaploWeek.days(today: "2026-12-09", selected: "2026-12-08") { $0 == "2026-12-07" || $0 == "2026-12-11" }
        #expect(days.map(\.id) == ["2026-12-07", "2026-12-08", "2026-12-09", "2026-12-10", "2026-12-11", "2026-12-12", "2026-12-13"])
        #expect(days.map(\.letter) == ["H", "K", "Sze", "Cs", "P", "Szo", "V"])
        #expect(days.filter(\.isSelected).map(\.id) == ["2026-12-08"])
        #expect(days.filter(\.isToday).map(\.id) == ["2026-12-09"])
        #expect(days.filter(\.isFuture).count == 4)
        #expect(days.filter(\.hasEntry).map(\.id) == ["2026-12-07"])   // a future day never shows an entry
    }

    @Test func weeksMoveByTheSameWeekdayAndStopAtToday() {
        #expect(NaploWeek.shift("2026-12-07", weeks: -1, today: "2026-12-07") == "2026-11-30")
        #expect(NaploWeek.shift("2026-11-30", weeks: -1, today: "2026-12-07") == "2026-11-23")
        #expect(NaploWeek.shift("2026-12-03", weeks: 1, today: "2026-12-07") == "2026-12-07")
        #expect(NaploWeek.shift("2026-11-26", weeks: 1, today: "2026-12-07") == "2026-12-03")
    }

    @Test func markWritesOnlyInsideTheServersWindow() {
        #expect(NaploPage.markWritable("2026-12-07", today: "2026-12-07"))
        #expect(NaploPage.markWritable("2026-11-30", today: "2026-12-07"))
        #expect(!NaploPage.markWritable("2026-11-29", today: "2026-12-07"))
        #expect(!NaploPage.markWritable("2026-12-08", today: "2026-12-07"))
    }
}
