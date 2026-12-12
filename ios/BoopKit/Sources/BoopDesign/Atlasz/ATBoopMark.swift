// Ported from the Design Lab (docs/superpowers/research/boop-arculat/design-lab) for the Living Atlas prototype (mezo-r36n9.415).
import SwiftUI

// Boop's new mark, drawn in code: an open ring of graphite particles and one companion dot.
// The dot is the character. It rests in the ring's opening, glances, leans in to listen, wanders
// inside the ring while thinking, speaks in small pulses, and rolls to the bottom to rest.
// The ring never spins as a whole, so the mark cannot be read as a loading spinner.

public enum ATBoopState: String, CaseIterable, Identifiable, Sendable {
    case jelen, figyel, gondolkodik, valaszol, pihen, zavar, unnepel
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .jelen: "jelen van"
        case .figyel: "figyel"
        case .gondolkodik: "gondolkodik"
        case .valaszol: "válaszol"
        case .pihen: "pihen"
        case .zavar: "valami nincs rendben"
        case .unnepel: "ünnepel"
        }
    }
}

public struct ATBoopMark: View {
    var state: ATBoopState = .jelen
    var color: Color
    /// Colour of the dot; the ring always uses `color`.
    var dot: Color? = nil
    /// Freeze the animation at one moment (screenshots, reduced motion).
    var still: Bool = false
    public init(state: ATBoopState = .jelen, color: Color, dot: Color? = nil, still: Bool = false) {
        self.state = state; self.color = color; self.dot = dot; self.still = still
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// On screen, no Reduce Motion, no Low Power Mode (`atLivelyMotion`): only then does the mark move.
    @State private var lively = false
    @State private var changedAt = Date()
    @State private var previous: ATBoopState = .jelen
    /// The mark's own time: it rests at one calm moment and carries on from where it stopped.
    @State private var clock = ATMotionClock()

    public var body: some View {
        // the calm states only breathe: 30 frames a second is enough; answering and celebrating pulse faster
        let fast = state == .valaszol || state == .unnepel
        TimelineView(.animation(minimumInterval: 1.0 / (fast ? 60.0 : 30.0), paused: still || !lively)) { timeline in
            Canvas { ctx, size in
                let frozen = still || !lively
                let t = still ? 2.4 : 2.4 + clock.time(at: timeline.date)
                let k = frozen ? 1 : ATBoopMath.ease(min(1, timeline.date.timeIntervalSince(changedAt) / 0.7))
                let sinceChange = frozen ? 10 : timeline.date.timeIntervalSince(changedAt)
                ATBoopRenderer.draw(in: &ctx, size: size, from: previous, to: state, blend: k, time: t,
                                  sinceChange: sinceChange, ring: color, dot: dot ?? color)
            }
        }
        .onChange(of: state) { old, _ in
            previous = old
            changedAt = Date()
        }
        .aspectRatio(1, contentMode: .fit)
        .atLivelyMotion { lively = $0; clock.set(running: $0) }
        .accessibilityElement()
        .accessibilityLabel("Atlas")
        .accessibilityValue(state.title)
    }
}

enum ATBoopMath {
    static func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }
    static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
    static func mix(_ a: CGPoint, _ b: CGPoint, _ k: Double) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
    }
    /// Shortest signed angular distance, in (-π, π].
    static func wrap(_ a: Double) -> Double {
        var x = a.truncatingRemainder(dividingBy: 2 * .pi)
        if x > .pi { x -= 2 * .pi }
        if x <= -.pi { x += 2 * .pi }
        return x
    }
    static func smooth(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = max(0, min(1, (x - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)
    }
}

private struct ATBoopPose {
    var gapCenter: Double   // radians, screen space (y down); upper right = -π/4
    var gapWidth: Double    // opening, radians
    var band: Double        // band thickness relative to the ring radius
    var density: Double     // 0…1
    var breaks: Double      // 0…1, two extra openings (unsettled)
    var flow: Double        // 0…1, a density wave travelling along the ring (thinking)
    var dotScale: Double

    static func of(_ s: ATBoopState) -> ATBoopPose {
        switch s {
        case .jelen:       ATBoopPose(gapCenter: -.pi / 4, gapWidth: 0.62, band: 0.105, density: 1.00, breaks: 0, flow: 0, dotScale: 1.00)
        case .figyel:      ATBoopPose(gapCenter: -.pi / 4, gapWidth: 1.25, band: 0.090, density: 0.95, breaks: 0, flow: 0, dotScale: 1.30)
        case .gondolkodik: ATBoopPose(gapCenter: -.pi / 4, gapWidth: 0.20, band: 0.120, density: 1.00, breaks: 0, flow: 1, dotScale: 0.92)
        case .valaszol:    ATBoopPose(gapCenter: -.pi / 4, gapWidth: 0.74, band: 0.100, density: 1.00, breaks: 0, flow: 0, dotScale: 1.08)
        case .pihen:       ATBoopPose(gapCenter: -.pi / 4, gapWidth: 0.48, band: 0.055, density: 0.55, breaks: 0, flow: 0, dotScale: 0.90)
        case .zavar:       ATBoopPose(gapCenter: -.pi / 4, gapWidth: 0.70, band: 0.095, density: 0.85, breaks: 1, flow: 0, dotScale: 0.95)
        case .unnepel:     ATBoopPose(gapCenter: -.pi / 4, gapWidth: 0.06, band: 0.115, density: 1.00, breaks: 0, flow: 0, dotScale: 1.15)
        }
    }

    static func mix(_ a: ATBoopPose, _ b: ATBoopPose, _ k: Double) -> ATBoopPose {
        ATBoopPose(gapCenter: ATBoopMath.mix(a.gapCenter, b.gapCenter, k), gapWidth: ATBoopMath.mix(a.gapWidth, b.gapWidth, k),
                 band: ATBoopMath.mix(a.band, b.band, k), density: ATBoopMath.mix(a.density, b.density, k),
                 breaks: ATBoopMath.mix(a.breaks, b.breaks, k), flow: ATBoopMath.mix(a.flow, b.flow, k),
                 dotScale: ATBoopMath.mix(a.dotScale, b.dotScale, k))
    }
}

private struct Grain {
    var theta: Double, radial: Double, size: Double, alpha: Double, phase: Double
}

enum ATBoopRenderer {
    private static let grains: [Grain] = {
        var rng = ATSeededRandom(seed: 20261212)
        return (0..<340).map { i in
            let halo = i >= 250   // the last ones are loose dust around the ring
            return Grain(theta: rng.range(-.pi, .pi), radial: rng.gauss() * (halo ? 2.6 : 1),
                         size: halo ? rng.range(0.25, 0.8) : rng.range(0.45, 1.7),
                         alpha: halo ? rng.range(0.15, 0.5) : rng.range(0.45, 1), phase: rng.range(0, 2 * .pi))
        }
    }()

    /// Where the dot is, in ring-radius units relative to the centre, for one state at one moment.
    private static func dotPosition(_ s: ATBoopState, _ t: Double, since: Double) -> CGPoint {
        let gap = -Double.pi / 4
        func polar(_ a: Double, _ r: Double) -> CGPoint { CGPoint(x: cos(a) * r, y: sin(a) * r) }
        switch s {
        case .jelen:
            // Rests in the opening; every few seconds it glances along the ring and comes back.
            let cycle = t.truncatingRemainder(dividingBy: 6.5)
            let glance = cycle < 1.6 ? sin(cycle / 1.6 * .pi) : 0
            return polar(gap + 0.05 * sin(t * 0.9) - 0.30 * glance, 1.0 + 0.015 * sin(t * 1.3))
        case .figyel:
            // Steps into the wide opening and leans outward, toward whoever is speaking.
            return polar(gap + 0.03 * sin(t * 0.7), 1.07 + 0.02 * sin(t * 2.1))
        case .gondolkodik:
            // Wanders inside the ring on an uneven path — never a circle.
            return CGPoint(x: 0.36 * sin(t * 1.25) + 0.08 * sin(t * 3.1), y: 0.27 * sin(t * 1.85 + 0.8) + 0.05 * cos(t * 2.7))
        case .valaszol:
            return polar(gap, 1.0 + 0.03 * max(0, sin(t * 7.5)) * (0.5 + 0.5 * sin(t * 1.2)))
        case .pihen:
            // Rolled to the bottom, lying against the inside of the ring.
            return polar(.pi / 2 + 0.02 * sin(t * 0.45), 0.82)
        case .zavar:
            // Stands apart; a short tremble, then stillness.
            let tremble = max(0, 1 - since / 1.2) * 0.03 * sin(since * 38)
            return polar(gap, 1.48 + tremble)
        case .unnepel:
            // One lap of honour around the ring, then home.
            let lap = ATBoopMath.ease(min(1, since / 1.3))
            return polar(gap + 2 * .pi * lap, 1.0 + 0.10 * sin(lap * .pi))
        }
    }

    private static func dotPulse(_ s: ATBoopState, _ t: Double) -> Double {
        switch s {
        case .figyel: 1 + 0.06 * sin(t * 2.2)
        case .valaszol: 1 + 0.22 * max(0, sin(t * 7.5)) * (0.55 + 0.45 * sin(t * 1.2))
        case .pihen: 1 + 0.03 * sin(t * 0.9)
        case .unnepel: 1 + 0.10 * max(0, sin(t * 4))
        default: 1 + 0.025 * sin(t * 1.4)
        }
    }

    static func draw(in ctx: inout GraphicsContext, size: CGSize, from: ATBoopState, to: ATBoopState, blend k: Double,
                     time t: Double, sinceChange: Double, ring: Color, dot: Color) {
        let side = min(size.width, size.height)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = side * 0.31
        let pose = ATBoopPose.mix(.of(from), .of(to), k)
        let breath = 1 + 0.018 * sin(t * 0.8)
        let small = side < 72
        let p = ATBoopMath.mix(dotPosition(from, t, since: 10), dotPosition(to, t, since: sinceChange), k)
        let dotCenter = CGPoint(x: center.x + p.x * radius, y: center.y + p.y * radius)

        func openness(_ theta: Double) -> Double {
            let d = abs(ATBoopMath.wrap(theta - pose.gapCenter))
            var m = ATBoopMath.smooth(pose.gapWidth * 0.5 - 0.10, pose.gapWidth * 0.5 + 0.16, d)
            if pose.breaks > 0.01 {
                for extra in [2.0 * .pi / 3, 4.0 * .pi / 3] {
                    let e = abs(ATBoopMath.wrap(theta - pose.gapCenter - extra))
                    m *= 1 - pose.breaks * (1 - ATBoopMath.smooth(0.16, 0.34, e))
                }
            }
            return m
        }

        // A soft arc under the particles keeps the mark legible at tab-bar size.
        let under = small ? 0.50 : 0.10
        let steps = 72
        for i in 0..<steps {
            let a0 = -Double.pi + Double(i) / Double(steps) * 2 * .pi
            let a1 = a0 + 2 * .pi / Double(steps) + 0.01
            let m = openness((a0 + a1) / 2)
            if m < 0.02 { continue }
            let far = abs(ATBoopMath.wrap((a0 + a1) / 2 - pose.gapCenter)) / .pi
            var seg = Path()
            seg.addArc(center: center, radius: radius * breath, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
            ctx.stroke(seg, with: .color(ring.opacity(under * m * pose.density)),
                       style: StrokeStyle(lineWidth: radius * pose.band * (small ? 2.4 : 1.5) * (0.55 + 0.75 * far), lineCap: .butt))
        }

        if !small {
            for g in grains {
                var theta = g.theta
                if pose.flow > 0.01 { theta += pose.flow * 0.10 * sin(t * 0.9 + g.phase) }
                let m = openness(theta)
                if m < 0.03 { continue }
                let far = abs(ATBoopMath.wrap(theta - pose.gapCenter)) / .pi   // 0 at the opening, 1 opposite
                let thick = pose.band * (0.42 + 0.85 * far)
                let shimmer = 0.012 * sin(t * 1.1 + g.phase)
                let r = radius * (breath + g.radial * thick + shimmer)
                var alpha = g.alpha * m * pose.density * exp(-0.22 * g.radial * g.radial)
                if pose.flow > 0.01 { alpha *= 1 - pose.flow * 0.45 * (0.5 + 0.5 * sin(3 * theta - t * 1.7)) }
                let s = g.size * side / 150
                let pt = CGPoint(x: center.x + cos(theta) * r, y: center.y + sin(theta) * r)
                ctx.fill(Path(ellipseIn: CGRect(x: pt.x - s, y: pt.y - s, width: 2 * s, height: 2 * s)),
                         with: .color(ring.opacity(min(1, alpha))))
            }
        }

        // Thinking leaves a short trace behind the dot.
        let thinking = (to == .gondolkodik ? k : 0) + (from == .gondolkodik ? 1 - k : 0)
        if thinking > 0.05 && !small {
            for i in 1...7 {
                let q = dotPosition(.gondolkodik, t - Double(i) * 0.055, since: 10)
                let s = side * 0.020 * (1 - Double(i) / 9)
                let c = CGPoint(x: center.x + q.x * radius, y: center.y + q.y * radius)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - s, y: c.y - s, width: 2 * s, height: 2 * s)),
                         with: .color(dot.opacity(0.30 * thinking * (1 - Double(i) / 8))))
            }
        }

        let dr = side * (small ? 0.075 : 0.052) * pose.dotScale * ATBoopMath.mix(dotPulse(from, t), dotPulse(to, t), k)
        ctx.fill(Path(ellipseIn: CGRect(x: dotCenter.x - dr, y: dotCenter.y - dr, width: 2 * dr, height: 2 * dr)), with: .color(dot))
        if !small {
            // Three satellite grains: the dot is a cluster of graphite, not a vector circle.
            for (dx, dy, s, a) in [(1.25, -0.55, 0.22, 0.75), (-0.95, 1.05, 0.17, 0.6), (0.35, 1.45, 0.12, 0.45)] {
                let r = dr * s
                let c = CGPoint(x: dotCenter.x + dx * dr, y: dotCenter.y + dy * dr)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(dot.opacity(a)))
            }
        }
    }
}

/// The alternative kept in the race: a small contour form with the same companion dot.
struct ATBoopContourMark: View {
    var color: Color
    var body: some View {
        Canvas { ctx, size in
            let side = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let n = side < 72 ? 5 : 13
            for i in 0..<n {
                let f = Double(i + 1) / Double(n)
                // Inner contours drift toward the upper right, so the form leans and "looks".
                let shift = (1 - f) * side * 0.10
                let rx = side * 0.36 * f, ry = side * 0.30 * f
                var p = Path()
                for step in 0...90 {
                    let a = Double(step) / 90 * 2 * .pi
                    let wob = 1 + 0.05 * sin(2 * a + 0.6) + 0.03 * sin(3 * a + f * 2)
                    let pt = CGPoint(x: c.x + shift * 0.8 + cos(a) * rx * wob, y: c.y - shift * 0.6 + sin(a) * ry * wob)
                    step == 0 ? p.move(to: pt) : p.addLine(to: pt)
                }
                p.closeSubpath()
                ctx.stroke(p, with: .color(color.opacity(0.9)), lineWidth: side < 72 ? 1.2 : 0.9)
            }
            let r = side * 0.045
            ctx.fill(Path(ellipseIn: CGRect(x: c.x + side * 0.33 - r, y: c.y - side * 0.31 - r, width: 2 * r, height: 2 * r)), with: .color(color))
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
