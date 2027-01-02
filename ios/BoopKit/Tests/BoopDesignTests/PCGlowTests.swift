import Testing
@testable import BoopDesign

/// The chest ring's glow, as the owner settled it: a quarter dimmer (mezo-r36n9.641: „egy kicsit túl erős … 25%-al
/// vegyük vissza”), at the first, slow pace (mezo-r36n9.646: „legyen mégis az eredeti lassabb speed. ez így most picit
/// gyors”, after a pass of 0.4 s up and 1.7 s in all).
@Suite struct PCGlowTests {
    @Test func theGlowIsAQuarterDimmerThanTheStill() {
        #expect(PCGlow.peak == 0.75)
    }

    @Test func itComesUpSlowlyAndLetsGoSlowly() {
        #expect(PCGlow.rise == 1.1)
        #expect(PCGlow.lit == 1.5, "the fade starts after the rise and a short hold")
        #expect(PCGlow.fade == 1.6)
    }
}
