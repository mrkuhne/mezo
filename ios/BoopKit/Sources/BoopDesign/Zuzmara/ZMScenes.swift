import SwiftUI

/// The five winter windows of Atlas · Zúzmara, drawn in code (mezo-r36n9.439): one family — layered ridges with snow
/// edges, a line of spruce, a small cabin with a chimney, frost in the foreground — each page its own hour and place.
/// Ma: dawn over the ridges. Étel: a sheltered valley with birches. Napló: dusk over a frozen lake, moon and first
/// stars. Edzés: sharp peaks and the path up. Test: still mist over the lake. Dark mode turns every scene to its night.
///
/// `weather` (round 2 §1) lays the user's inner weather over the scene — sun, clouds and snow, wind, fog, night →
/// sunrise, the lit trail, the cabin's windows, alpenglow, frost or heavy flakes. nil = `ZMWeather.calm`. A change
/// springs over in ≈0.6 s (a still cross-fade under Reduce Motion, where the moving layers hold a still frame).
public struct ZMDrawnScene: View {
    let scene: ZMScene
    let weather: ZMWeather?
    let stage: Int?
    @Environment(\.accessibilityReduceMotion) private var reduce
    /// `stage` (onboarding): how much of the Ma scene is drawn — 1 sky and the far ridge, 2 + near ridge, pines, cabin;
    /// nil (the default) = the whole scene, so nothing else changes. A stage change fades the layers in.
    public init(scene: ZMScene, weather: ZMWeather? = nil, stage: Int? = nil) { self.scene = scene; self.weather = weather; self.stage = stage }

    public var body: some View {
        ZMWeatherCanvas(scene: scene, v: ZMWeatherVector(weather ?? .calm, reveal: stage.map(Double.init) ?? 9))
            .animation(ZMMotion.resolve(ZMMotion.weather, reduce: reduce), value: weather)
            .animation(ZMMotion.resolve(.easeInOut(duration: 1.1), reduce: reduce), value: stage)
            .accessibilityHidden(true)
    }
}

// MARK: - geometry shared by the still and the moving layers

/// Where things stand in a scene of a given size: the ridges, the summit the trail climbs, the cabin and its chimney.
struct ZMSceneGeometry {
    struct Ridge { let base: CGFloat; let points: [CGPoint] }

    let ridges: [Ridge]
    let summit: CGPoint
    let cabinBase: CGPoint
    let cabinScale: CGFloat
    /// The zig-zag up the first ridge, from its foot to the summit.
    let trail: [CGPoint]

    init(scene: ZMScene, size: CGSize) {
        let w = size.width, h = size.height
        // (base, amplitude, seed, peaks) — the first ridge carries the trail
        let specs: [(CGFloat, CGFloat, Int, Int)] = switch scene {
        case .ma: [(0.56, 0.20, 1, 5), (0.68, 0.14, 2, 4)]
        case .etel: [(0.58, 0.10, 4, 3)]
        case .naplo: [(0.58, 0.12, 6, 4)]
        case .edzes: [(0.50, 0.30, 8, 3), (0.70, 0.16, 9, 5)]
        case .test: [(0.60, 0.08, 11, 4)]
        }
        let all = specs.map { Ridge(base: $0.0, points: Self.points(w, h, base: $0.0, amp: $0.1, seed: $0.2, peaks: $0.3)) }
        ridges = all
        let first = all[0].points
        let peaks = stride(from: 1, to: first.count - 1, by: 2).map { first[$0] }
        let inner = peaks.filter { $0.x > w * 0.15 && $0.x < w * 0.9 }
        let top: CGPoint = if scene == .edzes, let right = peaks.min(by: { abs($0.x - w * 0.84) < abs($1.x - w * 0.84) }) {
            right   // Edzés: the peak its path already climbs toward
        } else {
            (inner.isEmpty ? peaks : inner).min { $0.y < $1.y } ?? CGPoint(x: w / 2, y: h / 2)
        }
        summit = top

        let (fx, fy, k): (CGFloat, CGFloat, CGFloat) = switch scene {
        case .ma: (0.80, 0.886, 0.066)
        case .etel: (0.79, 0.866, 0.066)
        case .naplo: (0.80, 0.664, 0.044)
        case .edzes: (0.86, 0.905, 0.062)
        case .test: (0.79, 0.644, 0.040)
        }
        cabinBase = CGPoint(x: w * fx, y: h * fy)
        cabinScale = min(w, h * 1.7) * k

        let foot = top.y + (h * all[0].base - top.y) * 0.82
        let legs = 5
        var zig: [CGPoint] = (0...legs).map { i in
            let f = CGFloat(i) / CGFloat(legs)
            let y = foot + (top.y - foot) * f
            let half = (y - top.y) * 0.42
            return CGPoint(x: top.x + (i % 2 == 0 ? -half : half), y: y)
        }
        zig[legs] = top
        trail = zig
    }

    /// A ridge line: alternate valleys and peaks across the width (the scene's silhouettes are straight segments).
    static func points(_ w: CGFloat, _ h: CGFloat, base: CGFloat, amp: CGFloat, seed: Int, peaks: Int) -> [CGPoint] {
        let n = peaks * 2
        return (0...n).map { i in
            let x = w * CGFloat(i) / CGFloat(n)
            let up = i % 2 == 1
            let k = 0.55 + 0.45 * sin(Double(i * 3 + seed * 5) * 1.3)
            let y = h * (base - (up ? amp * CGFloat(k) : amp * 0.18 * CGFloat(k)))
            return CGPoint(x: x + (up ? w * 0.02 * CGFloat(sin(Double(seed + i))) : 0), y: y)
        }
    }

    var wallHeight: CGFloat { cabinScale * 0.52 }
    var chimneyRect: CGRect {
        CGRect(x: cabinBase.x + cabinScale * 0.20, y: cabinBase.y - wallHeight - cabinScale * 0.46,
               width: cabinScale * 0.12, height: cabinScale * 0.36)
    }
    var chimneyTop: CGPoint { CGPoint(x: chimneyRect.midX, y: chimneyRect.minY - cabinScale * 0.05) }
    var windowRects: [CGRect] {
        let s = cabinScale * 0.17
        let y = cabinBase.y - wallHeight * 0.74
        return [CGRect(x: cabinBase.x - cabinScale * 0.33, y: y, width: s, height: s),
                CGRect(x: cabinBase.x + cabinScale * 0.12, y: y, width: s, height: s)]
    }

    /// The point `f` (0 = foot, 1 = summit) of the way along the trail.
    func pointOnTrail(_ f: CGFloat) -> CGPoint {
        let lengths = zip(trail, trail.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        var left = max(0, min(1, f)) * lengths.reduce(0, +)
        for (i, l) in lengths.enumerated() {
            if left <= l, l > 0 {
                let t = left / l
                return CGPoint(x: trail[i].x + (trail[i + 1].x - trail[i].x) * t, y: trail[i].y + (trail[i + 1].y - trail[i].y) * t)
            }
            left -= l
        }
        return summit
    }
}

// MARK: - the land (still layer)

extension ZMSceneLook {
    func drawLand(_ ctx: inout GraphicsContext, _ size: CGSize) {
        guard let scene else { return }
        let w = size.width, h = size.height
        let geo = ZMSceneGeometry(scene: scene, size: size)
        let lean = CGFloat(v.wind) * 0.22
        switch scene {
        case .ma:
            var farLayer = ctx
            farLayer.opacity = zmRamp(v.reveal, 0, 1)   // onboarding: the far ridge is the first thing drawn
            ridge(&farLayer, geo.ridges[0], w, h, color: far, cap: true, glow: 1)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.28, amount: 0.8)
            let nearAmt = zmRamp(v.reveal, 1, 2)   // onboarding: the near land is drawn in from stage 2
            if nearAmt > 0.005 {
                var c = ctx
                c.opacity = nearAmt
                ridge(&c, geo.ridges[1], w, h, color: mid, cap: true, glow: 0.5)
                veil(&c, w, h, from: 0.42, amount: 0.55)
                spruces(&c, w, h, base: 0.84, count: 16, height: 0.16, seed: 3, lean: lean)
                cabin(&c, geo)
                veil(&c, w, h, from: 0.5, amount: 0.45)
                foreground(&c, w, h, base: 0.88)
            }
        case .etel:
            ridge(&ctx, geo.ridges[0], w, h, color: far, cap: true, glow: 1)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.30, amount: 0.75)
            hills(&ctx, w, h, base: 0.74, amp: 0.06, color: mid.opacity(0.8))
            veil(&ctx, w, h, from: 0.45, amount: 0.5)
            birches(&ctx, w, h, base: 0.86, count: 9, seed: 5, lean: lean)
            cabin(&ctx, geo)
            veil(&ctx, w, h, from: 0.5, amount: 0.45)
            foreground(&ctx, w, h, base: 0.86)
        case .naplo:
            ridge(&ctx, geo.ridges[0], w, h, color: mid, cap: false, glow: 0.7)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.30, amount: 0.7)
            spruces(&ctx, w, h, base: 0.66, count: 22, height: 0.09, seed: 7, lean: lean)
            lake(&ctx, w, h, top: 0.66)
            reflection(&ctx, w, h, line: 0.66, count: 22, height: 0.09, seed: 7, lean: lean)
            cabin(&ctx, geo, reflect: true)
            veil(&ctx, w, h, from: 0.55, amount: 0.4)
        case .edzes:
            ridge(&ctx, geo.ridges[0], w, h, color: far, cap: true, glow: 1)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.25, amount: 0.8)
            ridge(&ctx, geo.ridges[1], w, h, color: mid, cap: true, glow: 0.5)
            veil(&ctx, w, h, from: 0.42, amount: 0.55)
            path(&ctx, w, h, to: geo.trail[0])
            spruces(&ctx, w, h, base: 0.88, count: 12, height: 0.14, seed: 10, lean: lean)
            cabin(&ctx, geo)
            veil(&ctx, w, h, from: 0.5, amount: 0.45)
            foreground(&ctx, w, h, base: 0.90)
        case .test:
            ridge(&ctx, geo.ridges[0], w, h, color: far.opacity(0.7), cap: false, glow: 0.7)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.35, amount: 0.7)
            spruces(&ctx, w, h, base: 0.64, count: 26, height: 0.07, seed: 12, lean: lean)
            lake(&ctx, w, h, top: 0.64)
            reflection(&ctx, w, h, line: 0.64, count: 26, height: 0.07, seed: 12, lean: lean)
            cabin(&ctx, geo, reflect: true)
            veil(&ctx, w, h, from: 0.5, amount: 0.45)
            mist(&ctx, w, h)
        }
    }

    // MARK: pieces

    /// A ridge with snow on every peak; alpenglow (the day's balance) warms its upper slopes and caps.
    private func ridge(_ ctx: inout GraphicsContext, _ r: ZMSceneGeometry.Ridge, _ w: CGFloat, _ h: CGFloat,
                       color: Color, cap: Bool, glow weight: Double) {
        let pts = r.points
        var body = Path()
        body.move(to: CGPoint(x: 0, y: h))
        for p in pts { body.addLine(to: p) }
        body.addLine(to: CGPoint(x: w, y: h))
        body.closeSubpath()
        ctx.fill(body, with: .color(color))
        let g = v.glow * weight
        if g > 0.01 {
            let top = pts.map(\.y).min() ?? 0
            ctx.fill(body, with: .linearGradient(Gradient(colors: [rose.opacity(0.5 * g), rose.opacity(0)]),
                                                 startPoint: CGPoint(x: 0, y: top),
                                                 endPoint: CGPoint(x: 0, y: top + (h * r.base - top) * 0.95)))
        }
        guard cap else { return }
        for i in stride(from: 1, to: pts.count - 1, by: 2) {   // a small cap below each summit
            let p = pts[i], l = pts[i - 1], rt = pts[i + 1]
            let t: CGFloat = 0.28
            var capPath = Path()
            capPath.move(to: p)
            capPath.addLine(to: CGPoint(x: p.x + (rt.x - p.x) * t, y: p.y + (rt.y - p.y) * t))
            capPath.addLine(to: CGPoint(x: p.x + (rt.x - p.x) * t * 0.55, y: p.y + (rt.y - p.y) * t * 0.8))
            capPath.addLine(to: CGPoint(x: p.x + (l.x - p.x) * t * 0.35, y: p.y + (l.y - p.y) * t * 0.9))
            capPath.addLine(to: CGPoint(x: p.x + (l.x - p.x) * t, y: p.y + (l.y - p.y) * t))
            capPath.closeSubpath()
            // caps fade with the ridge into overcast and fog instead of floating on their own
            let veiled = (1 - 0.5 * overcast) * (1 - 0.55 * v.fog)
            ctx.fill(capPath, with: .color(snow.opacity((night ? 0.55 : 0.85) * veiled)))
            if g > 0.01 { ctx.fill(capPath, with: .color(rose.opacity(0.6 * g))) }
        }
    }

    /// Fog between the layers: each veil makes everything behind it paler (clarity → sharp, no veil).
    private func veil(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, from top: CGFloat, amount: Double) {
        let a = v.fog * amount * (night ? 0.6 : 1)
        guard a > 0.005 else { return }
        let rect = CGRect(x: 0, y: h * top, width: w, height: h * (1 - top))
        ctx.fill(Path(rect), with: .linearGradient(
            Gradient(stops: [.init(color: fogTone.opacity(0), location: 0), .init(color: fogTone.opacity(a), location: 0.45),
                             .init(color: fogTone.opacity(a * 0.85), location: 1)]),
            startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
    }

    /// The trail up the first ridge: a faint snow track (shown once motivation is answered; always on Edzés), lit
    /// lantern by lantern from the foot as far as motivation reaches, a beacon on the summit at the top.
    private func trail(_ ctx: inout GraphicsContext, _ geo: ZMSceneGeometry, _ size: CGSize) {
        let shown = scene == .edzes ? 1 : v.trailShown
        guard shown > 0.01 else { return }
        let u = unit(size)
        var line = Path()
        line.addLines(geo.trail)
        let lw = max(0.8, size.height * 0.0055)
        ctx.stroke(line, with: .color(snow.opacity((night ? 0.45 : 0.75) * shown)),
                   style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round, dash: [lw * 2.2, lw * 2.4]))
        let lit = v.trail * shown
        guard lit > 0.01 else { return }
        ctx.stroke(line.trimmedPath(from: 0, to: lit), with: .color(lamp.opacity(night ? 0.7 : 0.6)),
                   style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
        let lanterns = 7
        for j in 0..<lanterns {
            let a = min(1, max(0, lit * Double(lanterns) - Double(j)))
            guard a > 0.01 else { continue }
            let p = geo.pointOnTrail((CGFloat(j) + 0.5) / CGFloat(lanterns))
            let r = 5 * u
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [lamp.opacity(0.55 * a), lamp.opacity(0)]), center: p, startRadius: 0, endRadius: r))
            let c = 1.2 * u
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - c, y: p.y - c, width: c * 2, height: c * 2)), with: .color(lampCore.opacity(a)))
        }
        if lit > 0.9 {   // the summit reached: a small beacon
            let s = geo.summit, r = 12 * u, a = (lit - 0.9) * 10
            ctx.fill(Path(ellipseIn: CGRect(x: s.x - r, y: s.y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [lamp.opacity(0.6 * a), lamp.opacity(0)]), center: s, startRadius: 0, endRadius: r))
            let c = 1.6 * u
            ctx.fill(Path(ellipseIn: CGRect(x: s.x - c, y: s.y - c, width: c * 2, height: c * 2)), with: .color(lampCore.opacity(a)))
        }
    }

    /// The cabin: dark log walls, a roof under thick snow, a chimney (its smoke is in the moving layer), two windows
    /// that light up with connection — mirrored as a warm streak in the ice on the lake scenes.
    private func cabin(_ ctx: inout GraphicsContext, _ geo: ZMSceneGeometry, reflect: Bool = false) {
        let b = geo.cabinBase, s = geo.cabinScale, wall = geo.wallHeight
        let chim = geo.chimneyRect
        ctx.fill(Path(chim), with: .color(near))
        ctx.fill(Path(roundedRect: CGRect(x: chim.minX - s * 0.025, y: chim.minY - s * 0.04, width: chim.width + s * 0.05, height: s * 0.07),
                      cornerRadius: s * 0.035), with: .color(snow.opacity(0.92)))
        ctx.fill(Path(CGRect(x: b.x - s / 2, y: b.y - wall, width: s, height: wall)), with: .color(near))
        var roof = Path()
        roof.move(to: CGPoint(x: b.x - s * 0.66, y: b.y - wall + s * 0.04))
        roof.addLine(to: CGPoint(x: b.x, y: b.y - wall - s * 0.44))
        roof.addLine(to: CGPoint(x: b.x + s * 0.66, y: b.y - wall + s * 0.04))
        roof.closeSubpath()
        ctx.fill(roof, with: .color(snow.opacity(night ? 0.82 : 0.97)))
        var eave = Path()
        eave.move(to: CGPoint(x: b.x - s * 0.62, y: b.y - wall + s * 0.05))
        eave.addLine(to: CGPoint(x: b.x + s * 0.62, y: b.y - wall + s * 0.05))
        ctx.stroke(eave, with: .color(near.opacity(0.7)), lineWidth: max(0.6, s * 0.035))
        let dark = night ? ZM.hex(0x0C1722) : ZM.hex(0x223747)
        let lit = v.lights
        for r in geo.windowRects {
            ctx.fill(Path(r), with: .color(dark))
            guard lit > 0.01 else { continue }
            let c = CGPoint(x: r.midX, y: r.midY), g = s * 0.6
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - g, y: c.y - g, width: g * 2, height: g * 2)),
                     with: .radialGradient(Gradient(colors: [lamp.opacity(0.5 * lit), lamp.opacity(0)]), center: c, startRadius: 0, endRadius: g))
            ctx.fill(Path(r), with: .color(lamp.mix(with: lampCore, by: 0.35).opacity(lit)))
            if reflect {
                let streak = CGRect(x: r.minX, y: b.y + s * 0.08, width: r.width, height: s * 0.9)
                ctx.fill(Path(streak), with: .linearGradient(Gradient(colors: [lamp.opacity(0.35 * lit), lamp.opacity(0)]),
                                                             startPoint: CGPoint(x: 0, y: streak.minY), endPoint: CGPoint(x: 0, y: streak.maxY)))
            }
        }
    }

    private func hills(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, amp: CGFloat, color: Color) {
        var p = Path()
        p.move(to: .init(x: 0, y: h))
        p.addLine(to: .init(x: 0, y: h * base))
        p.addCurve(to: .init(x: w, y: h * (base + amp * 0.3)),
                   control1: .init(x: w * 0.35, y: h * (base - amp)), control2: .init(x: w * 0.65, y: h * (base + amp)))
        p.addLine(to: .init(x: w, y: h)); p.closeSubpath()
        ctx.fill(p, with: .color(color))
    }

    /// Spruces in three stacked tiers; the wind (stress) leans them, each a little differently.
    private func spruces(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, count: Int, height: CGFloat,
                         seed: Int, lean: CGFloat) {
        for i in 0..<count {
            let jitter = zmNoise(i, seed)
            let cx = w * (CGFloat(i) + 0.3 + 0.4 * jitter) / CGFloat(count)
            let tall = h * height * (0.6 + 0.6 * zmNoise(i + 3, seed))
            let b = h * base + h * 0.01 * jitter
            let k = lean * (0.8 + 0.4 * zmNoise(i, seed + 17))
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x + (b - y) * k, y: y) }
            var tree = Path()
            for t in 0..<3 {   // three stacked tiers: a spruce, not a triangle
                let top = b - tall + tall * CGFloat(t) * 0.26
                let bottom = b - tall * (0.42 - CGFloat(t) * 0.21)
                let half = tall * (0.16 + CGFloat(t) * 0.07)
                tree.move(to: at(cx, top))
                tree.addLine(to: at(cx + half, bottom))
                tree.addLine(to: at(cx - half, bottom))
                tree.closeSubpath()
            }
            tree.addRect(CGRect(x: cx - tall * 0.02, y: b - tall * 0.05, width: tall * 0.04, height: tall * 0.06))
            ctx.fill(tree, with: .color(near.opacity(0.92)))
            var frost = Path()   // frost on the tiers' upper edges
            frost.move(to: at(cx, b - tall))
            frost.addLine(to: at(cx + tall * 0.09, b - tall * 0.78))
            ctx.stroke(frost, with: .color(snow.opacity(0.55)), lineWidth: max(1, tall * 0.03))
        }
    }

    private func birches(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, count: Int, seed: Int, lean: CGFloat) {
        for i in 0..<count {
            let x = w * (0.08 + 0.84 * CGFloat(i) / CGFloat(max(count - 1, 1))) + w * 0.02 * zmNoise(i, seed)
            let top = h * (0.30 + 0.18 * zmNoise(i + 5, seed))
            let foot = h * base
            let tw = max(1.5, w * 0.006)
            let shift = (foot - top) * lean * 0.7
            func xAt(_ y: CGFloat) -> CGFloat { x + shift * (foot - y) / (foot - top) }
            var trunk = Path()
            trunk.move(to: CGPoint(x: x, y: foot))
            trunk.addLine(to: CGPoint(x: x + tw, y: foot))
            trunk.addLine(to: CGPoint(x: xAt(top) + tw, y: top))
            trunk.addLine(to: CGPoint(x: xAt(top), y: top))
            trunk.closeSubpath()
            ctx.fill(trunk, with: .color(snow.opacity(night ? 0.6 : 0.95)))
            for m in 0..<4 {   // the dark marks of birch bark
                let y = top + (foot - top) * (0.18 + 0.2 * CGFloat(m)) + 4 * zmNoise(m, i)
                ctx.fill(Path(CGRect(x: xAt(y), y: y, width: tw, height: 2)), with: .color(near.opacity(0.7)))
            }
            var crown = ctx
            crown.addFilter(.blur(radius: 10))
            crown.fill(Path(ellipseIn: CGRect(x: xAt(top) - w * 0.04, y: top - h * 0.04, width: w * 0.08, height: h * 0.14)),
                       with: .color(mid.opacity(0.16)))
        }
    }

    private func lake(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, top: CGFloat) {
        let rect = CGRect(x: 0, y: h * top, width: w, height: h * (1 - top))
        let sky = self.sky
        ctx.fill(Path(rect), with: .linearGradient(Gradient(colors: [sky[1].opacity(0.9), sky[0].opacity(0.95)]),
                                                   startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
        for i in 0..<7 {   // ice lines
            let y = rect.minY + rect.height * (0.15 + 0.12 * CGFloat(i))
            let x0 = w * (0.1 + 0.5 * zmNoise(i, 21)), len = w * (0.15 + 0.3 * zmNoise(i, 22))
            var l = Path(); l.move(to: .init(x: x0, y: y)); l.addLine(to: .init(x: x0 + len, y: y))
            ctx.stroke(l, with: .color(.white.opacity(night ? 0.18 : 0.45)), lineWidth: 1)
        }
        ctx.fill(Path(CGRect(x: 0, y: rect.minY, width: w, height: 1)), with: .color(.white.opacity(0.5)))
    }

    /// The shore's spruces mirrored in the ice, faint.
    private func reflection(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, line: CGFloat, count: Int, height: CGFloat,
                            seed: Int, lean: CGFloat) {
        var m = ctx
        m.opacity = night ? 0.18 : 0.22
        m.translateBy(x: 0, y: h * line * 2)
        m.scaleBy(x: 1, y: -1)
        m.addFilter(.blur(radius: 1.5))
        spruces(&m, w, h, base: line, count: count, height: height, seed: seed, lean: lean)
    }

    /// Edzés: the path up from the valley, meeting the trail's foot under the summit.
    private func path(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, to end: CGPoint) {
        var p = Path()
        p.move(to: .init(x: w * 0.30, y: h))
        p.addCurve(to: .init(x: w * 0.62, y: h * 0.62), control1: .init(x: w * 0.75, y: h * 0.92), control2: .init(x: w * 0.30, y: h * 0.72))
        p.addCurve(to: end, control1: .init(x: w * 0.86, y: h * 0.56), control2: .init(x: end.x - w * 0.08, y: end.y + h * 0.06))
        ctx.stroke(p, with: .color(snow.opacity(0.8)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 6]))
    }

    private func foreground(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat) {
        var p = Path()
        p.move(to: .init(x: 0, y: h))
        p.addLine(to: .init(x: 0, y: h * base))
        p.addCurve(to: .init(x: w, y: h * (base - 0.02)), control1: .init(x: w * 0.3, y: h * (base - 0.05)),
                   control2: .init(x: w * 0.7, y: h * (base + 0.04)))
        p.addLine(to: .init(x: w, y: h)); p.closeSubpath()
        ctx.fill(p, with: .color(ground))
        for i in 0..<18 {   // hoarfrost glints
            let x = w * zmNoise(i, 31), y = h * (base + 0.02 + (1 - base - 0.04) * zmNoise(i, 32))
            let r: CGFloat = 0.8 + 1.4 * zmNoise(i, 33)
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(night ? 0.5 : 0.95)))
        }
    }

    private func mist(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
        var m = ctx
        m.addFilter(.blur(radius: 14))
        for i in 0..<3 {
            let y = h * (0.56 + 0.08 * CGFloat(i))
            m.fill(Path(ellipseIn: CGRect(x: -w * 0.1 + w * 0.2 * CGFloat(i), y: y, width: w * 0.9, height: h * 0.08)),
                   with: .color(.white.opacity(night ? 0.10 : 0.35)))
        }
    }
}
