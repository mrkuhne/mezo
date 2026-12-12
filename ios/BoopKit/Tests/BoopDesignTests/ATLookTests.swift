import Testing
import SwiftUI
import UIKit
@testable import BoopDesign

/// Living Atlas (mezo-r36n9.415): the look switch, the handover's canonical palette and its contrast floor.
/// These tests never write `VKLook.current` — it is one global, and the other suites read tokens in parallel.
struct ATLookTests {
    @Test func shippedLookStaysTheDefault() {
        #expect(VKLook.allCases == [.eredeti, .atlasz])
        #expect(VKLook.storageKey == "boop.look")
        #expect(VKLook.allCases.map(\.label) == ["Eredeti", "Living Atlas"])
        #expect(!VKLook.eredeti.atlas && VKLook.atlasz.atlas)
    }

    @Test func parseAcceptsTheLaunchArgumentAndOlderStoredNames() {
        for s in ["eredeti", "Eredeti", "original", "0"] { #expect(VKLook.parse(s) == .eredeti) }
        // `a`, `b`, `finomitott`, `elo` are what an earlier two-variant prototype stored: all mean Living Atlas now
        for s in ["atlasz", "atlas", "ATLAS", "living-atlas", "1", "a", "b", "finomitott", "elo"] {
            #expect(VKLook.parse(s) == .atlasz)
        }
        for s in ["", "napkelte", "2"] { #expect(VKLook.parse(s) == nil) }
    }

    /// The handover's tokens (§04), light and dark.
    @Test func canonicalPalette() {
        #expect(hex(AT.mineral) == 0xF2F4F2 && hex(AT.porcelain) == 0xFFFFFF && hex(AT.graphite) == 0x182425)
        #expect(hex(AT.ocean) == 0x24668B && hex(AT.forest) == 0x287B58 && hex(AT.petrol) == 0x154B50)
        #expect(hex(AT.seaGlass) == 0xA3D7C6 && hex(AT.glacier) == 0xB9D7E5 && hex(AT.sand) == 0xDED7C8)
        #expect(hex(AT.night) == 0x152024 && hex(AT.nightCard) == 0x203237 && hex(AT.nightRaised) == 0x294348)
        #expect(hex(AT.chalk) == 0xF2F4F2 && hex(AT.jade) == 0xA3D7C6 && hex(AT.sky) == 0x8BC9E8)
    }

    /// Handover §04: text 4.5 : 1, large text and meaningful graphics 3 : 1.
    @Test func inksMeetTheContrastFloor() {
        // light: on the mineral canvas and on a porcelain card
        for ground in [AT.mineral, AT.porcelain] {
            let g = rgb(ground, .light)
            #expect(contrast(over(rgba(AT.ink, .light), g), g) >= 4.5)
            #expect(contrast(over(rgba(AT.ink2, .light), g), g) >= 4.5)
            #expect(contrast(over(rgba(AT.ink3, .light), g), g) >= 4.5)
            #expect(contrast(over(rgba(AT.blue, .light), g), g) >= 4.5)
            #expect(contrast(over(rgba(AT.green, .light), g), g) >= 4.5)
            #expect(contrast(over(rgba(AT.sea, .light), g), g) >= 3.0)   // sleep's hue: dials and large figures only
        }
        // dark: on the canvas and on a card
        for ground in [AT.night, AT.nightCard] {
            let g = rgb(ground, .dark)
            #expect(contrast(over(rgba(AT.ink, .dark), g), g) >= 4.5)
            #expect(contrast(over(rgba(AT.ink2, .dark), g), g) >= 4.5)
            #expect(contrast(over(rgba(AT.ink3, .dark), g), g) >= 3.0)   // meta ink
            #expect(contrast(over(rgba(AT.blue, .dark), g), g) >= 4.5)
            #expect(contrast(over(rgba(AT.green, .dark), g), g) >= 4.5)
        }
    }

    /// The hero card and its buttons: chalk text on petrol, petrol ink on the cream pill, the action pill in both modes.
    @Test func heroAndButtonsMeetTheContrastFloor() {
        let petrolTop = rgb(AT.rgb(0x1B5A5F), .light), petrolBottom = rgb(AT.rgb(0x113F44), .light)
        let chalk = rgba(AT.chalk, .light)
        #expect(contrast(over(chalk, petrolTop), petrolTop) >= 4.5)
        #expect(contrast(over(chalk, petrolBottom), petrolBottom) >= 4.5)
        // the body runs at 90 % and the caption at 74 % of chalk
        let body = (r: chalk.r, g: chalk.g, b: chalk.b, a: 0.90), caption = (r: chalk.r, g: chalk.g, b: chalk.b, a: 0.74)
        #expect(contrast(over(body, petrolTop), petrolTop) >= 4.5)
        #expect(contrast(over(caption, petrolTop), petrolTop) >= 4.5)
        #expect(contrast(rgb(AT.rgb(0x123A3F), .light), rgb(AT.rgb(0xF1EDE2), .light)) >= 4.5)   // „Beszéljük meg"
        for scheme in [UIUserInterfaceStyle.light, .dark] {
            #expect(contrast(rgb(AT.onAction, scheme), rgb(AT.action, scheme)) >= 4.5)
            #expect(contrast(rgb(AT.onTonal, scheme), rgb(AT.tonal, scheme)) >= 4.5)
        }
    }

    // MARK: helpers (the same arithmetic as VKAppearanceTests)

    private func rgba(_ c: Color, _ scheme: UIUserInterfaceStyle) -> (r: Double, g: Double, b: Double, a: Double) {
        let ui = UIColor(c).resolvedColor(with: UITraitCollection(userInterfaceStyle: scheme))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b), Double(a))
    }
    private func rgb(_ c: Color, _ s: UIUserInterfaceStyle) -> (Double, Double, Double) { let v = rgba(c, s); return (v.r, v.g, v.b) }
    private func hex(_ c: Color) -> Int {
        let v = rgba(c, .light)
        return Int((v.r * 255).rounded()) << 16 | Int((v.g * 255).rounded()) << 8 | Int((v.b * 255).rounded())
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
