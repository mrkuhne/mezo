import SwiftUI

// Horizont surfaces: the reading panel (day), the instrument panel (night), the well, the painted horizon, the
// insight card with its vignette, the hex seal. See docs/superpowers/research/atlas-horizont/01-kreativ-irany.md §3.

public enum HZSurface: Sendable {
    /// Reading: white / dusk navy, a soft lilac shadow in light.
    case day
    /// Instrument: night in both looks; its content is forced into the dark scheme.
    case night
    /// A well inside a panel.
    case well
    /// Only the shape (for a painted or tinted fill drawn by the caller).
    case bare
}

public extension View {
    /// Puts the content on a Horizont surface. `padding` nil = no inner padding.
    func hzPanel(_ surface: HZSurface = .day, radius: CGFloat = HZRadius.panel,
                 padding: CGFloat? = HZSpace.l) -> some View {
        modifier(HZPanelModifier(surface: surface, radius: radius, padding: padding))
    }
}

private struct HZPanelModifier: ViewModifier {
    let surface: HZSurface
    let radius: CGFloat
    let padding: CGFloat?
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let inner = content.padding(padding ?? 0)
        switch surface {
        case .day:
            inner
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(HZ.panel, in: shape)
                .overlay(shape.strokeBorder(HZ.hairline, lineWidth: scheme == .dark ? 1 : 0.5))
                .shadow(color: HZ.shadow, radius: 18, y: 8)
        case .night:
            inner
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.colorScheme, .dark)
                .background {
                    shape.fill(LinearGradient(colors: [HZ.night, HZ.nightDeep], startPoint: .top, endPoint: .bottom))
                        .overlay(alignment: .topTrailing) {
                            // a faint violet nebula in the corner: the instrument's own light, not decoration
                            RadialGradient(colors: [HZ.violet.opacity(0.22), .clear], center: .topTrailing,
                                           startRadius: 0, endRadius: 180)
                                .clipShape(shape)
                        }
                }
                .overlay(shape.strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.14), .white.opacity(0.03)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1))
                .shadow(color: scheme == .dark ? .clear : Color(hex: 0x1B1540).opacity(0.18), radius: 16, y: 8)
        case .well:
            inner
                .background(HZ.well, in: shape)
        case .bare:
            inner.clipShape(shape)
        }
    }
}

/// A panel's caps label with an optional "Mind ›" link on the right ("TODAY'S SCHEDULE … View All").
public struct HZSectionHead: View {
    let title: String
    let action: (title: String, run: () -> Void)?
    let color: Color
    public init(_ title: String, color: Color = HZ.ink3, action: (title: String, run: () -> Void)? = nil) {
        self.title = title; self.action = action; self.color = color
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            HZLabel(title, color: color).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let action {
                Button(action: action.run) {
                    HStack(spacing: 2) {
                        Text(action.title).font(HZFont.subhead.weight(.medium))
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(HZ.ink2)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(HZPressStyle())
            }
        }
    }
}

// MARK: - painted horizon

/// The painted world at the top of a page: the painting (or a drawn sky when it is missing), a veil that turns it
/// into a reading ground, a slow parallax tied to the scroll. Reduce Motion: no parallax.
public struct HZWorldHero<Content: View>: View {
    let world: HZWorld
    let height: CGFloat
    let scroll: CGFloat
    let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    public init(world: HZWorld, height: CGFloat = 340, scroll: CGFloat = 0, @ViewBuilder content: () -> Content) {
        self.world = world; self.height = height; self.scroll = scroll; self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: HZRadius.panel, style: .continuous)
        ZStack(alignment: .bottomLeading) {
            HZPainting(world: world)
                .offset(y: reduceMotion ? 0 : min(max(scroll * 0.18, -30), 40))
                .scaleEffect(reduceMotion ? 1 : 1 + max(0, -scroll) / 900, anchor: .bottom)
                .frame(height: height)
                .clipped()
            // the veil: the bottom third reads like the night panel so white type always holds
            LinearGradient(stops: [
                .init(color: .clear, location: 0.0),
                .init(color: HZ.nightDeep.opacity(0.10), location: 0.38),
                .init(color: HZ.nightDeep.opacity(0.78), location: 0.82),
                .init(color: HZ.nightDeep.opacity(0.92), location: 1.0),
            ], startPoint: .top, endPoint: .bottom)
            content
                .padding(HZSpace.l + 2)
                .environment(\.colorScheme, .dark)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(scheme == .dark ? 0.10 : 0.0), lineWidth: 1))
        .shadow(color: Color(hex: 0x2A1C66).opacity(scheme == .dark ? 0 : 0.22), radius: 22, y: 12)
    }
}

/// A world's painting, or its drawn sky (gradient + horizon glow + planet) when the asset is missing.
public struct HZPainting: View {
    let world: HZWorld
    public init(world: HZWorld) { self.world = world }
    public var body: some View {
        GeometryReader { geo in
            ZStack {
                HZDrawnSky(world: world)
                if let name = world.painting, HZAssets.has(name) {
                    Image(name).resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

/// The fallback sky: always right with no painting at all.
public struct HZDrawnSky: View {
    let world: HZWorld
    public init(world: HZWorld) { self.world = world }
    public var body: some View {
        GeometryReader { g in
            ZStack {
                LinearGradient(colors: world.sky, startPoint: .top, endPoint: .bottom)
                Circle().fill(RadialGradient(colors: [HZ.amber.opacity(0.85), HZ.rose.opacity(0.25), .clear],
                                             center: .center, startRadius: 0, endRadius: g.size.width * 0.45))
                    .frame(width: g.size.width * 0.9).offset(y: g.size.height * 0.42)
                Circle().fill(LinearGradient(colors: [.white.opacity(0.9), world.sky[1].opacity(0.6)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: g.size.width * 0.12)
                    .offset(x: g.size.width * 0.28, y: -g.size.height * 0.28)
                    .opacity(0.8)
            }
        }
    }
}

/// Image assets may be missing on a fresh checkout; components check before they draw.
public enum HZAssets {
    nonisolated(unsafe) private static var cache: [String: Bool] = [:]
    public static func has(_ name: String) -> Bool {
        if let hit = cache[name] { return hit }
        #if canImport(UIKit)
        let ok = UIImage(named: name) != nil
        #else
        let ok = false
        #endif
        cache[name] = ok
        return ok
    }
}

// MARK: - insight card

/// An observation with its painted vignette at the right edge ("INSPIRE ME" quote cards): the quote mark in the arc,
/// the text, the source in caps. The vignette fades into the panel; it never sits under text.
public struct HZInsightCard<Trailing: View>: View {
    let text: String
    let source: String?
    let vignette: String?
    let tint: Color
    let trailing: Trailing

    public init(_ text: String, source: String? = nil, vignette: String? = nil, tint: Color = HZ.violet,
                @ViewBuilder trailing: () -> Trailing) {
        self.text = text; self.source = source; self.vignette = vignette; self.tint = tint; self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: HZSpace.m) {
            HZQuoteMark(color: tint).frame(width: 18, height: 14).padding(.top, 3)
            VStack(alignment: .leading, spacing: 6) {
                Text(text).font(HZFont.callout.weight(.medium)).foregroundStyle(HZ.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let source { HZLabel("— " + source) }
                trailing
            }
            Spacer(minLength: vignette == nil ? 0 : 86)
        }
        .padding(HZSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .trailing) {
            if let vignette, HZAssets.has(vignette) {
                Image(vignette).resizable().scaledToFill()
                    .frame(width: 120)
                    .mask(LinearGradient(colors: [.clear, .black.opacity(0.9), .black], startPoint: .leading, endPoint: .trailing))
                    .clipped()
                    .accessibilityHidden(true)
            }
        }
        .background(HZ.panel)
        .clipShape(RoundedRectangle(cornerRadius: HZRadius.inner + 2, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: HZRadius.inner + 2, style: .continuous).strokeBorder(HZ.hairline, lineWidth: 1))
    }
}

public extension HZInsightCard where Trailing == EmptyView {
    init(_ text: String, source: String? = nil, vignette: String? = nil, tint: Color = HZ.violet) {
        self.init(text, source: source, vignette: vignette, tint: tint) { EmptyView() }
    }
}

/// The opening quote mark, drawn (two slanted drops).
public struct HZQuoteMark: View {
    let color: Color
    public init(color: Color = HZ.violet) { self.color = color }
    public var body: some View {
        Canvas { ctx, size in
            let w = size.width / 2 - 1
            for i in 0..<2 {
                let x = CGFloat(i) * (w + 2)
                var p = Path()
                p.addEllipse(in: CGRect(x: x, y: size.height * 0.35, width: w, height: w))
                p.move(to: CGPoint(x: x + 1, y: size.height * 0.55))
                p.addQuadCurve(to: CGPoint(x: x + w * 0.85, y: 0), control: CGPoint(x: x, y: size.height * 0.05))
                p.addLine(to: CGPoint(x: x + w, y: size.height * 0.12))
                p.addQuadCurve(to: CGPoint(x: x + w * 0.5, y: size.height * 0.5), control: CGPoint(x: x + w * 0.4, y: size.height * 0.2))
                ctx.fill(p, with: .linearGradient(Gradient(colors: [color, HZ.amber]), startPoint: .zero,
                                                  endPoint: CGPoint(x: size.width, y: size.height)))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - hex seal

/// A hexagonal seal for a real achievement (a record, a kept streak): arc-gradient rim, glyph inside.
public struct HZHexSeal<Glyph: View>: View {
    let lit: Bool
    let size: CGFloat
    let glyph: Glyph
    public init(lit: Bool = true, size: CGFloat = 56, @ViewBuilder glyph: () -> Glyph) {
        self.lit = lit; self.size = size; self.glyph = glyph()
    }
    public var body: some View {
        ZStack {
            HZHexagon().fill(LinearGradient(colors: [HZ.night, Color(hex: 0x2A2360)], startPoint: .top, endPoint: .bottom))
            HZHexagon().strokeBorder(lit ? AnyShapeStyle(HZ.arc(.topLeading, .bottomTrailing)) : AnyShapeStyle(HZ.track),
                                     lineWidth: 2.5)
            glyph.foregroundStyle(lit ? AnyShapeStyle(HZ.arc(.top, .bottom)) : AnyShapeStyle(Color.white.opacity(0.35)))
        }
        .frame(width: size, height: size * 1.08)
        .shadow(color: lit ? HZ.violet.opacity(0.35) : .clear, radius: 10)
        .environment(\.colorScheme, .dark)
    }
}

public struct HZHexagon: InsettableShape {
    var inset: CGFloat = 0
    public init() {}
    public func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let w = r.width, h = r.height
        var p = Path()
        let pts = [CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.maxX, y: r.minY + h * 0.25),
                   CGPoint(x: r.maxX, y: r.minY + h * 0.75), CGPoint(x: r.midX, y: r.maxY),
                   CGPoint(x: r.minX, y: r.minY + h * 0.75), CGPoint(x: r.minX, y: r.minY + h * 0.25)]
        _ = w
        p.move(to: pts[0])
        for pt in pts.dropFirst() { p.addLine(to: pt) }
        p.closeSubpath()
        return p
    }
    public func inset(by amount: CGFloat) -> HZHexagon { var c = self; c.inset += amount; return c }
}
