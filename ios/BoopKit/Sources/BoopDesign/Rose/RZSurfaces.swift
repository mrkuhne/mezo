import SwiftUI

/// The ground of every page: **one glass slab** — a monochrome blush (umber at night) with the reference's
/// architectural reflections: two broad diagonal beams of light and the thin lines of a window frame crossing the
/// whole screen. The page's tone is only a whisper in the upper corner. Painted once (no blur, no animation), so a
/// long page scrolls over it for free.
public struct RZGround: View {
    let tone: RZTone
    public init(_ tone: RZTone = .ma) { self.tone = tone }
    public var body: some View {
        ZStack {
            LinearGradient(colors: [RZ.groundTop, RZ.groundMid, RZ.groundLow], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [RZ.cool.opacity(0.75), RZ.cool.opacity(0)], center: .init(x: 0.0, y: 0.0), startRadius: 0, endRadius: 340)
            RadialGradient(colors: [tone.bloom.opacity(0.55), tone.bloom.opacity(0)], center: .init(x: 1.0, y: 0.06), startRadius: 0, endRadius: 360)
            RZReflections()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The reference's window reflections: two soft diagonal beams and a few hairline frame lines, in white light (by
/// day) or a faint copper glow (by night). Decoration only; never moves.
public struct RZReflections: View {
    @Environment(\.colorScheme) private var scheme
    public init() {}
    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let light: Color = scheme == .dark ? Color(hex: 0xE0A47B) : .white
            let k: Double = scheme == .dark ? 0.10 : 1
            ZStack {
                beam(w: w, h: h, x: 0.18, width: 0.34, color: light, alpha: 0.42 * k)
                beam(w: w, h: h, x: 0.62, width: 0.16, color: light, alpha: 0.30 * k)
                Path { p in
                    // two parallel mullions and one transom, tilted like a reflected window
                    p.move(to: CGPoint(x: w * 0.30, y: -20)); p.addLine(to: CGPoint(x: w * 1.05, y: h * 0.62))
                    p.move(to: CGPoint(x: w * 0.42, y: -20)); p.addLine(to: CGPoint(x: w * 1.10, y: h * 0.56))
                    p.move(to: CGPoint(x: -20, y: h * 0.40)); p.addLine(to: CGPoint(x: w * 0.75, y: -10))
                }
                .stroke(light.opacity(0.55 * k), lineWidth: 1)
            }
            .blendMode(scheme == .dark ? .plusLighter : .normal)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private func beam(w: CGFloat, h: CGFloat, x: CGFloat, width: CGFloat, color: Color, alpha: Double) -> some View {
        LinearGradient(stops: [.init(color: color.opacity(0), location: 0), .init(color: color.opacity(alpha), location: 0.5),
                               .init(color: color.opacity(0), location: 1)], startPoint: .leading, endPoint: .trailing)
            .frame(width: w * width, height: h * 1.6)
            .rotationEffect(.degrees(-34))
            .position(x: w * x, y: h * 0.42)
    }
}

/// How high a pane floats.
public enum RZLift: Sendable { case flat, raised, floating }

/// **The pane** — pearl glass: a translucent wash over the ground, a bright top rim, a whisper of copper round the
/// edge and a soft warm shadow. It is painted, not blurred: over the smooth ground it reads as frosted glass and
/// costs nothing while scrolling. With Reduce Transparency it turns opaque.
public struct RZPaneShape: View {
    var radius: CGFloat
    var lift: RZLift
    var tint: Color?
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorSchemeContrast) private var contrast
    public init(radius: CGFloat = RZ.Radius.pane, lift: RZLift = .raised, tint: Color? = nil) {
        self.radius = radius; self.lift = lift; self.tint = tint
    }
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape.fill(solid ? AnyShapeStyle(RZ.groundTop) : AnyShapeStyle(LinearGradient(colors: [RZ.glassTop, RZ.glassLow], startPoint: .topLeading, endPoint: .bottomTrailing)))
            // the slab's own reflection: one faint diagonal band, so every pane reads as a piece of glass
            .overlay { if !solid { RZSheen(radius: radius).opacity(0.55) } }
            // the tint is a wash from the top-trailing corner, never a flat fill: pass it already faint (≈ 0.1–0.2)
            .overlay { if let tint { shape.fill(LinearGradient(colors: [tint, tint.opacity(0)], startPoint: .topTrailing, endPoint: .bottomLeading)) } }
            .overlay(shape.strokeBorder(LinearGradient(stops: [.init(color: RZ.glassRim, location: 0), .init(color: RZ.glassRim.opacity(0.2), location: 0.5),
                                                              .init(color: RZ.glassRim.opacity(0.6), location: 1)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.6))
            .overlay(shape.strokeBorder(contrast == .increased ? RZ.ink3 : RZ.glassEdge, lineWidth: contrast == .increased ? 1 : 0.7))
            .background {
                switch lift {
                case .flat: EmptyView()
                case .raised: shape.fill(RZ.glassLow.opacity(0.01)).shadow(color: RZ.glassShadow, radius: 20, x: 0, y: 12)
                case .floating: shape.fill(RZ.glassLow.opacity(0.01)).shadow(color: RZ.glassShadow.opacity(1.4), radius: 30, x: 0, y: 18)
                }
            }
            .accessibilityHidden(true)
    }
}

/// **The light arc** — the reference's diagonal reflection: one soft band of light across a hero pane. Still by
/// default; `drift` (-1…1) slides it a few points (a scroll or a press may feed it). Decoration only.
public struct RZSheen: View {
    var radius: CGFloat
    var drift: CGFloat
    public init(radius: CGFloat = RZ.Radius.hero, drift: CGFloat = 0) { self.radius = radius; self.drift = drift }
    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            LinearGradient(stops: [.init(color: .white.opacity(0), location: 0.30), .init(color: .white.opacity(0.34), location: 0.46),
                                   .init(color: .white.opacity(0.10), location: 0.54), .init(color: .white.opacity(0), location: 0.66)],
                           startPoint: .init(x: 0.0, y: 1.0), endPoint: .init(x: 1.0, y: 0.0))
                .frame(width: w * 1.6).offset(x: -w * 0.3 + drift * 24)
                .blendMode(.plusLighter)
        }
        .opacity(0.55)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

public extension View {
    /// Content on a pane: padding and the pearl glass behind it.
    func rzPane(padding: CGFloat = 18, radius: CGFloat = RZ.Radius.pane, lift: RZLift = .raised, tint: Color? = nil) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background { RZPaneShape(radius: radius, lift: lift, tint: tint) }
    }
    /// A hero pane: larger radius, floats higher, carries the light arc.
    func rzHeroPane(padding: CGFloat = 20, tint: Color? = nil) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background { RZPaneShape(radius: RZ.Radius.hero, lift: .floating, tint: tint).overlay(RZSheen(radius: RZ.Radius.hero)) }
    }
    /// A quiet inset well: a tile inside a pane, an input, an unlit state. Never a second card with its own shadow.
    func rzWell(padding: CGFloat = 12, radius: CGFloat = RZ.Radius.tile) -> some View {
        self.padding(padding).background(RZ.well, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// A section's head on the open ground: a small-caps eyebrow, the title, and an optional action on the right.
public struct RZSectionHead<Trailing: View>: View {
    let eyebrow: String?
    let title: String
    let trailing: Trailing
    public init(_ title: String, eyebrow: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title; self.eyebrow = eyebrow; self.trailing = trailing()
    }
    public var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                if let eyebrow { Text(eyebrow).rzLabel(RZ.copperText) }
                Text(title).font(RZType.title).foregroundStyle(RZ.ink).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 4)
    }
}

public extension RZSectionHead where Trailing == EmptyView {
    init(_ title: String, eyebrow: String? = nil) { self.init(title, eyebrow: eyebrow) { EmptyView() } }
}

/// The small text action beside a section head („Mind", „Részletek"): copper text and a chevron, a 44 pt target.
public struct RZLinkButton: View {
    let title: String
    let action: () -> Void
    public init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title).font(.footnote.weight(.semibold))
                Image(systemName: "chevron.right").font(.caption2.weight(.bold)).accessibilityHidden(true)
            }
            .foregroundStyle(RZ.copperText)
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(RZPress())
    }
}

/// The press of everything tappable in Rosé: it sinks a hair, dims, and ticks. Reduce Motion: only dims.
public struct RZPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let tick: Bool
    let scale: CGFloat
    public init(tick: Bool = true, scale: CGFloat = 0.97) { self.tick = tick; self.scale = scale }
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? scale : 1)
            .opacity(configuration.isPressed ? 0.84 : 1)
            .animation(RZMotion.micro, value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, now in now && tick }
    }
}
