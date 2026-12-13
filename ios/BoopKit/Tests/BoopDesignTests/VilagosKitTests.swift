import Testing
@testable import BoopDesign

/// The Világos kit's pure helpers (`mezo-r36n9.288.3`).
struct VilagosKitTests {
    @Test func dotsFillTheShare() {
        #expect(vkDotsOn(cols: 9, rows: 2, fraction: 0.5) == 9)
        #expect(vkDotsOn(cols: 7, rows: 3, fraction: 1.4) == 21)
        #expect(vkDotsOn(cols: 7, rows: 3, fraction: -0.2) == 0)
    }

    @Test func bandTrimClampsToOneTurn() {
        #expect(vkBandTrim(20...40) == 0.2...0.4)
        #expect(vkBandTrim(20...140) == 0.2...1.0)
        #expect(vkBandTrim(0...20) == 0.0...0.2)
    }

    @Test func ticksLightTheShare() {
        #expect(vkTicksOn(count: 44, fraction: 0.709) == 31)
        #expect(vkTicksOn(count: 44, fraction: 2) == 44)
        #expect(vkTicksOn(count: 40, fraction: 0) == 0)
    }

    @Test func tabsInOrder() {
        #expect(VKTab.allCases.map(\.title) == ["Ma", "Étel", "Napló", "Edzés", "Test"])
    }
}
