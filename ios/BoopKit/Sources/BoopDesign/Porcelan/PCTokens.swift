import SwiftUI

// ATLAS · Porcelán (design experiment mezo-r36n9.438) — the tokens. Creative direction:
// docs/superpowers/research/atlas-porcelan/01-kreativ-irany.md. Every colour answers in light and dark
// ("éji porcelán": deep teal ink, never black). Nothing here is read by the shipping look.

/// The Porcelán palette, shape and spacing.
public enum PC {
    static func hex(_ v: UInt32, _ alpha: Double = 1) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
            .opacity(alpha)
    }
    static func pair(_ light: UInt32, _ dark: UInt32) -> Color { Color.vk(hex(dark), light: hex(light)) }

    // ground
    public static let ground = pair(0xF3F7F6, 0x0F1D1E)
    public static let washCool = pair(0xCFEDE6, 0x12403D)
    public static let washWarm = pair(0xFBD9C6, 0x3A2620)

    // surfaces
    public static let tile = pair(0xFFFFFF, 0x1A2C2D)
    public static let tileLow = pair(0xF7FBFA, 0x162627)
    public static let well = pair(0xE7EFED, 0x0B1617)
    public static let hairline = Color.vk(.white.opacity(0.08), light: hex(0x10302E, 0.09))
    public static let rim = Color.vk(.white.opacity(0.14), light: .white)

    // ink
    public static let ink = pair(0x10302E, 0xEAF4F2)
    public static let ink2 = pair(0x48625F, 0xA9BFBC)
    public static let ink3 = pair(0x5A706D, 0x8BA19E)

    // the one action colour
    public static let action = pair(0x0B857F, 0x2CC5B6)
    public static let actionGlow = pair(0x19B3A6, 0x5FE0D2)
    public static let onAction = pair(0xFFFFFF, 0x06201E)
    /// The action colour as small text on a tile (AA in both looks).
    public static let actionText = pair(0x0A746F, 0x4FD6C8)
    /// A faint action tint: the selected tab's seat, a chosen chip's ground.
    public static let actionSoft = Color.vk(hex(0x2CC5B6, 0.16), light: hex(0x0B857F, 0.10))

    // temperature
    public static let warm = pair(0xF7B79A, 0xFF9A7A)
    public static let warmDeep = pair(0xB4472A, 0xFFB59C)
    public static let warmSoft = Color.vk(hex(0xFF9A7A, 0.16), light: hex(0xF7B79A, 0.30))
    public static let cool = pair(0x7FD3C5, 0x8FE0D0)
    public static let coolDeep = pair(0x0B6F63, 0xA6ECDF)
    public static let coolSoft = Color.vk(hex(0x8FE0D0, 0.14), light: hex(0x7FD3C5, 0.26))
    public static let coral = pair(0xEE7D5B, 0xFF8A68)

    // data
    public static let recovery = pair(0x2FB89A, 0x4FD6B8)
    public static let load = pair(0xF08A5D, 0xFF9E73)
    public static let sleep = pair(0x7C8FE0, 0x9AA9F2)
    public static let protein = pair(0xE86E8A, 0xF58DA5)
    public static let carbs = pair(0xF2B441, 0xF7C866)
    public static let fat = pair(0x6BA8F0, 0x8CBDF6)
    public static let better = pair(0x1F9D6B, 0x45C990)
    public static let worse = pair(0xD9534A, 0xFF7B70)

    /// Shadows are teal-grey, never black, so a tile lifts off the porcelain instead of dirtying it.
    /// The glaze's highlight over a pastel card.
    public static let sheen = Color.vk(.white.opacity(0.05), light: .white.opacity(0.55))
    /// The light a raised surface throws back on its upper-left side.
    public static let glow = Color.vk(.white.opacity(0.045), light: .white.opacity(0.95))
    public static func shade(_ opacity: Double) -> Color {
        Color.vk(.black.opacity(opacity * 2.2), light: hex(0x1B4A46, opacity))
    }

    // shape and spacing (4-pt grid)
    public static let tileRadius: CGFloat = 28
    public static let wellRadius: CGFloat = 20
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

    public static let recovery = PCHue(strong: PC.recovery, soft: PC.coolSoft, text: PC.coolDeep, tint: PC.pair(0xDDF2EA, 0x17332F))
    public static let load = PCHue(strong: PC.load, soft: PC.warmSoft, text: PC.warmDeep, tint: PC.pair(0xFCE4D8, 0x38241C))
    public static let sleep = PCHue(strong: PC.sleep, soft: Color.vk(PC.hex(0x9AA9F2, 0.16), light: PC.hex(0x7C8FE0, 0.16)),
                                    text: PC.pair(0x4254B8, 0xB7C2F7), tint: PC.pair(0xE5E8FB, 0x232844))
    public static let food = PCHue(strong: PC.carbs, soft: Color.vk(PC.hex(0xF7C866, 0.16), light: PC.hex(0xF2B441, 0.20)),
                                   text: PC.pair(0x7E5200, 0xF7D58A), tint: PC.pair(0xFBEFCF, 0x352B16))
    /// Napló's sky blue.
    public static let sky = PCHue(strong: PC.pair(0x5B9BD8, 0x86B9EC), soft: Color.vk(PC.hex(0x86B9EC, 0.16), light: PC.hex(0x5B9BD8, 0.16)),
                                  text: PC.pair(0x285F95, 0xABD0F4), tint: PC.pair(0xDFEDF9, 0x1A2D40))
    /// Test's lavender.
    public static let lavender = PCHue(strong: PC.pair(0x9583D6, 0xB3A5EC), soft: Color.vk(PC.hex(0xB3A5EC, 0.16), light: PC.hex(0x9583D6, 0.16)),
                                       text: PC.pair(0x5B489F, 0xCCC1F5), tint: PC.pair(0xEAE5F9, 0x2A2540))
    /// The three macros as pastels (Étel's tiles and bars).
    public static let protein = PCHue(strong: PC.protein, soft: PC.protein.opacity(0.16), text: PC.pair(0x9C2F4B, 0xF9B3C4), tint: PC.pair(0xFBE2E8, 0x3A1F27))
    public static let carbs = PCHue(strong: PC.carbs, soft: PC.carbs.opacity(0.18), text: PC.pair(0x7E5200, 0xF7D58A), tint: PC.pair(0xFBEFCF, 0x352B16))
    public static let fat = PCHue(strong: PC.fat, soft: PC.fat.opacity(0.16), text: PC.pair(0x285F95, 0xABD0F4), tint: PC.pair(0xDFEDF9, 0x1A2D40))

    public static let action = PCHue(strong: PC.action, soft: PC.actionSoft, text: PC.actionText, tint: PC.pair(0xDDF2EA, 0x17332F))
    public static let neutral = PCHue(strong: PC.ink3, soft: PC.well, text: PC.ink2)
}

/// What a page wears: its own hue (the tab's well, the week strip, the lead card) and a ground of the same family —
/// porcelain in the hue with two soft washes, the page's own from the top-left and a companion from the bottom-right.
/// The neutral surfaces follow the ground so a raised tile never looks cut from another page (owner, 2026-12-17).
public struct PCSkin: Sendable {
    public let hue: PCHue
    public let ground: Color
    public let washA: Color
    public let washB: Color
    public let tile: Color
    public let tileLow: Color
    public let well: Color

    public static let ma = PCSkin(hue: .recovery, ground: PC.pair(0xF0F8F5, 0x0F1D1E), washA: PC.pair(0xC3ECE0, 0x14453F),
                                  washB: PC.pair(0xFBD9C6, 0x3A2620), tile: PC.pair(0xFFFFFF, 0x1B2E2E), tileLow: PC.pair(0xF3FAF7, 0x152526),
                                  well: PC.pair(0xE1EEEA, 0x0A1516))
    public static let etel = PCSkin(hue: .food, ground: PC.pair(0xFCF8EE, 0x1B1810), washA: PC.pair(0xFBE5AE, 0x4A3A17),
                                    washB: PC.pair(0xFAD6C0, 0x3B231B), tile: PC.pair(0xFFFFFF, 0x2E291D), tileLow: PC.pair(0xFCF8EF, 0x252118),
                                    well: PC.pair(0xF1EADB, 0x120F09))
    public static let naplo = PCSkin(hue: .sky, ground: PC.pair(0xF1F6FB, 0x101923), washA: PC.pair(0xC2DDF5, 0x1B3D5E),
                                     washB: PC.pair(0xE3DBF6, 0x2A2547), tile: PC.pair(0xFFFFFF, 0x1D2A38), tileLow: PC.pair(0xF4F8FC, 0x17222E),
                                     well: PC.pair(0xE2EAF2, 0x0A1119))
    public static let edzes = PCSkin(hue: .load, ground: PC.pair(0xFDF5F1, 0x1E1512), washA: PC.pair(0xFBCDB7, 0x542D1F),
                                     washB: PC.pair(0xFBE6BD, 0x3B2F16), tile: PC.pair(0xFFFFFF, 0x32231E), tileLow: PC.pair(0xFDF6F2, 0x281C18),
                                     well: PC.pair(0xF4E7E0, 0x140D0B))
    public static let test = PCSkin(hue: .lavender, ground: PC.pair(0xF7F5FC, 0x161425), washA: PC.pair(0xD7CEF6, 0x352D60),
                                    washB: PC.pair(0xC9E8EC, 0x17383E), tile: PC.pair(0xFFFFFF, 0x262239), tileLow: PC.pair(0xF7F5FC, 0x1E1B2F),
                                    well: PC.pair(0xE9E6F3, 0x0E0C19))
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
    /// The Reduce Motion answer to everything above.
    /// The bottom bar folding and opening on scroll: long enough to follow with the eye.
    public static let fold = Animation.smooth(duration: 0.55)
    public static let fade = Animation.easeInOut(duration: 0.18)
    /// Lines of a page arriving one after the other.
    public static func stagger(_ index: Int) -> Animation { .smooth(duration: 0.34).delay(0.04 * Double(index)) }
}

public extension View {
    /// The small quiet label: caption, semibold, tracked.
    func pcLabel(_ color: Color = PC.ink3) -> some View {
        font(PCFont.label).tracking(0.6).textCase(.uppercase).foregroundStyle(color)
    }
}

private struct PCGrooveKey: EnvironmentKey { static let defaultValue: Color? = nil }
