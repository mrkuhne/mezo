import Testing
@testable import BoopDesign

/// The chest ring's glow, as the owner settled it (mezo-r36n9.641): „egy kicsit túl erős … 25%-al vegyük vissza. és
/// túl sokáig marad úgy és lassan jön fel”.
@Suite struct PCGlowTests {
    @Test func theGlowIsAQuarterDimmerThanTheStill() {
        #expect(PCGlow.peak == 0.75)
    }

    @Test func itComesUpQuicklyAndDoesNotLinger() {
        #expect(PCGlow.rise <= 0.5)
        #expect(PCGlow.lit >= PCGlow.rise, "the fade must not start before the ring is fully lit")
        #expect(PCGlow.lit - PCGlow.rise <= 0.4, "held at full only for a moment")
        #expect(PCGlow.lit + PCGlow.fade <= 2.0, "the whole pass")
    }
}
