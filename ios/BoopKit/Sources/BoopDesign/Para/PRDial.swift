import SwiftUI

// The instruments: the tick dial (the look's own gauge), the track with its triangle marker, a mist chart.

/// The dial's geometry, shared by the canvas and the knob so both animate as one.
struct PRDialGeometry {
    let size: CGSize
    /// The arc opens downward: 200° of sweep.
    static let start = Angle.degrees(170)
    static let sweep = 200.0
    var center: CGPoint { CGPoint(x: size.width / 2, y: size.height * 0.86) }
    var radius: CGFloat { min(size.width / 2 - 26, size.height * 0.78) }
    func angle(_ t: Double) -> Angle { .degrees(Self.start.degrees + Self.sweep * min(max(t, 0), 1)) }
    func point(_ t: Double, radius r: CGFloat? = nil) -> CGPoint {
        let a = angle(t).radians, rr = r ?? radius
        return CGPoint(x: center.x + cos(a) * rr, y: center.y + sin(a) * rr)
    }
}

/// The tick dial: an arc with a knob at today's value, and ticks whose heights are the days behind it.
/// With no history the ticks swell around the knob, like breath on glass.
public struct PRDial<Knob: View>: View {
    let value: Double?
    var history: [Double]
    var hue: Color
    var lowLabel: String?
    var highLabel: String?
    /// A target range 0…1, drawn as a soft wide arc under the track.
    var band: ClosedRange<Double>?
    @ViewBuilder var knob: Knob
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown: Double = 0

    /// - Parameters:
    ///   - value: 0…1, or nil when there is nothing to show (the knob rests at the start, hollow).
    ///   - history: recent values 0…1, oldest first; drawn as tick heights along the arc.
    public init(value: Double?, history: [Double] = [], hue: Color = .white, lowLabel: String? = nil, highLabel: String? = nil,
                band: ClosedRange<Double>? = nil, @ViewBuilder knob: () -> Knob) {
        self.value = value; self.history = history; self.hue = hue
        self.lowLabel = lowLabel; self.highLabel = highLabel; self.band = band; self.knob = knob()
    }

    public var body: some View {
        GeometryReader { geo in
            let g = PRDialGeometry(size: geo.size)
            ZStack {
                PRDialFace(value: shown, has: value != nil, history: history, hue: hue, band: band).frame(width: geo.size.width, height: geo.size.height)
                PRDialKnob(value: shown, geometry: g) {
                    knob.frame(width: 52, height: 52)
                        .background { Circle().fill(.white).shadow(color: .black.opacity(0.22), radius: 8, y: 4) }
                        .overlay { Circle().strokeBorder(hue.opacity(value == nil ? 0 : 0.9), lineWidth: 2.5).padding(-4) }
                        .opacity(value == nil ? 0.55 : 1)
                }
                if let lowLabel { Text(lowLabel).font(.prLabel).foregroundStyle(PR.ink3).position(x: g.point(0).x + 4, y: g.center.y + 16) }
                if let highLabel { Text(highLabel).font(.prLabel).foregroundStyle(PR.ink3).position(x: g.point(1).x - 4, y: g.center.y + 16) }
            }
        }
        .onAppear { withAnimation(reduce ? nil : PRMotion.settle.delay(0.12)) { shown = value ?? 0 } }
        .onChange(of: value) { _, v in withAnimation(reduce ? PRMotion.still : PRMotion.settle) { shown = v ?? 0 } }
        .accessibilityHidden(true)
    }
}

private struct PRDialKnob<Knob: View>: View, @preconcurrency Animatable {
    var value: Double
    let geometry: PRDialGeometry
    @ViewBuilder var knob: Knob
    var animatableData: Double { get { value } set { value = newValue } }
    var body: some View { knob.position(geometry.point(value)) }
}

private struct PRDialFace: View, @preconcurrency Animatable {
    var value: Double
    let has: Bool
    let history: [Double]
    let hue: Color
    var band: ClosedRange<Double>? = nil
    var animatableData: Double { get { value } set { value = newValue } }

    var body: some View {
        Canvas { ctx, size in
            let g = PRDialGeometry(size: size)
            let c = g.center, r = g.radius
            // the quiet rings behind: the glass wiped in circles
            for (i, k) in [1.34, 1.17].enumerated() {
                var ring = Path()
                ring.addArc(center: c, radius: r * k, startAngle: .degrees(178), endAngle: .degrees(362), clockwise: false)
                ctx.stroke(ring, with: .color(.white.opacity(i == 0 ? 0.07 : 0.11)), style: StrokeStyle(lineWidth: 1, dash: i == 0 ? [2, 5] : []))
            }
            // track and progress
            var track = Path()
            track.addArc(center: c, radius: r, startAngle: PRDialGeometry.start, endAngle: g.angle(1), clockwise: false)
            ctx.stroke(track, with: .color(.white.opacity(0.26)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            if let band {
                var b = Path()
                b.addArc(center: c, radius: r, startAngle: g.angle(band.lowerBound), endAngle: g.angle(band.upperBound), clockwise: false)
                ctx.stroke(b, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: 11, lineCap: .round))
            }
            if has {
                var done = Path()
                done.addArc(center: c, radius: r, startAngle: PRDialGeometry.start, endAngle: g.angle(value), clockwise: false)
                ctx.stroke(done, with: .color(.white), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            // ticks, outside the arc
            let count = 49
            for i in 0..<count {
                let t = Double(i) / Double(count - 1)
                let height: CGFloat
                if history.count > 1 {
                    let pos = t * Double(history.count - 1)
                    let lo = Int(pos.rounded(.down)), hi = min(lo + 1, history.count - 1)
                    let v = history[lo] + (history[hi] - history[lo]) * (pos - Double(lo))
                    height = 5 + CGFloat(min(max(v, 0), 1)) * 20
                } else {
                    let d = abs(t - value)
                    height = 5 + (has ? CGFloat(exp(-d * d * 90)) * 18 : 0)
                }
                let near = has ? max(0, 1 - abs(t - value) * 5) : 0
                let a = g.angle(t).radians
                let from = CGPoint(x: c.x + cos(a) * (r + 9), y: c.y + sin(a) * (r + 9))
                let to = CGPoint(x: c.x + cos(a) * (r + 9 + height), y: c.y + sin(a) * (r + 9 + height))
                var tick = Path(); tick.move(to: from); tick.addLine(to: to)
                ctx.stroke(tick, with: .color(.white.opacity(0.34 + 0.6 * near)), style: StrokeStyle(lineWidth: i % 6 == 0 ? 1.6 : 1.1, lineCap: .round))
            }
            // the mark above the knob's place
            if has {
                let a = g.angle(value).radians, rr = r + 40
                let tip = CGPoint(x: c.x + cos(a) * (rr - 7), y: c.y + sin(a) * (rr - 7))
                let l = CGPoint(x: c.x + cos(a - 0.05) * rr, y: c.y + sin(a - 0.05) * rr)
                let rt = CGPoint(x: c.x + cos(a + 0.05) * rr, y: c.y + sin(a + 0.05) * rr)
                var tri = Path(); tri.move(to: tip); tri.addLine(to: l); tri.addLine(to: rt); tri.closeSubpath()
                ctx.fill(tri, with: .color(hue))
            }
        }
    }
}

/// A small dial for a tile: the arc and a dot, no ticks.
public struct PRMiniDial: View {
    let value: Double?
    var hue: Color
    var lineWidth: CGFloat
    public init(value: Double?, hue: Color = .white, lineWidth: CGFloat = 3) { self.value = value; self.hue = hue; self.lineWidth = lineWidth }
    public var body: some View {
        ZStack {
            PRArc(to: 1).stroke(Color.white.opacity(0.24), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            if let value {
                PRArc(to: value).stroke(hue, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .prAnimation(PRMotion.settle, value: value)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The dial's arc as a shape (0…1 of the 200° sweep), for small gauges.
public struct PRArc: Shape {
    var to: Double
    public init(to: Double) { self.to = to }
    public var animatableData: Double { get { to } set { to = newValue } }
    public func path(in rect: CGRect) -> Path {
        let r = min(rect.width / 2, rect.height / 1.18) - 3
        let c = CGPoint(x: rect.midX, y: rect.minY + r + 3)
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: PRDialGeometry.start,
                 endAngle: .degrees(PRDialGeometry.start.degrees + PRDialGeometry.sweep * min(max(to, 0), 1)), clockwise: false)
        return p
    }
}

/// The track: a line that is solid up to the value, dotted after it, with a triangle riding on it.
public struct PRTrack: View {
    let value: Double
    var target: Double?
    var hue: Color?
    var lowLabel: String?
    var highLabel: String?
    @Environment(\.prOnPorcelain) private var porcelain
    public init(value: Double, target: Double? = nil, hue: Color? = nil, lowLabel: String? = nil, highLabel: String? = nil) {
        self.value = value; self.target = target; self.hue = hue; self.lowLabel = lowLabel; self.highLabel = highLabel
    }
    public var body: some View {
        let ink = porcelain ? PR.onPorcelain : Color.white
        VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width, x = w * min(max(value, 0), 1), y = geo.size.height - 5
                ZStack(alignment: .topLeading) {
                    Path { p in p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: w, y: y)) }
                        .stroke(ink.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))
                    Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: x, y: y)) }
                        .stroke(hue ?? ink, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    if let target {
                        Rectangle().fill(ink.opacity(0.7)).frame(width: 1.5, height: 10).position(x: w * min(max(target, 0), 1), y: y)
                    }
                    PRTriangle().fill(hue ?? ink).frame(width: 12, height: 9).position(x: x, y: y - 8)
                }
                .prAnimation(PRMotion.settle, value: value)
            }
            .frame(height: 20)
            if lowLabel != nil || highLabel != nil {
                HStack {
                    Text(lowLabel ?? "").font(.prCaption).prInk(3)
                    Spacer()
                    Text(highLabel ?? "").font(.prCaption).prInk(3)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct PRTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY)); p.addLine(to: CGPoint(x: rect.minX, y: rect.minY)); p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.closeSubpath(); return p
    }
}

/// A line through mist: a thin white curve over a fading fill, gaps left open where a day has no value.
public struct PRMistChart: View {
    let values: [Double?]
    var hue: Color
    var baseline: Double?
    /// Your usual range, drawn as a faint strip behind the line.
    var band: ClosedRange<Double>?
    @State private var drawn: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.prOnPorcelain) private var porcelain
    public init(values: [Double?], hue: Color = .white, baseline: Double? = nil, band: ClosedRange<Double>? = nil) {
        self.values = values; self.hue = hue; self.baseline = baseline; self.band = band
    }

    public var body: some View {
        GeometryReader { geo in
            let pts = points(in: geo.size)
            ZStack {
                if let band, let range {
                    let span = max(range.upperBound - range.lowerBound, 0.0001)
                    let top = geo.size.height * (1 - CGFloat((band.upperBound - range.lowerBound) / span))
                    let bottom = geo.size.height * (1 - CGFloat((band.lowerBound - range.lowerBound) / span))
                    RoundedRectangle(cornerRadius: 4).fill((porcelain ? PR.onPorcelain : .white).opacity(0.12))
                        .frame(height: max(bottom - top, 2)).position(x: geo.size.width / 2, y: (top + bottom) / 2)
                }
                if let baseline, let range {
                    let y = geo.size.height * (1 - CGFloat((baseline - range.lowerBound) / max(range.upperBound - range.lowerBound, 0.0001)))
                    Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: geo.size.width, y: y)) }
                        .stroke((porcelain ? PR.onPorcelain : .white).opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                }
                ForEach(Array(pts.enumerated()), id: \.offset) { _, run in
                    if run.count > 1 {
                        area(run, height: geo.size.height).fill(LinearGradient(colors: [hue.opacity(0.30), hue.opacity(0)], startPoint: .top, endPoint: .bottom)).opacity(Double(drawn))
                        line(run).trim(from: 0, to: drawn).stroke(porcelain ? PR.onPorcelain : .white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                    if let last = run.last, run.count == 1 || last == pts.last?.last {
                        Circle().fill(porcelain ? PR.onPorcelain : .white).frame(width: 7, height: 7).position(last).opacity(Double(drawn))
                    }
                }
            }
        }
        .onAppear { withAnimation(reduce ? nil : .easeOut(duration: 0.7).delay(0.1)) { drawn = 1 } }
        .accessibilityHidden(true)
    }

    private var range: ClosedRange<Double>? {
        let v = values.compactMap { $0 } + (band.map { [$0.lowerBound, $0.upperBound] } ?? [])
        guard let lo = v.min(), let hi = v.max() else { return nil }
        let pad = max((hi - lo) * 0.15, 0.0001)
        return (lo - pad)...(hi + pad)
    }
    /// Runs of consecutive known values.
    private func points(in size: CGSize) -> [[CGPoint]] {
        guard let range, values.count > 1 else { return [] }
        var runs: [[CGPoint]] = [], cur: [CGPoint] = []
        for (i, v) in values.enumerated() {
            if let v {
                let x = size.width * CGFloat(i) / CGFloat(values.count - 1)
                let y = size.height * (1 - CGFloat((v - range.lowerBound) / (range.upperBound - range.lowerBound)))
                cur.append(CGPoint(x: x, y: y))
            } else if !cur.isEmpty { runs.append(cur); cur = [] }
        }
        if !cur.isEmpty { runs.append(cur) }
        return runs
    }
    private func line(_ pts: [CGPoint]) -> Path {
        var p = Path(); p.move(to: pts[0])
        for i in 1..<pts.count {
            let a = pts[i - 1], b = pts[i], mid = (a.x + b.x) / 2
            p.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y))
        }
        return p
    }
    private func area(_ pts: [CGPoint], height: CGFloat) -> Path {
        var p = line(pts)
        p.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: height)); p.addLine(to: CGPoint(x: pts[0].x, y: height)); p.closeSubpath()
        return p
    }
}

/// Bars as soft pills, the chosen one lit.
public struct PRBars: View {
    public struct Bar: Identifiable, Sendable {
        public let id: Int
        public let value: Double
        public let label: String
        public var lit: Bool
        public init(id: Int, value: Double, label: String, lit: Bool = false) { self.id = id; self.value = value; self.label = label; self.lit = lit }
    }
    let bars: [Bar]
    var hue: Color
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.prOnPorcelain) private var porcelain
    public init(_ bars: [Bar], hue: Color = .white) { self.bars = bars; self.hue = hue }
    public var body: some View {
        let top = max(bars.map(\.value).max() ?? 1, 0.0001)
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(bars) { bar in
                VStack(spacing: 6) {
                    GeometryReader { geo in
                        VStack { Spacer(minLength: 0)
                            Capsule().fill(bar.lit ? hue : (porcelain ? PR.onPorcelain.opacity(0.18) : .white.opacity(0.28)))
                                .frame(height: max(6, geo.size.height * CGFloat(bar.value / top) * (grown ? 1 : 0.05)))
                        }
                    }
                    Text(bar.label).font(.prCaption).prInk(bar.lit ? 1 : 3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear { withAnimation(reduce ? nil : PRMotion.settle.delay(0.08)) { grown = true } }
        .accessibilityHidden(true)
    }
}
