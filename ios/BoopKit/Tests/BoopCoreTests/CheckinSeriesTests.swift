import Foundation
import Testing
@testable import BoopCore

struct CheckinSeriesTests {
    private let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }()

    private func at(_ day: Int, _ h: Int, _ m: Int = 0) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 11, day: day, hour: h, minute: m))!
    }

    private func c(_ slot: String, _ day: Int, _ h: Int, _ v: [String: Int]) -> LedgerCheckIn {
        LedgerCheckIn(id: UUID(), slot: slot, capturedAt: at(day, h), values: v)
    }

    @Test func seriesNoHistoryHasNoWeekLine() {
        let s = CheckinSeries.build(key: "energy", today: [c("06:30", 12, 8, ["energy": 6])], week: [:], calendar: cal)
        #expect(s.weekAverage == nil && s.trend == "ma ez az első" && s.latest == 6)
        #expect(s.todayPoints == [.init(minute: 480, value: 6)])
    }

    @Test func twoCheckInsSameSlotTwoPoints() {
        let today = [c("10:00", 12, 13, ["energy": 4]), c("10:00", 12, 11, ["energy": 6])]
        let s = CheckinSeries.build(key: "energy", today: today, week: [:], calendar: cal)
        #expect(s.todayPoints.map(\.value) == [6, 4])
    }

    @Test func weekAverageNeedsThreeDays() {
        let two = ["2026-11-10": [c("10:00", 10, 11, ["stress": 4])], "2026-11-11": [c("10:00", 11, 11, ["stress": 6])]]
        #expect(CheckinSeries.weekAverage("stress", week: two) == nil)
        var three = two
        three["2026-11-09"] = [c("10:00", 9, 11, ["stress": 5])]
        #expect(CheckinSeries.weekAverage("stress", week: three) == 5)
        let s = CheckinSeries.build(key: "stress", today: [c("10:00", 12, 11, ["stress": 8])], week: three, calendar: cal)
        #expect(s.trend == "a heti átlagod felett")
    }

    @Test func pagerOpensOnEnergy() {
        #expect(CheckinSeries.pagerOrder.count == 8 && CheckinSeries.pagerOrder.contains(CheckinSeries.start))
    }
}
