import Testing
@testable import BoopDesign

/// The relief of cards and icon seats: half of the first one, by the owner's choice (2026-12-23, „Legyen 50%").
struct PCReliefTests {
    @Test func theChosenStrengthIsHalf() {
        #expect(PCRelief.chosen == 0.5)
        #expect(PCRelief.k == PCRelief.chosen)   // the test run passes no `-pcRelief`
    }

    @Test func aQuieterReliefSitsCloserButNeverFlat() {
        #expect(PCRelief.reach(1) == 1)          // the first relief, unchanged
        #expect(PCRelief.reach(0.5) == 0.75)
        #expect(PCRelief.reach(0.01) > 0.5)      // the shade keeps a distance, so a raised piece still reads as raised
    }
}
