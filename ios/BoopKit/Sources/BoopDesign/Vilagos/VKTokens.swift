import SwiftUI

/// The Világos kit's tokens — every one answers in dark and light (light mode, mezo-r36n9.288.27); dark is the look the owner chose in the S0 spike (spec §11, decision #202,
/// `mezo-r36n9.288.3`). Our own values; no third-party assets. The name „világos" is the programme's, not the theme's.
public enum VK {
    // ground and ink
    /// A soft grey dark, not near-black (owner 2026-12-07: „túl sötét", wanted a greyer dark everywhere).
    public static let ground = Color.vk(Color(red: 0.125, green: 0.13, blue: 0.145),          // #202125
                                         light: Color(red: 0.941, green: 0.941, blue: 0.961),  // #F0F0F5
                                         atlasDark: AT.byGrafit(AT.night, grafit: AT.rgb(GR.P.canvas.dark)),
                                         atlasLight: AT.byGrafit(AT.mineral, grafit: AT.rgb(GR.P.canvas.light)))
    public static let ink = Color.vk(.white, light: Color(red: 0.09, green: 0.094, blue: 0.11),      // #17181C
                                     atlasDark: AT.chalk, atlasLight: AT.graphite)
    public static let ink2 = Color.vk(.white.opacity(0.64), light: Color(red: 0.29, green: 0.294, blue: 0.32),   // #4A4B52
                                      atlasDark: AT.ink2Dark, atlasLight: AT.rgb(0x455154))
    public static let ink3 = Color.vk(.white.opacity(0.36), light: Color(red: 0.40, green: 0.405, blue: 0.44),  // #666770, AA on the ground
                                      atlasDark: AT.metaDark, atlasLight: AT.metaLight)
    /// The "contrast ink" behind every old literal white on glass: white in dark, the ink colour in light, so
    /// `VK.fg.opacity(x)` keeps its role (a faint fill, a soft label) in both looks.
    public static let fg = Color.vk(.white, light: Color(red: 0.09, green: 0.094, blue: 0.11),
                                    atlasDark: AT.chalk, atlasLight: AT.graphite)
    public static let track = Color.vk(.white.opacity(0.08), light: .black.opacity(0.07),
                                       atlasDark: AT.chalk.opacity(0.09), atlasLight: AT.rgb(0x16292E).opacity(0.075))
    public static let hairline = Color.vk(.white.opacity(0.08), light: .black.opacity(0.08),
                                          atlasDark: AT.chalk.opacity(0.09), atlasLight: AT.rgb(0x16292E).opacity(0.09))

    // score hues: strong end, light end
    // Living Atlas: terhelés = ocean blue (performance), regeneráció = forest / jade (recovery), alvás = the calm
    // blue-teal (Design Handover v1.0 §04 „Colour as meaning").
    public static let terheles = Color.vk(fixed: Color(red: 0.98, green: 0.52, blue: 0.13),        // #FA8521
                                          atlasDark: AT.oceanLit, atlasLight: AT.ocean)
    public static let terheles2 = Color.vk(Color(red: 1.00, green: 0.78, blue: 0.30), light: Color(red: 1.00, green: 0.69, blue: 0.24),   // #FFC74D / #FFB03D
                                           atlasDark: AT.rgb(0xB4DDF2), atlasLight: AT.rgb(0x5BA3CB))
    public static let regen = Color.vk(fixed: Color(red: 0.13, green: 0.72, blue: 0.50),           // #21B880
                                       atlasDark: AT.forestLit, atlasLight: AT.forest)
    public static let regen2 = Color.vk(Color(red: 0.55, green: 0.90, blue: 0.66), light: Color(red: 0.31, green: 0.83, blue: 0.60),      // #8CE6A8 / #4FD399
                                        atlasDark: AT.rgb(0xB7E6D3), atlasLight: AT.rgb(0x5FB58F))
    public static let alvas = Color.vk(fixed: Color(red: 0.43, green: 0.36, blue: 0.95),           // #6E5CF2
                                       atlasDark: AT.tealLit, atlasLight: AT.teal)
    public static let alvas2 = Color.vk(Color(red: 0.70, green: 0.62, blue: 1.00), light: Color(red: 0.58, green: 0.52, blue: 1.00),      // #B39EFF / #9485FF
                                        atlasDark: AT.rgb(0xA6E4E4), atlasLight: AT.rgb(0x57B8B8))

    // semantic
    public static let better = Color.vk(fixed: Color(red: 0.13, green: 0.66, blue: 0.42),          // #21A86B
                                        atlasDark: AT.forestLit, atlasLight: AT.forest)
    public static let worse = Color(red: 0.93, green: 0.36, blue: 0.27)           // #ED5C45

    // macros
    // Atlas looks: the three macros stay three marks, inside the palette — ocean, forest and one warm sand.
    public static let protein = Color.vk(fixed: Color(red: 0.95, green: 0.38, blue: 0.52),         // #F26185
                                         atlasDark: AT.oceanLit, atlasLight: AT.ocean)
    public static let carbs = Color.vk(fixed: Color(red: 0.98, green: 0.72, blue: 0.20),           // #FAB833
                                       atlasDark: AT.rgb(0xD9B36A), atlasLight: AT.rgb(0xB8873A))
    public static let fat = Color.vk(fixed: Color(red: 0.40, green: 0.62, blue: 0.98),             // #669EFA
                                     atlasDark: AT.forestLit, atlasLight: AT.forest)

    /// The quiet blue-grey of a curve's base line.
    public static let curveBase = Color.vk(Color(red: 0.62, green: 0.74, blue: 0.78).opacity(0.85),   // #9EBDC7 85 %
                                            light: Color(red: 0.42, green: 0.52, blue: 0.57).opacity(0.85))

    /// A drop shadow that is black on the dark ground and a soft lavender-grey on the light one (§13.3).
    /// Ink on a saturated hue fill (badges, live set numbers, glow capsules): always the dark ground, in both looks —
    /// the dynamic `VK.ground` turns near-white in light and drops below 2.5 : 1 on orange or yellow.
    /// Ink on a white pill that sits on a coloured scene (the shipped look used `onHue` there). Atlas: always graphite.
    public static let onWhite = Color.vk(fixed: Color(red: 0.125, green: 0.13, blue: 0.145),
                                         atlasDark: AT.graphite, atlasLight: AT.graphite)
    /// Atlas: the hues are deep in light (chalk ink on them) and lit in dark (night ink on them).
    public static let onHue = Color.vk(fixed: Color(red: 0.125, green: 0.13, blue: 0.145),
                                       atlasDark: AT.rgb(0x0C2A2E), atlasLight: AT.chalk)

    public static func shade(_ opacity: Double) -> Color {
        Color.vk(.black.opacity(opacity), light: Color(red: 0.36, green: 0.33, blue: 0.55).opacity(opacity * 0.4),
                 atlasDark: .black.opacity(opacity), atlasLight: AT.rgb(0x16292E).opacity(opacity * 0.32))
    }
    /// A dark veil (under a sheet, behind a photo label): black in dark, a light ink veil in light.
    public static func scrim(_ opacity: Double) -> Color {
        Color.vk(.black.opacity(opacity), light: Color(red: 0.09, green: 0.094, blue: 0.11).opacity(opacity * 0.35))
    }

    public static let gap: CGFloat = 14
    public static let cardRadius: CGFloat = 24
}

/// A score's colour pair (strong end, light end).
public struct VKHue: Sendable, Equatable {
    public let strong: Color
    public let light: Color
    /// The hue as small text (§13): the light end in dark, a deep shade that reaches WCAG AA on white in light.
    public let text: Color
    public init(strong: Color, light: Color, textOnLight: Color? = nil, atlasTextOnLight: Color? = nil) {
        self.strong = strong; self.light = light
        self.text = Color.vk(light, light: textOnLight ?? strong, atlasDark: light, atlasLight: atlasTextOnLight ?? strong)
    }

    public static let terheles = VKHue(strong: VK.terheles, light: VK.terheles2, textOnLight: Color(red: 0.66, green: 0.29, blue: 0.0), atlasTextOnLight: AT.rgb(0x1D5878))   // #A84A00
    public static let regeneracio = VKHue(strong: VK.regen, light: VK.regen2, textOnLight: Color(red: 0.03, green: 0.45, blue: 0.29), atlasTextOnLight: AT.rgb(0x1F6A4A))   // #08734A
    public static let alvas = VKHue(strong: VK.alvas, light: VK.alvas2, textOnLight: Color(red: 0.33, green: 0.25, blue: 0.84), atlasTextOnLight: AT.petrol)   // #5440D6
    /// Kaja (mezo-r36n9.288.8): spring leaf into lime.
    public static let kaja = VKHue(strong: Color.vk(Color(red: 0.55, green: 0.80, blue: 0.22), light: Color(red: 0.42, green: 0.70, blue: 0.12),
                                                    atlasDark: AT.rgb(0x86C56A), atlasLight: AT.rgb(0x4E8C3F)),
                                   light: Color.vk(Color(red: 0.84, green: 0.95, blue: 0.48), light: Color(red: 0.66, green: 0.86, blue: 0.30),
                                                   atlasDark: AT.rgb(0xBDE5A2), atlasLight: AT.rgb(0x86BE72)),
                                   textOnLight: Color(red: 0.24, green: 0.44, blue: 0.03), atlasTextOnLight: AT.rgb(0x2F6427))   // #3D7008
    public static let neutral = VKHue(strong: Color.vk(.white.opacity(0.55), light: .black.opacity(0.45)),
                                      light: Color.vk(.white.opacity(0.8), light: .black.opacity(0.25)), textOnLight: VK.ink2)
}
