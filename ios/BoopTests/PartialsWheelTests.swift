import Testing
import CoreGraphics
@testable import Boop

/// The half-rep wheel (owner 2026-12-08, `mezo-r36n9.288.17`): drag up for more, one step a row, never below zero.
struct PartialsWheelTests {
    @Test func dragUpCountsUp() {
        #expect(PartialsWheel.count(start: 3, dragHeight: -92, rowHeight: 46) == 5)
    }

    @Test func neverBelowZero() {
        #expect(PartialsWheel.count(start: 1, dragHeight: 200, rowHeight: 46) == 0)
    }
}
