import SwiftUI

// Pára — the world seen through misted glass (look experiment, mezo-r36n9.431).
//
// One rule carries the whole look: the photograph behind is the weather, frosted glass holds what you read,
// and exactly ONE solid porcelain tile per screen holds what you do now. Type is thin and white on glass,
// dark on porcelain. Colour lives in the mist (one tone per main page) and in small accents — never in chrome.

/// The five main pages each have their own tone of the same mist (owner 2026-12-13: „egy köd, öt árnyalat").
public enum PRTone: String, CaseIterable, Sendable, Identifiable {
    case ma, etel, naplo, edzes, test
    public var id: String { rawValue }

    /// The glass tint by day: deep enough that white body text reaches 4.5 : 1 on it.
    public var day: Color {
        switch self {
        case .ma: Color(hex: 0x55718A)      // steel dawn
        case .etel: Color(hex: 0x5B7A68)    // sage garden
        case .naplo: Color(hex: 0x5F6494)   // indigo dusk
        case .edzes: Color(hex: 0x8A6F55)   // amber light in fog
        case .test: Color(hex: 0x3F7479)    // petrol water
        }
    }
    /// The glass tint by night.
    public var night: Color {
        switch self {
        case .ma: Color(hex: 0x1B2836)
        case .etel: Color(hex: 0x1A2A23)
        case .naplo: Color(hex: 0x1F2140)
        case .edzes: Color(hex: 0x2E2219)
        case .test: Color(hex: 0x12292C)
        }
    }
    /// The small coloured things: the dial's knob ring, week marks, the selected chip.
    public var accent: Color {
        switch self {
        case .ma: Color(hex: 0x9CCBEA)
        case .etel: Color(hex: 0xA6D6A4)
        case .naplo: Color(hex: 0xB9B7F7)
        case .edzes: Color(hex: 0xF4C08A)
        case .test: Color(hex: 0x8ADAD6)
        }
    }
    /// The accent as ink on porcelain (AA on the porcelain white).
    public var accentInk: Color {
        switch self {
        case .ma: Color(hex: 0x2C5F82)
        case .etel: Color(hex: 0x2F6B45)
        case .naplo: Color(hex: 0x4A4AA8)
        case .edzes: Color(hex: 0x8A531B)
        case .test: Color(hex: 0x1F6B70)
        }
    }
    /// The backdrop's own gradient (used alone when no photograph is bundled, and under it while it loads).
    public func sky(day: Bool) -> [Color] {
        switch (self, day) {
        case (.ma, true): [Color(hex: 0xA9BDCC), Color(hex: 0x6F8CA3), Color(hex: 0x4A657C)]
        case (.ma, false): [Color(hex: 0x24364A), Color(hex: 0x15212E), Color(hex: 0x0C141D)]
        case (.etel, true): [Color(hex: 0xB4C6B5), Color(hex: 0x779683), Color(hex: 0x4E6C5B)]
        case (.etel, false): [Color(hex: 0x21372D), Color(hex: 0x14221C), Color(hex: 0x0B1511)]
        case (.naplo, true): [Color(hex: 0xB5B6D6), Color(hex: 0x7B80AE), Color(hex: 0x525787)]
        case (.naplo, false): [Color(hex: 0x2A2C55), Color(hex: 0x181A36), Color(hex: 0x0E0F22)]
        case (.edzes, true): [Color(hex: 0xD9C3A8), Color(hex: 0xA98C6E), Color(hex: 0x76604B)]
        case (.edzes, false): [Color(hex: 0x40301F), Color(hex: 0x241B13), Color(hex: 0x130E0A)]
        case (.test, true): [Color(hex: 0xA5C9C9), Color(hex: 0x5E9499), Color(hex: 0x35676C)]
        case (.test, false): [Color(hex: 0x17383C), Color(hex: 0x0F2427), Color(hex: 0x081517)]
        }
    }
    /// The bundled photograph's asset name (in the app's own catalogue; absent in the kit's previews).
    public func asset(day: Bool) -> String { "para-\(rawValue)-\(day ? "nap" : "ej")" }
}

public enum PR {
    // ── ink on glass (white family) ──────────────────────────────────────────────────────────────────────────
    public static let ink = Color.white
    public static let ink2 = Color.white.opacity(0.80)
    /// Tertiary: captions and units only (≥ 3 : 1 on the day tints).
    public static let ink3 = Color.white.opacity(0.62)
    public static let line = Color.white.opacity(0.22)
    public static let faint = Color.white.opacity(0.12)

    // ── porcelain (the one solid tile) ───────────────────────────────────────────────────────────────────────
    public static func porcelain(day: Bool) -> Color { day ? Color(hex: 0xF6F8FA) : Color(hex: 0xE2E7EC) }
    public static let onPorcelain = Color(hex: 0x121A22)
    public static let onPorcelain2 = Color(hex: 0x44515C)
    public static let onPorcelain3 = Color(hex: 0x5F6E7A)
    public static let porcelainLine = Color(hex: 0x121A22).opacity(0.10)

    // ── the brand accent: the teal pill of the reference ─────────────────────────────────────────────────────
    public static let teal = Color(hex: 0x2F7F8A)
    public static let tealSoft = Color(hex: 0x86C9CF)

    // ── meaning ──────────────────────────────────────────────────────────────────────────────────────────────
    public static let better = Color(hex: 0x8FE0B4)
    public static let worse = Color(hex: 0xFFB8A1)
    public static let betterInk = Color(hex: 0x1E7F55)
    public static let worseInk = Color(hex: 0xB5472E)
    public static let warn = Color(hex: 0xF6D58A)

    // scores (the app's three daily scores keep their families, softened into the mist)
    public static let terheles = Color(hex: 0xF4B77E)
    public static let regeneracio = Color(hex: 0x93DDB6)
    public static let alvas = Color(hex: 0xBDB5F8)
    // macros
    public static let protein = Color(hex: 0xF4AEBB)
    public static let carbs = Color(hex: 0xF4D592)
    public static let fat = Color(hex: 0xADCBF7)

    // ── weather on the glass (PRTexture): a breath, readable only on a second look ──
    /// Opacity of the rain-and-crumple layer on glass tiles (day / night mist) and on the porcelain tile.
    public static let rainGlass: Double = 0.30
    public static let rainGlassNight: Double = 0.34
    public static let rainPorcelain: Double = 0.30
    // ── the lifted light glass (the old porcelain, retired 2026-12-14): milky veil over the frost ──
    public static let liftVeilDay: Double = 0.09
    public static let liftVeilNight: Double = 0.12
    public static let liftShadeDay: Double = 0.24

    // ── space, shape ─────────────────────────────────────────────────────────────────────────────────────────
    /// Tiles sit close, like pebbles: the gap is small on purpose.
    public static let gap: CGFloat = 6
    public static let margin: CGFloat = 10
    public static let pad: CGFloat = 20
    public static let radius: CGFloat = 38
    public static let radiusSmall: CGFloat = 26
    public static let touch: CGFloat = 44

    public enum Space { public static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 20, xl: CGFloat = 32 }
}

// ── type ─────────────────────────────────────────────────────────────────────────────────────────────────────
public extension Font {
    /// Outfit at a size that follows Dynamic Type through the given text style.
    static func pr(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    /// The one big number of a screen.
    static let prDisplay = Font.pr(76, .light, relativeTo: .largeTitle)
    static let prNumber = Font.pr(44, .light, relativeTo: .largeTitle)
    static let prNumberSmall = Font.pr(28, .light, relativeTo: .title)
    static let prTitle = Font.pr(30, .light, relativeTo: .title)
    static let prHeadline = Font.pr(18, .medium, relativeTo: .headline)
    static let prBody = Font.pr(15.5, .regular, relativeTo: .body)
    static let prLabel = Font.pr(13.5, .regular, relativeTo: .subheadline)
    static let prCaption = Font.pr(11.5, .medium, relativeTo: .caption)
}

// ── motion ───────────────────────────────────────────────────────────────────────────────────────────────────
/// One spring family, three lengths. Nothing waits for an animation: every one retargets when interrupted.
public enum PRMotion {
    /// A press, a toggle, a tick: 100–180 ms.
    public static let micro = Animation.spring(duration: 0.16, bounce: 0)
    /// A tile opening, the bar folding, a chip moving: 180–300 ms.
    public static let component = Animation.spring(duration: 0.30, bounce: 0.14)
    /// A page changing, a detail opening: 250–400 ms.
    public static let navigation = Animation.spring(duration: 0.40, bounce: 0.06)
    /// A needle or a number finding its place.
    public static let settle = Animation.spring(duration: 0.75, bounce: 0.16)
    /// The calm answer under Reduce Motion: a short cross-fade.
    public static let still = Animation.easeOut(duration: 0.14)
    public static func stagger(_ index: Int) -> Double { min(0.04 * Double(index), 0.28) }
}

// ── environment ──────────────────────────────────────────────────────────────────────────────────────────────
extension EnvironmentValues {
    /// Day mist or night mist — the look's own light/dark (the system scheme stays dark so system glass and
    /// not-yet-redesigned pages keep white ink).
    @Entry public var prDay: Bool = false
    /// The page's tone.
    @Entry public var prTone: PRTone = .ma
    /// The screen's full size, for aligning the frosted copy of the backdrop under every tile.
    @Entry public var prCanvas: CGSize = .zero
    /// True on a dark-ink tile (none in the light-glass look: the porcelain kind is now a lifted glass with light ink).
    @Entry public var prOnPorcelain: Bool = false
    /// True on the lifted (light-glass) tile: ink stays light, only the primary pill turns teal.
    @Entry public var prLifted: Bool = false
}

public extension View {
    /// Picks the right animation for the user's motion setting.
    func prAnimation<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(PRMotionModifier(animation: animation, value: value))
    }
    /// White on glass, dark on porcelain — primary, secondary, tertiary.
    func prInk(_ level: Int = 1) -> some View { modifier(PRInkModifier(level: level)) }
}

private struct PRMotionModifier<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View { content.animation(reduce ? PRMotion.still : animation, value: value) }
}

private struct PRInkModifier: ViewModifier {
    let level: Int
    @Environment(\.prOnPorcelain) private var porcelain
    func body(content: Content) -> some View {
        content.foregroundStyle(porcelain
            ? (level == 1 ? PR.onPorcelain : level == 2 ? PR.onPorcelain2 : PR.onPorcelain3)
            : (level == 1 ? PR.ink : level == 2 ? PR.ink2 : PR.ink3))
    }
}
