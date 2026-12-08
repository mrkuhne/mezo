import Testing
@testable import BoopDesign

/// The scale's faint neighbours and its snapping (owner 2026-12-08, `mezo-r36n9.288.17`).
struct VKScaleTests {
    @Test func twoNeighboursEachSide() {
        #expect(VKScale.neighbours(of: 12.5, step: 0.5, range: 0...300, count: 2) == [11.5, 12, 13, 13.5])
    }

    @Test func neighboursOutsideTheRangeAreBlank() {
        #expect(VKScale.neighbours(of: 0, step: 0.5, range: 0...300, count: 2) == [nil, nil, 0.5, 1])
        #expect(VKScale.neighbours(of: 60, step: 1, range: 1...60, count: 1) == [59, nil])
    }

    @Test func snapsToTheStepAndTheRange() {
        #expect(VKScale.snap(12.74, step: 0.5, range: 0...300) == 12.5)
        #expect(VKScale.snap(-3, step: 1, range: 1...60) == 1)
        #expect(VKScale.snap(0.1 + 0.2, step: 0.5, range: 0...300) == 0.5)
    }
}
