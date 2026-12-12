import SwiftUI

// Card surfaces of the Living Atlas (mezo-r36n9.415): not every card is the same card.
//   calm   — a quiet mineral card (most content)
//   tinted — the calm card with a wash of one colour (a block that belongs to a domain)
//   deep   — a deeply coloured hero card (petrol / ocean / forest); its content reads in chalk
public enum ATSurfaceKind: Sendable {
    case calm
    case tinted(Color)
    case deep(Color, Color)

    public var isDeep: Bool { if case .deep = self { true } else { false } }
    /// The deep pairs of the palette.
    public static let deepPetrol = ATSurfaceKind.deep(AT.rgb(0x1B5A5F), AT.rgb(0x113F44))
    public static let deepOcean = ATSurfaceKind.deep(AT.rgb(0x2A7099), AT.rgb(0x143E56))
    public static let deepForest = ATSurfaceKind.deep(AT.rgb(0x2F8A64), AT.rgb(0x154B41))
    public static let deepSea = ATSurfaceKind.deep(AT.rgb(0x24668B), AT.rgb(0x1D6B58))
}

/// The painted fill of a card surface (no clip, no shadow).
public struct ATSurfaceFill: View {
    let kind: ATSurfaceKind
    @Environment(\.colorScheme) private var scheme
    public init(_ kind: ATSurfaceKind) { self.kind = kind }
    public var body: some View {
        let dark = scheme == .dark
        let base = LinearGradient(colors: dark ? [AT.rgb(0x23373C), AT.nightCard] : [AT.porcelain, AT.rgb(0xFAFBFA)],
                                  startPoint: .top, endPoint: .bottom)
        switch kind {
        case .calm:
            Rectangle().fill(base)
        case .tinted(let c):
            Rectangle().fill(base)
                .overlay(LinearGradient(colors: [c.opacity(dark ? 0.34 : 0.22), c.opacity(dark ? 0.10 : 0.05), .clear],
                                        startPoint: .topTrailing, endPoint: .bottomLeading))
        case .deep(let a, let b):
            Rectangle().fill(LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RadialGradient(colors: [.white.opacity(0.16), .clear], center: .topLeading, startRadius: 0, endRadius: 360))
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.18)], startPoint: .center, endPoint: .bottom))
        }
    }
}

struct ATCard<Art: View>: ViewModifier {
    let kind: ATSurfaceKind
    let radius: CGFloat
    @ViewBuilder let art: () -> Art
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let dark = scheme == .dark
        content
            // a deep card's content reads in chalk: every token answers with its dark value
            .environment(\.colorScheme, kind.isDeep ? .dark : scheme)
            .background { ZStack { ATSurfaceFill(kind); art() } }
            .clipShape(shape)
            .overlay(shape.strokeBorder(hairline(dark), lineWidth: 1))
            // a small soft shadow (handover §04: opacity 0.06–0.12, radius 8–14, y 3–6), softer still in dark
            .shadow(color: shadow(dark), radius: kind.isDeep ? 14 : 11, x: 0, y: kind.isDeep ? 6 : 4)
    }
    private func hairline(_ dark: Bool) -> LinearGradient {
        switch kind {
        case .deep:
            LinearGradient(colors: [.white.opacity(0.26), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom)
        default:
            LinearGradient(colors: dark ? [.white.opacity(0.14), .white.opacity(0.04)] : [.white, AT.graphite.opacity(0.09)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
    private func shadow(_ dark: Bool) -> Color {
        switch kind {
        case .deep(_, let b): b.opacity(dark ? 0.40 : 0.26)
        default: dark ? .black.opacity(0.26) : AT.rgb(0x16292E).opacity(0.085)
        }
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
}

/// A small label chip on a card („KAJA", „RUTIN", a time).
public struct ATChip: View {
    let text: String
    var strong: Bool
    var tint: Color?
    public init(_ text: String, strong: Bool = true, tint: Color? = nil) { self.text = text; self.strong = strong; self.tint = tint }
    public var body: some View {
        Text(text)
            .font(.caption.weight(strong ? .bold : .semibold)).tracking(strong ? 0.6 : 0).monospacedDigit()
            .foregroundStyle(tint ?? (strong ? VK.ink : VK.ink2))
            .lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Capsule().fill(VK.fg.opacity(strong ? 0.08 : 0.05)))
            .overlay(Capsule().strokeBorder(VK.fg.opacity(0.08)))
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
