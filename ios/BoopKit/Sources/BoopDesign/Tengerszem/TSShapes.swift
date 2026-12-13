import SwiftUI

// The shape language of Tengerszem: pebbles (lake stones) for discrete things, depth contours (a lake seen from
// above) for the hero gauge, the waterline for dividers and levels, and the Atlas mark.

/// A lake pebble: a superellipse that is a touch flatter than a circle and never quite symmetric. Used for day
/// marks, icon buttons, the tab indicator. `seed` picks one of a few fixed tilts so a row of pebbles reads as stones.
public struct TSPebble: Shape {
    public var seed: Int
    public init(seed: Int = 0) { self.seed = seed }

    public func path(in rect: CGRect) -> Path {
        // A squircle with exponent ~2.6, with the four corner strengths nudged per seed.
        let k: [CGFloat] = TSPebble.variants[abs(seed) % TSPebble.variants.count]
        let w = rect.width, h = rect.height
        let cx = rect.midX, cy = rect.midY
        var p = Path()
        let steps = 72
        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
            let ct = cos(t), st = sin(t)
            // quadrant index → corner strength
            let q = (ct >= 0 ? 0 : 1) + (st >= 0 ? 0 : 2)
            let n = k[q]
            let x = pow(abs(ct), 2 / n) * (ct < 0 ? -1 : 1)
            let y = pow(abs(st), 2 / n) * (st < 0 ? -1 : 1)
            let pt = CGPoint(x: cx + x * w / 2, y: cy + y * h / 2)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    private static let variants: [[CGFloat]] = [
        [2.9, 2.5, 2.6, 3.1],
        [2.5, 3.0, 2.9, 2.6],
        [3.1, 2.7, 2.5, 2.8],
        [2.6, 2.6, 3.1, 2.9],
    ]
}

/// One closed depth contour: a circle whose radius breathes with two low harmonics, so stacked rings read as the
/// depth lines of a tarn on a map. `inset` 0 = the shore, 1 = the deepest point.
public struct TSContour: Shape {
    public var inset: CGFloat
    public var seed: Double
    public init(inset: CGFloat, seed: Double = 0) { self.inset = inset; self.seed = seed }

    public var animatableData: CGFloat {
        get { inset }
        set { inset = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        let r0 = min(rect.width, rect.height) / 2
        let r = r0 * (1 - 0.86 * inset)
        // wobble fades toward the centre: deep rings are rounder
        let wob = 0.075 * (1 - inset * 0.75)
        let c = CGPoint(x: rect.midX + r0 * 0.05 * inset * cos(seed), y: rect.midY + r0 * 0.07 * inset * sin(seed + 1))
        var p = Path()
        let steps = 96
        for i in 0...steps {
            let t = Double(i) / Double(steps) * 2 * .pi
            let m = 1 + wob * (sin(2 * t + seed) * 0.6 + sin(3 * t + seed * 1.7 + 0.8) * 0.4)
            let pt = CGPoint(x: c.x + CGFloat(cos(t) * m) * r, y: c.y + CGFloat(sin(t) * m) * r * 0.94)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// The Atlas mark: a sun-disc over a horizon with its reflection in the water. Atlas's sign wherever it speaks.
public struct TSAtlasMark: View {
    public var size: CGFloat
    public var color: Color
    public init(size: CGFloat = 20, color: Color = TS.sageText) { self.size = size; self.color = color }

    public var body: some View {
        Canvas { ctx, sz in
            let w = sz.width, h = sz.height
            let line = max(1.25, w * 0.075)
            let horizon = h * 0.56
            // the disc above the water
            let r = w * 0.25
            var disc = Path()
            disc.addArc(center: CGPoint(x: w / 2, y: horizon), radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            ctx.stroke(disc, with: .color(color), style: StrokeStyle(lineWidth: line, lineCap: .round))
            // the horizon
            var hz = Path()
            hz.move(to: CGPoint(x: w * 0.08, y: horizon)); hz.addLine(to: CGPoint(x: w * 0.92, y: horizon))
            ctx.stroke(hz, with: .color(color), style: StrokeStyle(lineWidth: line, lineCap: .round))
            // the reflection: two shortening strokes
            for (i, f) in [0.30, 0.16].enumerated() {
                let y = horizon + h * (0.14 + 0.13 * CGFloat(i))
                var s = Path()
                s.move(to: CGPoint(x: w / 2 - w * f, y: y)); s.addLine(to: CGPoint(x: w / 2 + w * f, y: y))
                ctx.stroke(s, with: .color(color.opacity(i == 0 ? 0.7 : 0.4)), style: StrokeStyle(lineWidth: line, lineCap: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The waterline: a hairline with a soft reflection under it. Separates sections on the open ground.
public struct TSWaterline: View {
    public init() {}
    public var body: some View {
        VStack(spacing: 3) {
            Rectangle().fill(TS.hairline).frame(height: 1)
            Rectangle().fill(TS.hairline.opacity(0.45)).frame(height: 1).padding(.horizontal, 28)
        }
        .accessibilityHidden(true)
    }
}

/// A level between 0 and 1 drawn as water in a rounded channel: the calm replacement of a progress bar. An
/// optional `mark` draws the target as a fine tick over the track.
public struct TSLevel: View {
    public var value: Double
    public var tint: Color
    public var mark: Double?
    public var height: CGFloat
    public init(_ value: Double, tint: Color = TS.sage, mark: Double? = nil, height: CGFloat = 8) {
        self.value = value; self.tint = tint; self.mark = mark; self.height = height
    }
    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let v = CGFloat(min(max(value, 0), 1))
            ZStack(alignment: .leading) {
                Capsule().fill(TS.track)
                Capsule().fill(tint).frame(width: max(height, w * v))
                    .opacity(value > 0 ? 1 : 0)
                if let mark {
                    Capsule().fill(TS.ink).frame(width: 2, height: height + 6)
                        .offset(x: w * CGFloat(min(max(mark, 0), 1)) - 1)
                }
            }
            .animation(TSMotion.component, value: value)
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// Atlas's face where the old look had Boop's sun (the chat, its header, the coaching cards): the Atlas mark on a
/// pebble of sage mist. While Atlas is thinking, a ring spreads out from the pebble like a ripple on the tarn; at rest
/// the pebble breathes slowly. Reduce Motion: still, the thinking state is a fuller pebble instead.
public struct TSAtlasFace: View {
    let size: CGFloat
    let thinking: Bool
    @State private var breathe = false
    @State private var ripple = false
    @Environment(\.accessibilityReduceMotion) private var still

    public init(size: CGFloat, thinking: Bool = false) { self.size = size; self.thinking = thinking }

    public var body: some View {
        ZStack {
            if thinking && !still {
                TSPebble(seed: 3).stroke(TS.sage.opacity(ripple ? 0 : 0.5), lineWidth: max(1, size * 0.03))
                    .frame(width: size, height: size)
                    .scaleEffect(ripple ? 1.55 : 1)
                    .onAppear { withAnimation(TSMotion.ripple.repeatForever(autoreverses: false)) { ripple = true } }
                    .onDisappear { ripple = false }
            }
            TSPebble(seed: 3).fill(thinking && still ? TS.sage.opacity(0.32) : TS.sageSoft)
                .frame(width: size, height: size)
                .overlay { TSPebble(seed: 3).stroke(TS.sage.opacity(0.35), lineWidth: max(0.75, size * 0.015)) }
            TSAtlasMark(size: size * 0.5, color: TS.sageText)
        }
        .scaleEffect(breathe ? 1.03 : 1)
        .onAppear {
            guard !still else { return }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { breathe = true }
        }
        .accessibilityHidden(true)
    }
}
