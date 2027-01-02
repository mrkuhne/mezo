import Testing
import UIKit
import BoopDesign
@testable import Boop

/// The doors the app's pictures come through: a clay icon for a symbol, and Atlas for a scene.
struct PCPictureTests {
    @Test func aSymbolHasItsClayIconAndAControlNever() {
        #expect(PCIconSet.name("drop.fill") == "pc-ico-drop")
        #expect(PCIconSet.name("chevron.right") == nil)
    }

    /// One picture per scene, the same for everyone (mezo-r36n9.611).
    @Test func theCharacterIsAtlasForEveryone() {
        #expect(PCFigure.name("merleg") == "pc-fig-merleg")
        #expect(PCFigure.name("nincs-ilyen-jelenet") == nil)
    }

    /// The blink and the glow are drawn over the picture, so each extra still must have its picture's exact size.
    @Test(arguments: ["pc-fig-reggel", "pc-fig-iras", "pc-fig-piheno", "pc-fig-udvozles", "pc-fig-siker", "pc-fig-ci-energy-2",
                      "pc-ind-hajnal", "pc-ind-beszel"])
    func aMotionStillLiesExactlyOverItsPicture(name: String) throws {
        let base = try #require(UIImage(named: name))
        for kind in ["pislog", "ragyog"] {
            guard let still = UIImage(named: "\(name)-\(kind)") else { continue }
            #expect(still.size == base.size, "\(name)-\(kind)")
        }
    }

    /// Every scene that speaks to the user glows, and every scene with open eyes blinks.
    @Test func theMainScenesHaveBothMotions() {
        for scene in ["reggel", "este", "etel", "iras", "test", "piheno", "beszelget"] {
            #expect(UIImage(named: "pc-fig-\(scene)-pislog") != nil, "\(scene) blink")
            #expect(UIImage(named: "pc-fig-\(scene)-ragyog") != nil, "\(scene) glow")
        }
    }
}
