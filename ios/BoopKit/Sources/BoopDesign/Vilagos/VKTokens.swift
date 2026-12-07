import SwiftUI

/// The Világos kit's tokens — the dark look the owner chose in the S0 spike (spec §11, decision #202,
/// `mezo-r36n9.288.3`). Our own values; no third-party assets. The name „világos" is the programme's, not the theme's.
public enum VK {
    // ground and ink
    /// A soft grey dark, not near-black (owner 2026-12-07: „túl sötét", wanted a greyer dark everywhere).
    public static let ground = Color(red: 0.125, green: 0.13, blue: 0.145)         // #202125
    public static let ink = Color.white
    public static let ink2 = Color.white.opacity(0.64)
    public static let ink3 = Color.white.opacity(0.36)
    public static let track = Color.white.opacity(0.08)
    public static let hairline = Color.white.opacity(0.08)

    // score hues: strong end, light end
    public static let terheles = Color(red: 0.98, green: 0.52, blue: 0.13)        // #FA8521
    public static let terheles2 = Color(red: 1.00, green: 0.78, blue: 0.30)       // #FFC74D
    public static let regen = Color(red: 0.13, green: 0.72, blue: 0.50)           // #21B880
    public static let regen2 = Color(red: 0.55, green: 0.90, blue: 0.66)          // #8CE6A8
    public static let alvas = Color(red: 0.43, green: 0.36, blue: 0.95)           // #6E5CF2
    public static let alvas2 = Color(red: 0.70, green: 0.62, blue: 1.00)          // #B39EFF

    // semantic
    public static let better = Color(red: 0.13, green: 0.66, blue: 0.42)          // #21A86B
    public static let worse = Color(red: 0.93, green: 0.36, blue: 0.27)           // #ED5C45

    // macros
    public static let protein = Color(red: 0.95, green: 0.38, blue: 0.52)         // #F26185
    public static let carbs = Color(red: 0.98, green: 0.72, blue: 0.20)           // #FAB833
    public static let fat = Color(red: 0.40, green: 0.62, blue: 0.98)             // #669EFA

    /// The quiet blue-grey of a curve's base line.
    public static let curveBase = Color(red: 0.62, green: 0.74, blue: 0.78).opacity(0.85)   // #9EBDC7 85 %

    public static let gap: CGFloat = 14
    public static let cardRadius: CGFloat = 24
}

/// A score's colour pair (strong end, light end).
public struct VKHue: Sendable, Equatable {
    public let strong: Color
    public let light: Color
    public init(strong: Color, light: Color) { self.strong = strong; self.light = light }

    public static let terheles = VKHue(strong: VK.terheles, light: VK.terheles2)
    public static let regeneracio = VKHue(strong: VK.regen, light: VK.regen2)
    public static let alvas = VKHue(strong: VK.alvas, light: VK.alvas2)
    /// Kaja (mezo-r36n9.288.8): spring leaf into lime.
    public static let kaja = VKHue(strong: Color(red: 0.55, green: 0.80, blue: 0.22), light: Color(red: 0.84, green: 0.95, blue: 0.48))
    public static let neutral = VKHue(strong: Color.white.opacity(0.55), light: Color.white.opacity(0.8))
}
