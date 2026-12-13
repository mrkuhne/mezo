import SwiftUI

/// **The sphere** — Atlas' celestial globe, the Ma page's hero and the brand's emblem. A wire globe (meridians,
/// parallels, a few joined stars on its surface) turning slowly; by day the same globe engraved in ink.
///
/// It is an emblem, not a chart: no value is encoded in it — the day's numbers ride the orbits drawn around it
/// (`CKOrbit`). It redraws ~20 times a second while visible and stands still under Reduce Motion or when `turning`
/// is false (the page pauses it once it has scrolled away).
public struct CKGlobe: View {
    let turning: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(turning: Bool = true) { self.turning = turning }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduce || !turning)) { time in
            let t = reduce ? 0 : time.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                Self.draw(&ctx, size, phase: t / 46 * .pi * 2, night: scheme == .dark)
            }
        }
        .background {
            if scheme == .dark {
                Circle().fill(RadialGradient(colors: [CK.cyan.opacity(0.22), CK.violet.opacity(0.10), .clear],
                                             center: .center, startRadius: 0, endRadius: 150))
                    .scaleEffect(1.5)
            } else {
                Circle().fill(RadialGradient(colors: [.white, Color(ck: 0xDDE4F6)], center: .init(x: 0.36, y: 0.3),
                                             startRadius: 2, endRadius: 150))
                    .shadow(color: Color(ck: 0x2B3470).opacity(0.18), radius: 22, y: 12)
                    .padding(2)
            }
        }
        .accessibilityHidden(true)
    }

    private static let tilt = 0.36   // radians: the globe leans towards the viewer
    private static let stars: [(lat: Double, lon: Double)] = {
        var rng = CKSeed(23)
        return (0..<16).map { _ in (asin(rng.unit() * 1.7 - 0.85), rng.unit() * .pi * 2) }
    }()
    private static let joins: [(Int, Int)] = [(0, 3), (3, 7), (7, 1), (1, 9), (9, 12), (4, 10), (10, 2), (2, 14), (5, 11), (11, 15), (6, 13)]

    /// Orthographic projection of a point on the unit sphere, rotated by `phase` about the pole and leaned by `tilt`.
    private static func project(lat: Double, lon: Double, phase: Double, r: CGFloat, c: CGPoint) -> (CGPoint, Double) {
        let x = cos(lat) * sin(lon + phase), y0 = sin(lat), z0 = cos(lat) * cos(lon + phase)
        let y = y0 * cos(tilt) - z0 * sin(tilt), z = y0 * sin(tilt) + z0 * cos(tilt)
        return (CGPoint(x: c.x + CGFloat(x) * r, y: c.y - CGFloat(y) * r), z)
    }

    private static func draw(_ ctx: inout GraphicsContext, _ size: CGSize, phase: Double, night: Bool) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2), r = min(size.width, size.height) / 2 - 2
        let wire = night ? Color(ck: 0x8FD8FF) : Color(ck: 0x24307A)
        let wire2 = night ? Color(ck: 0xA58CFF) : Color(ck: 0x5B3FE0)
        // front and back halves as two paths each, so the far side reads fainter
        var front = Path(), back = Path()
        func add(_ points: [(CGPoint, Double)]) {
            for i in 1..<points.count {
                let a = points[i - 1], b = points[i]
                if (a.1 + b.1) / 2 >= 0 { front.move(to: a.0); front.addLine(to: b.0) } else { back.move(to: a.0); back.addLine(to: b.0) }
            }
        }
        for m in 0..<9 {   // meridians
            let lon = Double(m) / 9 * .pi * 2
            add((0...28).map { project(lat: -.pi / 2 + Double($0) / 28 * .pi, lon: lon, phase: phase, r: r, c: c) })
        }
        for p in [-0.9, -0.45, 0, 0.45, 0.9] {   // parallels
            add((0...40).map { project(lat: p, lon: Double($0) / 40 * .pi * 2, phase: phase, r: r, c: c) })
        }
        ctx.stroke(back, with: .color(wire.opacity(night ? 0.13 : 0.10)), lineWidth: 0.7)
        ctx.stroke(front, with: .color(wire.opacity(night ? 0.42 : 0.30)), lineWidth: 0.8)
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                   with: .color(wire.opacity(night ? 0.55 : 0.45)), lineWidth: 1)

        // the constellation on its surface
        let pts = stars.map { project(lat: $0.lat, lon: $0.lon, phase: phase, r: r, c: c) }
        var lines = Path()
        for (a, b) in joins where pts[a].1 > -0.15 && pts[b].1 > -0.15 { lines.move(to: pts[a].0); lines.addLine(to: pts[b].0) }
        ctx.stroke(lines, with: .color(wire2.opacity(night ? 0.75 : 0.6)), lineWidth: 1)
        for (p, z) in pts {
            let near = z >= 0, s: CGFloat = near ? 2.4 + CGFloat(z) * 1.4 : 1.3
            let dot = Path(ellipseIn: CGRect(x: p.x - s, y: p.y - s, width: s * 2, height: s * 2))
            if night && near {
                var glow = ctx
                glow.addFilter(.blur(radius: 5))
                glow.fill(dot, with: .color(wire.opacity(0.9)))
            }
            ctx.fill(dot, with: .color(night ? Color.white.opacity(near ? 0.95 : 0.3) : wire2.opacity(near ? 0.9 : 0.3)))
        }
    }
}

/// One of the three values that ride the sphere's orbits.
public struct CKOrbitValue: Identifiable, Sendable {
    public let id: String
    public let value: Double?
    public let band: ClosedRange<Double>?
    public let hue: Color
    public init(id: String, value: Double?, band: ClosedRange<Double>? = nil, hue: Color) {
        self.id = id; self.value = value; self.band = band; self.hue = hue
    }
}

/// **The armillary** — the sphere with up to three concentric orbits around it (outermost first). The Ma hero.
public struct CKArmillary: View {
    let orbits: [CKOrbitValue]
    let turning: Bool
    public init(orbits: [CKOrbitValue], turning: Bool = true) { self.orbits = orbits; self.turning = turning }
    public var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                ForEach(Array(orbits.prefix(3).enumerated()), id: \.element.id) { i, o in
                    CKOrbit(value: o.value, band: o.band, hue: o.hue, line: 4)
                        .frame(width: side - CGFloat(i) * 30, height: side - CGFloat(i) * 30)
                }
                CKGlobe(turning: turning)
                    .frame(width: side - CGFloat(min(orbits.count, 3)) * 30 - 14, height: side - CGFloat(min(orbits.count, 3)) * 30 - 14)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
