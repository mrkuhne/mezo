import SwiftUI

// Atlas · Zúzmara — the design-experiment kit (mezo-r36n9.439). Canon: docs/superpowers/research/atlas-zuzmara/
// 00-kreativ-irany.md. Everything here is prefixed `ZM`; nothing outside the experiment depends on it.

/// The look switch of the experiment: launch with `-look zuzmara` (DEBUG) or flip it in the account sheet.
/// Read once at launch and on a change; the root is rebuilt with `.id` so every token resolves again.
public enum ZMLook {
    public static let storageKey = "atlas.look"
    nonisolated(unsafe) public static var isOn: Bool = UserDefaults.standard.string(forKey: storageKey) == "zuzmara"
    public static func set(_ on: Bool) {
        isOn = on
        UserDefaults.standard.set(on ? "zuzmara" : "eredeti", forKey: storageKey)
    }
}

/// Colour, type, spacing and shape tokens. Light and dark are designed separately: dark is polar night with ice-lit
/// slate tiles, not an inversion of the light board.
public enum ZM {
    static func hex(_ v: UInt32, _ a: Double = 1) -> Color {
        Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255,
              blue: Double(v & 0xFF) / 255, opacity: a)
    }

    // ground
    public static let ground1 = Color.vk(hex(0x0B121A), light: hex(0xEAF0F5))
    public static let ground2 = Color.vk(hex(0x111C27), light: hex(0xD9E3EB))
    // surfaces
    public static let milk = Color.vk(hex(0x16212D), light: hex(0xF8FBFD))
    public static let milkEdge = Color.vk(.white.opacity(0.09), light: .white)
    public static let milkShade = Color.vk(.black.opacity(0.35), light: hex(0x5A7690, 0.10))
    public static let slateA = Color.vk(hex(0xBFD5E6), light: hex(0x2B4760))
    public static let slateB = Color.vk(hex(0xE7F1F8), light: hex(0x42657F))
    public static let sunk = Color.vk(hex(0x0E1822), light: hex(0xE4ECF2))   // a well inside a tile
    // ink
    public static let ink = Color.vk(hex(0xEEF4F8), light: hex(0x122131))
    public static let ink2 = Color.vk(hex(0xA7B7C4), light: hex(0x46596A))
    public static let ink3 = Color.vk(hex(0x75879A), light: hex(0x6E7F8E))
    public static let onSlate = Color.vk(hex(0x10243A), light: hex(0xF2F8FC))
    public static let onSlate2 = Color.vk(hex(0x3C5871), light: hex(0xB6CBDB))
    // accent + data
    public static let glacier = Color.vk(hex(0x8DBBE0), light: hex(0x3F7CAE))
    public static let glacierSoft = Color.vk(hex(0x8DBBE0, 0.16), light: hex(0x3F7CAE, 0.12))
    public static let frost = Color.vk(hex(0x2A3A4B), light: hex(0xC9D7E3))
    public static let hairline = Color.vk(.white.opacity(0.08), light: hex(0x1E3A52, 0.10))
    public static let good = Color.vk(hex(0x7CC7B2), light: hex(0x3D8F7B))
    public static let watch = Color.vk(hex(0xE6A882), light: hex(0xB9714C))
    public static let steel = Color.vk(hex(0x9FB3C6), light: hex(0x7890A6))   // second data series
    public static let dusk = Color.vk(hex(0xB3A6D9), light: hex(0x7C6FB0))    // sleep, the one cool-violet note

    // shape + space
    public static let radius: CGFloat = 22
    public static let radiusSmall: CGFloat = 18
    public static let gap: CGFloat = 10
    public static let margin: CGFloat = 16
    public static let navHeight: CGFloat = 60
    /// Room under a page's last tile so it clears the floating bar.
    public static let bottomClearance: CGFloat = 132
}

// MARK: - ink that knows what it sits on

private struct ZMOnSlateKey: EnvironmentKey { static let defaultValue = false }

public extension EnvironmentValues {
    /// True inside a slate tile: the kit's text and instruments switch to the on-slate inks.
    var zmOnSlate: Bool {
        get { self[ZMOnSlateKey.self] }
        set { self[ZMOnSlateKey.self] = newValue }
    }
}

public enum ZMInk: Sendable { case primary, secondary, tertiary, accent }

private struct ZMInkModifier: ViewModifier {
    let ink: ZMInk
    @Environment(\.zmOnSlate) private var onSlate
    func body(content: Content) -> some View { content.foregroundStyle(ZM.ink(ink, onSlate: onSlate)) }
}

public extension View {
    /// Text colour from the kit, right on milk and on slate alike.
    func zmInk(_ ink: ZMInk = .primary) -> some View { modifier(ZMInkModifier(ink: ink)) }
}

public extension ZM {
    static func ink(_ ink: ZMInk, onSlate: Bool) -> Color {
        switch ink {
        case .primary: onSlate ? ZM.onSlate : ZM.ink
        case .secondary: onSlate ? ZM.onSlate2 : ZM.ink2
        case .tertiary: onSlate ? ZM.onSlate2.opacity(0.8) : ZM.ink3
        case .accent: onSlate ? ZM.onSlate : ZM.glacier
        }
    }
}

// MARK: - type

public extension Font {
    /// The micro label (uppercase, tracked by `ZMLabel`).
    static let zmLabel = Font.caption2.weight(.semibold)
    static let zmTitle = Font.title3.weight(.semibold)
    static let zmBody = Font.subheadline
    /// Atlas's own voice: the one serif italic line of a tile.
    static let zmVoice = Font.system(.callout, design: .serif).italic()
    static let zmVoiceLarge = Font.system(.title2, design: .serif).italic()
}
