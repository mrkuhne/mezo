import SwiftUI

// The Living Atlas ground and its moving parts (mezo-r36n9.415): a mineral page with paper grain, fine contour
// lines and two faint washes of colour; flowing lines and graphite particles for the hero cards. Everything is
// drawn in code, tinted from the palette, and stands still under Reduce Motion.

/// Soft washes of colour over the ground: ocean from the top, forest from the trailing edge.
struct ATWash: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let dark = scheme == .dark
        ZStack {
            EllipticalGradient(colors: [AT.ocean.opacity(dark ? 0.34 : 0.15), .clear], center: .init(x: 0.12, y: 0.06),
                               startRadiusFraction: 0, endRadiusFraction: 0.62)
            EllipticalGradient(colors: [AT.forest.opacity(dark ? 0.26 : 0.12), .clear], center: .init(x: 1.02, y: 0.44),
                               startRadiusFraction: 0, endRadiusFraction: 0.55)
            EllipticalGradient(colors: [AT.teal.opacity(dark ? 0.20 : 0.09), .clear], center: .init(x: 0.1, y: 0.98),
                               startRadiusFraction: 0, endRadiusFraction: 0.5)
        }
    }
}

/// The fine contour drawing of the ground: hills of a seeded field, like a map sheet.
public struct ATContourLayer: View {
    var seed: Int
    var strength: Double
    public init(seed: Int = 0, strength: Double = 1) { self.seed = seed; self.strength = strength }
    public var body: some View {
        ATContourField(bumps: Self.bumps[seed % Self.bumps.count], levels: 12, color: AT.contour.opacity(strength), lineWidth: 0.7, index: 4)
            .drawingGroup()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
    static let bumps: [[ATBump]] = [
        [ATBump(x: 0.86, y: 0.10, amp: 1.0, r: 0.30), ATBump(x: 0.10, y: 0.34, amp: 0.8, r: 0.26), ATBump(x: 0.78, y: 0.58, amp: 0.9, r: 0.34),
         ATBump(x: 0.16, y: 0.80, amp: 1.0, r: 0.30), ATBump(x: 0.60, y: 0.96, amp: 0.6, r: 0.22), ATBump(x: 0.46, y: 0.24, amp: 0.35, r: 0.16)],
        [ATBump(x: 1.00, y: 0.02, amp: 1.0, r: 0.34), ATBump(x: -0.04, y: 0.30, amp: 0.8, r: 0.26), ATBump(x: 1.02, y: 0.50, amp: 0.9, r: 0.30),
         ATBump(x: 0.00, y: 0.72, amp: 1.0, r: 0.30), ATBump(x: 0.86, y: 0.94, amp: 0.7, r: 0.26)],
    ]
}

/// The page ground of the Atlas looks. `contours: false` leaves the contour drawing to a parallax layer in the
/// scroll content (`atParallaxContours`).
public struct ATBackground: View {
    var contours: Bool
    @Environment(\.colorScheme) private var scheme
    public init(contours: Bool = true) { self.contours = contours }
    public var body: some View {
        ZStack {
            VK.ground
            ATWash()
            if contours { ATContourLayer() }
            ATPaperGrain(strength: scheme == .dark ? 0.05 : 0.07)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// The contour drawing lives behind the scroll content and moves a little slower than the page (a subtle scroll
    /// offset, no loop). Under Reduce Motion it scrolls with the page like a printed ground.
    public func atParallaxContours(_ on: Bool) -> some View { modifier(ATParallax(on: on)) }
}

struct ATParallax: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        if on {
            content.background(alignment: .top) {
                ATContourLayer(seed: 1, strength: 0.85)
                    .frame(height: 1700)
                    .visualEffect { [reduceMotion] c, p in
                        c.offset(y: reduceMotion ? 0 : -p.frame(in: .scrollView(axis: .vertical)).minY * 0.22)
                    }
                    .ignoresSafeArea()
            }
        } else {
            content
        }
    }
}

/// Flowing lines: a ribbon of fine lines that twists along its length — the „organic wave" of a hero card. Drawn in
/// a gradient; `animated` lets it flow slowly while it is on screen, otherwise it is one still moment.
public struct ATFlowLines: View {
    var colors: [Color]
    var lines: Int
    var animated: Bool
    var seed: Double
    var lineWidth: CGFloat
    /// Vertical centre of the ribbon (0 top … 1 bottom) and how tall it is, relative to the view.
    var centre: Double
    var spread: Double
    /// How strongly the ribbon is filled between its lines (0 = lines only).
    var body_: Double
    /// The ribbon's slope: how far its centre climbs from the leading to the trailing edge (in view heights).
    var rise: Double
    /// On screen, no Reduce Motion, no Low Power Mode: only then do the lines flow.
    @State private var lively = false
    /// The flow's own time: it rests at the still moment and carries on from where it stopped.
    @State private var clock = ATMotionClock()
    public init(colors: [Color], lines: Int = 22, animated: Bool = false, seed: Double = 0, lineWidth: CGFloat = 0.9,
                centre: Double = 0.5, spread: Double = 0.32, fill: Double = 0.12, rise: Double = 0) {
        self.colors = colors; self.lines = lines; self.animated = animated; self.seed = seed; self.lineWidth = lineWidth
        self.centre = centre; self.spread = spread; self.body_ = fill; self.rise = rise
    }
    public var body: some View {
        let moving = animated && lively
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !moving)) { timeline in
            Canvas { ctx, size in
                draw(&ctx, size, 2.1 + clock.time(at: timeline.date) * 0.16 + seed)
            }
        }
        .atLivelyMotion { lively = $0; clock.set(running: animated && $0) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        guard size.width > 2, size.height > 2, lines > 1 else { return }
        let shading = GraphicsContext.Shading.linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
        let steps = 64
        func point(_ u: Double, _ s: Int) -> CGPoint {
            let x = Double(s) / Double(steps)
            let mid = centre - rise * (x - 0.5) + 0.10 * sin(x * 3.1 + t * 0.9) + 0.04 * sin(x * 7.3 - t * 0.7)
            // the ribbon turns over along its length: where the cosine crosses zero the lines meet
            let turn = cos(x * 3.4 + t * 0.55 + 0.6) * 0.82 + 0.26 * sin(x * 1.7 - t * 0.3)
            let swell = 0.62 + 0.38 * sin(x * 2.2 + t * 0.4 + 1.1)
            return CGPoint(x: x * size.width, y: (mid + u * spread * turn * swell * 2) * size.height)
        }
        if body_ > 0 {
            // the silk between the outer lines
            var band = Path()
            for s in 0...steps { let p = point(-0.5, s); s == 0 ? band.move(to: p) : band.addLine(to: p) }
            for s in stride(from: steps, through: 0, by: -1) { band.addLine(to: point(0.5, s)) }
            band.closeSubpath()
            ctx.opacity = body_
            ctx.fill(band, with: shading)
        }
        for i in 0..<lines {
            let u = Double(i) / Double(lines - 1) - 0.5          // −0.5 … 0.5 across the ribbon
            var path = Path()
            for s in 0...steps { let p = point(u, s); s == 0 ? path.move(to: p) : path.addLine(to: p) }
            let edge = 1 - abs(u) * 1.2
            ctx.opacity = 0.28 + 0.55 * edge
            ctx.stroke(path, with: shading, style: StrokeStyle(lineWidth: i % 5 == 0 ? lineWidth * 1.5 : lineWidth, lineCap: .round, lineJoin: .round))
        }
    }
}
