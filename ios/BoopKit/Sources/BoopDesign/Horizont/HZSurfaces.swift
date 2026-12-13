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

/// The fallback sky: always right with no painting at all — the world's gradient, a starfield, the horizon glow, its
/// planet and the world's own silhouette on the horizon (Kristályváros spires, Kertkupola dome, Csillagvizsgáló,
/// Gerinc ridge, Köd nebula). Drawn in one `Canvas`, so it costs one layer.
public struct HZDrawnSky: View {
    let world: HZWorld
    public init(world: HZWorld) { self.world = world }

    public var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: world.sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            var rng = HZSeeded(seed: UInt64(world.key.unicodeScalars.reduce(7) { $0 &* 31 &+ UInt64($1.value) }))
            // stars in the upper half
            for _ in 0..<46 {
                let x = rng.next() * w, y = rng.next() * h * 0.55, r = 0.5 + rng.next() * 1.3
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(0.25 + rng.next() * 0.55)))
            }
            if world.key == "test" { nebula(&ctx, w, h) }
            // the horizon glow
            let horizon = h * 0.72
            ctx.fill(Path(ellipseIn: CGRect(x: -w * 0.1, y: horizon - h * 0.28, width: w * 1.2, height: h * 0.56)),
                     with: .radialGradient(Gradient(colors: [HZ.amber.opacity(0.75), HZ.rose.opacity(0.28), .clear]),
                                           center: CGPoint(x: w * 0.5, y: horizon), startRadius: 0, endRadius: w * 0.62))
            planet(&ctx, w, h)
            switch world.key {
            case "ma": spires(&ctx, w, h, horizon, &rng)
            case "etel": dome(&ctx, w, h, horizon)
            case "naplo": observatory(&ctx, w, h, horizon)
            case "edzes": ridge(&ctx, w, h)
            default: sea(&ctx, w, h, horizon)
            }
        }
        .accessibilityHidden(true)
    }

    private var ground: Color { HZ.nightDeep }

    private func planet(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
        let ringed = world.key == "naplo" || world.key == "test"
        let r = w * (ringed ? 0.13 : 0.08)
        let c = CGPoint(x: w * 0.74, y: h * (ringed ? 0.24 : 0.2))
        let body = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        ctx.fill(body, with: .linearGradient(Gradient(colors: [.white.opacity(0.92), world.hue.opacity(0.55), world.sky[0].opacity(0.4)]),
                                             startPoint: CGPoint(x: c.x - r, y: c.y - r), endPoint: CGPoint(x: c.x + r, y: c.y + r)))
        if ringed {
            var ring = Path(ellipseIn: CGRect(x: c.x - r * 1.9, y: c.y - r * 0.38, width: r * 3.8, height: r * 0.76))
            ring = ring.applying(CGAffineTransform(translationX: -c.x, y: -c.y).concatenating(.init(rotationAngle: -0.32))
                .concatenating(.init(translationX: c.x, y: c.y)))
            ctx.stroke(ring, with: .color(.white.opacity(0.55)), lineWidth: 1.6)
        }
    }

    private func silhouette(_ ctx: inout GraphicsContext, _ p: Path, _ h: CGFloat, top: CGFloat, alpha: Double = 0.92) {
        ctx.fill(p, with: .linearGradient(Gradient(colors: [world.sky.last!.opacity(alpha * 0.85), ground.opacity(alpha)]),
                                          startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
    }

    /// Kristályváros: slender crystal spires of different heights, a few lit windows, the lake under them.
    private func spires(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ horizon: CGFloat, _ rng: inout HZSeeded) {
        var p = Path()
        let count = 13
        for i in 0..<count {
            let cx = w * (0.04 + 0.92 * CGFloat(i) / CGFloat(count - 1)) + (rng.next() - 0.5) * 10
            let mid = 1 - abs(CGFloat(i) - CGFloat(count) / 2) / CGFloat(count)   // taller in the middle
            let top = horizon - h * (0.08 + 0.32 * mid * (0.6 + rng.next() * 0.5))
            let half = 5 + rng.next() * 9
            p.move(to: CGPoint(x: cx - half, y: horizon + 2))
            p.addLine(to: CGPoint(x: cx - half, y: top + half * 2.6))
            p.addLine(to: CGPoint(x: cx, y: top))
            p.addLine(to: CGPoint(x: cx + half, y: top + half * 2.6))
            p.addLine(to: CGPoint(x: cx + half, y: horizon + 2))
            p.closeSubpath()
            for _ in 0..<3 where rng.next() > 0.45 {
                let wy = top + half * 3 + rng.next() * (horizon - top - half * 3)
                ctx.fill(Path(CGRect(x: cx - 1, y: wy, width: 2, height: 2)), with: .color(HZ.amber.opacity(0.9)))
            }
        }
        silhouette(&ctx, p, h, top: horizon - h * 0.4)
        lake(&ctx, w, h, horizon)
    }

    /// Kertkupola: a geodesic glass dome on a low hill, glowing plants inside.
    private func dome(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ horizon: CGFloat) {
        var hill = Path()
        hill.move(to: CGPoint(x: 0, y: horizon + h * 0.04))
        hill.addQuadCurve(to: CGPoint(x: w, y: horizon), control: CGPoint(x: w * 0.5, y: horizon - h * 0.08))
        hill.addLine(to: CGPoint(x: w, y: h)); hill.addLine(to: CGPoint(x: 0, y: h)); hill.closeSubpath()
        let r = w * 0.27, c = CGPoint(x: w * 0.5, y: horizon - h * 0.02)
        let domeRect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
        var glass = Path()
        glass.addArc(center: c, radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        glass.closeSubpath()
        ctx.fill(glass, with: .linearGradient(Gradient(colors: [.white.opacity(0.18), world.hue.opacity(0.22)]),
                                              startPoint: domeRect.origin, endPoint: CGPoint(x: c.x, y: c.y)))
        for k in 1...3 {   // the plants: soft glowing mounds inside the glass
            let x = c.x + CGFloat(k - 2) * r * 0.5
            ctx.fill(Path(ellipseIn: CGRect(x: x - r * 0.28, y: c.y - r * 0.3, width: r * 0.56, height: r * 0.5)),
                     with: .radialGradient(Gradient(colors: [world.hue.opacity(0.8), world.hue.opacity(0)]),
                                           center: CGPoint(x: x, y: c.y - r * 0.08), startRadius: 0, endRadius: r * 0.3))
        }
        var grid = Path()
        for a in stride(from: 200.0, through: 340.0, by: 28.0) {   // meridians
            let rad = a * .pi / 180
            grid.move(to: c); grid.addLine(to: CGPoint(x: c.x + r * cos(rad), y: c.y + r * sin(rad)))
        }
        for f in [0.45, 0.75] {   // parallels
            grid.addArc(center: c, radius: r * f, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        }
        ctx.stroke(grid, with: .color(.white.opacity(0.35)), lineWidth: 0.8)
        ctx.stroke(glass, with: .color(.white.opacity(0.7)), lineWidth: 1.4)
        silhouette(&ctx, hill, h, top: horizon - h * 0.08)
    }

    /// Csillagvizsgáló: the domed observatory on a rocky rise, its window lit, the still lake below.
    private func observatory(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ horizon: CGFloat) {
        var rise = Path()
        rise.move(to: CGPoint(x: 0, y: horizon))
        rise.addLine(to: CGPoint(x: w * 0.12, y: horizon - h * 0.05))
        rise.addLine(to: CGPoint(x: w * 0.3, y: horizon - h * 0.1))
        rise.addLine(to: CGPoint(x: w * 0.42, y: horizon - h * 0.04))
        rise.addLine(to: CGPoint(x: w * 0.55, y: horizon))
        rise.addLine(to: CGPoint(x: w, y: horizon))
        rise.addLine(to: CGPoint(x: w, y: h)); rise.addLine(to: CGPoint(x: 0, y: h)); rise.closeSubpath()
        let base = CGRect(x: w * 0.2, y: horizon - h * 0.2, width: w * 0.16, height: h * 0.11)
        rise.addRect(base)
        rise.addArc(center: CGPoint(x: base.midX, y: base.minY), radius: base.width * 0.5,
                    startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        silhouette(&ctx, rise, h, top: horizon - h * 0.3)
        ctx.fill(Path(CGRect(x: base.midX - 3, y: base.minY - base.width * 0.5, width: 6, height: base.width * 0.5)),
                 with: .color(HZ.amber.opacity(0.85)))   // the slit, open to the sky
        ctx.fill(Path(CGRect(x: base.midX - 2, y: base.midY, width: 4, height: 5)), with: .color(HZ.amber.opacity(0.9)))
        lake(&ctx, w, h, horizon)
    }

    /// Gerinc: three layers of ridge climbing to a peak, a thin path of light, a slender tower on the far summit.
    private func ridge(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
        let layers: [(CGFloat, [CGFloat], Double)] = [
            (0.62, [0.7, 0.45, 0.62, 0.3, 0.5, 0.66], 0.45),
            (0.7, [0.78, 0.6, 0.5, 0.64, 0.42, 0.7], 0.7),
            (0.8, [0.86, 0.72, 0.8, 0.66, 0.84, 0.78], 0.95),
        ]
        for (i, layer) in layers.enumerated() {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: h * layer.1[0]))
            for (k, y) in layer.1.enumerated() where k > 0 {
                p.addLine(to: CGPoint(x: w * CGFloat(k) / CGFloat(layer.1.count - 1), y: h * y))
            }
            p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: 0, y: h)); p.closeSubpath()
            silhouette(&ctx, p, h, top: h * layer.0 - h * 0.2, alpha: layer.2)
            if i == 0 {   // the tower on the far summit
                let x = w * 0.6, y = h * 0.3
                ctx.fill(Path(CGRect(x: x - 1.5, y: y - h * 0.08, width: 3, height: h * 0.08)), with: .color(ground.opacity(0.6)))
                ctx.fill(Path(ellipseIn: CGRect(x: x - 2.5, y: y - h * 0.085, width: 5, height: 5)), with: .color(HZ.amber))
            }
        }
        var path = Path()   // the path of light up the near ridge
        path.move(to: CGPoint(x: w * 0.18, y: h))
        path.addCurve(to: CGPoint(x: w * 0.6, y: h * 0.66), control1: CGPoint(x: w * 0.4, y: h * 0.9),
                      control2: CGPoint(x: w * 0.36, y: h * 0.72))
        ctx.stroke(path, with: .color(HZ.amber.opacity(0.55)), style: StrokeStyle(lineWidth: 1.4, dash: [3, 4]))
    }

    /// Köd: soft clouds of colour over the dark sea.
    private func nebula(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
        var blurred = ctx
        blurred.addFilter(.blur(radius: 26))
        let clouds: [(CGFloat, CGFloat, CGFloat, Color)] = [
            (0.25, 0.3, 0.5, HZ.violet), (0.62, 0.22, 0.45, HZ.blue), (0.45, 0.45, 0.4, HZ.rose),
        ]
        for c in clouds {
            blurred.fill(Path(ellipseIn: CGRect(x: w * c.0 - w * c.2 / 2, y: h * c.1 - h * c.2 / 3, width: w * c.2, height: h * c.2 / 1.5)),
                         with: .color(c.3.opacity(0.45)))
        }
    }

    private func sea(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ horizon: CGFloat) {
        silhouette(&ctx, Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)), h, top: horizon)
        ctx.fill(Path(CGRect(x: 0, y: horizon - 0.5, width: w, height: 1)), with: .color(.white.opacity(0.6)))
    }

    private func lake(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ horizon: CGFloat) {
        for k in 0..<5 {   // light on still water
            let y = horizon + 8 + CGFloat(k) * 7
            let half = w * (0.18 - CGFloat(k) * 0.025)
            ctx.fill(Path(CGRect(x: w * 0.5 - half, y: y, width: half * 2, height: 1.2)), with: .color(HZ.amber.opacity(0.4 - Double(k) * 0.06)))
        }
    }
}

/// A tiny seeded generator: the same world draws the same sky every time.
struct HZSeeded {
    var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((state >> 33) & 0xFFFFFF) / CGFloat(0xFFFFFF)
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
