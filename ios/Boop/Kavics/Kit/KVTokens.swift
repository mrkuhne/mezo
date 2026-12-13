import SwiftUI
import BoopDesign

/// **Kavics** — the tokens of the calm, tactile ATLAS look (design experiment `mezo-r36n9.435`, spec
/// `docs/superpowers/research/atlas-kavics/01-design-rendszer.md` §3). Ivory paper, sage ink, soft relief.
/// Every colour answers for light and dark from the same definition (`Color.vk`).
enum KV {
    // MARK: Ground and surfaces
    static let ground = Color.vk(Color(hex: 0x161A17), light: Color(hex: 0xF4EFE8))
    static let surfaceHi = Color.vk(Color(hex: 0x252B26), light: Color(hex: 0xFDFBF7))
    static let surfaceLo = Color.vk(Color(hex: 0x1C211D), light: Color(hex: 0xF1EBE3))
    static let well = Color.vk(Color(hex: 0x0F120F), light: Color(hex: 0xE9E2D8))
    static let sand = Color.vk(Color(hex: 0x2C322D), light: Color(hex: 0xD9CFC2))
    static let hairline = Color.vk(Color.white.opacity(0.09), light: Color.black.opacity(0.07))

    // MARK: Ink
    static let ink = Color.vk(Color(hex: 0xECE7DF), light: Color(hex: 0x1F2622))
    static let ink2 = Color.vk(Color(hex: 0xB4B6AE), light: Color(hex: 0x56605A))
    static let ink3 = Color.vk(Color(hex: 0x8C9189), light: Color(hex: 0x636C66))
    /// Text and glyphs on a sage `strong` fill.
    static let onSage = Color.vk(Color(hex: 0x121612), light: .white)

    // MARK: Relief paint
    static let rimHi = Color.vk(Color.white.opacity(0.10), light: Color.white.opacity(0.95))
    static let rimLo = Color.vk(Color.white.opacity(0.02), light: Color.white.opacity(0.0))
    static let liftLight = Color.vk(Color.white.opacity(0.035), light: Color.white.opacity(0.9))
    static let liftShade = Color.vk(Color.black.opacity(0.55), light: Color(hex: 0x8E7F6B).opacity(0.26))
    static let wellShade = Color.vk(Color.black.opacity(0.7), light: Color(hex: 0x8E7F6B).opacity(0.34))
    static let wellLight = Color.vk(Color.white.opacity(0.05), light: Color.white.opacity(0.9))
    static func scrim(_ o: Double) -> Color { Color.vk(Color.black.opacity(o), light: Color(hex: 0x1F2622).opacity(o * 0.55)) }

    // MARK: Shape and space
    static let rCard: CGFloat = 28
    static let rTile: CGFloat = 22
    static let rControl: CGFloat = 16
    static let margin: CGFloat = 20
    static let s4: CGFloat = 4, s8: CGFloat = 8, s12: CGFloat = 12, s16: CGFloat = 16, s20: CGFloat = 20
    static let s28: CGFloat = 28, s40: CGFloat = 40
    /// Room a page's scroll content leaves for the bottom bar.
    static let barClearance: CGFloat = 118
    static let barHeight: CGFloat = 58
}

/// The five page hues and the two status hues; one low-saturation family.
enum KVHue: String, CaseIterable, Sendable {
    case sage, honey, mist, clay, lavender, brick

    /// Fills: the value of a gauge, a selected day, a primary button (sage).
    var strong: Color {
        switch self {
        case .sage: .vk(Color(hex: 0x93AC96), light: Color(hex: 0x5F7563))
        case .honey: .vk(Color(hex: 0xD9B56A), light: Color(hex: 0xC49A4A))
        case .mist: .vk(Color(hex: 0x8FB0C6), light: Color(hex: 0x6F8FA6))
        case .clay: .vk(Color(hex: 0xD99B7C), light: Color(hex: 0xC07F5E))
        case .lavender: .vk(Color(hex: 0xA9A0D2), light: Color(hex: 0x8B82B5))
        case .brick: .vk(Color(hex: 0xD98573), light: Color(hex: 0xB8604F))
        }
    }
    /// Secondary fills: the second lane of a bar, a quiet mark.
    var soft: Color {
        switch self {
        case .sage: .vk(Color(hex: 0x5E7361), light: Color(hex: 0xA7B8A7))
        case .honey: .vk(Color(hex: 0x8C6F35), light: Color(hex: 0xE2C88F))
        case .mist: .vk(Color(hex: 0x4F6A7C), light: Color(hex: 0xAFC3D1))
        case .clay: .vk(Color(hex: 0x8A5A42), light: Color(hex: 0xE0B49C))
        case .lavender: .vk(Color(hex: 0x625A8A), light: Color(hex: 0xBDB6D8))
        case .brick: .vk(Color(hex: 0x84463A), light: Color(hex: 0xDFA89C))
        }
    }
    /// The ground of a tinted tile.
    var tint: Color {
        switch self {
        case .sage: .vk(Color(hex: 0x222C24), light: Color(hex: 0xE3EAE1))
        case .honey: .vk(Color(hex: 0x2E281A), light: Color(hex: 0xF4E8CC))
        case .mist: .vk(Color(hex: 0x1D272E), light: Color(hex: 0xE1EAF0))
        case .clay: .vk(Color(hex: 0x2E211B), light: Color(hex: 0xF5E3D8))
        case .lavender: .vk(Color(hex: 0x24212F), light: Color(hex: 0xE9E6F3))
        case .brick: .vk(Color(hex: 0x2E1D1A), light: Color(hex: 0xF6E2DD))
        }
    }
    /// Text and line icons in the hue, readable on the ground, a surface and the hue's own tint.
    var ink: Color {
        switch self {
        case .sage: .vk(Color(hex: 0xA9C0AB), light: Color(hex: 0x46594A))
        case .honey: .vk(Color(hex: 0xE2C88F), light: Color(hex: 0x7A5A1C))
        case .mist: .vk(Color(hex: 0xAFC3D1), light: Color(hex: 0x456379))
        case .clay: .vk(Color(hex: 0xE0B49C), light: Color(hex: 0x8A4E30))
        case .lavender: .vk(Color(hex: 0xBDB6D8), light: Color(hex: 0x5B5190))
        case .brick: .vk(Color(hex: 0xDFA89C), light: Color(hex: 0x9A4435))
        }
    }
}

extension VKTab {
    /// The page's own hue (spec §2, signature 5).
    var kvHue: KVHue {
        switch self { case .ma: .sage; case .etel: .honey; case .naplo: .mist; case .edzes: .clay; case .test: .lavender }
    }
}

// MARK: Type

extension Font {
    /// Manrope at a size that follows Dynamic Type through `relativeTo`.
    static func kv(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(Lagy.manropeFamily, size: size, relativeTo: style).weight(weight)
    }
}

enum KVType {
    static let display = Font.kv(34, .semibold, relativeTo: .largeTitle)
    static let title = Font.kv(26, .semibold, relativeTo: .title)
    static let headline = Font.kv(19, .semibold, relativeTo: .headline)
    static let body = Font.kv(16, .regular, relativeTo: .body)
    static let bodyStrong = Font.kv(16, .semibold, relativeTo: .body)
    static let callout = Font.kv(14, .medium, relativeTo: .callout)
    static let caption = Font.kv(12.5, .medium, relativeTo: .caption)
    static let label = Font.kv(11, .semibold, relativeTo: .caption2)
    static let wordmark = Font.kv(12.5, .light, relativeTo: .caption)
    static let numXL = Font.kv(44, .semibold, relativeTo: .largeTitle).monospacedDigit()
    static let numL = Font.kv(30, .semibold, relativeTo: .title).monospacedDigit()
    static let numM = Font.kv(20, .semibold, relativeTo: .title3).monospacedDigit()
    static let numS = Font.kv(15, .semibold, relativeTo: .subheadline).monospacedDigit()
}

extension View {
    /// The tracked small caps of labels: `01 · A MAI NAPOD`.
    func kvLabel(_ color: Color = KV.ink3) -> some View {
        font(KVType.label).tracking(1.6).textCase(.uppercase).foregroundStyle(color)
    }
}

// MARK: Motion

enum KVMotion {
    /// Press, toggle, tick.
    static let micro = Animation.snappy(duration: 0.16)
    /// Expand, chip, the tab well, a day change.
    static let component = Animation.smooth(duration: 0.26)
    /// The bar morph, the header, sheets.
    static let nav = Animation.spring(response: 0.38, dampingFraction: 0.86)
    /// Gauges filling, numbers settling.
    static let settle = Animation.spring(response: 0.55, dampingFraction: 0.82)
    /// What every move becomes under Reduce Motion.
    static let calm = Animation.easeInOut(duration: 0.2)
    static let stagger: Double = 0.04

    static func pick(_ a: Animation, reduce: Bool) -> Animation { reduce ? calm : a }
}
