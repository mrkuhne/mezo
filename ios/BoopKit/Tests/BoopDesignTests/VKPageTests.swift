import Foundation
import Testing
@testable import BoopDesign

/// The shared loading look and button (mezo-r36n9.405).
struct VKPageTests {
    @Test func theLightCrossesTheWholeCardAndStartsAgain() {
        #expect(abs(VKShimmerPhase.center(at: 0) - -0.4) < 0.0001)
        #expect(abs(VKShimmerPhase.center(at: 0.95) - 0.5) < 0.0001)
        #expect(abs(VKShimmerPhase.center(at: 1.9) - -0.4) < 0.0001)
        #expect(VKShimmerPhase.center(at: 1.89) > 1.35)
    }

    @Test func aBoneIsRoundWhenSmallAndABlockWhenLarge() {
        #expect(VKBone(26, height: 26).radius == 13)
        #expect(VKBone(height: 34).radius == 17)
        #expect(VKBone(height: 46).radius == 12)
        #expect(VKBone(168, height: 168, radius: 84).radius == 84)
    }

    @Test func primaryAndSecondaryKeepTheOldInitialiser() {
        #expect(VKButton("Mentés") {}.style == .primary)
        #expect(VKButton("Mégse", primary: false) {}.style == .secondary)
        #expect(VKButton("Lezárás", style: .destructive) {}.style == .destructive)
    }
}
