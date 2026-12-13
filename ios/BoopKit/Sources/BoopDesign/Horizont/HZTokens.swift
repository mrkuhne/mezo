import SwiftUI

// ATLAS · Horizont — the design experiment's tokens (mezo-r36n9.440, docs/superpowers/research/atlas-horizont/).
//
// One system answers in light and dark: every colour is a `Color.vk(dark, light:)` pair, so the same view reads right
// in both looks. Night panels (the instruments) force the dark scheme on their content, which is why the components
// below never ask "am I on a night panel?" — the tokens resolve to their dark answer there by themselves.

/// The Horizont palette.
public enum HZ {
    // MARK: grounds and surfaces

    /// The page ground: lavender mist in light, deep space in dark.
    public static let ground = Color.vk(Color(hex: 0x0A0C1A), light: Color(hex: 0xF2F0FA))
    /// A reading panel: white in light, a lifted dusk navy in dark.
    public static let panel = Color.vk(Color(hex: 0x161932), light: .white)
    /// A well inside a panel (inputs, inset rows, chart tracks).
    public static let well = Color.vk(Color(hex: 0x1F2344), light: Color(hex: 0xF5F3FC))
    /// The instrument panel's fill — fixed, it is night in both looks (deeper than `panel` in dark).
    public static let night = Color(hex: 0x131630)
    public static let nightDeep = Color(hex: 0x0D1026)

    // MARK: ink

    public static let ink = Color.vk(Color(hex: 0xEFEEF9), light: Color(hex: 0x171A33))
    public static let ink2 = Color.vk(Color(hex: 0xA6A8C6), light: Color(hex: 0x51546F))
    /// Captions and caps labels — AA on its own ground in both looks.
    public static let ink3 = Color.vk(Color(hex: 0x8487A9), light: Color(hex: 0x6E7089))
    public static let hairline = Color.vk(.white.opacity(0.08), light: Color(hex: 0xE6E2F2))
    public static let track = Color.vk(.white.opacity(0.09), light: Color(hex: 0xECE8F7))

    // MARK: the energy — the Horizont arc and its four series hues

    public static let violet = Color(hex: 0x7C5CFF)
    public static let rose = Color(hex: 0xE9649B)
    public static let amber = Color(hex: 0xFFA443)
    public static let blue = Color(hex: 0x4F86FF)
    public static let green = Color(hex: 0x2FBF8F)
    public static let coral = Color(hex: 0xF25C6E)

    /// Small text in a series hue: the light shade in dark, a deep shade that reaches AA on white in light.
    public static let violetText = Color.vk(Color(hex: 0xB3A1FF), light: Color(hex: 0x5838E0))
    public static let amberText = Color.vk(Color(hex: 0xFFC27F), light: Color(hex: 0xA4520A))
    public static let blueText = Color.vk(Color(hex: 0x9DBBFF), light: Color(hex: 0x2B58C9))
    public static let greenText = Color.vk(Color(hex: 0x7EE0BC), light: Color(hex: 0x0E7351))
    public static let coralText = Color.vk(Color(hex: 0xFF9AA6), light: Color(hex: 0xB82639))

    /// The horizon arc: violet → rose → amber. Only for progress, the primary action, the active tab and the one
    /// highlighted word of a headline — never as decoration.
    public static let arcColors = [violet, rose, amber]
    public static let arc = LinearGradient(colors: arcColors, startPoint: .leading, endPoint: .trailing)
    public static let arcVertical = LinearGradient(colors: arcColors.reversed(), startPoint: .top, endPoint: .bottom)
    public static func arc(_ start: UnitPoint, _ end: UnitPoint) -> LinearGradient {
        LinearGradient(colors: arcColors, startPoint: start, endPoint: end)
    }

    /// The soft drop shadow of a light panel (none in dark: a hairline rim does the lifting there).
    public static let shadow = Color.vk(.clear, light: Color(hex: 0x5A46AA).opacity(0.10))
}

/// One world per main page: its painted horizon, its key hue and the hue's text shade.
public struct HZWorld: Sendable, Equatable {
    public let key: String
    /// Asset name of the painted horizon (nil = drawn fallback only).
    public let painting: String?
    public let hue: Color
    public let text: Color
    /// Two colours of the drawn fallback sky when there is no painting.
    public let sky: [Color]
    public init(key: String, painting: String?, hue: Color, text: Color, sky: [Color]) {
        self.key = key; self.painting = painting; self.hue = hue; self.text = text; self.sky = sky
    }

    public static let ma = HZWorld(key: "ma", painting: "hz-world-ma", hue: HZ.violet, text: HZ.violetText,
                                   sky: [Color(hex: 0x2A2160), Color(hex: 0xC56A9A), Color(hex: 0xFFB36B)])
    public static let etel = HZWorld(key: "etel", painting: "hz-world-etel", hue: HZ.green, text: HZ.greenText,
                                     sky: [Color(hex: 0x15304A), Color(hex: 0x3E8C7A), Color(hex: 0xF2C27B)])
    public static let naplo = HZWorld(key: "naplo", painting: "hz-world-naplo", hue: HZ.rose, text: HZ.violetText,
                                      sky: [Color(hex: 0x1C1A48), Color(hex: 0x6A4FB5), Color(hex: 0xE99AC0)])
    public static let edzes = HZWorld(key: "edzes", painting: "hz-world-edzes", hue: HZ.amber, text: HZ.amberText,
                                      sky: [Color(hex: 0x231B45), Color(hex: 0xB0587A), Color(hex: 0xFF9F4A)])
    public static let test = HZWorld(key: "test", painting: "hz-world-test", hue: HZ.blue, text: HZ.blueText,
                                     sky: [Color(hex: 0x0E1640), Color(hex: 0x3B4FB0), Color(hex: 0x9C7BE8)])
}

// MARK: - space, shape, motion

public enum HZSpace {
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
    /// The page's side margin.
    public static let page: CGFloat = 16
    /// The gap between panels of the bento.
    public static let gap: CGFloat = 12
    /// Room under the last panel for the dock.
    public static let dockClearance: CGFloat = 120
}

public enum HZRadius {
    public static let panel: CGFloat = 24
    public static let inner: CGFloat = 16
    public static let chip: CGFloat = 12
}

/// Horizont's motion words. Ranges from the brief: micro 100–180 ms, component 180–300 ms, navigation 250–400 ms;
/// one spring character (critically damped-ish, no bounce on data, a touch on chrome).
public enum HZMotion {
    /// A press, a tick, a toggle — ~150 ms.
    public static let micro = Animation.spring(response: 0.2, dampingFraction: 0.86)
    /// A component changing state (a section opening, a chip moving) — ~250 ms.
    public static let component = Animation.spring(response: 0.3, dampingFraction: 0.86)
    /// Chrome and navigation (the dock folding, a page arriving) — ~350 ms, a little life left in it.
    public static let navigation = Animation.spring(response: 0.38, dampingFraction: 0.82)
    /// Loaded content replacing its skeleton; a chart drawing in.
    public static let reveal = Animation.smooth(duration: 0.45)
    /// Numbers rolling to a new value.
    public static let number = Animation.smooth(duration: 0.35)
    /// The stagger between siblings arriving, capped so a long list never waits.
    public static func stagger(_ index: Int) -> Double { min(Double(index) * 0.045, 0.27) }
    /// Reduce Motion: every movement becomes a short cross-fade.
    public static func or(_ a: Animation, reduce: Bool) -> Animation { reduce ? .easeInOut(duration: 0.18) : a }
}

// MARK: - type

/// Horizont's type: condensed bold caps for headlines, tracked caps for labels, tabular numbers. All of it is
/// built on text styles, so it follows Dynamic Type.
public enum HZFont {
    /// The world headline ("MA RENDBEN VAGY").
    public static let display = Font.system(.largeTitle, design: .default, weight: .heavy).width(.condensed)
    /// A page name in the header.
    public static let pageTitle = Font.system(.largeTitle, design: .default, weight: .heavy).width(.condensed)
    /// A panel's headline.
    public static let title = Font.system(.title2, design: .default, weight: .bold).width(.condensed)
    public static let title3 = Font.system(.title3, design: .default, weight: .semibold)
    public static let body = Font.system(.body)
    public static let callout = Font.system(.callout)
    public static let subhead = Font.system(.subheadline)
    /// Caps labels: small, bold, tracked.
    public static let label = Font.system(.caption2, design: .default, weight: .bold)
    public static let labelL = Font.system(.caption, design: .default, weight: .bold)
    /// Numbers.
    public static let numberXL = Font.system(.largeTitle, design: .default, weight: .medium).monospacedDigit()
    public static let numberL = Font.system(.title, design: .default, weight: .medium).monospacedDigit()
    public static let numberM = Font.system(.title3, design: .default, weight: .medium).monospacedDigit()
    public static let numberS = Font.system(.subheadline, design: .default, weight: .semibold).monospacedDigit()
    /// The wordmark.
    public static let wordmark = Font.system(.footnote, design: .default, weight: .heavy).width(.expanded)
}

/// A tracked caps label ("OVERALL PROGRESS").
public struct HZLabel: View {
    let text: String
    let color: Color
    let large: Bool
    public init(_ text: String, color: Color = HZ.ink3, large: Bool = false) {
        self.text = text; self.color = color; self.large = large
    }
    public var body: some View {
        Text(text.uppercased(with: Locale(identifier: "hu_HU")))
            .font(large ? HZFont.labelL : HZFont.label)
            .tracking(large ? 1.6 : 1.4)
            .foregroundStyle(color)
            .lineLimit(2)
    }
}

/// A big number that rolls when it changes, with an optional unit in the label style beside it.
public struct HZNumber: View {
    let value: String
    let unit: String?
    let font: Font
    let color: Color
    public init(_ value: String, unit: String? = nil, font: Font = HZFont.numberL, color: Color = HZ.ink) {
        self.value = value; self.unit = unit; self.font = font; self.color = color
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value).font(font).foregroundStyle(color)
                .contentTransition(.numericText())
                .animation(HZMotion.number, value: value)
            if let unit { Text(unit).font(HZFont.subhead.weight(.medium)).foregroundStyle(HZ.ink2) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A headline in condensed caps whose last word (or a chosen one) burns in the arc — the reference's "IMPACT".
public struct HZHeadline: View {
    let text: String
    let highlight: String?
    let font: Font
    public init(_ text: String, highlight: String? = nil, font: Font = HZFont.display) {
        self.text = text; self.highlight = highlight; self.font = font
    }
    public var body: some View {
        let upper = text.uppercased(with: Locale(identifier: "hu_HU"))
        let word = (highlight ?? Self.lastWord(text)).uppercased(with: Locale(identifier: "hu_HU"))
        var a = AttributedString(upper)
        if !word.isEmpty, let r = a.range(of: word, options: .backwards) {
            a[r].foregroundColor = HZ.amber
        }
        return Text(a).font(font).foregroundStyle(HZ.ink)
            .lineSpacing(-2)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
    static func lastWord(_ s: String) -> String {
        s.split(whereSeparator: { $0 == " " || $0 == "\n" }).last.map { String($0).trimmingCharacters(in: .punctuationCharacters) } ?? ""
    }
}

// MARK: - helpers

public extension Color {
    /// 0xRRGGBB.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

/// The experiment's switch: read once at launch from `-atlasLook horizont|eredeti` (defaults key `atlas.look`).
/// The kit alone answers the original look (so its own tests see the VK tokens as on main); the app registers
/// Horizont as its default at launch (`registerAppDefault`), so on this branch the app opens in Horizont and
/// `eredeti` brings back the app as it is on main.
public enum HZLook {
    public static let storageKey = "atlas.look"
    nonisolated(unsafe) public static var isOn: Bool = {
        // `-atlasLook eredeti` on the command line wins over the stored choice
        (UserDefaults.standard.string(forKey: "atlasLook") ?? UserDefaults.standard.string(forKey: storageKey) ?? "eredeti") != "eredeti"
    }()

    /// Called first thing in the app's `init`, before any view reads `isOn`.
    public static func registerAppDefault() {
        UserDefaults.standard.register(defaults: [storageKey: "horizont"])
    }
}
