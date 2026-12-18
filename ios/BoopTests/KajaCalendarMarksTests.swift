import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Étel calendar's marks in Porcelán (mezo-r36n9.421.5): scored days, and the week reads a month needs.
struct KajaCalendarMarksTests {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Budapest")!
        return c
    }

    private func week(_ days: [(String, Int?, Bool)]) throws -> [KajaDay.WeekDay] {
        let json = "[" + days.map { d in
            "{\"date\":\"\(d.0)\",\"score\":\(d.1.map(String.init) ?? "null"),\"locked\":\(d.2)}"
        }.joined(separator: ",") + "]"
        return try JSONDecoder().decode([KajaDay.WeekDay].self, from: Data(json.utf8))
    }

    @Test func onlyDaysWithAScoreAreMarked() throws {
        let a = try week([("2026-12-14", 72, false), ("2026-12-15", nil, true), ("2026-12-16", nil, false)])
        let b = try week([("2026-12-07", 40, false), ("2026-12-08", 0, false)])
        #expect(KajaCalendarMarks.scored([a, b]) == ["2026-12-14", "2026-12-07", "2026-12-08"])
        #expect(KajaCalendarMarks.scored([]).isEmpty)
    }

    @Test func aPastMonthNeedsOneReadPerWeekFromItsFirstMonday() {
        // November 2026: the 1st is a Sunday, so its week starts on Monday 26 October; the 30th is a Monday
        let reads = KajaCalendarMarks.weekReads(selected: "2026-11-12", today: "2026-12-18", calendar: cal)
        #expect(reads == ["2026-10-26", "2026-11-02", "2026-11-09", "2026-11-16", "2026-11-23", "2026-11-30"])
    }

    @Test func theCurrentMonthStopsAtTodaysWeek() {
        // December 2026: the 1st is a Tuesday; today is Friday the 18th, so no week after it
        let reads = KajaCalendarMarks.weekReads(selected: "2026-12-18", today: "2026-12-18", calendar: cal)
        #expect(reads == ["2026-11-30", "2026-12-07", "2026-12-14"])
    }

    @Test func aBrokenDayReadsNothing() {
        #expect(KajaCalendarMarks.weekReads(selected: "nap", today: "2026-12-18", calendar: cal).isEmpty)
    }
}
