import SwiftUI

/// Napkelte look (spec docs/superpowers/specs/2026-11-10-boop-napkelte-design.md §4.1): a near-black ground, colour only in
/// the painted backdrop and the orbs, everything else white on glass.
public enum NK {
    /// The one gold in the app. It belongs to **records and nothing else** — the moment it marks a second
    /// thing it stops meaning "you have never done this before".
    public static let gold = Color(hex: 0xF2C94C)

    /// The two verdict colours of the set table: a set that met the plan or beat it, and one that fell short
    /// (owner, 2026-11-17). They say only how a set went **against what was asked** — never whether the day
    /// was good — so they are the warm green and the warm red of this world, not a traffic light.
    public static let good = Color(hex: 0x7FC08A)
    public static let under = Color(hex: 0xE2695C)

    public static let ground = Color.vk(Color(hex: 0x0D1218), light: VK.ground)

    /// The page never goes black: the deepest shade of the hue, as a soft vertical gradient (top, middle, bottom).
    public static func deepGround(_ h: Hue) -> [Color] {
        deepGround(.hue(h))
    }

    /// The deep ground under a sky (a metric's hue, or a mood sky such as kímélő's calm).
    public static func deepGround(_ s: NKSky) -> [Color] {
        let dark = Color(hex: 0x0D1218), light = Color(red: 0.941, green: 0.941, blue: 0.961)
        // light mode (§13): the sky's hue only as a faint wash over the light ground, never a muddy mid-tone
        return [Color.vk(s.top.mix(with: dark, by: 0.55), light: s.top.mix(with: light, by: 0.86)),
                Color.vk(s.top.mix(with: dark, by: 0.78), light: s.top.mix(with: light, by: 0.94)),
                Color.vk(s.top.mix(with: dark, by: 0.7), light: s.top.mix(with: light, by: 0.92))]
    }
}

/// What a painted backdrop is drawn with: a metric's colour world, or a mood sky. The evening's dusk is the Pulzus
/// sky (`.hue(.pulzus)`); kímélő mód has its own calm grey-blue (spec §10, spike `FrameMaiMode`). The orbs keep their
/// hues either way — a mood changes only the sky and the ground under it.
public enum NKSky: Hashable, Sendable {
    case hue(Hue)
    /// Kímélő mód: grey-blue sky over a pale sage horizon.
    case calm
    /// A room page's own sky (`Hue.roomSky`): lighter than the orb's world where the owner asked for it (#122).
    case room(Hue)

    /// Sky gradient: top, middle, horizon.
    public var colors: [Color] {
        switch self {
        case .hue(let h): h.sky
        case .room(let h): h.roomSky
        case .calm: [Color(hex: 0x2A3A4E), Color(hex: 0x6E8FA0), Color(hex: 0xD6E4DC)]
        }
    }

    /// The sky's dark top, the base of the deep ground.
    public var top: Color {
        switch self {
        case .hue(let h): h.top
        case .room(let h): h.roomTop
        case .calm: Color(hex: 0x1E3040)
        }
    }

    /// Seeds the ridge shapes, so a sky always has the same land.
    var seed: Double {
        switch self {
        case .hue(let h), .room(let h): Double(h.rawValue) * 0.9
        case .calm: 4.6
        }
    }
}

/// The five metrics and their colour worlds, in display order. "Készenlét" is called Forma (owner, 2026-11-10).
public enum Hue: Int, CaseIterable, Sendable {
    case forma, alvas, mozgas, fuel, pulzus
    /// The two areas of the life dashboard that have no metric behind them yet (L1/L4): they are colour worlds
    /// first — the ring already paints their orbs — so their pages can be built before their data exists.
    case penz, level
    /// Súly — the ninth area (owner 2026-11-24, `mezo-r36n9.158`): the weight course, in its own warm gold world
    /// (a brass scale), the one colour the ring did not have yet.
    case suly
    /// Évad — the tenth area (spike 2026-11-27, `mezo-r36n9.196`): the season, in its own evening-violet world
    /// (dusk plum over an apricot horizon), distinct from Forma's indigo-pink.
    case evad
    /// Sport — the eleventh area (owner 2026-11-27, `mezo-r36n9.188`, decisions #124–#128): volleyball and the other
    /// sports beside the gym, in an evening court-light coral world (navy dusk over a coral sun).
    case sport

    /// The five metric worlds; `Hue.allCases` includes Pénz and Levél, which have no metric.
    public static let metrics: [Hue] = [.forma, .alvas, .mozgas, .fuel, .pulzus]

    public var name: String { ["Forma", "Alvás", "Mozgás", "Fuel", "Pulzus", "Pénz", "Levél", "Súly", "Rutin", "Sport"][rawValue] }

    /// Sky gradient: top, middle, horizon.
    public var sky: [Color] {
        switch self {
        case .forma: [Color(hex: 0x24308A), Color(hex: 0x6A6FE0), Color(hex: 0xF3B7CF)]
        case .alvas: [Color(hex: 0x0A2152), Color(hex: 0x2C6CC4), Color(hex: 0x9FD6F5)]
        case .mozgas: [Color(hex: 0x2F57B0), Color(hex: 0xF09A55), Color(hex: 0xFFD98C)]
        case .fuel: [Color(hex: 0x15567A), Color(hex: 0x4FB9A2), Color(hex: 0xE9F3B4)]
        case .pulzus: [Color(hex: 0x45277A), Color(hex: 0xD86E9C), Color(hex: 0xFFC6A6)]
        case .penz: [Color(hex: 0x0C3A24), Color(hex: 0x2E8B57), Color(hex: 0xE4F3B8)]
        case .level: [Color(hex: 0x1E1A4A), Color(hex: 0x5B4BC4), Color(hex: 0xBFD9F5)]
        case .suly: [Color(hex: 0x3A2606), Color(hex: 0xC9901E), Color(hex: 0xFFE9A8)]
        case .evad: [Color(hex: 0x2A1242), Color(hex: 0x8A4FB8), Color(hex: 0xF4B48E)]
        case .sport: [Color(hex: 0x1C2350), Color(hex: 0xD9513F), Color(hex: 0xFFC4A0)]
        }
    }

    /// The orb shader's four colours (always four: three crash the shader).
    public var orb: [Color] {
        switch self {
        case .forma: [Color(hex: 0x2A1E6E), Color(hex: 0x6A4FD8), Color(hex: 0x9FB8FF), Color(hex: 0xF08BB4)]
        case .alvas: [Color(hex: 0x0B2C4F), Color(hex: 0x2A78C8), Color(hex: 0x8ED0F7), Color(hex: 0x6FD3B0)]
        case .mozgas: [Color(hex: 0x6B2A0E), Color(hex: 0xE0702E), Color(hex: 0xF7C27A), Color(hex: 0xF0508C)]
        case .fuel: [Color(hex: 0x0E3B2E), Color(hex: 0x2E9C74), Color(hex: 0xA6E8C8), Color(hex: 0xF4C860)]
        case .pulzus: [Color(hex: 0x5A0F2E), Color(hex: 0xD8467A), Color(hex: 0xF7A8C4), Color(hex: 0xF7C27A)]
        case .penz: [Color(hex: 0x0C2B1A), Color(hex: 0x2E8B57), Color(hex: 0xBFE8A8), Color(hex: 0xF2C94C)]
        case .level: [Color(hex: 0x1E1A4A), Color(hex: 0x5B4BC4), Color(hex: 0xB3A8F5), Color(hex: 0x7FD8E8)]
        case .suly: [Color(hex: 0x3B2606), Color(hex: 0xCF9426), Color(hex: 0xF4DB8C), Color(hex: 0xFFF6D2)]
        case .evad: [Color(hex: 0x2E0F3E), Color(hex: 0x9440AE), Color(hex: 0xF4B48E), Color(hex: 0xE7A2E6)]
        case .sport: [Color(hex: 0x3A0F14), Color(hex: 0xD9453A), Color(hex: 0xFF9E7A), Color(hex: 0xFFD7B0)]
        }
    }

    /// Glow around the orb, the path's lit line, floating lights.
    public var glow: Color {
        [Color(hex: 0x8B6CF0), Color(hex: 0x4BA8E6), Color(hex: 0xF29A4A), Color(hex: 0x4CC79A), Color(hex: 0xF06A9A),
         Color(hex: 0x5FD08A), Color(hex: 0x8E82F0), Color(hex: 0xE6B33A), Color(hex: 0xC77DE0),
         Color(hex: 0xF2674F)][rawValue]
    }

    /// The glow as small text (light mode, §13): the glow itself in dark, a deeper shade that reads on the light ground.
    public var glowText: Color { Color.vk(glow, light: glow.mix(with: .black, by: 0.38)) }

    /// The sky of the hue's own room pages: the Étel room is lighter and less saturated than the Fuel orb's world
    /// (owner, „világos 2”, decision #122); every other room paints with `sky`.
    public var roomSky: [Color] {
        switch self {
        case .fuel: [Color(hex: 0x4A8796), Color(hex: 0xA8D9CB), Color(hex: 0xF6F9E8)]
        // The Edzés room (owner, the spike's lighter step 2, decision #129): softer than the Mozgás orb's world.
        case .mozgas: [Color(hex: 0x5C7FC0), Color(hex: 0xF4BC8E), Color(hex: 0xFFEFCB)]
        default: sky
        }
    }

    /// The dark top under `roomSky`.
    public var roomTop: Color {
        switch self {
        case .fuel: Color(hex: 0x3D5F5C)
        case .mozgas: Color(hex: 0x34507E)
        default: top
        }
    }

    /// The hue's dark top, the base of the deep ground.
    public var top: Color {
        [Color(hex: 0x2E2470), Color(hex: 0x0F3552), Color(hex: 0x4A2810), Color(hex: 0x123F33), Color(hex: 0x4A1630),
         Color(hex: 0x0C2B1A), Color(hex: 0x1E1A4A), Color(hex: 0x3A2606), Color(hex: 0x2A1242),
         Color(hex: 0x3A1216)][rawValue]
    }
}

public extension Font {
    /// Headlines and Boop's voice (system New York).
    static func nkSerif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .serif) }
    /// Labels and eyebrows: monospaced caps.
    static func nkMono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight, design: .monospaced) }
    /// Numbers: Outfit Light.
    static func nkNumber(_ size: CGFloat) -> Font { .custom(Lagy.outfitFamily, size: size).weight(.light) }
}

/// A system font (sans, serif or mono) whose size follows the user's text size setting (Dynamic Type), relative to body.
struct NKScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let weight: Font.Weight, design: Font.Design
    init(size: CGFloat, weight: Font.Weight, design: Font.Design) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight; self.design = design
    }
    func body(content: Content) -> some View { content.font(.system(size: size, weight: weight, design: design)) }
}

public extension View {
    /// Napkelte text: `design: .serif` for headlines and Boop's voice, `.monospaced` for labels, default for body.
    func nkFont(_ size: CGFloat, _ weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(NKScaledFont(size: size, weight: weight, design: design))
    }
}
