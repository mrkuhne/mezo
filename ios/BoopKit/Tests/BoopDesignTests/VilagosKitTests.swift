import Testing
@testable import BoopDesign

/// The Világos kit's pure helpers (`mezo-r36n9.288.3`).
struct VilagosKitTests {

    @Test func ticksLightTheShare() {
        #expect(vkTicksOn(count: 44, fraction: 0.709) == 31)
        #expect(vkTicksOn(count: 44, fraction: 2) == 44)
        #expect(vkTicksOn(count: 40, fraction: 0) == 0)
    }

    @Test func tabsInOrder() {
        #expect(VKTab.allCases.map(\.title) == ["Ma", "Napló", "Edzés", "Test"])
    }
}
