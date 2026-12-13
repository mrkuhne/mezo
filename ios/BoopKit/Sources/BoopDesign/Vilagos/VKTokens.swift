import SwiftUI

/// The Világos kit's tokens — every one answers in dark and light (light mode, mezo-r36n9.288.27); dark is the look the owner chose in the S0 spike (spec §11, decision #202,
/// `mezo-r36n9.288.3`). Our own values; no third-party assets. The name „világos" is the programme's, not the theme's.
public enum VK {
    // ground and ink
    /// A soft grey dark, not near-black (owner 2026-12-07: „túl sötét", wanted a greyer dark everywhere).
    public static let ground = VKSkin.atrium ? Color.vk(Color(hex: 0x161C19), light: Color(hex: 0xF7F3EC))
        : Color.vk(Color(red: 0.125, green: 0.13, blue: 0.145),          // #202125
                   light: Color(red: 0.941, green: 0.941, blue: 0.961))  // #F0F0F5
    public static let ink = VKSkin.atrium ? Color.vk(Color(hex: 0xF2EEE4), light: Color(hex: 0x3A3B35))
        : Color.vk(.white, light: Color(red: 0.09, green: 0.094, blue: 0.11))      // #17181C
    public static let ink2 = VKSkin.atrium ? Color.vk(Color(hex: 0xF2EEE4).opacity(0.70), light: Color(hex: 0x5F6058))
        : Color.vk(.white.opacity(0.64), light: Color(red: 0.29, green: 0.294, blue: 0.32))   // #4A4B52
    public static let ink3 = VKSkin.atrium ? Color.vk(Color(hex: 0xF2EEE4).opacity(0.50), light: Color(hex: 0x86877E))
        : Color.vk(.white.opacity(0.36), light: Color(red: 0.40, green: 0.405, blue: 0.44))  // #666770, AA on the ground
    /// The "contrast ink" behind every old literal white on glass: white in dark, the ink colour in light, so
    /// `VK.fg.opacity(x)` keeps its role (a faint fill, a soft label) in both looks.
    public static let fg = VKSkin.atrium ? Color.vk(Color(hex: 0xF2EEE4), light: Color(hex: 0x3A3B35))
        : Color.vk(.white, light: Color(red: 0.09, green: 0.094, blue: 0.11))
    public static let track = Color.vk(.white.opacity(0.08), light: .black.opacity(0.07))
    public static let hairline = Color.vk(.white.opacity(0.08), light: .black.opacity(0.08))

    // score hues: strong end, light end
    public static let terheles = VKSkin.atrium ? Color.vk(Color(hex: 0xD98C6F), light: Color(hex: 0xA88763))
        : Color(red: 0.98, green: 0.52, blue: 0.13)        // #FA8521
    public static let terheles2 = VKSkin.atrium ? Color.vk(Color(hex: 0xEDB49C), light: Color(hex: 0xCDB394))
        : Color.vk(Color(red: 1.00, green: 0.78, blue: 0.30), light: Color(red: 1.00, green: 0.69, blue: 0.24))   // #FFC74D / #FFB03D
    public static let regen = VKSkin.atrium ? Color.vk(Color(hex: 0x9DB38F), light: Color(hex: 0x7E9579))
        : Color(red: 0.13, green: 0.72, blue: 0.50)           // #21B880
    public static let regen2 = VKSkin.atrium ? Color.vk(Color(hex: 0xC4D4B8), light: Color(hex: 0xB6C6AF))
        : Color.vk(Color(red: 0.55, green: 0.90, blue: 0.66), light: Color(red: 0.31, green: 0.83, blue: 0.60))      // #8CE6A8 / #4FD399
    public static let alvas = VKSkin.atrium ? Color.vk(Color(hex: 0x9DB8CB), light: Color(hex: 0x8C9BA1))
        : Color(red: 0.43, green: 0.36, blue: 0.95)           // #6E5CF2
    public static let alvas2 = VKSkin.atrium ? Color.vk(Color(hex: 0xC3D5E2), light: Color(hex: 0xBAC5C9))
        : Color.vk(Color(red: 0.70, green: 0.62, blue: 1.00), light: Color(red: 0.58, green: 0.52, blue: 1.00))      // #B39EFF / #9485FF

    // semantic
    public static let better = VKSkin.atrium ? Color.vk(Color(hex: 0x9DB38F), light: Color(hex: 0x6A8265))
        : Color(red: 0.13, green: 0.66, blue: 0.42)          // #21A86B
    public static let worse = VKSkin.atrium ? Color.vk(Color(hex: 0xE39F85), light: Color(hex: 0x9A6A4C))
        : Color(red: 0.93, green: 0.36, blue: 0.27)           // #ED5C45

    // macros
    public static let protein = VKSkin.atrium ? Color.vk(Color(hex: 0xD98C6F), light: Color(hex: 0xA88763))
        : Color(red: 0.95, green: 0.38, blue: 0.52)         // #F26185
    public static let carbs = VKSkin.atrium ? Color.vk(Color(hex: 0xDDBB72), light: Color(hex: 0xC8B07F))
        : Color(red: 0.98, green: 0.72, blue: 0.20)           // #FAB833
    public static let fat = VKSkin.atrium ? Color.vk(Color(hex: 0x8FC0B3), light: Color(hex: 0x86A08E))
        : Color(red: 0.40, green: 0.62, blue: 0.98)             // #669EFA

    /// The quiet blue-grey of a curve's base line.
    public static let curveBase = Color.vk(Color(red: 0.62, green: 0.74, blue: 0.78).opacity(0.85),   // #9EBDC7 85 %
                                            light: Color(red: 0.42, green: 0.52, blue: 0.57).opacity(0.85))

    /// A drop shadow that is black on the dark ground and a soft lavender-grey on the light one (§13.3).
    /// Ink on a saturated hue fill (badges, live set numbers, glow capsules): always the dark ground, in both looks —
    /// the dynamic `VK.ground` turns near-white in light and drops below 2.5 : 1 on orange or yellow.
    public static let onHue = VKSkin.atrium ? Color(hex: 0x3A3B35) : Color(red: 0.125, green: 0.13, blue: 0.145)

    public static func shade(_ opacity: Double) -> Color {
        VKSkin.atrium ? Color.vk(.black.opacity(opacity), light: Color(hex: 0x39402F).opacity(opacity * 0.4))
            : Color.vk(.black.opacity(opacity), light: Color(red: 0.36, green: 0.33, blue: 0.55).opacity(opacity * 0.4))
    }
    /// A dark veil (under a sheet, behind a photo label): black in dark, a light ink veil in light.
    public static func scrim(_ opacity: Double) -> Color {
        Color.vk(.black.opacity(opacity), light: Color(red: 0.09, green: 0.094, blue: 0.11).opacity(opacity * 0.35))
    }

    public static let gap: CGFloat = 14
    public static let cardRadius: CGFloat = 24
}

/// The Atrium design experiment (`mezo-r36n9.428`, branch `spike/atlas-atrium`): when on, the kit's colours answer in
/// the Atrium palette (warm ivory and deep green-black grounds, sage · clay · dusk · sand · jade hues), so every page
/// the experiment does not recompose still sits in the same room. Read once at launch: `-atrium NO` turns it off; it
/// is on by default only inside the app (package tests keep the base look).
public enum VKSkin {
    public static let atrium: Bool = {
        let d = UserDefaults.standard
        if d.object(forKey: "atrium") != nil { return d.bool(forKey: "atrium") }
        return Bundle.main.bundleIdentifier == "io.mrkuhne.boop"
    }()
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

    public static let terheles = VKHue(strong: VK.terheles, light: VK.terheles2,
                                       textOnLight: VKSkin.atrium ? Color(hex: 0x7E6243) : Color(red: 0.66, green: 0.29, blue: 0.0))   // #A84A00
    public static let regeneracio = VKHue(strong: VK.regen, light: VK.regen2,
                                          textOnLight: VKSkin.atrium ? Color(hex: 0x586E54) : Color(red: 0.03, green: 0.45, blue: 0.29))   // #08734A
    public static let alvas = VKHue(strong: VK.alvas, light: VK.alvas2,
                                    textOnLight: VKSkin.atrium ? Color(hex: 0x5E6D73) : Color(red: 0.33, green: 0.25, blue: 0.84))   // #5440D6
    /// Kaja (mezo-r36n9.288.8): spring leaf into lime.
    public static let kaja = VKSkin.atrium
        ? VKHue(strong: Color.vk(Color(hex: 0x9DB38F), light: Color(hex: 0x7E9579)),
                light: Color.vk(Color(hex: 0xC4D4B8), light: Color(hex: 0xB6C6AF)), textOnLight: Color(hex: 0x586E54))
        : VKHue(strong: Color.vk(Color(red: 0.55, green: 0.80, blue: 0.22), light: Color(red: 0.42, green: 0.70, blue: 0.12)),
                light: Color.vk(Color(red: 0.84, green: 0.95, blue: 0.48), light: Color(red: 0.66, green: 0.86, blue: 0.30)),
                textOnLight: Color(red: 0.24, green: 0.44, blue: 0.03))   // #3D7008
    public static let neutral = VKHue(strong: Color.vk(.white.opacity(0.55), light: .black.opacity(0.45)),
                                      light: Color.vk(.white.opacity(0.8), light: .black.opacity(0.25)), textOnLight: VK.ink2)
}
