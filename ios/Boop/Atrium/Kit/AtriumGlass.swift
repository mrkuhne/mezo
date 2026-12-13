import SwiftUI
import BoopDesign

// The Atrium's materials. Glass is rare on purpose: the hero's instruments and the navigation, nothing else.
// Everything on the floor is a plate (a quiet porcelain card) or open type between hairlines.

/// A thick slab of clear glass: real Liquid Glass, a bright bevelled rim, a hint of sage in its thickness and a soft
/// shadow that falls outside it (never darkening what is seen through it).
struct ATSlabModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    var tint: Color?
    var interactive = false
    var lift: CGFloat = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        // round 2: the reference's crystal block (frosted face, bevel, edge thickness) instead of Liquid Glass
        content
            .background {
                if reduceTransparency { shape.fill(AT.floor) } else { VKCrystal(shape, dark: scheme == .dark, depth: 3 * lift + 1) }
            }
    }

    private var glass: Glass {
        var g: Glass = scheme == .dark ? .regular : .clear
        if let tint { g = g.tint(tint) }
        return interactive ? g.interactive() : g
    }

    /// The bevel: light catches the top-left edge, the thickness shows sage at the bottom-right.
    private var rim: some View {
        ZStack {
            shape.strokeBorder(
                LinearGradient(stops: [
                    .init(color: .white.opacity(scheme == .dark ? 0.42 : 0.95), location: 0),
                    .init(color: .white.opacity(scheme == .dark ? 0.06 : 0.25), location: 0.45),
                    .init(color: AT.sage.opacity(scheme == .dark ? 0.30 : 0.38), location: 1),
                ], startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1.2)
            shape.inset(by: 1.2).strokeBorder(
                LinearGradient(colors: [.white.opacity(scheme == .dark ? 0.10 : 0.55), .clear],
                               startPoint: .top, endPoint: .center),
                lineWidth: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A contact shadow and an ambient one, cut out under the slab so the glass stays clear.
    private var shadow: some View {
        ZStack {
            shape.fill(AT.shade).blur(radius: 16 * lift).offset(y: 14 * lift).opacity(scheme == .dark ? 0.55 : 0.20)
            shape.fill(AT.shade).blur(radius: 3).offset(y: 2).opacity(scheme == .dark ? 0.45 : 0.12)
        }
        .mask {
            Rectangle().padding(-80)
                .overlay { shape.blendMode(.destinationOut) }
                .compositingGroup()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Puts the view on a slab of glass. Use only for the hero's instruments and the navigation.
    func atSlab<S: InsettableShape>(_ shape: S, tint: Color? = nil, interactive: Bool = false, lift: CGFloat = 1) -> some View {
        modifier(ATSlabModifier(shape: shape, tint: tint, interactive: interactive, lift: lift))
    }
    /// The usual slab: a rounded rectangle.
    func atSlab(radius: CGFloat = AT.slabRadius, tint: Color? = nil, interactive: Bool = false, lift: CGFloat = 1) -> some View {
        atSlab(RoundedRectangle(cornerRadius: radius, style: .continuous), tint: tint, interactive: interactive, lift: lift)
    }
    /// A quiet card on the floor: porcelain fill, a hairline, no shadow to speak of.
    func atPlate(radius: CGFloat = AT.plateRadius, padding: CGFloat = 16) -> some View {
        self.padding(padding).modifier(ATCrystalPlate(radius: radius))
    }
}

/// Atlas's mark: a small pearl with a champagne orbit — the companion's presence wherever it speaks or can be asked.
struct ATOrb: View {
    var size: CGFloat = 30
    /// The orbit ring breathes very slowly when true (never while the page scrolls; never with Reduce Motion).
    var alive = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turn = false

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: pearl, center: UnitPoint(x: 0.34, y: 0.28), startRadius: 0, endRadius: size * 0.72))
                .overlay {
                    Circle().fill(RadialGradient(colors: [.white.opacity(0.9), .white.opacity(0)],
                                                 center: UnitPoint(x: 0.32, y: 0.26), startRadius: 0, endRadius: size * 0.2))
                }
                .overlay { Circle().strokeBorder(.white.opacity(scheme == .dark ? 0.25 : 0.7), lineWidth: 0.8) }
                .shadow(color: AT.shade.opacity(scheme == .dark ? 0.5 : 0.22), radius: size * 0.12, y: size * 0.07)
                .frame(width: size * 0.74, height: size * 0.74)
            Ellipse()
                .trim(from: 0.06, to: 0.62)
                .stroke(AT.gold, style: StrokeStyle(lineWidth: max(1, size * 0.045), lineCap: .round))
                .frame(width: size, height: size * 0.44)
                .rotationEffect(.degrees(turn ? -14 : -24))
        }
        .frame(width: size, height: size)
        .onAppear {
            guard alive, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 5).repeatForever(autoreverses: true)) { turn = true }
        }
        .accessibilityHidden(true)
    }

    private var pearl: [Color] {
        scheme == .dark
            ? [Color(hex: 0xE9EFE2), Color(hex: 0x9DB38F), Color(hex: 0x4C6247)]
            : [Color(hex: 0xFFFFFF), Color(hex: 0xDDE5D3), Color(hex: 0x8FA584)]
    }
}

/// The frame of a sentence Atlas says: the pearl, the serif line, and an optional quiet second line.
struct ATVoice: View {
    let text: String
    var detail: String?
    var style: Font.TextStyle = .title3
    var lineLimit: Int? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text).font(.atVoice(style)).foregroundStyle(AT.ink).lineSpacing(2)
                .lineLimit(lineLimit).fixedSize(horizontal: false, vertical: true)
            if let detail, !detail.isEmpty {
                Text(detail).font(.subheadline).foregroundStyle(AT.ink2).lineLimit(lineLimit)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A card of the page in round 2: the same crystal block as the instruments (the reference has no opaque cards).
struct ATCrystalPlate: ViewModifier {
    let radius: CGFloat
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.background { VKCrystal(RoundedRectangle(cornerRadius: radius, style: .continuous), dark: scheme == .dark) }
    }
}
