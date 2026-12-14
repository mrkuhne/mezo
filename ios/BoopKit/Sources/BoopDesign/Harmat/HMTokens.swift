import SwiftUI

/// **Harmat** — the mint–peach milk-glass look of the Atlas design experiment (`mezo-r36n9.433`, direction in
/// `docs/superpowers/research/atlas-harmat/01-irany.md`). One material (milk glass), two accents (emerald = go / done /
/// recovery, coral = energy / load / attention), a ground whose warmth carries the day's balance. Every token answers
/// in light and dark through `Color.vk`, so the two looks are one system, not an inversion.
public enum HM {
    /// The look switch: `-atlas.look harmat` (or the stored default) opens the Harmat shell; anything else is the
    /// shipped app. Read once at launch: the experiment never changes the look under a running screen.
    public static let on: Bool = UserDefaults.standard.string(forKey: "atlas.look") == "harmat"

    // ink
    public static let ink = Color.vk(Color(hm: 0xF1F7F4), light: Color(hm: 0x1F2B29))
    public static let ink2 = Color.vk(Color(hm: 0xF1F7F4).opacity(0.72), light: Color(hm: 0x4E5B57))
    /// Small quiet text; AA on the light ground and on a panel.
    public static let ink3 = Color.vk(Color(hm: 0xF1F7F4).opacity(0.50), light: Color(hm: 0x67736F))
    /// Text and icons on a saturated fill (buttons, the picked day).
    public static let onFill = Color.white

    // emerald — go, done, recovery, the primary action
    public static let emerald = Color.vk(Color(hm: 0x5FD6A9), light: Color(hm: 0x2DB089))
    public static let emeraldFill = Color.vk(Color(hm: 0x25A97D), light: Color(hm: 0x229C79))
    public static let emeraldText = Color.vk(Color(hm: 0x7BE3BC), light: Color(hm: 0x0F7D5B))
    public static let mintSoft = Color.vk(Color(hm: 0x1E3D33), light: Color(hm: 0xD3F1E4))

    // coral — energy, load, kcal, attention
    public static let coral = Color.vk(Color(hm: 0xFF9A7B), light: Color(hm: 0xF2876A))
    public static let coralFill = Color.vk(Color(hm: 0xE06A4C), light: Color(hm: 0xE9694A))
    public static let coralText = Color.vk(Color(hm: 0xFFB199), light: Color(hm: 0xBF4A2B))
    /// The light ends of the two accents (the old kit's gradient partners under this look).
    public static let peachHi = Color.vk(Color(hm: 0xFFC2AD), light: Color(hm: 0xF8B39C))
    public static let mintHi = Color.vk(Color(hm: 0x9BE7C8), light: Color(hm: 0x6FD3AE))
    public static let peachSoft = Color.vk(Color(hm: 0x472A21), light: Color(hm: 0xFDE3D6))

    // the quiet extras: only where the meaning already exists in the app
    public static let indigo = Color.vk(Color(hm: 0xA29EFF), light: Color(hm: 0x6E6AD8))        // sleep
    public static let indigoText = Color.vk(Color(hm: 0xB9B6FF), light: Color(hm: 0x4F4AC0))
    public static let indigoSoft = Color.vk(Color(hm: 0x2A2950), light: Color(hm: 0xDEDDF8))
    public static let sky = Color.vk(Color(hm: 0x7FC1EE), light: Color(hm: 0x4F9FD6))           // water, fat
    public static let amber = Color.vk(Color(hm: 0xF2BC5C), light: Color(hm: 0xE09A2B))         // carbs, caution
    public static let amberText = Color.vk(Color(hm: 0xF5CB80), light: Color(hm: 0x94610A))
    public static let rose = Color.vk(Color(hm: 0xF58FA8), light: Color(hm: 0xE2607F))          // protein

    // milk glass
    public static let panel = Color.vk(.white.opacity(0.07), light: .white.opacity(0.60))
    /// The light that falls on the top of a panel (milk glass catching the light).
    public static let panelSheen = Color.vk(.white.opacity(0.03), light: .white.opacity(0.30))
    public static let panelEdge = Color.vk(.white.opacity(0.11), light: .white.opacity(0.95))
    /// A tile inside a panel: a breath darker than the milk, never a second card.
    public static let tile = Color.vk(.white.opacity(0.06), light: .white.opacity(0.62))
    public static let track = Color.vk(.white.opacity(0.11), light: Color(hm: 0x12312A).opacity(0.08))
    /// A resting bar (the week bars that are not today).
    public static let barRest = Color.vk(.white.opacity(0.16), light: Color(hm: 0x1F2B29).opacity(0.10))
    public static let hairline = Color.vk(.white.opacity(0.09), light: Color(hm: 0x12312A).opacity(0.08))
    /// The tint over the blurred chrome (dock, condensed head).
    public static let chrome = Color.vk(Color(hm: 0x14231F).opacity(0.55), light: .white.opacity(0.58))
    public static func shadow(_ k: Double = 1) -> Color {
        Color.vk(.black.opacity(0.34 * k), light: Color(hm: 0x5A6E66).opacity(0.10 * k))
    }

    // the thermal ground: cool end, middle, warm end
    public static let groundCool = Color.vk(Color(hm: 0x0C1A17), light: Color(hm: 0xD5F0E4))
    public static let groundMid = Color.vk(Color(hm: 0x12201C), light: Color(hm: 0xF6F1E9))
    public static let groundWarm = Color.vk(Color(hm: 0x2B1B17), light: Color(hm: 0xF9D2BE))
    /// One flat value for places that cannot carry the gradient (the old kit's pages under this look).
    public static let groundFlat = Color.vk(Color(hm: 0x111E1B), light: Color(hm: 0xEEF5F0))

    // shape and space (4-pt grid)
    public static let rPanel: CGFloat = 24
    public static let rTile: CGFloat = 18
    public static let rChip: CGFloat = 14
    public static let margin: CGFloat = 20
    public static let gap: CGFloat = 14
    /// Room a page leaves under its content for the floating dock.
    public static let dockRoom: CGFloat = 118
}

/// What a value or a word means, as a colour: the only way colour enters text in this look.
public enum HMTone: Sendable, Equatable {
    case plain, good, warm, sleep, water, caution, quiet

    public var text: Color {
        switch self {
        case .plain: HM.ink
        case .good: HM.emeraldText
        case .warm: HM.coralText
        case .sleep: HM.indigoText
        case .water: HM.sky
        case .caution: HM.amberText
        case .quiet: HM.ink3
        }
    }
    /// The mark colour (rings, bars, dots).
    public var mark: Color {
        switch self {
        case .plain: HM.ink
        case .good: HM.emerald
        case .warm: HM.coral
        case .sleep: HM.indigo
        case .water: HM.sky
        case .caution: HM.amber
        case .quiet: HM.ink3
        }
    }
    /// The soft wash behind an icon or a chip of this tone.
    public var soft: Color {
        switch self {
        case .good: HM.mintSoft
        case .warm: HM.peachSoft
        case .sleep: HM.indigoSoft
        case .water: HM.sky.opacity(0.18)
        case .caution: HM.amber.opacity(0.20)
        case .plain, .quiet: HM.tile
        }
    }
}

// Type: Outfit (bundled) for what is read first — the verdict, titles, numbers; the system font for everything read
// second. Every size is tied to a text style, so Dynamic Type moves it.
extension Font {
    public static func hm(_ size: CGFloat, _ weight: Font.Weight = .semibold, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    /// The verdict line: the page's one sentence.
    public static let hmVerdict = Font.hm(22, .semibold, relativeTo: .title)
    public static let hmPageName = Font.hm(22, .semibold, relativeTo: .largeTitle)
    public static let hmTitle = Font.hm(17, .semibold, relativeTo: .headline)
    public static let hmHeadline = Font.hm(15, .semibold, relativeTo: .subheadline)
    public static let hmNumberXL = Font.hm(34, .semibold, relativeTo: .largeTitle)
    public static let hmNumberL = Font.hm(26, .semibold, relativeTo: .title)
    public static let hmNumberM = Font.hm(19, .semibold, relativeTo: .title3)
    public static let hmNumberS = Font.hm(16, .semibold, relativeTo: .callout)
    public static let hmWordmark = Font.hm(12, .semibold, relativeTo: .caption)
    public static let hmLabel = Font.footnote.weight(.medium)
    public static let hmCaption = Font.caption.weight(.medium)
}

/// Motion tokens: three speeds, one spring family. Under Reduce Motion callers pass `nil` travel and keep the fade.
public enum HMMotion {
    /// A press, a tick, a chip: 0.14 s.
    public static let micro = Animation.easeOut(duration: 0.14)
    /// A component changing shape or value: about 0.3 s, no bounce to speak of.
    public static let component = Animation.spring(response: 0.32, dampingFraction: 0.86)
    /// Chrome and navigation: the dock folding, a page arriving.
    public static let navigation = Animation.spring(response: 0.42, dampingFraction: 0.88)
    /// A value filling in (rings, bars) the first time it is seen.
    public static let fill = Animation.spring(response: 0.7, dampingFraction: 0.9)
    /// The step between staggered entrances.
    public static let stagger: Double = 0.045
}

extension Color {
    init(hm hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
