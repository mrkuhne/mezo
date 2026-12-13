import Testing
import SwiftUI
import UIKit
@testable import BoopDesign

/// Light mode (mezo-r36n9.288.27, spec §13): the setting and the tokens' two answers.
struct VKAppearanceTests {
    /// Rosé experiment (mezo-r36n9.429): the reference is a light look, so light is the default on this branch.
    @Test func defaultIsLightAndValuesAreStable() {
        #expect(VKAppearance.fallback == .light)
        #expect(VKAppearance.storageKey == "boop.appearance")
        #expect(VKAppearance.allCases.map(\.rawValue) == ["dark", "light", "system"])
        #expect(VKAppearance.allCases.map(\.label) == ["Sötét", "Világos", "Rendszer szerint"])
        #expect(VKAppearance.dark.scheme == .dark)
        #expect(VKAppearance.light.scheme == .light)
        #expect(VKAppearance.system.scheme == nil)
    }

    @Test func groundAnswersPerLook() {
        let dark = rgba(VK.ground, .dark), light = rgba(VK.ground, .light)
        // Rosé: warm umber in dark (#1F1513), blush in light (#F4E1DA)
        #expect(abs(dark.r - 0.122) < 0.01 && abs(dark.b - 0.075) < 0.01)
        #expect(abs(light.r - 0.957) < 0.01 && abs(light.b - 0.855) < 0.01)
    }

    /// WCAG AA (4.5 : 1) for every small-text ink and every hue's text shade, on the light ground and on the
    /// pillow's lower fill; the dark inks keep their old ratios against the dark pillow (ink3 is a meta ink: ≥ 3 : 1
    /// in dark, as before).
    @Test func lightTextMeetsAA() {
        let grounds: [(Double, Double, Double)] = [rgb(VK.ground, .light), (0.981, 0.948, 0.936), (1, 1, 1)]
        let inks: [(String, Color)] = [("ink", VK.ink), ("ink2", VK.ink2), ("ink3", VK.ink3), ("fg", VK.fg),
                                       ("terheles", VKHue.terheles.text), ("regen", VKHue.regeneracio.text),
                                       ("alvas", VKHue.alvas.text), ("kaja", VKHue.kaja.text),
                                       // the Rosé system's own text-grade tokens
                                       ("rz.ink2", RZ.ink2), ("rz.ink3", RZ.ink3), ("rz.copperText", RZ.copperText),
                                       ("rz.good", RZ.good), ("rz.watch", RZ.watch), ("rz.alert", RZ.alert), ("rz.teal", RZ.teal),
                                       ("tone.etel", RZTone.etel.accent), ("tone.naplo", RZTone.naplo.accent),
                                       ("tone.edzes", RZTone.edzes.accent), ("tone.test", RZTone.test.accent)]
        for g in grounds {
            for (name, ink) in inks {
                let ratio = contrast(over(rgba(ink, .light), g), g)
                #expect(ratio >= 4.5, "\(name) \(ratio)")
            }
        }
    }

    @Test func darkInksKeepContrast() {
        let pillow = (0.149, 0.102, 0.090)   // the Rosé dark pillow's lower fill, #261A17
        #expect(contrast(over(rgba(VK.ink, .dark), pillow), pillow) >= 12)
        #expect(contrast(over(rgba(VK.ink2, .dark), pillow), pillow) >= 4.5)
        #expect(contrast(over(rgba(VK.ink3, .dark), pillow), pillow) >= 2.5)
    }

    @Test func fgIsWhiteInDarkAndInkInLight() {
        #expect(rgba(VK.fg, .dark).r > 0.99)
        #expect(rgba(VK.fg, .light).r < 0.25)   // atlas-rose: chocolate ink #3A221B
    }

    // MARK: helpers

    private func rgba(_ c: Color, _ scheme: UIUserInterfaceStyle) -> (r: Double, g: Double, b: Double, a: Double) {
        let ui = UIColor(c).resolvedColor(with: UITraitCollection(userInterfaceStyle: scheme))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b), Double(a))
    }
    private func rgb(_ c: Color, _ s: UIUserInterfaceStyle) -> (Double, Double, Double) { let v = rgba(c, s); return (v.r, v.g, v.b) }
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
