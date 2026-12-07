import XCTest
@testable import BoopDesign

final class VKDialRingTests: XCTestCase {
    func testLitTicksFollowValueShare() {
        XCTAssertEqual(vkDialLitTicks(value: 76, max: 100, ticks: 64), 49)
        XCTAssertEqual(vkDialLitTicks(value: nil, max: 100, ticks: 64), 0)
        XCTAssertEqual(vkDialLitTicks(value: 150, max: 100, ticks: 64), 64)
        XCTAssertEqual(vkDialLitTicks(value: 0, max: 100, ticks: 64), 0)
        XCTAssertEqual(vkDialLitTicks(value: 50, max: 0, ticks: 64), 0)
    }

    func testBandMapsOntoTickRange() {
        XCTAssertEqual(vkDialTickRange(band: 40...60, max: 100, ticks: 64), 25...38)
        XCTAssertEqual(vkDialTickRange(band: -5...200, max: 100, ticks: 64), 0...63)
    }
}
