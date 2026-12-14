import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// ATLAS · Fényasztal (design experiment, mezo-r36n9.434): the tokens of the look built from the holographic
// reference — one luminous hue on a near-black blue ground; by day the same table as a backlit drafting board.
// Canon: docs/superpowers/research/atlas-fenyasztal/01-kreativ-irany-es-terv.md §3.

/// Which look the app wears. Read once at launch: `-look eredeti` shows the untouched app for comparison.
public extension EnvironmentValues {
    /// True while the page is not the one in front (a hidden tab): the stage's light stops moving.
    @Entry var faStill: Bool = false
}

public enum FALook {
    public static let storageKey = "look"
    public static let enabled: Bool = UserDefaults.standard.string(forKey: storageKey) != "eredeti"
}

/// The Fényasztal tokens — every colour answers in dark and light.
public enum FA {
    // ground
    public static let ground = Color.vk(Color(hex: 0x02070D), light: Color(hex: 0xEDF3F6))
    public static let ground2 = Color.vk(Color(hex: 0x071521), light: Color(hex: 0xDFEAF0))
    // surfaces
    public static let panel = Color.vk(Color(hex: 0x0A1B28).opacity(0.78), light: Color.white.opacity(0.82))
    public static let panelDeep = Color.vk(Color(hex: 0x06111B), light: Color(hex: 0xF6FAFC))
    public static let cell = Color.vk(Color(hex: 0x3FE0FF).opacity(0.07), light: Color(hex: 0x00708F).opacity(0.06))
    public static let cellLit = Color.vk(Color(hex: 0x3FE0FF).opacity(0.16), light: Color(hex: 0x19B8DC).opacity(0.16))
    public static let track = Color.vk(Color(hex: 0x3FE0FF).opacity(0.13), light: Color(hex: 0x0B6E8C).opacity(0.14))
    // lines
    public static let line = Color.vk(Color(hex: 0x3FE0FF).opacity(0.26), light: Color(hex: 0x0B6E8C).opacity(0.28))
    public static let lineSoft = Color.vk(Color(hex: 0x3FE0FF).opacity(0.12), light: Color(hex: 0x0B6E8C).opacity(0.13))
    public static let lineStrong = Color.vk(Color(hex: 0x3FE0FF).opacity(0.92), light: Color(hex: 0x00708F))
    // the light: everything lit
    public static let light = Color.vk(Color(hex: 0x3FE0FF), light: Color(hex: 0x00708F))
    public static let lightHi = Color.vk(Color(hex: 0xA6F4FF), light: Color(hex: 0x19B8DC))
    /// The one bright edge line under a lit plate.
    public static let lightStrongEdge = Color.vk(Color(hex: 0x7FEBFF), light: Color(hex: 0x19B8DC))
    public static let lightDeep = Color.vk(Color(hex: 0x0E8FB8), light: Color(hex: 0x0B5C78))
    // ink
    public static let ink = Color.vk(Color(hex: 0xEAF7FF), light: Color(hex: 0x062A3A))
    public static let ink2 = Color.vk(Color(hex: 0x9DB8C7), light: Color(hex: 0x3D6274))
    public static let ink3 = Color.vk(Color(hex: 0x6C8B9B), light: Color(hex: 0x4D6A79))
    /// Ink on a lit fill (the primary button, a lit badge).
    public static let onLight = Color.vk(Color(hex: 0x02131C), light: .white)
    // signals — colour only ever means something
    public static let warm = Color.vk(Color(hex: 0xFFA24A), light: Color(hex: 0xA14E00))
    public static let ok = Color.vk(Color(hex: 0x3EE08F), light: Color(hex: 0x0A7A45))
    public static let alert = Color.vk(Color(hex: 0xFF5D6C), light: Color(hex: 0xC2283A))
    // macros
    public static let protein = Color.vk(Color(hex: 0xFF7AA8), light: Color(hex: 0xC22E64))
    public static let carbs = Color.vk(Color(hex: 0xFFC04A), light: Color(hex: 0x9A6500))
    public static let fat = Color.vk(Color(hex: 0x6FA8FF), light: Color(hex: 0x2D62C4))
    /// A second light for a second series on one chart (sport next to gym).
    public static let second = Color.vk(Color(hex: 0x8E9BFF), light: Color(hex: 0x4A57C9))

    /// The glow of a lit thing: a cyan bloom in the dark, a faint tinted shadow by day.
    public static func glow(_ strength: Double = 0.6) -> Color {
        Color.vk(Color(hex: 0x3FE0FF).opacity(strength), light: Color(hex: 0x19B8DC).opacity(strength * 0.35))
    }
    /// The soft lift of a panel by day; nothing in the dark (light is the elevation there).
    public static let lift = Color.vk(.clear, light: Color(hex: 0x0B5C78).opacity(0.10))

    // MARK: Holographic glass (third round): a box is a thin pane the field shows through, lit at its rim.
    /// The glass body: barely there, so the field and its lights show through.
    public static let glass = Color.vk(Color(hex: 0x0A1E2C).opacity(0.34), light: Color.white.opacity(0.42))
    /// The sheen where the light enters the glass (top-left corner).
    public static let sheen = Color.vk(Color(hex: 0xBFF6FF).opacity(0.10), light: Color.white.opacity(0.80))
    /// The rim: bright where the light hits (top), faint underneath.
    public static let rimHi = Color.vk(Color(hex: 0xBFF6FF).opacity(0.62), light: Color.white)
    public static let rimLo = Color.vk(Color(hex: 0x3FE0FF).opacity(0.14), light: Color(hex: 0x0B6E8C).opacity(0.22))
    /// The holographic film on a rim: the hues drift round the edge.
    public static let film: [Color] = [
        Color.vk(Color(hex: 0x3FE0FF), light: Color(hex: 0x19B8DC)),
        Color.vk(Color(hex: 0x9D8CFF), light: Color(hex: 0x7B6CF0)),
        Color.vk(Color(hex: 0xFF8AD8), light: Color(hex: 0xE070C0)),
        Color.vk(Color(hex: 0x7DFFD4), light: Color(hex: 0x3ACFA0)),
        Color.vk(Color(hex: 0x3FE0FF), light: Color(hex: 0x19B8DC)),
    ]
    /// The soft breath around a glass box: cyan in the dark, a tinted lift by day.
    public static let halo = Color.vk(Color(hex: 0x3FE0FF).opacity(0.07), light: Color(hex: 0x0B5C78).opacity(0.10))
    /// The three soft lights of the field the glass shows: cyan above, violet right, mint low left.
    public static let aura1 = Color.vk(Color(hex: 0x3FE0FF).opacity(0.10), light: Color(hex: 0x19B8DC).opacity(0.12))
    public static let aura2 = Color.vk(Color(hex: 0x8E7BFF).opacity(0.08), light: Color(hex: 0x7B6CF0).opacity(0.08))
    public static let aura3 = Color.vk(Color(hex: 0x3EE0B0).opacity(0.06), light: Color(hex: 0x3ACFA0).opacity(0.08))
    /// The veil under white type on a photo.
    public static func veil(_ opacity: Double) -> Color { Color(hex: 0x02070D).opacity(opacity) }

    // spacing
    public static let s1: CGFloat = 4
    public static let s2: CGFloat = 8
    public static let s3: CGFloat = 12
    public static let s4: CGFloat = 16
    public static let s5: CGFloat = 24
    /// The gap between panels on the wall.
    public static let gap: CGFloat = 10
    /// The page's side margin.
    public static let margin: CGFloat = 14
    // shape
    public static let rPanel: CGFloat = 14
    public static let rCell: CGFloat = 12
    public static let rChip: CGFloat = 8
}

/// The signal a readout carries.
public enum FATone: Sendable, Equatable {
    case normal, ok, warm, alert, nodata
    public var color: Color {
        switch self {
        case .normal: FA.light
        case .ok: FA.ok
        case .warm: FA.warm
        case .alert: FA.alert
        case .nodata: FA.ink3
        }
    }
}

/// Type: Outfit for numerals, titles and labels, the system face for running text; everything scales with Dynamic Type.
public enum FAFont {
    /// A big thin readout.
    public static func num(_ size: CGFloat, _ weight: Font.Weight = .light, relativeTo style: Font.TextStyle = .title) -> Font {
        .custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    /// A panel title.
    public static let title = Font.custom(Lagy.outfitFamily, size: 15, relativeTo: .subheadline).weight(.medium)
    /// A headline inside a panel.
    public static let headline = Font.custom(Lagy.outfitFamily, size: 19, relativeTo: .title3).weight(.medium)
    /// A page-level display line.
    public static let display = Font.custom(Lagy.outfitFamily, size: 26, relativeTo: .title).weight(.regular)
    // running text is the system face, so the pages that are not rebuilt yet read the same
    public static let body = Font.subheadline.weight(.regular)
    public static let bodyStrong = Font.subheadline.weight(.semibold)
    public static let caption = Font.caption.weight(.medium)
    /// The uppercase micro label (use with `faMicro()`).
    public static let micro = Font.custom(Lagy.outfitFamily, size: 10.5, relativeTo: .caption2).weight(.medium)
    public static let button = Font.custom(Lagy.outfitFamily, size: 15, relativeTo: .subheadline).weight(.semibold)
}

public extension Text {
    /// The HUD's uppercase micro label.
    func faMicro(_ color: Color = FA.ink3) -> some View {
        self.font(FAFont.micro).tracking(0.9).textCase(.uppercase).foregroundStyle(color)
    }
}

/// Motion tokens (canon §3): micro for presses, component for panels, nav for the dock and pages.
public enum FAMotion {
    public static let micro = Animation.easeOut(duration: 0.14)
    public static let component = Animation.spring(response: 0.28, dampingFraction: 0.86)
    public static let nav = Animation.spring(response: 0.38, dampingFraction: 0.88)
    /// A gauge sweeping to its value.
    public static let gauge = Animation.spring(response: 0.75, dampingFraction: 0.9)
    /// The first load's cascade; never used on an interactive path.
    public static func stagger(_ index: Int) -> Animation { component.delay(Double(min(index, 8)) * 0.04) }
}

/// Haptics by meaning.
@MainActor public enum FAHaptics {
    public static func tap() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.7)
        #endif
    }
    public static func select() {
        #if canImport(UIKit)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }
    public static func done() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
    public static func failed() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        #endif
    }
}

/// The press of anything tappable on the table: a small sink and a brighter face, back at once.
public struct FAPressStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .brightness(configuration.isPressed ? 0.06 : 0)
            .animation(FAMotion.micro, value: configuration.isPressed)
    }
}
