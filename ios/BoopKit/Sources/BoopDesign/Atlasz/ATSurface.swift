import SwiftUI

// Card surfaces of the Living Atlas (mezo-r36n9.415): not every card is the same card.
//   calm    — a quiet porcelain card (data and controls come first)                                  → level: Quiet
//   tinted  — the calm card with a wash of one colour (first Atlas pass)
//   pigment — a card that *is* a colour: ocean, forest or sea, pooled where its artwork sits          → level: Expressive
//   deep    — a deeply coloured card (petrol / ocean / forest); its content reads in chalk            → level: Hero
public enum ATSurfaceKind: Sendable {
    case calm
    case tinted(Color)
    case pigment(ATTone, ATPool)
    case deep(Color, Color)

    public var isDeep: Bool { if case .deep = self { true } else { false } }
    /// The deep pairs of the palette.
    public static let deepPetrol = ATSurfaceKind.deep(AT.rgb(0x1B5A5F), AT.rgb(0x113F44))
    public static let deepOcean = ATSurfaceKind.deep(AT.rgb(0x2A7099), AT.rgb(0x143E56))
    public static let deepForest = ATSurfaceKind.deep(AT.rgb(0x2F8A64), AT.rgb(0x154B41))
    public static let deepSea = ATSurfaceKind.deep(AT.rgb(0x24668B), AT.rgb(0x1D6B58))
}

/// One pigment of the illustrated pass, as a card surface (final art direction pass).
/// Light: `paper` is the side the words sit on — light enough that the meta ink keeps 4.5 : 1 — while `body` and
/// `core` are the pigment pooled where the artwork is. Dark: the card is its own hue (`night` → `nightDeep`) with a
/// lit `glow`, so an ocean card, a forest card and a quiet slate card no longer share one petrol shade.
public struct ATTone: Sendable {
    public let paper: Color, body: Color, core: Color, edge: Color
    public let night: Color, nightDeep: Color, glow: Color
    init(paper: UInt32, body: UInt32, core: UInt32, edge: Color, night: UInt32, nightDeep: UInt32, glow: Color) {
        self.paper = AT.rgb(paper); self.body = AT.rgb(body); self.core = AT.rgb(core); self.edge = edge
        self.night = AT.rgb(night); self.nightDeep = AT.rgb(nightDeep); self.glow = glow
    }
    public static let ocean = ATTone(paper: 0xE4EFF5, body: 0x93C0DB, core: 0x5F9FC6, edge: AT.ocean, night: 0x183F57, nightDeep: 0x102838, glow: AT.oceanLit)
    public static let forest = ATTone(paper: 0xE6F1EA, body: 0x97CCAE, core: 0x62B38C, edge: AT.forest, night: 0x18443A, nightDeep: 0x0F2A24, glow: AT.forestLit)
    public static let sea = ATTone(paper: 0xE2F1EF, body: 0x8ACAC6, core: 0x4FAAAA, edge: AT.teal, night: 0x16454A, nightDeep: 0x0F2B30, glow: AT.tealLit)
    public static let all: [ATTone] = [.ocean, .forest, .sea]
    /// The pigment as two washes for a watercolour map over this surface.
    public var washes: [Color] { [AT.dyn(body, dark: glow.opacity(0.45)), AT.dyn(core, dark: glow.opacity(0.85))] }
    /// Fine lines (contours, a route) drawn on this surface.
    public var lineInk: Color { AT.dyn(edge.opacity(0.62), dark: glow.opacity(0.50)) }
}

/// Where a pigment surface pools its colour: around the top trailing corner — wide on a slide (`corner`), tighter on
/// a card whose words run to the trailing edge (`crest`) — or as a band across the top (`band`).
public enum ATPool: Sendable { case corner, crest, band }

/// The painted fill of a card surface (no clip, no shadow).
public struct ATSurfaceFill: View {
    let kind: ATSurfaceKind
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(_ kind: ATSurfaceKind) { self.kind = kind }
    public var body: some View {
        let dark = scheme == .dark
        let rich = VKLook.current.rich
        // the quiet card: porcelain; in the illustrated pass's dark mode a neutral slate, so the hue cards stand apart
        let base = LinearGradient(colors: dark ? (rich ? [AT.rgb(0x293237), AT.rgb(0x20282C)] : [AT.rgb(0x23373C), AT.nightCard])
                                              : [AT.porcelain, AT.rgb(rich ? 0xF6F8F6 : 0xFAFBFA)],
                                  startPoint: .top, endPoint: .bottom)
        switch kind {
        case .calm:
            Rectangle().fill(base)
        case .tinted(let c):
            Rectangle().fill(base)
                .overlay(LinearGradient(colors: [c.opacity(dark ? 0.34 : 0.22), c.opacity(dark ? 0.10 : 0.05), .clear],
                                        startPoint: .topTrailing, endPoint: .bottomLeading))
        case .pigment(let tone, let pool):
            GeometryReader { geo in
                let w = geo.size.width
                if dark {
                    Rectangle().fill(LinearGradient(colors: [tone.night, tone.nightDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(RadialGradient(colors: [tone.glow.opacity(0.26), tone.glow.opacity(0.08), tone.glow.opacity(0)],
                                                center: .topTrailing, startRadius: 0, endRadius: w * (pool == .crest ? 0.62 : 0.84)))
                        .overlay(LinearGradient(colors: [.clear, .black.opacity(0.14)], startPoint: .center, endPoint: .bottom))
                } else if typeSize.isAccessibilitySize {
                    // at the largest text sizes the words reach every corner: the pigment stays a light wash, so the
                    // secondary ink keeps its contrast wherever it lands
                    Rectangle().fill(tone.paper)
                        .overlay(LinearGradient(colors: [tone.body.opacity(0.50), tone.body.opacity(0.10)], startPoint: .topTrailing, endPoint: .bottomLeading))
                } else {
                    Rectangle().fill(tone.paper)
                        .overlay {
                            switch pool {
                            case .corner, .crest:
                                RadialGradient(stops: [.init(color: tone.core, location: 0), .init(color: tone.body, location: 0.30),
                                                       .init(color: tone.body.opacity(0.60), location: 0.58), .init(color: tone.body.opacity(0), location: 1)],
                                               center: .topTrailing, startRadius: 0, endRadius: w * (pool == .crest ? 0.58 : 0.80))
                            case .band:
                                LinearGradient(stops: [.init(color: tone.core.opacity(0.85), location: 0), .init(color: tone.body.opacity(0.70), location: 0.5),
                                                       .init(color: tone.body.opacity(0), location: 1)],
                                               startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.36))
                            }
                        }
                }
            }
        case .deep(let a, let b):
            Rectangle().fill(LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RadialGradient(colors: [.white.opacity(0.16), .clear], center: .topLeading, startRadius: 0, endRadius: 360))
                // the illustrated pass: a second, cooler pigment in the far corner — the surface is not one flat petrol
                .overlay(RadialGradient(colors: [AT.rgb(0x2C7DA8).opacity(rich ? 0.30 : 0), .clear], center: .bottomLeading, startRadius: 0, endRadius: 380))
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.18)], startPoint: .center, endPoint: .bottom))
        }
    }
}

struct ATCard<Art: View>: ViewModifier {
    let kind: ATSurfaceKind
    let radius: CGFloat
    /// Uneven corners (the layout exploration's organic tiles); nil → `radius` on all four.
    var corners: RectangleCornerRadii? = nil
    @ViewBuilder let art: () -> Art
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = UnevenRoundedRectangle(cornerRadii: corners ?? RectangleCornerRadii(topLeading: radius, bottomLeading: radius, bottomTrailing: radius, topTrailing: radius),
                                           style: .continuous)
        let dark = scheme == .dark
        let rich = VKLook.current.rich
        content
            // a deep card's content reads in chalk: every token answers with its dark value
            .environment(\.colorScheme, kind.isDeep ? .dark : scheme)
            .background { ZStack { ATSurfaceFill(kind); art() } }
            .clipShape(shape)
            .overlay(shape.strokeBorder(hairline(dark), lineWidth: 1))
            // a small soft shadow (handover §04: opacity 0.06–0.12, radius 8–14, y 3–6), softer still in dark
            .shadow(color: shadow(dark), radius: kind.isDeep || rich ? 14 : 11, x: 0, y: kind.isDeep || rich ? 6 : 4)
            // the illustrated pass: a tight contact shadow under the ambient one, so the card sits *on* the ground
            .modifier(ATContactShadow(on: rich, dark: dark))
    }
    private func hairline(_ dark: Bool) -> LinearGradient {
        switch kind {
        case .deep:
            LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom)
        case .pigment(let tone, _):
            LinearGradient(colors: dark ? [tone.glow.opacity(0.42), .white.opacity(0.05)] : [.white.opacity(0.95), tone.edge.opacity(0.26)],
                           startPoint: .top, endPoint: .bottom)
        default:
            LinearGradient(colors: dark ? [.white.opacity(VKLook.current.rich ? 0.18 : 0.14), .white.opacity(0.04)] : [.white, AT.graphite.opacity(0.09)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
    private func shadow(_ dark: Bool) -> Color {
        switch kind {
        case .deep(_, let b): b.opacity(dark ? 0.40 : 0.26)
        case .pigment(let tone, _): dark ? .black.opacity(0.34) : tone.edge.opacity(0.15)
        default: dark ? .black.opacity(0.26) : AT.rgb(0x16292E).opacity(0.085)
        }
    }
}

private struct ATContactShadow: ViewModifier {
    let on: Bool
    let dark: Bool
    func body(content: Content) -> some View {
        if on {
            content.shadow(color: dark ? .black.opacity(0.30) : AT.rgb(0x16292E).opacity(0.07), radius: 1.5, x: 0, y: 1)
        } else { content }
    }
}

extension View {
    /// A Living Atlas card: the surface, optional artwork inside it (clipped to the card), hairline and depth.
    public func atCard<Art: View>(_ kind: ATSurfaceKind, radius: CGFloat = 24, @ViewBuilder art: @escaping () -> Art) -> some View {
        modifier(ATCard(kind: kind, radius: radius, art: art))
    }
    public func atCard(_ kind: ATSurfaceKind, radius: CGFloat = 24) -> some View {
        modifier(ATCard(kind: kind, radius: radius, art: { EmptyView() }))
    }
    /// A card with uneven corners: a tile that leans toward its neighbour (the layout exploration, mezo-r36n9.415).
    public func atCard<Art: View>(_ kind: ATSurfaceKind, corners: RectangleCornerRadii, @ViewBuilder art: @escaping () -> Art) -> some View {
        modifier(ATCard(kind: kind, radius: 0, corners: corners, art: art))
    }
}

/// A small label chip on a card („KAJA", „RUTIN", a time).
public struct ATChip: View {
    let text: String
    var strong: Bool
    var tint: Color?
    /// On a deep surface: a shaded pill instead of a lit one, so small (and tinted) type keeps 4.5 : 1 on it.
    var deep: Bool
    public init(_ text: String, strong: Bool = true, tint: Color? = nil, deep: Bool = false) {
        self.text = text; self.strong = strong; self.tint = tint; self.deep = deep
    }
    public var body: some View {
        Text(text)
            .font(.caption.weight(strong ? .bold : .semibold)).tracking(strong ? 0.6 : 0).monospacedDigit()
            .foregroundStyle(tint ?? (strong ? VK.ink : VK.ink2))
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Capsule().fill(deep ? Color.black.opacity(0.32) : VK.fg.opacity(strong ? 0.08 : 0.05)))
            .overlay(Capsule().strokeBorder(deep ? Color.white.opacity(0.14) : VK.fg.opacity(0.08)))
    }
}

/// The primary capsule of a card: petrol on a light card, a lit pill on a deep one.
public struct ATCapsuleLabel: View {
    let text: String
    var arrow: Bool
    var onDeep: Bool
    public init(_ text: String, arrow: Bool = true, onDeep: Bool = false) { self.text = text; self.arrow = arrow; self.onDeep = onDeep }
    public var body: some View {
        HStack(spacing: 8) {
            // one line always: in a narrow row at the largest text sizes the label shrinks instead of breaking per letter
            Text(text).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
            if arrow { Image(systemName: "arrow.right").font(.subheadline.weight(.bold)) }
        }
        .foregroundStyle(onDeep ? AT.rgb(0x123A3F) : AT.onAction)
        .padding(.horizontal, 20).frame(minHeight: 46)
        .background(Capsule().fill(onDeep ? AnyShapeStyle(AT.rgb(0xF1EDE2)) : AnyShapeStyle(LinearGradient(colors: [AT.action.mix(with: .white, by: 0.10), AT.action], startPoint: .top, endPoint: .bottom))))
        .overlay(Capsule().strokeBorder(.white.opacity(onDeep ? 0 : 0.18)))
        .shadow(color: (onDeep ? Color.black : AT.petrol).opacity(0.22), radius: 8, y: 4)
    }
}
