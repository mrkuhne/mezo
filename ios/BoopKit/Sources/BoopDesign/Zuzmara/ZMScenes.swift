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
        case .ma: []
        case .etel: [(0.62, 0.22, 4, 3)]
        case .naplo: []   // composed by hand below
        case .edzes: [(0.52, 0.32, 8, 3), (0.72, 0.20, 9, 5)]
        case .test: [(0.62, 0.30, 11, 4)]
        }
        // Ma's range is composed by hand (four massifs, the highest left of the middle, a gap where the sun stands)
        let ma: [(CGFloat, CGFloat)] = [(0, 0.60), (0.10, 0.47), (0.20, 0.61), (0.33, 0.365), (0.45, 0.60), (0.555, 0.45),
                                        (0.69, 0.61), (0.865, 0.405), (1, 0.57)]
        // Napló's range too (higher peaks over the lake, the tallest left of the middle, a gap under the moon)
        let naplo: [(CGFloat, CGFloat)] = [(0, 0.57), (0.09, 0.43), (0.19, 0.58), (0.33, 0.27), (0.46, 0.57), (0.57, 0.37),
                                           (0.68, 0.59), (0.79, 0.45), (1, 0.58)]
        // Edzés's range too (mezo-r36n9.439): sharp peaks rising to the right, the highest the summit its route climbs to
        let edzes: [(CGFloat, CGFloat)] = [(0, 0.53), (0.10, 0.41), (0.21, 0.56), (0.36, 0.30), (0.50, 0.55), (0.645, 0.25),
                                           (0.765, 0.43), (0.885, 0.11), (1, 0.47)]
        let all = scene == .ma ? [Ridge(base: 0.70, points: ma.map { CGPoint(x: w * $0.0, y: h * $0.1) })]
            : scene == .edzes ? [Ridge(base: 0.70, points: edzes.map { CGPoint(x: w * $0.0, y: h * $0.1) })]
            : scene == .naplo ? [Ridge(base: 0.64, points: naplo.map { CGPoint(x: w * $0.0, y: h * $0.1) })]
            : specs.map { Ridge(base: $0.0, points: Self.points(w, h, base: $0.0, amp: $0.1, seed: $0.2, peaks: $0.3)) }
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
        case .ma: (0.655, 0.846, 0.078)   // between two of the Ma hero's dials
        case .etel: (0.79, 0.866, 0.066)
        case .naplo: (0.80, 0.664, 0.044)
        case .edzes: (0.80, 0.885, 0.060)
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
            range(&farLayer, geo.ridges[0], w, h, snowy: 1, glow: 1)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.28, amount: 0.8)
            valleyMist(&farLayer, w, h, from: 0.45, to: 0.74, amount: 0.50)
            let nearAmt = zmRamp(v.reveal, 1, 2)   // onboarding: the near land is drawn in from stage 2
            if nearAmt > 0.005 {
                var c = ctx
                c.opacity = nearAmt
                wood(&c, w, h, lean: lean)
                veil(&c, w, h, from: 0.42, amount: 0.55)
                clearing(&c, w, h, lean: lean)
                cabin(&c, geo)
                veil(&c, w, h, from: 0.5, amount: 0.45)
            }
        case .etel:
            range(&ctx, geo.ridges[0], w, h, snowy: 1, glow: 1)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.30, amount: 0.75)
            hills(&ctx, w, h, base: 0.74, amp: 0.06, color: mid.opacity(0.8))
            veil(&ctx, w, h, from: 0.45, amount: 0.5)
            birches(&ctx, w, h, base: 0.86, count: 10, seed: 5, lean: lean)
            cabin(&ctx, geo)
            veil(&ctx, w, h, from: 0.5, amount: 0.45)
            foreground(&ctx, w, h, base: 0.86)
        case .naplo:
            range(&ctx, geo.ridges[0], w, h, snowy: 0.75, glow: 0.7)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.30, amount: 0.7)
            spruces(&ctx, w, h, base: 0.66, count: 22, height: 0.09, seed: 7, lean: lean)
            lake(&ctx, w, h, top: 0.66)
            mirroredRange(&ctx, geo.ridges[0], w, h, line: 0.66)
            reflection(&ctx, w, h, line: 0.66, count: 22, height: 0.09, seed: 7, lean: lean)
            cabin(&ctx, geo, reflect: true)
            veil(&ctx, w, h, from: 0.55, amount: 0.4)
        case .edzes:
            // Ma's treatment (mezo-r36n9.439): the high range, valley air, the wooded foothill, the clearing — and the
            // route (`ZMEdzesRoute`) as a faint snow track from the clearing to the summit; the page lights it.
            range(&ctx, geo.ridges[0], w, h, snowy: 1, glow: 1)
            veil(&ctx, w, h, from: 0.25, amount: 0.8)
            valleyMist(&ctx, w, h, from: 0.42, to: 0.70, amount: 0.45)
            wood(&ctx, w, h, lean: lean)
            veil(&ctx, w, h, from: 0.42, amount: 0.55)
            clearing(&ctx, w, h, lean: lean)
            ctx.stroke(ZMEdzesRoute.path(in: size), with: .color(snow.opacity(night ? 0.40 : 0.62)),
                       style: StrokeStyle(lineWidth: max(1, h * 0.007), lineCap: .round, dash: [h * 0.012, h * 0.022]))
            cabin(&ctx, geo)
            veil(&ctx, w, h, from: 0.5, amount: 0.45)
        case .test:
            range(&ctx, geo.ridges[0], w, h, snowy: 0.75, glow: 0.7)
            trail(&ctx, geo, size)
            veil(&ctx, w, h, from: 0.35, amount: 0.7)
            spruces(&ctx, w, h, base: 0.64, count: 26, height: 0.07, seed: 12, lean: lean)
            lake(&ctx, w, h, top: 0.64)
            reflection(&ctx, w, h, line: 0.64, count: 26, height: 0.07, seed: 12, lean: lean)
            cabin(&ctx, geo, reflect: true)
            veil(&ctx, w, h, from: 0.5, amount: 0.45)
            mist(&ctx, w, h)
            // the near shore: dark spruce stands at both sides framing the lake (the Test hero's ring sits between)
            for (x0, x1, seed) in [(0.0, 0.24, 31), (0.80, 1.0, 37)] as [(CGFloat, CGFloat, Int)] {
                var side = ctx
                side.clip(to: Path(CGRect(x: w * x0, y: 0, width: w * (x1 - x0), height: h)))
                spruces(&side, w, h, base: 1.02, count: 8, height: 0.40, seed: seed, lean: lean)
            }
        }
    }

    // MARK: pieces

    /// A jagged line from `a` to `b` (both ends exact): rock, not a ruler.
    private func rough(_ a: CGPoint, _ b: CGPoint, _ jitter: CGFloat, _ seed: Int) -> [CGPoint] {
        let n = max(3, Int(abs(b.x - a.x) / 6))
        return (0...n).map { i in
            let t = CGFloat(i) / CGFloat(n)
            let j = i == 0 || i == n ? 0 : (zmNoise(i, seed) - 0.5) * jitter
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t + j)
        }
    }

    private func poly(_ pts: [CGPoint]) -> Path {
        var p = Path()
        p.addLines(pts)
        p.closeSubpath()
        return p
    }

    /// A mountain range: every peak is its own faceted massif — a lit and a shaded face, a ragged snow cap, a few soft
    /// rock planes. The low ones stand behind. Alpenglow (the day's balance) warms the upper slopes and the caps.
    private func range(_ ctx: inout GraphicsContext, _ r: ZMSceneGeometry.Ridge, _ w: CGFloat, _ h: CGFloat,
                       snowy: Double, glow weight: Double) {
        let pts = r.points
        let floor = h * r.base
        var body = pts
        body += [CGPoint(x: w, y: h), CGPoint(x: 0, y: h)]
        ctx.fill(poly(body), with: .linearGradient(Gradient(colors: [rockLight, rockMid]),
                                                   startPoint: CGPoint(x: 0, y: pts.map(\.y).min() ?? 0), endPoint: CGPoint(x: 0, y: floor)))
        let g = v.glow * weight
        let veiled = (1 - 0.45 * overcast) * (1 - 0.5 * v.fog) * snowy
        let order = stride(from: 1, to: pts.count - 1, by: 2).sorted { pts[$0].y > pts[$1].y }
        for i in order {
            let p = pts[i], tall = max(1, floor - p.y)
            let lw = (p.x - pts[i - 1].x) * 1.45, rw = (pts[i + 1].x - p.x) * 1.55
            let j = min(5, tall * 0.045)
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: p.x + (x < 0 ? lw : rw) * x, y: p.y + tall * y) }
            let foot0 = at(-1, 1), foot1 = at(1, 1), s0 = at(-0.37, 0.37), s1 = at(0.38, 0.36), edge = at(0.09, 0.52)
            let left = rough(foot0, s0, j, i * 7 + 1) + rough(s0, p, j, i * 7 + 2)
            let right = rough(p, s1, j, i * 7 + 3) + rough(s1, foot1, j, i * 7 + 4)
            let face = poly(left + right)
            ctx.fill(face, with: .linearGradient(Gradient(colors: [rockLight, rockMid]),
                                                 startPoint: p, endPoint: CGPoint(x: p.x, y: p.y + tall * 1.1)))
            ctx.fill(poly(right + [at(0.13, 1), at(-0.06, 0.63), edge]), with: .color(rockMid.opacity(0.72)))
            var planes = ctx
            planes.clip(to: face)
            for k in 0..<8 {
                let t = 0.24 + 0.6 * zmNoise(k, i * 11 + 5)
                let q = at(-t * 0.9, t)
                planes.fill(poly([q, CGPoint(x: q.x + lw * 0.17, y: q.y - tall * 0.11), CGPoint(x: q.x + lw * 0.10, y: q.y + tall * 0.06),
                                  CGPoint(x: q.x - lw * 0.21, y: q.y + tall * 0.22)]),
                            with: .color((k % 2 == 0 ? rockMid : snow).opacity(0.14)))
            }
            let cap = poly(rough(s0, p, j, i * 7 + 2) + rough(p, s1, j, i * 7 + 3)
                + [at(0.17, 0.23), at(0.13, 0.32), at(0.07, 0.23), at(-0.06, 0.49), at(-0.045, 0.27), at(-0.21, 0.37), at(-0.15, 0.24)])
            if g > 0.01 {
                ctx.fill(face, with: .linearGradient(Gradient(colors: [rose.opacity(0.5 * g), rose.opacity(0)]),
                                                     startPoint: p, endPoint: CGPoint(x: p.x, y: p.y + tall * 0.95)))
            }
            // caps fade with the range into overcast and fog instead of floating on their own
            ctx.fill(cap, with: .color(peakSnow.opacity((night ? 0.80 : 0.96) * veiled)))
            ctx.fill(poly([p, edge, at(0.07, 0.27), at(0.25, 0.31)]), with: .color(rockLight.opacity(0.55 * veiled)))
            if g > 0.01 { ctx.fill(cap, with: .color(rose.opacity(0.6 * g))) }
        }
    }

    /// The pale air standing in the valley at the foot of the range (always there, a breath of it; fog has its own veils).
    private func valleyMist(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, from top: CGFloat, to bottom: CGFloat, amount: Double) {
        let rect = CGRect(x: 0, y: h * top, width: w, height: h * (1 - top))
        let a = amount * (night ? 0.5 : 1) * (1 - 0.5 * nightAmt)
        let peak = (bottom - top) / (1 - top)   // thickest at `bottom`, then thinning out: never a cut edge
        ctx.fill(Path(rect), with: .linearGradient(
            Gradient(stops: [.init(color: peakSnow.opacity(0), location: 0), .init(color: peakSnow.opacity(a), location: peak),
                             .init(color: peakSnow.opacity(0), location: 1)]),
            startPoint: rect.origin, endPoint: CGPoint(x: 0, y: rect.maxY)))
    }

    /// Ma's wooded foothill: a soft slope under a close line of small, far pines.
    private func wood(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, lean: CGFloat) {
        func line(_ f: CGFloat) -> CGFloat { h * (0.655 + 0.030 * sin(f * 5.2) - 0.07 * pow(abs(f - 0.5) * 2, 2)) }
        var hill = (0...40).map { CGPoint(x: w * CGFloat($0) / 40, y: line(CGFloat($0) / 40)) }
        hill += [CGPoint(x: w, y: h), CGPoint(x: 0, y: h)]
        var trees = Path()
        for i in 0..<110 {
            let f = CGFloat(i) / 109
            trees.addPath(Self.pine(CGPoint(x: w * f, y: line(f) + h * 0.018), tall: h * (0.020 + 0.042 * zmNoise(i, 61)), lean: lean))
        }
        let tone = GraphicsContext.Shading.linearGradient(Gradient(colors: [rockMid.mix(with: pineFar, by: 0.45), pineFar]),
                                                          startPoint: CGPoint(x: 0, y: h * 0.58), endPoint: CGPoint(x: 0, y: h * 0.80))
        ctx.fill(poly(hill), with: tone)
        ctx.fill(trees, with: tone)
        valleyMist(&ctx, w, h, from: 0.60, to: 0.80, amount: 0.30)
    }

    /// Ma's clearing: a dark treeline that rises toward both sides like a frame, then the snow field.
    private func clearing(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, lean: CGFloat) {
        func line(_ f: CGFloat) -> CGFloat { h * (0.835 - 0.075 * pow(abs(f - 0.525) / 0.525, 2)) }
        var bank = (0...40).map { CGPoint(x: w * CGFloat($0) / 40, y: line(CGFloat($0) / 40)) }
        bank += [CGPoint(x: w, y: h), CGPoint(x: 0, y: h)]
        var back = Path(), front = Path()
        for i in 0..<74 {
            let f = (CGFloat(i) + zmNoise(i, 71)) / 74
            let tall = h * (0.030 + 0.062 * zmNoise(i, 72)) * (1 + 1.5 * abs(f - 0.46))
            let tree = Self.pine(CGPoint(x: w * f, y: line(f) + h * 0.012), tall: tall, lean: lean * (0.8 + 0.4 * zmNoise(i, 73)))
            if i % 4 == 0 { back.addPath(tree) } else { front.addPath(tree) }
        }
        ctx.fill(back, with: .color(pineFar.mix(with: pineNear, by: 0.5)))
        ctx.fill(poly(bank), with: .color(pineNear))
        ctx.fill(front, with: .color(pineNear))
        func field(_ l: CGFloat, _ c0: CGFloat, _ c1: CGFloat, _ r: CGFloat, _ color: Color) {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: h))
            p.addLine(to: CGPoint(x: 0, y: h * l))
            p.addCurve(to: CGPoint(x: w, y: h * r), control1: CGPoint(x: w * 0.33, y: h * c0), control2: CGPoint(x: w * 0.66, y: h * c1))
            p.addLine(to: CGPoint(x: w, y: h)); p.closeSubpath()
            ctx.fill(p, with: .color(color))
        }
        field(0.815, 0.85, 0.83, 0.812, peakSnow.mix(with: rockMid, by: night ? 0.55 : 0.04))
        field(0.825, 0.89, 0.82, 0.885, rockLight.mix(with: rockMid, by: night ? 0.6 : 0))
        field(0.890, 0.84, 0.93, 0.895, rockMid)
    }

    /// One pine with drooping tiers, 100 units tall, its foot at the origin.
    private static let pineShape: [CGPoint] = [
        (-1, 0), (-1, -12), (-16, -10), (-10, -17), (-19, -15), (-10, -25), (-16, -23), (-8, -35), (-14, -32), (-6, -46), (-12, -42),
        (-5, -56), (-10, -53), (-3, -70), (-7, -67), (-2, -82), (-4, -80), (0, -100), (5, -78), (3, -81), (8, -63), (4, -68), (11, -50),
        (6, -55), (13, -38), (8, -42), (16, -27), (9, -30), (18, -17), (13, -18), (20, -9), (1, -12), (1, 0),
    ].map { CGPoint(x: $0.0, y: $0.1) }

    static func pine(_ foot: CGPoint, tall: CGFloat, lean: CGFloat) -> Path {
        let k = tall / 100
        var p = Path()
        p.addLines(pineShape.map { CGPoint(x: foot.x + ($0.x - $0.y * lean) * k, y: foot.y + $0.y * k) })
        p.closeSubpath()
        return p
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

    /// A line of pines; the wind (stress) leans them, each a little differently. `count` sets the rhythm, a second,
    /// smaller and paler row fills the gaps behind.
    private func spruces(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, count: Int, height: CGFloat,
                         seed: Int, lean: CGFloat) {
        func row(_ n: Int, _ scale: CGFloat, _ s: Int) -> Path {
            var all = Path()
            for i in 0..<n {
                let jitter = zmNoise(i, s)
                let f = (CGFloat(i) + 0.2 + 0.6 * jitter) / CGFloat(n)
                all.addPath(Self.pine(CGPoint(x: w * f, y: h * base + h * 0.008 * jitter),
                                      tall: h * height * scale * (0.5 + 0.6 * zmNoise(i + 3, s)) * (0.85 + 0.5 * abs(f - 0.5)),
                                      lean: lean * (0.8 + 0.4 * zmNoise(i, s + 17))))
            }
            return all
        }
        ctx.fill(row(count * 2, 0.75, seed + 40), with: .color(pineFar.mix(with: pineNear, by: 0.35)))
        ctx.fill(row(count * 2, 1.05, seed), with: .color(pineNear))
    }

    /// Étel's birch groves (mezo-r36n9.439, after the Codex mockup): two clumps, one at each side of the valley, the
    /// trunks leaning a little outward, white bark with dark marks, fine branches rising and drooping twigs, a soft haze
    /// of bare crown. The middle stays open on the far ridge and the sun.
    private func birches(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, count: Int, seed: Int, lean: CGFloat) {
        let foot = h * base
        let bark = snow.opacity(night ? 0.7 : 0.97)
        let shade = near.mix(with: mid, by: 0.3).opacity(night ? 0.55 : 0.5)
        let twig = (night ? mid : near).opacity(night ? 0.55 : 0.42)
        // (x as a fraction of the width, height as a fraction of the scene, own lean, which side)
        var trees: [(CGFloat, CGFloat, CGFloat, CGFloat)] = []
        for i in 0..<count {
            let left = i % 2 == 0
            let k = CGFloat(i / 2)
            let x = left ? 0.025 + k * 0.052 + 0.02 * zmNoise(i, seed) : 0.975 - k * 0.05 - 0.02 * zmNoise(i, seed)
            let tall = 0.50 + 0.22 * zmNoise(i + 3, seed) - k * 0.05
            let tilt = (left ? -1 : 1) * (0.06 + 0.08 * zmNoise(i + 7, seed))
            trees.append((x, tall, tilt, left ? -1 : 1))
        }
        // the far ones first
        for (i, t) in trees.enumerated().sorted(by: { $0.element.1 < $1.element.1 }) {
            let x0 = w * t.0, top = foot - h * t.1
            let tw = max(1.6, w * 0.0068) * (0.8 + 0.4 * t.1)
            let slope = t.2 + lean * 0.7 * t.3
            func xAt(_ y: CGFloat) -> CGFloat { x0 + (foot - y) * slope + sin((foot - y) / h * 5 + CGFloat(i)) * w * 0.003 }
            // the crown haze
            var crown = ctx
            crown.addFilter(.blur(radius: 6))
            crown.fill(Path(ellipseIn: CGRect(x: xAt(top) - w * 0.035, y: top - h * 0.01, width: w * 0.07, height: (foot - top) * 0.55)),
                       with: .color(near.opacity(night ? 0.16 : 0.12)))
            // branches: thin, rising outward, with a drooping tip
            for b in 0..<14 {
                let f = 0.30 + CGFloat(b) * 0.05 + 0.03 * zmNoise(b, i + seed)
                let y = foot - (foot - top) * f
                let side: CGFloat = b % 2 == 0 ? 1 : -1
                let len = w * (0.012 + 0.022 * zmNoise(b + 11, i)) * (1.25 - f * 0.6)
                let start = CGPoint(x: xAt(y), y: y)
                let end = CGPoint(x: start.x + side * len * 0.55, y: y - len * 1.25)
                var br = Path()
                br.move(to: start)
                br.addQuadCurve(to: end, control: CGPoint(x: start.x + side * len * 0.45, y: y - len * 0.35))
                ctx.stroke(br, with: .color(twig), style: StrokeStyle(lineWidth: max(0.5, tw * 0.26), lineCap: .round))
                // the hanging twigs of a birch
                for d in 0..<2 {
                    let at = CGPoint(x: start.x + (end.x - start.x) * (0.55 + 0.4 * CGFloat(d)),
                                     y: start.y + (end.y - start.y) * (0.55 + 0.4 * CGFloat(d)))
                    var droop = Path()
                    droop.move(to: at)
                    droop.addQuadCurve(to: CGPoint(x: at.x + side * len * 0.18, y: at.y + len * 0.7),
                                       control: CGPoint(x: at.x + side * len * 0.25, y: at.y))
                    ctx.stroke(droop, with: .color(twig.opacity(0.55)), style: StrokeStyle(lineWidth: 0.45, lineCap: .round))
                }
            }
            // the trunk: tapering, white, shaded on the right
            var trunk = Path()
            trunk.move(to: CGPoint(x: xAt(foot) - tw * 0.6, y: foot))
            trunk.addLine(to: CGPoint(x: xAt(top) - tw * 0.15, y: top))
            trunk.addLine(to: CGPoint(x: xAt(top) + tw * 0.15, y: top))
            trunk.addLine(to: CGPoint(x: xAt(foot) + tw * 0.6, y: foot))
            trunk.closeSubpath()
            ctx.fill(trunk, with: .color(bark))
            var side = Path()
            side.move(to: CGPoint(x: xAt(foot) + tw * 0.15, y: foot))
            side.addLine(to: CGPoint(x: xAt(top) + 0.02, y: top))
            side.addLine(to: CGPoint(x: xAt(top) + tw * 0.15, y: top))
            side.addLine(to: CGPoint(x: xAt(foot) + tw * 0.6, y: foot))
            side.closeSubpath()
            ctx.fill(side, with: .color(mid.opacity(night ? 0.35 : 0.28)))
            // the dark marks of birch bark, short dashes across the trunk
            for m in 0..<9 {
                let f = 0.06 + CGFloat(m) * 0.1 + 0.04 * zmNoise(m, i + seed)
                let y = foot - (foot - top) * f
                let half = tw * (0.6 - 0.45 * f)
                let off = (zmNoise(m + 21, i) - 0.5) * half
                ctx.fill(Path(CGRect(x: xAt(y) - half + off, y: y, width: half * (0.7 + 0.5 * zmNoise(m + 3, i)), height: max(1, h * 0.006))),
                         with: .color(shade))
            }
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

    /// Napló: the peaks mirrored in the still lake, soft and faint, clipped to the water.
    private func mirroredRange(_ ctx: inout GraphicsContext, _ r: ZMSceneGeometry.Ridge, _ w: CGFloat, _ h: CGFloat, line: CGFloat) {
        var m = ctx
        m.clip(to: Path(CGRect(x: 0, y: h * line, width: w, height: h * (1 - line))))
        m.opacity = night ? 0.30 : 0.36
        m.translateBy(x: 0, y: h * line * 2)
        m.scaleBy(x: 1, y: -1)
        m.addFilter(.blur(radius: 1.2))
        range(&m, r, w, h, snowy: 0.6, glow: 0.5)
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
