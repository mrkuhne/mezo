import XCTest
import BoopCore
@testable import Boop

final class ZMSulyLastDaysTests: XCTestCase {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }

    func testSevenDaysOldestFirstWithLastWeighInPerDay() {
        let logs = [SulyLog(id: "a", date: "2026-12-10", kg: 85.0), SulyLog(id: "b", date: "2026-12-16", kg: 84.6),
                    SulyLog(id: "c", date: "2026-12-16", kg: 84.5), SulyLog(id: "d", date: "2026-12-01", kg: 90)]
        let days = zmSulyLastDays(logs, today: "2026-12-16", calendar: cal)
        XCTAssertEqual(days.map(\.day), ["2026-12-10", "2026-12-11", "2026-12-12", "2026-12-13", "2026-12-14", "2026-12-15", "2026-12-16"])
        XCTAssertEqual(days.first?.kg, 85.0)
        XCTAssertEqual(days.last?.kg, 84.5)
        XCTAssertNil(days[3].kg)
    }

    func testCrossesMonthAndUnreadableToday() {
        let days = zmSulyLastDays([], today: "2027-01-02", calendar: cal)
        XCTAssertEqual(days.first?.day, "2026-12-27")
        XCTAssertTrue(zmSulyLastDays([], today: "nope", calendar: cal).isEmpty)
    }
}
