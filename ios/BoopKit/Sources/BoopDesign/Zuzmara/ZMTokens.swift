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
    /// `-zmClassic YES`: round 2 as it was (the cold white board and the mountains in Ma's and Test's heroes), kept for
    /// a side-by-side look. Read once at launch.
    public static let classic = UserDefaults.standard.bool(forKey: "zmClassic")
}

/// Colour, type, spacing and shape tokens. Light and dark are designed separately: dark is polar night with ice-lit
/// slate tiles, not an inversion of the light board.
public enum ZM {
    static func hex(_ v: UInt32, _ a: Double = 1) -> Color {
        Color(.sRGB, red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255,
              blue: Double(v & 0xFF) / 255, opacity: a)
    }

    // ground
    public static let ground1 = Color.vk(hex(0x0B121A), light: hex(ZMLook.classic ? 0xEAF0F5 : 0xF7F1E8))
    public static let ground2 = Color.vk(hex(0x111C27), light: hex(ZMLook.classic ? 0xD9E3EB : 0xE9E4DE))
    static let groundGlow = Color.vk(hex(0x8DBBE0, 0.16), light: hex(0xFFE9D2))   // the warm light at the top of a page
    // surfaces
    public static let milk = Color.vk(hex(0x16212D), light: hex(ZMLook.classic ? 0xF8FBFD : 0xFFFCF6))
    public static let milkEdge = Color.vk(.white.opacity(0.09), light: .white)
    public static let milkShade = Color.vk(.black.opacity(0.35), light: hex(0x5A7690, 0.10))
    public static let slateA = Color.vk(hex(0xBFD5E6), light: hex(0x2B4760))
    public static let slateB = Color.vk(hex(0xE7F1F8), light: hex(0x42657F))
    public static let sunk = Color.vk(hex(0x0E1822), light: hex(ZMLook.classic ? 0xE4ECF2 : 0xF1EBE1))   // a well inside a tile
    // ink
    public static let ink = Color.vk(hex(0xEEF4F8), light: hex(0x122131))
    public static let ink2 = Color.vk(hex(0xA7B7C4), light: hex(0x46596A))
    public static let ink3 = Color.vk(hex(0x75879A), light: hex(0x6E7F8E))
    public static let onSlate = Color.vk(hex(0x10243A), light: hex(0xF2F8FC))
    public static let onSlate2 = Color.vk(hex(0x3C5871), light: hex(0xB6CBDB))
    // accent + data
    public static let glacier = Color.vk(hex(0x8DBBE0), light: hex(0x3F7CAE))
    /// A tinted tile's surface: the accent at a whisper (a clean ice blue on the warm board).
    static let ice = Color.vk(hex(0x243445), light: hex(0xE2ECF4))
    public static let glacierSoft = Color.vk(hex(0x8DBBE0, 0.16), light: hex(0x3F7CAE, 0.12))
    public static let frost = Color.vk(hex(0x2A3A4B), light: hex(0xC9D7E3))
    public static let hairline = Color.vk(.white.opacity(0.08), light: hex(0x1E3A52, 0.10))
    public static let good = Color.vk(hex(0x7CC7B2), light: hex(0x3D8F7B))
    /// Toward a limit, off the usual: red (round 3), so it never reads as the food topic's peach.
    public static let watch = ZMLook.classic ? Color.vk(hex(0xE6A882), light: hex(0xB9714C)) : Color.vk(hex(0xF08F86), light: hex(0xC0453F))
    public static let steel = Color.vk(hex(0x9FB3C6), light: hex(0x7890A6))   // second data series

    // shape + space
    public static let radius: CGFloat = 22
    public static let radiusSmall: CGFloat = 18
    public static let gap: CGFloat = 10
    public static let margin: CGFloat = 16
    public static let navHeight: CGFloat = 60
    /// Room under a page's last tile so it clears the floating bar.
    public static let bottomClearance: CGFloat = 132
}

// MARK: - the five pastels

/// A topic and its pastel (round 3): the same topic wears the same colour on every page, the blues stay dominant.
/// `wash` is a tile's surface, `ink` its glyphs, bars and small words (≥ 4.5:1 on the wash and on milk), `glow` the
/// light of the figure. Water, weight and health values have no topic: they stay blue.
public enum ZMTopic: String, CaseIterable, Sendable {
    /// Alvás: lavender · Étel: peach · Mozgás: mint · Hangulat és Napló: rose · Energia: butter.
    case sleep, food, move, mood, energy

    typealias Tones = (wash: UInt32, washDark: UInt32, ink: UInt32, inkDark: UInt32, glow: UInt32)
    var tones: Tones {
        switch self {
        case .sleep: (0xE3DCF4, 0x272A45, 0x62549C, 0xC6BCEE, 0xB9A8F0)
        case .food: (0xFADFCB, 0x2F2B31, 0x98512B, 0xF2C3A4, 0xF7B78F)
        case .move: (0xD3EADD, 0x1A3036, 0x2C6D56, 0xA6DCC6, 0x8FE0BF)
        case .mood: (0xF6D7DC, 0x302A39, 0x974A60, 0xF0BAC6, 0xF3A6B6)
        case .energy: (0xFAEFCC, 0x29303A, 0x76590E, 0xEDD593, 0xF8D97E)
        }
    }
    public var wash: Color { ZMLook.classic ? ZM.milk : Color.vk(ZM.hex(tones.washDark), light: ZM.hex(tones.wash)) }
    public var ink: Color { ZMLook.classic ? ZM.glacier : Color.vk(ZM.hex(tones.inkDark), light: ZM.hex(tones.ink)) }
    /// The topic's mark on a slate tile (dark in light mode, ice-light in dark mode).
    public var onSlate: Color { ZMLook.classic ? ZM.onSlate2 : Color.vk(ZM.hex(tones.ink), light: ZM.hex(tones.glow)) }
    public var glow: Color { ZM.hex(tones.glow) }
}

// MARK: - ink that knows what it sits on

private struct ZMOnSlateKey: EnvironmentKey { static let defaultValue = false }
private struct ZMTopicKey: EnvironmentKey { static let defaultValue: ZMTopic? = nil }

public extension EnvironmentValues {
    /// True inside a slate tile: the kit's text and instruments switch to the on-slate inks.
    var zmOnSlate: Bool {
        get { self[ZMOnSlateKey.self] }
        set { self[ZMOnSlateKey.self] = newValue }
    }
    /// The topic of the pastel tile around (`ZMTile(.topic(…))` sets it): the kit's accent becomes the topic's ink.
    var zmTopic: ZMTopic? {
        get { self[ZMTopicKey.self] }
        set { self[ZMTopicKey.self] = newValue }
    }
}

public enum ZMInk: Sendable { case primary, secondary, tertiary, accent }

private struct ZMInkModifier: ViewModifier {
    let ink: ZMInk
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    func body(content: Content) -> some View {
        content.foregroundStyle(ink == .accent ? ZM.accent(onSlate: onSlate, topic: topic) : ZM.ink(ink, onSlate: onSlate))
    }
}

public extension View {
    /// Text colour from the kit, right on milk and on slate alike.
    func zmInk(_ ink: ZMInk = .primary) -> some View { modifier(ZMInkModifier(ink: ink)) }
}

public extension ZM {
    /// The accent where it stands: the topic's ink on a pastel tile, the on-slate ink on slate, glacier elsewhere.
    static func accent(onSlate: Bool, topic: ZMTopic?) -> Color {
        if !onSlate, let topic { return topic.ink }
        return ink(.accent, onSlate: onSlate)
    }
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
