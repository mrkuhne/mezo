import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// Living Atlas prototype (mezo-r36n9.415, brief: docs/superpowers/research/boop-arculat/08-living-atlas-megbizas.md).
//
// One switch for the whole kit: `VKLook.current` is read by every token (through `Color.vk`) and by the kit parts
// that change shape (card surface, dial, hero, Boop's mark). `.eredeti` is the shipped look and stays the default,
// so nothing changes until a look is picked. The root (`vkAppearanceRoot`) rebuilds the tree when it changes.

/// Which visual identity the kit paints.
public enum VKLook: String, CaseIterable, Sendable, Identifiable {
    /// The shipped look.
    case eredeti
    /// Variant A — „Finomított Boop": the calm Living Atlas (mineral ground, blue / green, fine contours).
    case finomitott
    /// Variant B — „Élő Boop": A plus the expressive layer (deep hero cards, moving contours, parallax).
    case elo

    public static let storageKey = "boop.look"
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .eredeti: "Eredeti"
        case .finomitott: "A · Finomított"
        case .elo: "B · Élő"
        }
    }
    public var short: String {
        switch self { case .eredeti: "Eredeti"; case .finomitott: "A"; case .elo: "B" }
    }
    /// Either of the two new looks.
    public var atlas: Bool { self != .eredeti }
    /// The expressive variant (motion, deep hero cards).
    public var living: Bool { self == .elo }

    /// The look every token and kit part reads when it paints. Written only by the root, on the main thread.
    nonisolated(unsafe) public static var current: VKLook =
        VKLook(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .eredeti

    /// Launch argument values (`-look eredeti|a|b`).
    public static func parse(_ s: String) -> VKLook? {
        switch s.lowercased() {
        case "eredeti", "original", "0": .eredeti
        case "a", "finomitott": .finomitott
        case "b", "elo": .elo
        default: nil
        }
    }
}

extension EnvironmentValues {
    /// The look, for views that want to react to it in their body (most kit parts read `VKLook.current`).
    @Entry public var vkLook: VKLook = .eredeti
}

/// The Living Atlas palette (owner, 2026-12-12) and the shades derived from it.
public enum AT {
    public static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
    // the six given colours
    public static let mineral = rgb(0xF3F4F1)
    public static let stone = rgb(0xE5E8E5)
    public static let graphite = rgb(0x171D21)
    public static let ocean = rgb(0x24668B)
    public static let forest = rgb(0x287B58)
    public static let petrol = rgb(0x154B50)
    // derived
    public static let teal = rgb(0x1B7F86)
    public static let night = rgb(0x0F1619)          // the dark ground
    public static let nightCard = rgb(0x182125)
    public static let chalk = rgb(0xF4F6F3)          // ink on the dark ground and on deep cards
    public static let oceanLit = rgb(0x4C9BCB)       // the hues as they glow on the dark ground
    public static let forestLit = rgb(0x3FAE7F)
    public static let tealLit = rgb(0x38B0B2)

    /// One colour with a light and a dark answer inside the Atlas looks only (for the new parts).
    public static func dyn(_ light: Color, dark: Color) -> Color { Color.vk(dark, light: light) }
    public static let ink = dyn(graphite, dark: chalk)
    public static let ink2 = dyn(rgb(0x3F4A51), dark: chalk.opacity(0.68))
    public static let ink3 = dyn(rgb(0x66727A), dark: chalk.opacity(0.42))
    public static let line = dyn(graphite.opacity(0.10), dark: chalk.opacity(0.10))
    /// Fine contour lines over the ground.
    public static let contour = dyn(rgb(0x4B6C74).opacity(0.22), dark: rgb(0x8FC2C4).opacity(0.16))
    public static let blue = dyn(ocean, dark: oceanLit)
    public static let green = dyn(forest, dark: forestLit)
    public static let sea = dyn(teal, dark: tealLit)
    /// The fill of a primary button and its label.
    public static let action = dyn(petrol, dark: rgb(0x2E8F8B))
    public static let onAction = dyn(chalk, dark: rgb(0x071113))
}

extension Color {
    /// A token with its own answer in the Atlas looks: `dark` / `light` paint the shipped look, the Atlas pair paints
    /// variants A and B.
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
