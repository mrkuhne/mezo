import Testing
import SwiftUI
import UIKit
@testable import BoopDesign

/// Living Atlas (mezo-r36n9.415): the look switch, the handover's canonical palette and its contrast floor.
/// These tests never write `VKLook.current` — it is one global, and the other suites read tokens in parallel.
struct ATLookTests {
    @Test func shippedLookStaysTheDefault() {
        #expect(VKLook.allCases == [.eredeti, .atlasz, .atlaszRajz, .grafit])
        #expect(VKLook.storageKey == "boop.look")
        #expect(VKLook.allCases.map(\.label) == ["Eredeti", "Living Atlas", "Living Atlas · illusztrált", "Atlas · Graphite"])
        #expect(!VKLook.eredeti.atlas && VKLook.atlasz.atlas && VKLook.atlaszRajz.atlas)
        // only the illustrated pass composes the engraved plates: the first Atlas pass stays as it was reviewed
        #expect(!VKLook.eredeti.rich && !VKLook.atlasz.rich && VKLook.atlaszRajz.rich)
        // the final direction (mezo-r36n9.419) stands on the illustrated pass and is the only Graphite look
        #expect(VKLook.grafit.atlas && VKLook.grafit.rich && VKLook.grafit.grafit)
        #expect(!VKLook.eredeti.grafit && !VKLook.atlasz.grafit && !VKLook.atlaszRajz.grafit)
        // the owner's rename: the companion is Atlas in every visible text
        #expect(VKLook.allCases.allSatisfy { $0.companion == "Atlas" })
    }

    @Test func parseAcceptsTheLaunchArgumentAndOlderStoredNames() {
        for s in ["eredeti", "Eredeti", "original", "0"] { #expect(VKLook.parse(s) == .eredeti) }
        // `a`, `b`, `finomitott`, `elo` are what an earlier two-variant prototype stored: all mean Living Atlas now
        for s in ["atlasz", "atlas", "ATLAS", "living-atlas", "1", "a", "b", "finomitott", "elo"] {
            #expect(VKLook.parse(s) == .atlasz)
        }
        for s in ["atlaszrajz", "atlas2", "Atlas2", "atlas+", "rajz", "illusztralt", "studio", "2"] {
            #expect(VKLook.parse(s) == .atlaszRajz)
        }
        for s in ["grafit", "Graphite", "atlas3", "3"] { #expect(VKLook.parse(s) == .grafit) }
        for s in ["", "napkelte", "4"] { #expect(VKLook.parse(s) == nil) }
    }

    /// The illustrated pass: every drawing the Ma page composes ships in the bundle, with a chalk partner for dark
    /// and deep surfaces, and the object's place inside each plate is known (so the two tones land the same).
    @MainActor @Test func everyPlateShipsWithItsPartnerAndItsFrame() {
        for subject in ["bowl", "dumbbell", "volleyball", "shoe", "fern", "back", "loupe", "spyglass", "compass", "stones", "terrain"] {
            #expect(ATInkStore.has("eng-" + subject), "pencil \(subject)")
            #expect(ATInkStore.has("eng-" + subject + "-chalk"), "chalk \(subject)")
        }
        for chalkOnly in ["sunrise", "evening", "moon", "heart"] { #expect(ATInkStore.has("eng-" + chalkOnly + "-chalk")) }
        // the non-figurative maps the final pass composes into plates (contours, grain, a sport's movement)
        for lines in ["contour", "contour-core", "rub", "sport-route", "sport-ridge", "sport-wind", "sport-laps", "force-arc", "sleep-strata"] {
            #expect(ATInkStore.has(lines), "lines \(lines)")
        }
        for wash in ["sweep", "ring", "ridge", "bloom", "bands"] { #expect(ATInkStore.has("wash-" + wash)) }
        #expect(ATInkStore.engraving("bowl", dark: false) == "eng-bowl" && ATInkStore.engraving("bowl", dark: true) == "eng-bowl-chalk")
        #expect(ATInkStore.engraving("moon", dark: false) == "eng-moon-chalk")   // no pencil moon: the partner stands in
        for (name, box) in ATInkStore.subjects {
            #expect(ATInkStore.has(name), "frame for a plate that is not in the bundle: \(name)")
            #expect(box.x0 >= 0 && box.x1 <= 1 && box.x0 < box.x1 && box.y0 >= 0 && box.y1 <= 1 && box.y0 < box.y1)
        }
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

    /// The final art direction pass: a pigment card is darker than porcelain (light) and lighter than the night card
    /// (dark). On the side the words sit on — the tone's paper, and its paper with a fifth of the pooled pigment over
    /// it — every ink and accent of that look still reaches 4.5 : 1; in dark, on the tone's own night colour.
    @Test func inksHoldOnThePigmentSurfaces() {
        let lightInks = [AT.graphite, AT.rgb(0x455154), AT.Rich.metaLight, AT.ocean, AT.Rich.greenLight, AT.Rich.seaLight]
        let darkInks = [AT.chalk, AT.Rich.ink2Dark, AT.Rich.metaDark, AT.Rich.blueDark, AT.Rich.greenDark, AT.Rich.seaDark]
        for tone in ATTone.all {
            let paper = rgb(tone.paper, .light), body = rgba(tone.body, .light)
            let tinted = over((r: body.r, g: body.g, b: body.b, a: 0.2), paper)
            for ground in [paper, tinted] {
                for ink in lightInks { #expect(contrast(over(rgba(ink, .light), ground), ground) >= 4.5) }
            }
            // the deepest pigment, under the drawing: the main ink and the graphite drawing still stand clear
            let core = rgb(tone.core, .light)
            #expect(contrast(over(rgba(AT.graphite, .light), core), core) >= 4.5)
            let night = rgb(tone.night, .dark)
            for ink in darkInks { #expect(contrast(over(rgba(ink, .dark), night), night) >= 4.5) }
        }
    }

    /// The first Atlas pass and the shipped look keep their own inks and accents: the final pass's deeper shades
    /// answer only in its own look.
    @Test func theOtherLooksKeepTheirInks() {
        #expect(!VKLook.atlasz.rich && !VKLook.eredeti.rich && VKLook.atlaszRajz.rich)
        if !VKLook.current.rich {
            #expect(hex(AT.ink3) == 0x5F6C73 && hex(AT.green) == 0x287B58 && hex(AT.sea) == 0x1B7F86)
        }
        #expect(hex(AT.Rich.metaLight) == 0x56636A && hex(AT.Rich.greenLight) == 0x216E4E && hex(AT.Rich.seaLight) == 0x17696F)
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
