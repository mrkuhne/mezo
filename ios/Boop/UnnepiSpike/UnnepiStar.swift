#if DEBUG
import SwiftUI
import BoopDesign

// MARK: - The drawn gold star (full · half · outline)

enum UStarFill: Equatable { case outline, half, full }

/// Five rounded points with real facets: each one is lit by the direction it faces, so it reads as struck gold.
struct UStar: View, Equatable {
    let fill: UStarFill
    let size: CGFloat

    nonisolated static func == (a: UStar, b: UStar) -> Bool { a.fill == b.fill && a.size == b.size }

    var body: some View {
        Canvas { ctx, s in
            let shape = Self.outline(in: s)
            // The unlit star is a faint glass outline.
            if fill != .full {
                ctx.fill(shape, with: .color(.white.opacity(0.07)))
                ctx.stroke(shape, with: .color(.white.opacity(0.42)), lineWidth: max(1, s.width * 0.022))
            }
            guard fill != .outline else { return }
            var gold = ctx
            if fill == .half { gold.clip(to: Path(CGRect(x: 0, y: 0, width: s.width / 2, height: s.height))) }
            Self.drawGold(&gold, size: s, shape: shape)
            if fill == .half {
                var edge = Path()
                edge.move(to: CGPoint(x: s.width / 2, y: s.height * 0.08))
                edge.addLine(to: CGPoint(x: s.width / 2, y: s.height * 0.735))
                ctx.stroke(edge, with: .color(Color(hex: 0xFFF3D0).opacity(0.75)), lineWidth: max(0.8, s.width * 0.014))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static func points(in s: CGSize) -> (center: CGPoint, ring: [CGPoint]) {
        let c = CGPoint(x: s.width / 2, y: s.height * 0.53)
        let outer = s.width * 0.49, inner = outer * 0.47
        let ring = (0..<10).map { i -> CGPoint in
            let r = i.isMultiple(of: 2) ? outer : inner
            let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
            return CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
        }
        return (c, ring)
    }

    private static func outline(in s: CGSize) -> Path {
        let (_, p) = points(in: s)
        var path = Path()
        let mid = { (a: CGPoint, b: CGPoint) in CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        path.move(to: mid(p[9], p[0]))
        for i in 0..<10 {
            path.addArc(tangent1End: p[i], tangent2End: mid(p[i], p[(i + 1) % 10]),
                        radius: s.width * (i.isMultiple(of: 2) ? 0.035 : 0.05))
            path.addLine(to: mid(p[i], p[(i + 1) % 10]))
        }
        path.closeSubpath()
        return path
    }

    private static func drawGold(_ ctx: inout GraphicsContext, size s: CGSize, shape: Path) {
        let (c, p) = points(in: s)
        let w = s.width
        ctx.drawLayer { layer in
            layer.clip(to: shape)
            layer.fill(shape, with: .linearGradient(
                Gradient(colors: [Color(hex: 0xFFE9A6), Color(hex: 0xF2C94C), Color(hex: 0xB9781F)]),
                startPoint: CGPoint(x: w * 0.3, y: 0), endPoint: CGPoint(x: w * 0.7, y: s.height)))
            for i in 0..<10 {
                let a = p[i], b = p[(i + 1) % 10]
                // The edge's outward normal against a light from the upper left.
                var n = CGPoint(x: b.y - a.y, y: a.x - b.x)
                let len = max(0.001, hypot(n.x, n.y)); n = CGPoint(x: n.x / len, y: n.y / len)
                let light = n.x * -0.5 + n.y * -0.866
                var facet = Path()
                facet.move(to: c); facet.addLine(to: a); facet.addLine(to: b); facet.closeSubpath()
                layer.fill(facet, with: .color(light > 0 ? Color(hex: 0xFFF8DC).opacity(0.62 * light)
                                                         : Color(hex: 0x6E3F08).opacity(0.5 * -light)))
            }
            // A soft bloom of light on the upper left, as on polished metal.
            layer.fill(Path(ellipseIn: CGRect(x: w * 0.16, y: s.height * 0.14, width: w * 0.46, height: s.height * 0.42)),
                       with: .radialGradient(Gradient(colors: [.white.opacity(0.5), .clear]),
                                             center: CGPoint(x: w * 0.38, y: s.height * 0.34), startRadius: 0, endRadius: w * 0.24))
        }
        ctx.stroke(shape, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFFBEA), Color(hex: 0xE2A93B)]),
                                                startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height)),
                   lineWidth: max(0.8, w * 0.02))
    }
}

/// One star catching light: `age` is the time since it lit (nil = not lit). Everything is a function of that number.
struct UIgnitingStar: View {
    let target: UStarFill
    let size: CGFloat
    let age: Double?
    var glow = true

    var body: some View {
        let lit = age != nil && target != .outline
        let a = age ?? 0
        let u = min(1, a / 0.5)
        ZStack {
            if lit, glow {
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFD874).opacity(0.75), Color(hex: 0xFFB347).opacity(0.25), .clear],
                                         center: .center, startRadius: 0, endRadius: size * 0.95))
                    .frame(width: size * 1.9, height: size * 1.9)
                    .blendMode(.plusLighter)
                    .opacity((target == .half ? 0.5 : 0.75) + 0.6 * (1 - u))
                    .scaleEffect(1 + 0.45 * (1 - u))
            }
            UStar(fill: .outline, size: size).equatable().opacity(lit ? 1 - u : 1)
            if lit {
                UStar(fill: target, size: size).equatable()
                    .scaleEffect(1 + 0.7 * exp(-7 * a) * cos(13 * a))
                    .brightness(0.45 * pow(1 - u, 2))
                if u < 1 {
                    Circle().stroke(Color(hex: 0xFFE7A8), lineWidth: 1.6 * (1 - u))
                        .frame(width: size, height: size)
                        .scaleEffect(0.5 + 1.35 * u)
                        .opacity(0.85 * (1 - u))
                }
            }
        }
        .frame(width: size, height: size)
    }
}

/// Small still stars for a recap.
struct UStarRow: View {
    let stars: Double
    var size: CGFloat = 26
    var body: some View {
        HStack(spacing: size * 0.2) {
            ForEach(0..<5, id: \.self) { i in UStar(fill: uFill(stars, i), size: size).equatable() }
        }
        .shadow(color: Color(hex: 0xFFB347).opacity(0.45), radius: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(uStarsSpoken(stars))
    }
}

func uFill(_ stars: Double, _ i: Int) -> UStarFill {
    let v = stars - Double(i)
    return v >= 1 ? .full : v >= 0.5 ? .half : .outline
}

/// Sparks thrown off when a star lights: pure function of the same clock, nothing is simulated.
struct USparks: View {
    let bursts: [(at: CGPoint, age: Double, power: Double)]
    var body: some View {
        Canvas { ctx, _ in
            ctx.blendMode = .plusLighter
            for (b, burst) in bursts.enumerated() where burst.age > 0 && burst.age < 0.95 {
                let u = burst.age / 0.95
                let count = Int(12 * burst.power)
                for k in 0..<count {
                    let seed = Double(b * 31 + k * 17)
                    let jitter = abs(sin(seed * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
                    let angle = Double(k) / Double(count) * 2 * .pi + jitter * 0.7
                    let reach = (26 + 44 * jitter) * burst.power * (1 - pow(1 - u, 3))
                    let x = burst.at.x + cos(angle) * reach
                    let y = burst.at.y + sin(angle) * reach + 26 * u * u
                    let r = (1.1 + 1.9 * jitter) * (1 - u)
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)),
                             with: .color(Color(hex: jitter > 0.5 ? 0xFFF1C2 : 0xFFC65A).opacity(1 - u * u)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
#endif
