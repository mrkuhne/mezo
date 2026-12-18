import Foundation
import Testing
@testable import BoopDesign

/// The Porcelán day picker's grid and its closed days (`mezo-r36n9.421.2`: the week strip left the main pages, a day is
/// chosen in the calendar).
@MainActor struct PCCalendarTests {
    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "hu_HU")
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    @Test func aMonthStartsUnderItsWeekdayMondayFirst() {
        // 2026-12-01 is a Tuesday: one empty cell, then 31 days
        let december = PCCalendarSheet.cells(of: PCCalendarSheet.firstDay(of: day(2026, 12, 18)))
        #expect(december.count == 32)
        #expect(december.first.map { $0 == nil } == true)
        #expect(december.dropFirst().allSatisfy { $0 != nil })
        #expect(december[1].map(PCCalendarSheet.ymd) == "2026-12-01")
        #expect(december.last.flatMap { $0 }.map(PCCalendarSheet.ymd) == "2026-12-31")
        // 2027-02-01 is a Monday: no empty cell, 28 days
        let february = PCCalendarSheet.cells(of: PCCalendarSheet.firstDay(of: day(2027, 2, 9)))
        #expect(february.count == 28)
        #expect(february.first.flatMap { $0 }.map(PCCalendarSheet.ymd) == "2027-02-01")
    }

    @Test func daysAfterTheLatestAreClosedAndTheLatestIsOpen() {
        let latest = day(2026, 12, 18)
        #expect(!PCCalendarSheet.closed(day(2026, 12, 17), latest: latest))
        #expect(!PCCalendarSheet.closed(day(2026, 12, 18), latest: latest))
        #expect(PCCalendarSheet.closed(day(2026, 12, 19), latest: latest))
    }

    @Test func withoutALatestDayTheFutureIsOpen() {
        #expect(!PCCalendarSheet.closed(day(2027, 6, 1), latest: nil))
    }
}
