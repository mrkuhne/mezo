import SwiftUI

/// The Világos kit's tokens — every one answers in dark and light.
///
/// **ATLAS Rosé experiment (`mezo-r36n9.429`, branch `spike/atlas-rose`):** the values are re-pointed to the Rosé
/// palette (blush / pearl / copper, dark = warm umber), so every page still built from this kit speaks the same
/// colour language as the five re-composed main pages. Names and roles are unchanged; `RZ` (BoopDesign/Rose) holds
/// the new system's own tokens.
public enum VK {
    // ground and ink
    public static let ground = Color.vk(Color(hex: 0x1F1513), light: Color(hex: 0xF4E1DA))
    public static let ink = Color.vk(Color(hex: 0xF7ECE5), light: Color(hex: 0x2E211D))
    public static let ink2 = Color.vk(Color(hex: 0xF7ECE5).opacity(0.72), light: Color(hex: 0x5C4840))
    public static let ink3 = Color.vk(Color(hex: 0xF7ECE5).opacity(0.50), light: Color(hex: 0x755C52))   // AA on the blush ground
    /// The "contrast ink" behind every old literal white on glass: ivory in dark, the ink colour in light, so
    /// `VK.fg.opacity(x)` keeps its role (a faint fill, a soft label) in both looks.
    public static let fg = Color.vk(Color(hex: 0xFFF4EC), light: Color(hex: 0x2E211D))
    public static let track = Color.vk(.white.opacity(0.08), light: Color(hex: 0x8A4B2A).opacity(0.09))
    public static let hairline = Color.vk(.white.opacity(0.09), light: Color(hex: 0x8A4B2A).opacity(0.11))

    // score hues: strong end, light end — tuned warm so they sit on blush without shouting
    public static let terheles = Color(hex: 0xE0763A)
    public static let terheles2 = Color.vk(Color(hex: 0xF6BE8A), light: Color(hex: 0xF0A871))
    public static let regen = Color(hex: 0x3BA283)
    public static let regen2 = Color.vk(Color(hex: 0x9ADFC4), light: Color(hex: 0x6CCBAA))
    public static let alvas = Color(hex: 0x7C6BD6)
    public static let alvas2 = Color.vk(Color(hex: 0xBDB0F5), light: Color(hex: 0xA396EC))

    // semantic
    public static let better = Color(hex: 0x3F9A6E)
    public static let worse = Color(hex: 0xCF5540)

    // macros
    public static let protein = Color(hex: 0xD9627F)
    public static let carbs = Color(hex: 0xE3A63C)
    public static let fat = Color(hex: 0x6F9BD6)

    /// The quiet warm grey of a curve's base line.
    public static let curveBase = Color.vk(Color(hex: 0xC7B3A9).opacity(0.85), light: Color(hex: 0x8A746A).opacity(0.85))

    /// Ink on a saturated hue fill (badges, live set numbers, glow capsules): always the dark ground, in both looks —
    /// the dynamic `VK.ground` turns near-white in light and drops below 2.5 : 1 on orange or yellow.
    public static let onHue = Color(hex: 0x211614)

    /// A drop shadow that is black on the dark ground and a soft copper-brown on the light one.
    public static func shade(_ opacity: Double) -> Color {
        Color.vk(.black.opacity(opacity), light: Color(hex: 0x8A4B2A).opacity(opacity * 0.36))
    }
    /// A dark veil (under a sheet, behind a photo label): black in dark, a light ink veil in light.
    public static func scrim(_ opacity: Double) -> Color {
        Color.vk(.black.opacity(opacity), light: Color(hex: 0x2E211D).opacity(opacity * 0.35))
    }

    public static let gap: CGFloat = 14
    public static let cardRadius: CGFloat = 26
}

/// A score's colour pair (strong end, light end).
public struct VKHue: Sendable, Equatable {
    public let strong: Color
    public let light: Color
    /// The hue as small text (§13): the light end in dark, a deep shade that reaches WCAG AA on white in light.
    public let text: Color
    public init(strong: Color, light: Color, textOnLight: Color? = nil) {
        self.strong = strong; self.light = light
        self.text = Color.vk(light, light: textOnLight ?? strong)
    }

    public static let terheles = VKHue(strong: VK.terheles, light: VK.terheles2, textOnLight: Color(hex: 0x9A4416))
    public static let regeneracio = VKHue(strong: VK.regen, light: VK.regen2, textOnLight: Color(hex: 0x1C6E55))
    public static let alvas = VKHue(strong: VK.alvas, light: VK.alvas2, textOnLight: Color(hex: 0x5545B0))
    /// Étel: pistachio into olive.
    public static let kaja = VKHue(strong: Color.vk(Color(hex: 0xB7CC6A), light: Color(hex: 0x86A23B)),
                                   light: Color.vk(Color(hex: 0xDCEB9A), light: Color(hex: 0xB5CC6E)),
                                   textOnLight: Color(hex: 0x4D6714))
    public static let neutral = VKHue(strong: Color.vk(.white.opacity(0.55), light: .black.opacity(0.45)),
                                      light: Color.vk(.white.opacity(0.8), light: .black.opacity(0.25)), textOnLight: VK.ink2)
}
