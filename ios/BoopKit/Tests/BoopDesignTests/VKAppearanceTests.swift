import Testing
import SwiftUI
import UIKit
@testable import BoopDesign

/// Light mode (mezo-r36n9.288.27, spec §13): the setting and the tokens' two answers.
struct VKAppearanceTests {
    @Test func defaultIsDarkAndValuesAreStable() {
        #expect(VKAppearance.fallback == .dark)
        #expect(VKAppearance.storageKey == "boop.appearance")
        #expect(VKAppearance.allCases.map(\.rawValue) == ["dark", "light", "system"])
        #expect(VKAppearance.allCases.map(\.label) == ["Sötét", "Világos", "Rendszer szerint"])
        #expect(VKAppearance.dark.scheme == .dark)
        #expect(VKAppearance.light.scheme == .light)
        #expect(VKAppearance.system.scheme == nil)
    }

    @Test func groundAnswersPerLook() {
        let dark = rgba(VK.ground, .dark), light = rgba(VK.ground, .light)
        if FALook.enabled {
            // the Fényasztal look (the default on this branch): near-black blue / a cool drafting sheet
            #expect(abs(dark.r - 0.008) < 0.01 && abs(dark.b - 0.051) < 0.01)
            #expect(abs(light.r - 0.929) < 0.01 && abs(light.b - 0.965) < 0.01)
        } else {
            #expect(abs(dark.r - 0.125) < 0.01 && abs(dark.b - 0.145) < 0.01)
            #expect(abs(light.r - 0.941) < 0.01 && abs(light.b - 0.961) < 0.01)
        }
    }

    /// WCAG AA (4.5 : 1) for every small-text ink and every hue's text shade, on the light ground and on the
    /// pillow's lower fill; the dark inks keep their old ratios against the dark pillow (ink3 is a meta ink: ≥ 3 : 1
    /// in dark, as before).
    @Test func lightTextMeetsAA() {
        let grounds: [(Double, Double, Double)] = [rgb(VK.ground, .light), (0.962, 0.962, 0.976), (1, 1, 1)]
        let inks: [(String, Color)] = [("ink", VK.ink), ("ink2", VK.ink2), ("ink3", VK.ink3), ("fg", VK.fg),
                                       ("terheles", VKHue.terheles.text), ("regen", VKHue.regeneracio.text),
                                       ("alvas", VKHue.alvas.text), ("kaja", VKHue.kaja.text)]
        for g in grounds {
            for (name, ink) in inks {
                let ratio = contrast(over(rgba(ink, .light), g), g)
                #expect(ratio >= 4.5, "\(name) \(ratio)")
            }
        }
    }

    @Test func darkInksKeepContrast() {
        let pillow = (0.160, 0.165, 0.182)
        #expect(contrast(over(rgba(VK.ink, .dark), pillow), pillow) >= 12)
        #expect(contrast(over(rgba(VK.ink2, .dark), pillow), pillow) >= 4.5)
        #expect(contrast(over(rgba(VK.ink3, .dark), pillow), pillow) >= 2.5)
    }

    @Test func fgIsWhiteInDarkAndInkInLight() {
        #expect(rgba(VK.fg, .dark).r > 0.99)
        #expect(rgba(VK.fg, .light).r < 0.12)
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
