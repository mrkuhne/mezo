import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Living Atlas (mezo-r36n9.415; art direction: the owner's Design Handover v1.0, 2026-12-12).
//
// One switch for the whole kit: `VKLook.current` is read by every token (through `Color.vk`) and by the kit parts
// that change shape (card surface, dial, hero, Boop's mark). `.eredeti` is the shipped look and stays the default,
// so nothing changes until the Living Atlas look is picked. The root (`vkAppearanceRoot`) rebuilds the tree when it
// changes. The first milestone paints only the Ma page in the new look; the other tabs get the palette for free.

/// Which visual identity the kit paints.
public enum VKLook: String, CaseIterable, Sendable, Identifiable {
    /// The shipped look.
    case eredeti
    /// Living Atlas — the approved direction: a mineral ground with fine contours, quiet porcelain cards, one deep
    /// petrol hero card per view, precision dials, artwork inside the surfaces.
    case atlasz
    /// Living Atlas with the engraved illustration family composed into the cards (round 2, the visual fidelity
    /// pass): the same structure and tokens as `.atlasz`, richer art, colour and depth. Kept beside `.atlasz` so the
    /// two can be compared at run time.
    case atlaszRajz
    /// Atlas — Graphite & Living Forms (mezo-r36n9.419, the owner's final direction): the four main pages are
    /// recomposed on the Graphite kit (`BoopDesign/Grafit`), the companion is called Atlas, and the deeper pages
    /// keep the illustrated pass. The earlier looks stay beside it as controls.
    case grafit

    public static let storageKey = "boop.look"
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .eredeti: "Eredeti"
        case .atlasz: "Living Atlas"
        case .atlaszRajz: "Living Atlas · illusztrált"
        case .grafit: "Atlas · Graphite"
        }
    }
    public var short: String {
        switch self { case .eredeti: "Eredeti"; case .atlasz: "Atlas"; case .atlaszRajz: "Atlas+"; case .grafit: "Grafit" }
    }
    /// The new look, in either of its two passes.
    public var atlas: Bool { self != .eredeti }
    /// The illustrated pass: engraved plates, pigment washes, deeper surfaces.
    public var rich: Bool { self == .atlaszRajz || self == .grafit }
    /// The final direction: the main pages on the Graphite kit, the companion named Atlas.
    public var grafit: Bool { self == .grafit }

    /// A stored or typed value → the look. Accepts the launch argument (`-look eredeti|atlas|atlas2`) and the two variant
    /// names an earlier prototype stored (`finomitott`, `elo`, `a`, `b`), which now all mean Living Atlas.
    public static func parse(_ s: String) -> VKLook? {
        switch s.lowercased() {
        case "eredeti", "original", "0": .eredeti
        case "atlasz", "atlas", "living-atlas", "1", "a", "b", "finomitott", "elo": .atlasz
        case "atlaszrajz", "atlas2", "atlas+", "rajz", "illusztralt", "studio", "2": .atlaszRajz
        case "grafit", "graphite", "atlas3", "3": .grafit
        default: nil
        }
    }

    /// The companion's name. The owner renamed it with the final direction (2026-12-12): every visible text says
    /// Atlas, in every look; technical names (bundle id, types, API paths, the server's own texts) are unchanged.
    public var companion: String { "Atlas" }

    /// The look every token and kit part reads when it paints. Written only by the root, on the main thread.
    nonisolated(unsafe) public static var current: VKLook =
        parse(UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .eredeti
}

extension EnvironmentValues {
    /// The look, for views that want to react to it in their body (most kit parts read `VKLook.current`).
    @Entry public var vkLook: VKLook = .eredeti
}

/// The Living Atlas palette (Design Handover v1.0, §04 Tokens) and the shades derived from it.
public enum AT {
    public static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    // the nine canonical colours of the light palette
    public static let mineral = rgb(0xF2F4F2)        // canvas
    public static let porcelain = rgb(0xFFFFFF)      // card / raised
    public static let graphite = rgb(0x182425)       // main ink
    public static let ocean = rgb(0x24668B)          // blue accents — performance, activity
    public static let forest = rgb(0x287B58)         // green accents — recovery, completed
    public static let petrol = rgb(0x154B50)         // hero / primary
    public static let seaGlass = rgb(0xA3D7C6)       // soft jade
    public static let glacier = rgb(0xB9D7E5)        // soft blue
    public static let sand = rgb(0xDED7C8)           // warm neutral
    // the dark palette
    public static let night = rgb(0x152024)          // canvas
    public static let nightCard = rgb(0x203237)      // surface
    public static let nightRaised = rgb(0x294348)    // raised
    public static let chalk = rgb(0xF2F4F2)          // primary ink on the dark ground and on deep cards
    public static let jade = rgb(0xA3D7C6)           // accent jade
    public static let sky = rgb(0x8BC9E8)            // accent blue
    // derived
    public static let stone = rgb(0xE4E8E5)          // a groove or track on the mineral ground
    public static let teal = rgb(0x1B7F86)           // sleep: the calm blue-teal between ocean and petrol
    public static let oceanLit = rgb(0x6FB6DC)       // the hues as they glow on the dark ground
    public static let forestLit = rgb(0x62C79B)
    public static let tealLit = rgb(0x4FBDC4)

    /// One colour with a light and a dark answer inside the Atlas look only (for the new parts).
    public static func dyn(_ light: Color, dark: Color) -> Color { Color.vk(dark, light: light) }
    public static let ink = dyn(graphite, dark: chalk)
    public static let ink2 = dyn(rgb(0x455154), dark: ink2Dark)
    public static let ink3 = dyn(metaLight, dark: metaDark)
    /// One colour of the first Atlas pass with its answer in the illustrated pass (resolved when it is painted).
    public static func byLook(_ first: Color, rich: Color) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { t in UIColor(VKLook.current.rich ? rich : first).resolvedColor(with: t) })
        #else
        return first
        #endif
    }
    /// One colour of the Atlas looks with its answer in the Graphite look (resolved when it is painted).
    public static func byGrafit(_ other: Color, grafit: Color) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { t in UIColor(VKLook.current.grafit ? grafit : other).resolvedColor(with: t) })
        #else
        return other
        #endif
    }
    // The illustrated pass paints cards in pigment (light) and in their own hue (dark), both less bright or less dark
    // than porcelain and the night card: the meta and secondary inks answer a shade stronger there, so they keep
    // 4.5 : 1 on every tone's text side (`ATLookTests.inksHoldOnThePigmentSurfaces`).
    public static let metaLight = byLook(rgb(0x5F6C73), rich: Rich.metaLight)   // 4.9 : 1 on the mineral canvas
    public static let metaDark = byLook(chalk.opacity(0.46), rich: Rich.metaDark)
    public static let ink2Dark = byLook(chalk.opacity(0.70), rich: Rich.ink2Dark)
    /// The illustrated pass's own shades: the tokens answer with these in that look only.
    enum Rich {
        static let metaLight = rgb(0x56636A), metaDark = chalk.opacity(0.61), ink2Dark = chalk.opacity(0.78)
        static let blueDark = rgb(0x7CC3EA)
        static let greenLight = rgb(0x216E4E), greenDark = rgb(0x6FD3A6)
        static let seaLight = rgb(0x17696F), seaDark = rgb(0x5CC8CE)
    }
    public static let line = dyn(graphite.opacity(0.10), dark: chalk.opacity(0.10))
    /// Fine contour lines over the ground.
    public static let contour = dyn(rgb(0x4B6C74).opacity(0.20), dark: rgb(0x9CCFD0).opacity(0.13))
    // accents: in the illustrated pass a shade deeper on light surfaces and more saturated on dark ones, so blue,
    // green and teal read as three colours (jade and sky were two pale neighbours)
    public static let blue = dyn(ocean, dark: byLook(sky, rich: Rich.blueDark))
    public static let green = dyn(byLook(forest, rich: Rich.greenLight), dark: byLook(jade, rich: Rich.greenDark))
    public static let sea = dyn(byLook(teal, rich: Rich.seaLight), dark: byLook(tealLit, rich: Rich.seaDark))
    /// The fill of a primary button and its label: petrol with chalk ink; on the dark ground a jade pill with night ink.
    public static let action = dyn(petrol, dark: jade)
    public static let onAction = dyn(chalk, dark: rgb(0x0C2A2E))
    /// A quiet secondary control: a tonal fill and its ink.
    public static let tonal = dyn(rgb(0xE3EBE8), dark: nightRaised)
    public static let onTonal = dyn(petrol, dark: chalk)
}

extension Color {
    /// A token with its own answer in the Atlas looks: `dark` / `light` paint the shipped look, the Atlas pair paints
    /// Living Atlas look.
    public static func vk(_ dark: Color, light: Color, atlasDark: Color, atlasLight: Color) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { t in
            let isLight = t.userInterfaceStyle == .light
            let c = VKLook.current.atlas ? (isLight ? atlasLight : atlasDark) : (isLight ? light : dark)
            return UIColor(c).resolvedColor(with: t)
        })
        #else
        return dark
        #endif
    }
    /// A token that was one fixed colour in the shipped look.
    public static func vk(fixed: Color, atlasDark: Color, atlasLight: Color) -> Color {
        vk(fixed, light: fixed, atlasDark: atlasDark, atlasLight: atlasLight)
    }
}
