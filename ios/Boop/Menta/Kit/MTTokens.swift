import SwiftUI
import UIKit
import BoopDesign

/// **Menta** — the token set of the ATLAS design experiment (`mezo-r36n9.437`): mint air, peach sun, milk-glass slabs,
/// ripe objects. Every colour has a light and a dark answer taken from the same idea (light = a morning market,
/// dark = the same stall after sunset), so dark is designed, not inverted. Nothing here touches `VK`/`NK`: the
/// existing pages keep their own tokens when they are pushed from a Menta page.
enum MT {
    // MARK: colour

    /// One colour with a light and a dark answer, resolved by the view's own look (so it follows `vkAppearanceRoot`).
    static func dyn(_ light: UInt32, _ dark: UInt32, la: Double = 1, da: Double = 1) -> Color {
        Color(uiColor: UIColor { t in
            let isDark = t.userInterfaceStyle == .dark
            let hex = isDark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: isDark ? da : la)
        })
    }

    /// The ground: mint end, the milky middle, the warm end (the warm end is swapped per page — `MTTone`).
    static let groundMint = dyn(0xD9F0E3, 0x0A1511)
    static let groundMid = dyn(0xF2F8F3, 0x0E1B16)
    static let groundPeach = dyn(0xFCE4D4, 0x2B1A13)

    /// Milk glass: the slab every group of content sits on.
    static let milk = dyn(0xFFFFFF, 0xFFFFFF, la: 0.64, da: 0.065)
    /// A denser milk for tiles, inputs and things that sit on a slab.
    static let milkStrong = dyn(0xFFFFFF, 0xFFFFFF, la: 0.88, da: 0.11)
    /// The lit top edge of a slab.
    static let milkEdge = dyn(0xFFFFFF, 0xFFFFFF, la: 0.92, da: 0.13)
    /// The solid stand-in where a translucent fill would let content read through (bars over scrolling pages).
    static let milkSolid = dyn(0xF6FAF7, 0x13221C)

    static let ink = dyn(0x10241C, 0xEEF6F1)
    static let ink2 = dyn(0x3F534A, 0xB6C8BF)
    /// Captions: still AA (≥ 4.5 : 1) on the ground and on milk in both looks.
    static let ink3 = dyn(0x5D7067, 0x8EA298)
    static let hairline = dyn(0x10241C, 0xFFFFFF, la: 0.08, da: 0.10)
    static let track = dyn(0x10241C, 0xFFFFFF, la: 0.07, da: 0.09)

    /// The one accent: bottle green. `leaf` fills (white text on it is AA), `leafText` is the accent as text/icon.
    static let leaf = dyn(0x1F7A55, 0x23855C)
    static let leafHi = dyn(0x2C9A6C, 0x2FA070)
    static let leafText = dyn(0x186B49, 0x66DBA7)
    static let leafSoft = dyn(0xD2EDDE, 0x14382A)
    static let onLeaf = Color.white

    /// The partner: peach. Secondary emphasis, load, warmth.
    static let peach = dyn(0xF29A6B, 0xF5A679)
    static let peachText = dyn(0xA8491F, 0xF8B893)
    static let peachSoft = dyn(0xFCE1D0, 0x3B2418)

    /// The fruit palette for data: only ever as data colour, never as decoration.
    static let sun = dyn(0xE2A021, 0xF2C04F)
    static let sunText = dyn(0x8A5E00, 0xF4CB6B)
    static let sunSoft = dyn(0xFBEBC4, 0x3A2E12)
    static let berry = dyn(0xD2475C, 0xF0728A)
    static let berryText = dyn(0xAE2A41, 0xF58CA0)
    static let berrySoft = dyn(0xFADCE1, 0x3D1B22)
    static let sky = dyn(0x3F92CC, 0x7FC0EC)
    static let skyText = dyn(0x1F6AA0, 0x93CBF0)
    static let skySoft = dyn(0xD9ECF8, 0x162C3B)
    static let plum = dyn(0x7A5BC2, 0xA58BE6)
    static let plumText = dyn(0x5A3FA0, 0xB9A4EE)
    static let plumSoft = dyn(0xE6DEF6, 0x271F3D)

    /// The soft drop under slabs and floating things.
    static func shade(_ a: Double) -> Color { dyn(0x1A3A2C, 0x000000, la: a, da: min(1, a * 2.6)) }

    // MARK: type — Outfit for display and numbers, Manrope for reading (both bundled, both scale with Dynamic Type)

    static func display(_ size: CGFloat, _ weight: Font.Weight = .semibold, relativeTo style: Font.TextStyle = .title2) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    static func text(_ size: CGFloat, _ weight: Font.Weight = .medium, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(Lagy.manropeFamily, size: size, relativeTo: style).weight(weight)
    }

    /// The page name and a hero's two-tone headline.
    static let hero = display(34, .semibold, relativeTo: .largeTitle)
    static let title = display(26, .semibold, relativeTo: .title)
    static let head = display(20, .semibold, relativeTo: .title3)
    static let sub = display(17, .medium, relativeTo: .headline)
    /// The price-tag number.
    static let price = display(44, .medium, relativeTo: .largeTitle)
    static let priceSmall = display(28, .medium, relativeTo: .title)
    static let num = display(20, .semibold, relativeTo: .title3)
    static let body = text(15, .medium, relativeTo: .subheadline)
    static let bodyStrong = text(15, .bold, relativeTo: .subheadline)
    static let label = text(13, .semibold, relativeTo: .footnote)
    static let caption = text(12, .medium, relativeTo: .caption)
    /// The tracked overline (`ATLAS`, section eyebrows).
    static let over = text(11, .heavy, relativeTo: .caption2)

    // MARK: space, shape

    static let s1: CGFloat = 4, s2: CGFloat = 8, s3: CGFloat = 12, s4: CGFloat = 16, s5: CGFloat = 20
    static let s6: CGFloat = 24, s8: CGFloat = 32, s10: CGFloat = 40
    /// The page's side margin.
    static let margin: CGFloat = 20
    /// The room the bottom bar needs under the last piece of content.
    static let barRoom: CGFloat = 132

    static let rChip: CGFloat = 12, rTile: CGFloat = 20, rCard: CGFloat = 28, rHero: CGFloat = 36
}

/// The warm end of the ground, one per main page: the same room at a different hour, never a different room.
enum MTTone: Equatable {
    case ma, etel, naplo, edzes, test, neutral

    var warm: Color {
        switch self {
        case .ma: MT.groundPeach
        case .etel: MT.dyn(0xFDE9C9, 0x2C2212)
        case .naplo: MT.dyn(0xF3E4F2, 0x21182B)
        case .edzes: MT.dyn(0xDDEFD2, 0x16261A)
        case .test: MT.dyn(0xD9ECF6, 0x12222C)
        case .neutral: MT.groundMid
        }
    }
}

/// A data tone: fill, readable text and the soft ground of a chip.
enum MTInk: Equatable {
    case leaf, peach, sun, berry, sky, plum, neutral

    var fill: Color {
        switch self {
        case .leaf: MT.leaf; case .peach: MT.peach; case .sun: MT.sun; case .berry: MT.berry
        case .sky: MT.sky; case .plum: MT.plum; case .neutral: MT.ink3
        }
    }
    var text: Color {
        switch self {
        case .leaf: MT.leafText; case .peach: MT.peachText; case .sun: MT.sunText; case .berry: MT.berryText
        case .sky: MT.skyText; case .plum: MT.plumText; case .neutral: MT.ink2
        }
    }
    var soft: Color {
        switch self {
        case .leaf: MT.leafSoft; case .peach: MT.peachSoft; case .sun: MT.sunSoft; case .berry: MT.berrySoft
        case .sky: MT.skySoft; case .plum: MT.plumSoft; case .neutral: MT.track
        }
    }
}

/// **Motion tokens.** Three speeds and one character: a short, well-damped spring that can be caught mid-flight.
/// Micro 140 ms · component ≈ 300 ms · navigation ≈ 400 ms. `pop` is the only bouncy one, kept for the coin's
/// „megvan” moment. Under Reduce Motion everything becomes `calm` (a 180 ms cross-fade, no travel).
enum MTMotion {
    static let micro = Animation.easeOut(duration: 0.14)
    static let press = Animation.spring(response: 0.22, dampingFraction: 0.72)
    static let component = Animation.spring(response: 0.30, dampingFraction: 0.84)
    static let nav = Animation.spring(response: 0.40, dampingFraction: 0.86)
    static let pop = Animation.spring(response: 0.28, dampingFraction: 0.56)
    static let draw = Animation.easeOut(duration: 0.7)
    static let calm = Animation.easeInOut(duration: 0.18)
    /// The delay between two neighbours in a staggered entrance.
    static let stagger = 0.045

    static func pick(_ animation: Animation, reduce: Bool) -> Animation { reduce ? calm : animation }
}

/// Haptics, one place: a light tick for a press, a soft thud for a toggle, success for „saved”.
@MainActor enum MTHaptic {
    static func tick() { UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7) }
    static func thud() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
    static func done() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warn() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}
