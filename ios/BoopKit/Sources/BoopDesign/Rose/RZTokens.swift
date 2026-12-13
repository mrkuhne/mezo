import SwiftUI

/// **ATLAS Rosé — gyöngyház és réz** (design experiment `mezo-r36n9.429`): the tokens. One material (pearl glass),
/// one metal (copper), one warm ground, one cool counter-accent (deep teal). Every colour answers in light and dark;
/// dark is not an inversion — it is the same room at night: warm umber, smoked glass, brighter copper.
public enum RZ {
    // MARK: ground — the dawn wash every main page sits on
    public static let groundTop = Color.vk(Color(hex: 0x1A1210), light: Color(hex: 0xF9F0EC))
    public static let groundMid = Color.vk(Color(hex: 0x1F1513), light: Color(hex: 0xF4E1DA))
    public static let groundLow = Color.vk(Color(hex: 0x2A1915), light: Color(hex: 0xEED3C8))
    /// The cool silver-blue corner of the glass (the reference's upper-left reflection).
    public static let cool = Color.vk(Color(hex: 0x252A38), light: Color(hex: 0xDFE5F0))

    // MARK: ink
    public static let ink = Color.vk(Color(hex: 0xF7ECE5), light: Color(hex: 0x2E211D))
    public static let ink2 = Color.vk(Color(hex: 0xF7ECE5).opacity(0.72), light: Color(hex: 0x5C4840))
    public static let ink3 = Color.vk(Color(hex: 0xF7ECE5).opacity(0.50), light: Color(hex: 0x755C52))
    /// Ink on a copper or deep fill, in both looks.
    public static let onMetal = Color(hex: 0xFFF7F1)

    // MARK: copper — the metal. Accent only: rims, medallions, the primary action, the selected state.
    public static let copper = Color.vk(Color(hex: 0xE0A47B), light: Color(hex: 0xB5704A))
    /// Text-grade copper: reaches AA on the blush ground and on pearl glass.
    public static let copperText = Color.vk(Color(hex: 0xF0C3A2), light: Color(hex: 0x8A4B2A))
    public static let copperLight = Color.vk(Color(hex: 0xF6D6BB), light: Color(hex: 0xE2B08A))
    public static let copperShade = Color.vk(Color(hex: 0xA5653F), light: Color(hex: 0x8F4F2D))
    /// The lit face of a medallion or the primary pill.
    /// In the dark the face is struck deeper than the rims' copper, so the white words on it keep their contrast.
    public static var metal: LinearGradient {
        LinearGradient(colors: [Color.vk(Color(hex: 0xD49A72), light: Color(hex: 0xE2B08A)),
                                Color.vk(Color(hex: 0xA9683F), light: Color(hex: 0xB5704A)),
                                Color.vk(Color(hex: 0x7A4528), light: Color(hex: 0x8F4F2D))],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    /// A hairline of metal: the rim of a pane, a ring's edge.
    public static var metalLine: LinearGradient {
        LinearGradient(colors: [copperLight.opacity(0.9), copper.opacity(0.35), copperLight.opacity(0.7)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    // MARK: teal — the one cool counter-accent (the reference's deep tile)
    public static let teal = Color.vk(Color(hex: 0x8FC7CF), light: Color(hex: 0x1F4A5C))
    public static let tealSoft = Color.vk(Color(hex: 0x8FC7CF).opacity(0.18), light: Color(hex: 0x1F4A5C).opacity(0.10))

    // MARK: glass
    public static let glassTop = Color.vk(.white.opacity(0.10), light: .white.opacity(0.80))
    public static let glassLow = Color.vk(.white.opacity(0.05), light: .white.opacity(0.54))
    public static let glassRim = Color.vk(.white.opacity(0.22), light: .white)
    public static let glassEdge = Color.vk(Color(hex: 0xE0A47B).opacity(0.18), light: Color(hex: 0xB5704A).opacity(0.14))
    public static let glassShadow = Color.vk(.black.opacity(0.45), light: Color(hex: 0x8A4B2A).opacity(0.13))
    /// A quiet inset well (a track, an unlit tile, an input).
    public static let well = Color.vk(.white.opacity(0.06), light: Color(hex: 0x8A4B2A).opacity(0.07))
    public static let hairline = Color.vk(.white.opacity(0.10), light: Color(hex: 0x8A4B2A).opacity(0.12))

    // MARK: meaning
    public static let good = Color.vk(Color(hex: 0x8FD0A8), light: Color(hex: 0x2F6B4A))
    public static let watch = Color.vk(Color(hex: 0xF0C27A), light: Color(hex: 0x85550A))
    public static let alert = Color.vk(Color(hex: 0xF09A86), light: Color(hex: 0xA8402B))

    // MARK: shape
    public enum Radius {
        public static let tile: CGFloat = 18
        public static let pane: CGFloat = 28
        public static let hero: CGFloat = 36
    }
    // MARK: space — a 4 pt grid
    public enum Space {
        public static let xs: CGFloat = 4
        public static let s: CGFloat = 8
        public static let m: CGFloat = 12
        public static let l: CGFloat = 16
        public static let xl: CGFloat = 24
        public static let xxl: CGFloat = 36
        /// The page's side margin.
        public static let page: CGFloat = 18
        /// Room under the last block for the floating dock.
        public static let dock: CGFloat = 132
    }
}

/// The page's tint in the dawn wash — the same family on every page, a different hour of the same morning.
public enum RZTone: String, Sendable, CaseIterable {
    case ma, etel, naplo, edzes, test
    /// The warm bloom in the upper-right of the ground.
    public var bloom: Color {
        switch self {
        case .ma: Color.vk(Color(hex: 0xB5704A).opacity(0.30), light: Color(hex: 0xF3C3A8))
        case .etel: Color.vk(Color(hex: 0xB98A3E).opacity(0.26), light: Color(hex: 0xF5D3A6))
        case .naplo: Color.vk(Color(hex: 0x8B6BA8).opacity(0.28), light: Color(hex: 0xE6CDE2))
        case .edzes: Color.vk(Color(hex: 0xC4623A).opacity(0.30), light: Color(hex: 0xF2B99F))
        case .test: Color.vk(Color(hex: 0x4E8C99).opacity(0.26), light: Color(hex: 0xCFE2E4))
        }
    }
    /// The page's accent for small marks (week-strip dots, the header's thread). Text-safe in light.
    public var accent: Color {
        switch self {
        case .ma: RZ.copperText
        case .etel: Color.vk(Color(hex: 0xF0C98A), light: Color(hex: 0x8A5A12))
        case .naplo: Color.vk(Color(hex: 0xD3B6E6), light: Color(hex: 0x6B4A86))
        case .edzes: Color.vk(Color(hex: 0xF4AE8E), light: Color(hex: 0x9A4422))
        case .test: Color.vk(Color(hex: 0x9FD2DA), light: Color(hex: 0x1F5F6E))
        }
    }
}

/// Type: Outfit (geometric, the reference's voice) for the brand, titles and numbers; the system face for reading
/// text, so Dynamic Type and Hungarian diacritics stay perfect. Every size scales with the user's text size.
public enum RZType {
    public static func display(_ size: CGFloat, _ weight: Font.Weight = .medium, relativeTo style: Font.TextStyle = .title) -> Font {
        Font.custom(Lagy.outfitFamily, size: size, relativeTo: style).weight(weight)
    }
    /// The page name in the header.
    public static let page = display(34, .medium, relativeTo: .largeTitle)
    /// A hero statement (Atlas's read of the day).
    public static let hero = display(26, .medium, relativeTo: .title)
    public static let title = display(20, .medium, relativeTo: .title3)
    /// A row's or tile's name.
    public static let rowTitle = Font.subheadline.weight(.semibold)
    public static let body = Font.subheadline
    public static let caption = Font.footnote
    /// A big value in a gauge or tile.
    public static func number(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        display(size, .medium, relativeTo: style)
    }
}

/// Motion: three speeds, one spring family. Micro answers a touch, component changes a state in place, nav moves
/// between places. All springs — interruptible, and they keep the gesture's momentum.
public enum RZMotion {
    /// 100–180 ms: a press, a tick, a chip.
    public static let micro = Animation.spring(duration: 0.16, bounce: 0)
    /// 180–300 ms: a value, an expanding section, a selection sliding.
    public static let component = Animation.spring(duration: 0.28, bounce: 0.14)
    /// 250–400 ms: the dock's morph, a page change, a sheet's content.
    public static let nav = Animation.spring(duration: 0.38, bounce: 0.16)
    /// A gauge filling on first sight.
    public static let gauge = Animation.spring(duration: 0.9, bounce: 0.08)
    /// The delay between two blocks entering one after the other.
    public static let stagger: Double = 0.05
}

public extension View {
    /// The small-caps label of the system: a section's eyebrow, a tile's unit, the brand line.
    func rzLabel(_ color: Color = RZ.ink3, tracking: CGFloat = 1.1) -> some View {
        self.font(.caption2.weight(.semibold)).textCase(.uppercase).tracking(tracking).foregroundStyle(color)
    }
    /// Animates with `animation` unless the user asked for reduced motion; then the change is instant (a cross-fade
    /// where the caller already uses opacity).
    func rzAnimation<V: Equatable>(_ animation: Animation = RZMotion.component, value: V) -> some View {
        modifier(RZReducedAnimation(animation: animation, value: value))
    }
    /// A block entering with the page: fades up 10 pt, `index` steps after the first. No movement with Reduce Motion.
    func rzEnter(_ index: Int = 0, shown: Bool = true) -> some View {
        modifier(RZEnter(index: index, shown: shown))
    }
}

private struct RZReducedAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation
    let value: V
    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

private struct RZEnter: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let index: Int
    let shown: Bool
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on || reduceMotion ? 0 : 10)
            .onAppear { if shown { play() } }
            .onChange(of: shown) { _, now in if now { play() } else { on = false } }
    }
    private func play() {
        guard !on else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : RZMotion.nav.delay(Double(min(index, 8)) * RZMotion.stagger)) { on = true }
    }
}
