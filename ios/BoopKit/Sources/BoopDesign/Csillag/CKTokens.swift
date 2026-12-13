import SwiftUI

/// **Csillagkép** — the tokens of the ATLAS „Constellation" look experiment (`mezo-r36n9.436`,
/// `docs/design_2.0/prototypes/atlas-csillagkep/00-irany-es-terv.md`). Night is the sky itself, day is the printed
/// star chart: every token answers in both, and neither is the other inverted.
///
/// Three rules the whole kit keeps: a point of light is a measured value, a line is a recognised connection, and
/// glow is spent on one thing per screen region.
public enum CK {
    // MARK: ground
    /// The top of the sky / the paper.
    public static let ground0 = Color.vk(Color(ck: 0x04060E), light: Color(ck: 0xF4F6FB))
    /// The bottom of the sky / the paper's shaded edge.
    public static let ground1 = Color.vk(Color(ck: 0x0A1022), light: Color(ck: 0xE8ECF6))
    /// A panel's fill (level 1).
    public static let panel = Color.vk(Color(ck: 0x111936).opacity(0.62), light: Color.white.opacity(0.84))
    /// A pressed or raised panel.
    public static let panelHi = Color.vk(Color(ck: 0x1A2448).opacity(0.78), light: Color.white)
    /// The floor of chrome (bar, compact header) where material is not used.
    public static let chrome = Color.vk(Color(ck: 0x0A0F22).opacity(0.86), light: Color(ck: 0xF7F8FC).opacity(0.90))

    // MARK: ink
    public static let ink = Color.vk(Color(ck: 0xF2F5FF), light: Color(ck: 0x0E1433))
    public static let ink2 = Color.vk(Color(ck: 0xA9B4D6), light: Color(ck: 0x46507A))
    public static let ink3 = Color.vk(Color(ck: 0x7682A8), light: Color(ck: 0x687298))
    public static let hairline = Color.vk(Color(ck: 0x9DB4FF).opacity(0.16), light: Color(ck: 0x1B2559).opacity(0.11))
    public static let track = Color.vk(Color(ck: 0x9DB4FF).opacity(0.13), light: Color(ck: 0x1B2559).opacity(0.10))
    /// Ink on a saturated light fill (the primary button, a lit chip): always the night ground.
    public static let onLight = Color(ck: 0x050816)

    // MARK: light — the one gradient (brand, selection, Atlas)
    public static let cyan = Color.vk(Color(ck: 0x45D9FF), light: Color(ck: 0x0886B5))
    public static let violet = Color.vk(Color(ck: 0x8E6BFF), light: Color(ck: 0x5B3FE0))
    public static var light: LinearGradient {
        LinearGradient(colors: [cyan, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    /// The brighter pair for fills that carry `onLight` ink (identical in both looks).
    public static var lightFill: LinearGradient {
        LinearGradient(colors: [Color(ck: 0x5FE0FF), Color(ck: 0xA18BFF)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    // MARK: data hues (flat, never mixed with each other)
    public static let mint = Color.vk(Color(ck: 0x57E6C1), light: Color(ck: 0x0B8F6E))
    public static let amber = Color.vk(Color(ck: 0xFFB86B), light: Color(ck: 0xB8650F))
    public static let gold = Color.vk(Color(ck: 0xFFD66B), light: Color(ck: 0x9C7400))
    public static let rose = Color.vk(Color(ck: 0xFF7EB6), light: Color(ck: 0xC8357B))
    public static let sleep = Color.vk(Color(ck: 0xA493FF), light: Color(ck: 0x5B3FE0))
    public static let sky = Color.vk(Color(ck: 0x6FB6FF), light: Color(ck: 0x1F6FD0))

    // MARK: space, shape
    public static let margin: CGFloat = 20
    public static let gap: CGFloat = 12
    public static let section: CGFloat = 32
    public static let chipRadius: CGFloat = 14
    public static let panelRadius: CGFloat = 22
    public static let heroRadius: CGFloat = 30
    public static let hit: CGFloat = 44

    // MARK: motion
    /// A touch answering (press, toggle, tick): ~140 ms.
    public static let micro: Animation = .easeOut(duration: 0.14)
    /// A component changing shape or place: ~300 ms, no overshoot to speak of.
    public static let component: Animation = .spring(response: 0.32, dampingFraction: 0.86)
    /// A navigation-sized move (bar fold, page change, hero settle): ~400 ms.
    public static let navigation: Animation = .spring(response: 0.42, dampingFraction: 0.88)
    /// A value drawing itself in (orbit arc, spark line).
    public static let draw: Animation = .spring(response: 0.7, dampingFraction: 0.9)
    /// Reduce Motion's answer to all of the above.
    public static let still: Animation = .easeInOut(duration: 0.18)

    public static func motion(_ a: Animation, reduce: Bool) -> Animation { reduce ? still : a }
}

/// A domain's colour and its plain name; pages pick one for their hero instrument and marks.
public struct CKHue: Sendable, Equatable {
    public let color: Color
    public init(_ color: Color) { self.color = color }

    public static let terheles = CKHue(CK.amber)
    public static let regeneracio = CKHue(CK.mint)
    public static let alvas = CKHue(CK.sleep)
    public static let etel = CKHue(CK.gold)
    public static let naplo = CKHue(CK.rose)
    public static let test = CKHue(CK.mint)
    public static let sport = CKHue(CK.sky)
    public static let atlas = CKHue(CK.cyan)
}

public extension Color {
    /// `0xRRGGBB`.
    init(ck hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - type

public extension Font {
    /// Outfit — page names, big numerals. Scales with Dynamic Type relative to `style`.
    static func ckDisplay(_ size: CGFloat, _ weight: Font.Weight = .light, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    /// Outfit at a fixed size — inside instruments whose geometry cannot grow (a dial's centre, the bar).
    static func ckFixed(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(Lagy.outfitFamily, fixedSize: size).weight(weight)
    }
}

public extension View {
    /// The small letterspaced label over a section or a value (11 pt at the default size, scales).
    func ckLabel(_ color: Color = CK.ink3) -> some View {
        font(.caption2.weight(.semibold)).tracking(1.3).textCase(.uppercase).foregroundStyle(color)
    }
    /// Body copy on the sky.
    func ckBody(_ color: Color = CK.ink2) -> some View {
        font(.subheadline).foregroundStyle(color).lineSpacing(2)
    }
}

// MARK: - look reading

/// Whether the view is on the night sky (dark) or the day chart (light).
public struct CKNight: Sendable {
    public let on: Bool
}

public extension EnvironmentValues {
    /// The Csillagkép look is active for this subtree (set by the experiment's shell; false everywhere else).
    @Entry var ckLook: Bool = false
    /// The settings behind the top row's gear (the shell hands in the account sheet); nil hides the gear.
    @Entry var ckSettings: CKEnvAction<Void>? = nil
}

/// A closure handed down the environment. Equal to any other, so a shell that hands in a fresh one on every update
/// does not redraw every page that reads it (a bare closure would).
public struct CKEnvAction<Input>: Equatable {
    let run: @MainActor (Input) -> Void
    public init(_ run: @escaping @MainActor (Input) -> Void) { self.run = run }
    @MainActor public func callAsFunction(_ input: Input) { run(input) }
    public static func == (a: CKEnvAction, b: CKEnvAction) -> Bool { true }
}

public extension CKEnvAction where Input == Void {
    @MainActor func callAsFunction() { run(()) }
}
