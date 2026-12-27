import Testing
import BoopDesign
@testable import Boop

/// The doors the app's pictures come through: a clay icon for a symbol, and the character for the profile's sex.
struct PCPictureTests {
    @Test func aSymbolHasItsClayIconAndAControlNever() {
        #expect(PCIconSet.name("drop.fill") == "pc-ico-drop")
        #expect(PCIconSet.name("chevron.right") == nil)
    }

    @Test func theCharacterFollowsTheProfile() {
        #expect(PCFigure.name("merleg", sex: "M") == "pc-fig-merleg-m")
        #expect(PCFigure.name("merleg", sex: "F") == "pc-fig-merleg-f")
    }
}
