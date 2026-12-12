// Ported from the Design Lab (docs/superpowers/research/boop-arculat/design-lab) for the Living Atlas prototype (mezo-r36n9.415).
import SwiftUI

// Procedural artwork: fields, orbits, dust, hatching and halftone. All deterministic (seeded) and all driven by
// values the caller passes in, so the picture is a drawing of the data and never a wallpaper.

/// A hill of a scalar field, in the unit space of the view (x and y 0…1, radius relative to the width).
public struct ATBump: Sendable {
    public var x: Double, y: Double, amp: Double, r: Double
    public init(x: Double, y: Double, amp: Double, r: Double) { self.x = x; self.y = y; self.amp = amp; self.r = r }
}

/// Contour lines of a field made of bumps (marching squares). More or higher bumps → more, tighter lines.
public struct ATContourField: View {
    var bumps: [ATBump]
    var levels = 9
    var color: Color
    var lineWidth: CGFloat = 0.8
    /// Every n-th line is drawn heavier (an index contour); nil = all equal.
    var index: Int? = 4
    public init(bumps: [ATBump], levels: Int = 9, color: Color, lineWidth: CGFloat = 0.8, index: Int? = 4) {
        self.bumps = bumps; self.levels = levels; self.color = color; self.lineWidth = lineWidth; self.index = index
    }

    public var body: some View {
        Canvas { ctx, size in
            guard size.width > 2, size.height > 2, !bumps.isEmpty else { return }
            let nx = 96
            let aspect = Double(size.height / size.width)
            let ny = max(8, Int(Double(nx) * aspect))
            var field = [Double](repeating: 0, count: (nx + 1) * (ny + 1))
            var peak = 0.0
            for j in 0...ny {
                for i in 0...nx {
                    let x = Double(i) / Double(nx), y = Double(j) / Double(ny)
                    var v = 0.0
                    for b in bumps {
                        let dx = x - b.x, dy = (y - b.y) * aspect
                        v += b.amp * exp(-(dx * dx + dy * dy) / (2 * b.r * b.r))
                    }
                    field[j * (nx + 1) + i] = v
                    peak = max(peak, v)
                }
            }
            guard peak > 0 else { return }
            let cw = size.width / CGFloat(nx), ch = size.height / CGFloat(ny)
            for level in 0..<levels {
                let t = peak * (0.10 + 0.84 * Double(level) / Double(max(levels - 1, 1)))
                var path = Path()
                for j in 0..<ny {
                    for i in 0..<nx {
                        let a = field[j * (nx + 1) + i], b = field[j * (nx + 1) + i + 1]
                        let c = field[(j + 1) * (nx + 1) + i + 1], d = field[(j + 1) * (nx + 1) + i]
                        var code = 0
                        if a > t { code |= 8 }
                        if b > t { code |= 4 }
                        if c > t { code |= 2 }
                        if d > t { code |= 1 }
                        if code == 0 || code == 15 { continue }
                        let x0 = CGFloat(i) * cw, y0 = CGFloat(j) * ch
                        func lerp(_ p: Double, _ q: Double) -> CGFloat { CGFloat((t - p) / (q - p)) }
                        let top = CGPoint(x: x0 + cw * lerp(a, b), y: y0)
                        let right = CGPoint(x: x0 + cw, y: y0 + ch * lerp(b, c))
                        let bottom = CGPoint(x: x0 + cw * lerp(d, c), y: y0 + ch)
                        let left = CGPoint(x: x0, y: y0 + ch * lerp(a, d))
                        func seg(_ p: CGPoint, _ q: CGPoint) { path.move(to: p); path.addLine(to: q) }
                        switch code {
                        case 1, 14: seg(left, bottom)
                        case 2, 13: seg(bottom, right)
                        case 3, 12: seg(left, right)
                        case 4, 11: seg(top, right)
                        case 6, 9: seg(top, bottom)
                        case 7, 8: seg(left, top)
                        case 5: seg(left, top); seg(bottom, right)
                        case 10: seg(top, right); seg(left, bottom)
                        default: break
                        }
                    }
                }
                let heavy = index.map { level % $0 == 0 } ?? false
                ctx.stroke(path, with: .color(color.opacity(heavy ? 1 : 0.55)),
                           style: StrokeStyle(lineWidth: heavy ? lineWidth * 1.6 : lineWidth, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Concentric orbits: each value (0…1) is an arc on its own ring, with a small body at its end.
struct ATOrbitRings: View {
    var values: [Double]
    var colors: [Color]
    var track: Color
    var lineWidth: CGFloat = 1.5
    /// Start angle of every arc, degrees (−90 = top).
    var start: Double = -90

    var body: some View {
        Canvas { ctx, size in
            let outer = min(size.width, size.height) / 2 - 6
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let step = outer / CGFloat(values.count + 1)
            for (i, value) in values.enumerated() {
                let r = outer - CGFloat(i) * step
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(track), lineWidth: 0.75)
                let end = start + 360 * max(0.01, min(1, value))
                var arc = Path()
                arc.addArc(center: c, radius: r, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
                let color = colors[min(i, colors.count - 1)]
                ctx.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                let a = end * .pi / 180
                let p = CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a)))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A pile of graphite grains: `amount` (0…1) sets how many grains there are and how dense the heart of the pile is.
struct ATDustPile: View {
    var amount: Double
    var seed: UInt64 = 1
    var color: Color
    /// How far the grains scatter, relative to the smaller side (0.5 fills the frame).
    var spread: Double = 0.34

    var body: some View {
        Canvas { ctx, size in
            var rng = ATSeededRandom(seed: seed)
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let s = Double(min(size.width, size.height))
            let count = Int(18 + 260 * max(0, min(1, amount)))
            for _ in 0..<count {
                let tight = rng.unit() < 0.55 + 0.3 * amount
                let k = (tight ? 0.38 : 1.0) * spread * s
                let x = c.x + CGFloat(rng.gauss() * k), y = c.y + CGFloat(rng.gauss() * k * 0.9)
                let r = CGFloat(rng.range(0.35, tight ? 1.7 : 1.1)) * CGFloat(max(1, s / 90))
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)),
                         with: .color(color.opacity(rng.range(0.35, 1) * (tight ? 1 : 0.6))))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Loose dust across a whole area. `gather` 0 = evenly scattered, 1 = drawn toward the focus point.
public struct ATDustField: View {
    var count = 260
    var gather: Double = 0
    var focus = UnitPoint(x: 0.5, y: 0.5)
    var seed: UInt64 = 7
    var color: Color
    public init(count: Int = 260, gather: Double = 0, focus: UnitPoint = UnitPoint(x: 0.5, y: 0.5), seed: UInt64 = 7, color: Color) {
        self.count = count; self.gather = gather; self.focus = focus; self.seed = seed; self.color = color
    }

    public var body: some View {
        Canvas { ctx, size in
            var rng = ATSeededRandom(seed: seed)
            for _ in 0..<count {
                let ux = rng.unit(), uy = rng.unit()
                let gx = focus.x + rng.gauss() * 0.12, gy = focus.y + rng.gauss() * 0.12
                let x = CGFloat(ux + (gx - ux) * gather) * size.width
                let y = CGFloat(uy + (gy - uy) * gather) * size.height
                let r = CGFloat(rng.range(0.3, 1.5))
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(color.opacity(rng.range(0.25, 0.95))))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Diagonal hatching that fills its frame; clip it with a shape. Pattern is the "second colour" of categories
/// that have no hue of their own.
struct ATHatch: View {
    var spacing: CGFloat = 4
    var color: Color
    var lineWidth: CGFloat = 0.8
    /// true = lines rise to the right, false = fall.
    var rising = true

    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            var x = -size.height
            while x < size.width {
                if rising {
                    path.move(to: CGPoint(x: x, y: size.height))
                    path.addLine(to: CGPoint(x: x + size.height, y: 0))
                } else {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                }
                x += spacing
            }
            ctx.stroke(path, with: .color(color), lineWidth: lineWidth)
        }
        .accessibilityHidden(true)
    }
}

/// A halftone screen. `level` 0…1 sets the dot size; with `fade` the dots shrink across the frame, with
/// `radial` they shrink from the centre outward (a printed disc).
struct ATHalftone: View {
    enum Mode { case flat, fade, radial }
    var level: Double = 0.5
    var mode: Mode = .flat
    var pitch: CGFloat = 6
    var color: Color

    var body: some View {
        Canvas { ctx, size in
            let cols = Int(size.width / pitch) + 1, rows = Int(size.height / pitch) + 1
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let reach = min(size.width, size.height) / 2
            for row in 0..<rows {
                for col in 0..<cols {
                    let x = CGFloat(col) * pitch + (row % 2 == 0 ? 0 : pitch / 2), y = CGFloat(row) * pitch
                    var k = level
                    switch mode {
                    case .flat: break
                    case .fade: k = level * Double(1 - x / max(size.width, 1))
                    case .radial:
                        let d = Double(hypot(x - c.x, y - c.y) / max(reach, 1))
                        if d > 1 { continue }
                        k = level * (1 - d * d)
                    }
                    let r = pitch * 0.62 * CGFloat(max(0, min(1, k)))
                    guard r > 0.25 else { continue }
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(color))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A small deterministic generator, so every drawing is the same on every launch.
struct ATSeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * unit() }
    /// Approximately normal, mean 0, deviation 1.
    mutating func gauss() -> Double { (unit() + unit() + unit() + unit() - 2) * 1.732 }
}
