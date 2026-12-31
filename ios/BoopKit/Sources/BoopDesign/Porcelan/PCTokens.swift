import SwiftUI

// ATLAS · Porcelán (design experiment mezo-r36n9.438) — the tokens. Creative direction:
// docs/superpowers/research/atlas-porcelan/01-kreativ-irany.md. The app is always dark
// (mezo-r36n9.548): `Color.vk` answers with the dark half of every pair; the light halves are history.

/// The Porcelán palette, shape and spacing.
public enum PC {
    static func hex(_ v: UInt32, _ alpha: Double = 1) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
            .opacity(alpha)
    }
    static func pair(_ light: UInt32, _ dark: UInt32) -> Color { Color.vk(hex(dark), light: hex(light)) }

    // ground: ONE for all five pages — a warm white with a breath of blue from the top-left and of peach from the
    // bottom-right (round 7, owner 2026-12-17); in the dark one deep blue ink
    public static let ground = pair(0xFAF9F7, 0x121A26)
    public static let washCool = pair(0xD7EBFC, 0x19324B)
    public static let washWarm = pair(0xFFEADE, 0x311F19)

    // surfaces
    public static let tile = pair(0xFFFFFF, 0x1E2836)
    public static let tileLow = pair(0xFCFBFA, 0x19222F)
    public static let well = Color.black.opacity(0.28)
    /// The pressed-in surface where transparency is reduced.
    static let wellSolid = hex(0x0C121B)
    public static let hairline = Color.vk(.white.opacity(0.08), light: hex(0x1B2A3A, 0.09))
    public static let rim = Color.vk(.white.opacity(0.14), light: .white)

    // ink
    public static let ink = pair(0x1B2A3A, 0xEAF0F6)
    public static let ink2 = pair(0x4B5A6B, 0xD0DAE4)
    public static let ink3 = pair(0x5E6C7C, 0xC1CBD7)

    // the one action colour
    public static let action = pair(0x0B857F, 0x2CC5B6)
    public static let actionGlow = pair(0x19B3A6, 0x5FE0D2)
    public static let onAction = pair(0xFFFFFF, 0x06201E)
    /// The action colour as small text on a tile (AA in dark and light).
    public static let actionText = pair(0x0A746F, 0x4FD6C8)
    /// A faint action tint: the selected tab's seat, a chosen chip's ground.
    public static let actionSoft = Color.vk(hex(0x2CC5B6, 0.16), light: hex(0x0B857F, 0.10))

    // The five area hues: the same lightness and chroma (OKLCH 0.70 / 0.115; honey a step lighter, as yellow must be),
    // only the hue turns — so no area outshouts another and all sit on the one ground.
    static let teal = pair(0x27B5A9, 0x5BCDC1), tealText = pair(0x015D56, 0x9CE0D8), tealTint = pair(0xD8F4F0, 0x13363E)
    // SPIKE (mezo-r36n9.607.1): a sixth hue for Párom, the rose turned to pink at the same lightness and chroma.
    static let blush = pair(0xD67FA2, 0xED9BBB), blushText = pair(0x773853, 0xF8BFD3), blushTint = pair(0xFEE6EE, 0x412831)
    static let honey = pair(0xDDA741, 0xDBB066), honeyText = pair(0x694900, 0xE9CD9D), honeyTint = pair(0xF9EBD4, 0x3B2E18)
    static let blue = pair(0x64A3E3, 0x83BDF8), blueText = pair(0x205282, 0xAFD5FE), blueTint = pair(0xE0EFFE, 0x203244)
    static let rose = pair(0xDB8469, 0xF2A086), roseText = pair(0x7B3B27, 0xFBC2B0), roseTint = pair(0xFFE7E0, 0x422921)
    static let violet = pair(0xA98DDB, 0xC2A8F1), violetText = pair(0x58427C, 0xD8C7F9), violetTint = pair(0xF0E9FF, 0x332C42)

    // temperature
    public static let warm = pair(0xF0B7A3, 0xF2A086)
    public static let warmDeep = roseText
    public static let warmSoft = rose.opacity(0.18)
    public static let cool = pair(0x8AD3CB, 0x5BCDC1)
    public static let coolDeep = tealText
    public static let coolSoft = teal.opacity(0.18)
    public static let coral = rose

    // data
    public static let recovery = teal
    public static let load = rose
    public static let sleep = violet
    public static let protein = rose
    public static let carbs = honey
    public static let fat = blue
    public static let better = pair(0x1F9D6B, 0x45C990)
    public static let worse = pair(0xD9534A, 0xFF7B70)
    /// The bad mark as words (a destructive button): deep enough for 4.5 : 1 on a white tile.
    public static let worseText = pair(0xB3362E, 0xFF8A80)

    /// Shadows are blue-grey, never black, so a tile lifts off the porcelain instead of dirtying it.
    /// The glaze's highlight over a pastel card.
    public static let sheen = Color.vk(.white.opacity(0.05), light: .white.opacity(0.55))
    /// The light a raised surface throws back on its upper-left side.
    public static let glow = Color.vk(.white.opacity(0.045), light: .white.opacity(0.95))
    public static func shade(_ opacity: Double) -> Color {
        Color.vk(.black.opacity(opacity * 2.2), light: hex(0x26405C, opacity))
    }

    /// The empty part of a measure that stands in a well: the well's own colour would hide it.
    public static let grooveInWell = Color.white.opacity(0.11)

    // shape and spacing (4-pt grid)
    public static let tileRadius: CGFloat = 20
    public static let wellRadius: CGFloat = 15
    public static let smallRadius: CGFloat = 14
    public static let margin: CGFloat = 20
    public static let groupGap: CGFloat = 28
    public static let gap: CGFloat = 12
    public static let tilePadding: CGFloat = 18
}

/// A data hue as a pair: the strong end for marks, a deep end for small text on a tile.
public struct PCHue: Sendable, Equatable {
    public let strong: Color
    public let soft: Color
    public let text: Color
    /// The pastel a whole card wears in this hue (`PCTile(tint:)`).
    public let tint: Color
    public init(strong: Color, soft: Color, text: Color, tint: Color? = nil) {
        self.strong = strong; self.soft = soft; self.text = text; self.tint = tint ?? soft
    }

    /// Ma · Regeneráció.
    public static let recovery = PCHue(strong: PC.teal, soft: PC.teal.opacity(0.18), text: PC.tealText, tint: PC.tealTint)
    /// Edzés · Terhelés.
    public static let load = PCHue(strong: PC.rose, soft: PC.rose.opacity(0.18), text: PC.roseText, tint: PC.roseTint)
    /// Étel.
    public static let food = PCHue(strong: PC.honey, soft: PC.honey.opacity(0.20), text: PC.honeyText, tint: PC.honeyTint)
    /// Napló.
    public static let sky = PCHue(strong: PC.blue, soft: PC.blue.opacity(0.18), text: PC.blueText, tint: PC.blueTint)
    /// Test · Alvás.
    public static let lavender = PCHue(strong: PC.violet, soft: PC.violet.opacity(0.18), text: PC.violetText, tint: PC.violetTint)
    public static let sleep = lavender
    /// SPIKE (mezo-r36n9.607.1): Párom.
    public static let blush = PCHue(strong: PC.blush, soft: PC.blush.opacity(0.18), text: PC.blushText, tint: PC.blushTint)
    /// The three macros borrow from the five: no sixth colour.
    public static let protein = load
    public static let carbs = food
    public static let fat = sky

    public static let action = PCHue(strong: PC.action, soft: PC.actionSoft, text: PC.actionText, tint: PC.tealTint)
    public static let neutral = PCHue(strong: PC.ink3, soft: PC.well, text: PC.ink2)
}

/// What a page wears: its own hue (the menu's and the week's seat, the lead card, its marks) on the one shared ground.
/// Only `hue` differs between pages (round 7): the ground, washes and surfaces are the same everywhere.
public struct PCSkin: Sendable {
    public let hue: PCHue
    public let ground: Color
    public let washA: Color
    public let washB: Color
    public let tile: Color
    public let tileLow: Color
    public let well: Color

    private static func page(_ hue: PCHue) -> PCSkin {
        PCSkin(hue: hue, ground: PC.ground, washA: PC.washCool, washB: PC.washWarm, tile: PC.tile, tileLow: PC.tileLow, well: PC.well)
    }
    public static let ma = page(.recovery)
    public static let etel = page(.food)
    public static let naplo = page(.sky)
    public static let edzes = page(.load)
    public static let test = page(.lavender)
    /// SPIKE (mezo-r36n9.607.1): Párom.
    public static let parom = page(.blush)
}

private struct PCSkinKey: EnvironmentKey { static let defaultValue = PCSkin.ma }
public extension EnvironmentValues {
    /// The page's skin; every Porcelán surface reads it, sub-pages and sheets inherit it.
    var pcSkin: PCSkin { get { self[PCSkinKey.self] } set { self[PCSkinKey.self] = newValue } }
    /// The track of dials and bars on a pastel card: plain shade, so a mint page never shows through a honey card.
    /// nil = the page's own well.
    var pcGroove: Color? { get { self[PCGrooveKey.self] } set { self[PCGrooveKey.self] = newValue } }
}

/// Which way a page's ground leans: the first weight is the page's own wash, the second the companion's.
public enum PCLean: Sendable, Equatable {
    case balanced, warm, cool, pale
    /// A live lean for Ma: 0 = fully cool (recovered), 1 = fully warm (loaded).
    case live(Double)

    var weights: (cool: Double, warm: Double) {
        switch self {
        case .balanced: return (1.0, 0.80)
        case .warm: return (1.0, 1.0)
        case .cool: return (1.0, 0.55)
        case .pale: return (0.80, 0.60)
        case .live(let t):
            let x = min(max(t, 0), 1)
            return (1.0 - 0.35 * x, 0.45 + 0.55 * x)
        }
    }
}

/// Porcelán's type: Outfit for the wordmark, display lines and every number; the system face for running text.
public enum PCFont {
    public static func display(_ size: CGFloat, _ weight: Font.Weight = .semibold, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    public static func number(_ size: CGFloat, _ weight: Font.Weight = .medium, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight).monospacedDigit()
    }
    /// The page name in the header.
    public static let page = display(34, .semibold, relativeTo: .largeTitle)
    /// A group's title.
    public static let group = display(21, .semibold, relativeTo: .title3)
    /// A tile's own title.
    public static let tile = Font.system(.headline, design: .rounded).weight(.semibold)
    public static let body = Font.system(.subheadline)
    public static let bodyStrong = Font.system(.subheadline).weight(.semibold)
    /// The small quiet label over a number.
    public static let label = Font.system(.caption).weight(.semibold)
    public static let footnote = Font.system(.footnote)
}

/// Porcelán's motion words. Reduce Motion callers swap travel for a fade (`PCMotion.fade`).
public enum PCMotion {
    /// Press, toggle, a chip changing: 0.14 s.
    public static let micro = Animation.snappy(duration: 0.14)
    /// A value changing in place, a section opening: 0.26 s.
    public static let component = Animation.smooth(duration: 0.26)
    /// A tab change, the bar's morph, a page arriving: a spring that can be turned round mid-way.
    public static let navigate = Animation.spring(response: 0.38, dampingFraction: 0.84)
    /// A gesture letting go: keeps its velocity.
    public static let settle = Animation.interpolatingSpring(mass: 1, stiffness: 170, damping: 22)
    /// The bottom bar folding and opening on scroll: long enough to follow with the eye.
    public static let fold = Animation.smooth(duration: 0.55)
    /// The Reduce Motion answer to everything above.
    public static let fade = Animation.easeInOut(duration: 0.18)
}

public extension View {
    /// The small quiet label: caption, semibold, tracked.
    func pcLabel(_ color: Color = PC.ink3) -> some View {
        font(PCFont.label).tracking(0.6).textCase(.uppercase).foregroundStyle(color)
    }
}

private struct PCGrooveKey: EnvironmentKey { static let defaultValue: Color? = nil }
