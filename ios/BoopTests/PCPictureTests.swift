import Testing
import UIKit
import BoopCore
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

    /// Atlas speaks on the Ma card in every part of the day, so each part's picture glows. The midday one (the coffee)
    /// had no glow still, and from 12:30 to the evening message that is the picture on the phone („telefonon még mindig
    /// nem látom a ragyogsát csak a pislogást”, mezo-r36n9.645).
    @Test(arguments: DayMessage.Part.allCases)
    func everyPartOfTheDayGlowsOnMa(part: DayMessage.Part) {
        #expect(UIImage(named: "pc-fig-\(part.scene)-ragyog") != nil, "\(part.scene)")
    }

    /// The glow has to be seen on a cream chest: a whitish halo was invisible („a ragyogást egyáltalán nem látom”,
    /// mezo-r36n9.630), so most of what a glow still shows is in the ring's own colours.
    @Test(arguments: ["pc-fig-reggel", "pc-fig-kave", "pc-fig-piheno", "pc-fig-siker", "pc-ind-beszel", "pc-ind-emlek"])
    func aGlowStillIsColoured(name: String) throws {
        let cg = try #require(UIImage(named: "\(name)-ragyog")?.cgImage)
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try #require(CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                         space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var seen = 0, coloured = 0
        for i in stride(from: 0, to: px.count, by: 4) where px[i + 3] > 25 {
            let a = Double(px[i + 3]), r = Double(px[i]) / a, g = Double(px[i + 1]) / a, b = Double(px[i + 2]) / a
            let hi = max(r, g, b), lo = min(r, g, b)
            seen += 1
            if hi > 0, (hi - lo) / hi > 0.3 { coloured += 1 }
        }
        #expect(seen > 2_000, "\(name): the glow is too small to see")
        #expect(Double(coloured) > 0.6 * Double(seen), "\(name): \(coloured) of \(seen) visible points are coloured")
    }
}
