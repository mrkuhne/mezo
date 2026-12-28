import Testing
import SwiftUI
import UIKit
@testable import BoopDesign

/// The app is always dark (mezo-r36n9.548): the inks' contrast on the dark pillow.
struct VKAppearanceTests {
    @Test func darkInksKeepContrast() {
        let pillow = (0.160, 0.165, 0.182)
        #expect(contrast(over(rgba(VK.ink, .dark), pillow), pillow) >= 12)
        #expect(contrast(over(rgba(VK.ink2, .dark), pillow), pillow) >= 4.5)
        #expect(contrast(over(rgba(VK.ink3, .dark), pillow), pillow) >= 2.5)
    }

    @Test func fgIsWhite() {
        #expect(rgba(VK.fg, .dark).r > 0.99)
    }

    /// The widgets run outside the app and follow the phone's setting: a token must not turn light there.
    @Test func tokensStayDarkOnALightPhone() {
        for c in [PC.ground, PC.tile, PC.ink, PC.ink2, PC.action, PCHue.food.text, PCHue.food.tint, VK.ink] {
            #expect(rgba(c, .light) == rgba(c, .dark))
        }
        #expect(lum(over(rgba(PC.ground, .light), (0, 0, 0))) < 0.03)
    }

    // MARK: helpers

    private func rgba(_ c: Color, _ scheme: UIUserInterfaceStyle) -> (r: Double, g: Double, b: Double, a: Double) {
        let ui = UIColor(c).resolvedColor(with: UITraitCollection(userInterfaceStyle: scheme))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b), Double(a))
    }
    private func over(_ fg: (r: Double, g: Double, b: Double, a: Double), _ bg: (Double, Double, Double)) -> (Double, Double, Double) {
        (fg.r * fg.a + bg.0 * (1 - fg.a), fg.g * fg.a + bg.1 * (1 - fg.a), fg.b * fg.a + bg.2 * (1 - fg.a))
    }
    private func lum(_ c: (Double, Double, Double)) -> Double {
        func ch(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * ch(c.0) + 0.7152 * ch(c.1) + 0.0722 * ch(c.2)
    }
    private func contrast(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> Double {
        let l1 = lum(a), l2 = lum(b)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}
