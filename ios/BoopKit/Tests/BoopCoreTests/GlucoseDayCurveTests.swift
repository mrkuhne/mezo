import XCTest
@testable import BoopCore

final class GlucoseDayCurveTests: XCTestCase {
    func testZeroBeforeFirstMealAndPeakAfterSeventyMinutesOfAnHour() {
        let pts = glucoseDayCurve(meals: [(at: 8, band: .high)], from: 6, to: 12, step: 0.1)
        XCTAssertEqual(pts[0]!, 0, accuracy: 0.0001)       // 06:00
        XCTAssertEqual(pts[19]!, 0, accuracy: 0.0001)      // 07:54
        XCTAssertEqual(pts[27]!, 0.95, accuracy: 0.001)    // 08:42 = +0.7 h
        XCTAssertLessThan(pts[50]!, 0.2)                    // 11:00, well down
    }

    func testOverlappingMealsSumAndCap() {
        let pts = glucoseDayCurve(meals: [(at: 12, band: .mid), (at: 12, band: .mid)], from: 11, to: 14, step: 0.1)
        XCTAssertEqual(pts[17]!, 1.1, accuracy: 0.0001)     // 12:42, 0.55 + 0.55 capped
    }

    func testUnknownBandLeavesAGap() {
        let pts = glucoseDayCurve(meals: [(at: 9, band: nil)], from: 8, to: 11, step: 0.5)
        XCTAssertNotNil(pts[0])          // 08:00
        XCTAssertNil(pts[2])             // 09:00
        XCTAssertNotNil(pts[5])          // 10:30
    }
}
