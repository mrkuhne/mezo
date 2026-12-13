import SwiftUI

// Horizont data visualisation: one ring, one segmented donut, one bar, one curve, one orbit. Every chart draws in
// once (reveal) and moves to a new value with the number roll; Reduce Motion shows the end state at once. A missing
// value is never drawn as zero: it is a dashed track and „–”.

/// A ring gauge: gradient arc on a track, the number and a caps label in the middle ("82% HIGH").
public struct HZRing: View {
    let value: Double?
    let center: String
    let caption: String?
    let colors: [Color]
    let lineWidth: CGFloat
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(value: Double?, center: String, caption: String? = nil, colors: [Color] = HZ.arcColors,
                lineWidth: CGFloat = 10) {
        self.value = value; self.center = center; self.caption = caption; self.colors = colors; self.lineWidth = lineWidth
    }

    public var body: some View {
        ZStack {
            Circle().stroke(HZ.track, style: StrokeStyle(lineWidth: lineWidth, dash: value == nil ? [3, 6] : []))
            if value != nil {
                Circle().trim(from: 0, to: max(0.001, min(1, shown)))
                    .stroke(AngularGradient(colors: colors + [colors.last ?? .white], center: .center,
                                            startAngle: .degrees(0), endAngle: .degrees(360 * max(shown, 0.05))),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: (colors.last ?? .white).opacity(0.45), radius: 6)
            }
            VStack(spacing: 0) {
                Text(center).font(HZFont.numberM).foregroundStyle(HZ.ink)
                    .contentTransition(.numericText()).minimumScaleFactor(0.6).lineLimit(1)
                if let caption { HZLabel(caption).minimumScaleFactor(0.7) }
            }
            .padding(lineWidth + 4)
        }
        .onAppear { animate(to: value ?? 0, first: true) }
        .onChange(of: value) { _, v in animate(to: v ?? 0, first: false) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([caption, center].compactMap { $0 }.joined(separator: " "))
    }

    private func animate(to v: Double, first: Bool) {
        if reduceMotion { shown = v; return }
        withAnimation(first ? HZMotion.reveal.delay(0.1) : HZMotion.number) { shown = v }
    }
}

/// One slice of a segmented donut.
public struct HZSlice: Identifiable, Sendable {
    public let id: String
    public let value: Double
    public let color: Color
    public init(id: String, value: Double, color: Color) { self.id = id; self.value = value; self.color = color }
}

/// The segmented donut ("76% COMPLETE"): slices with gaps between them, the centre is the caller's.
public struct HZDonut<Center: View>: View {
    let slices: [HZSlice]
    let lineWidth: CGFloat
    let center: Center
    @State private var drawn: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(slices: [HZSlice], lineWidth: CGFloat = 12, @ViewBuilder center: () -> Center) {
        self.slices = slices; self.lineWidth = lineWidth; self.center = center()
    }

    public var body: some View {
        let total = max(slices.map(\.value).reduce(0, +), 0.0001)
        let gap = slices.count > 1 ? 0.012 : 0
        ZStack {
            Circle().stroke(HZ.track, lineWidth: lineWidth)
            ForEach(Array(slices.enumerated()), id: \.element.id) { i, s in
                let start = slices.prefix(i).map(\.value).reduce(0, +) / total
                let end = start + s.value / total
                Circle().trim(from: min(start + gap, end) * drawn, to: max(end - gap, start) * drawn)
                    .stroke(s.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            center
        }
        .onAppear {
            if reduceMotion { drawn = 1 } else { withAnimation(HZMotion.reveal.delay(0.1)) { drawn = 1 } }
        }
    }
}

/// A gradient progress bar (the "FOCUS SESSION" and "62%" bars). nil = an empty dashed track.
public struct HZBar: View {
    let fraction: Double?
    let colors: [Color]
    let height: CGFloat
    public init(_ fraction: Double?, colors: [Color] = HZ.arcColors, height: CGFloat = 6) {
        self.fraction = fraction; self.colors = colors; self.height = height
    }
    public var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(HZ.track)
                if let f = fraction {
                    Capsule().fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(height, g.size.width * min(1, max(0, f))))
                        .shadow(color: (colors.last ?? .clear).opacity(0.4), radius: 4)
                        .animation(HZMotion.number, value: f)
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// One column of `HZColumns`.
public struct HZColumn: Identifiable, Sendable {
    public let id: String
    public let value: Double?
    public let label: String
    public let selected: Bool
    public let accessibility: String
    public init(id: String, value: Double?, label: String, selected: Bool = false, accessibility: String) {
        self.id = id; self.value = value; self.label = label; self.selected = selected; self.accessibility = accessibility
    }
}

/// Gradient columns ("FOCUS STREAK"): rounded bars rising violet → amber, the selected day's label in a lit disc.
public struct HZColumns: View {
    let columns: [HZColumn]
    let maxValue: Double?
    let height: CGFloat
    let onPick: ((String) -> Void)?
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ columns: [HZColumn], max maxValue: Double? = nil, height: CGFloat = 96, onPick: ((String) -> Void)? = nil) {
        self.columns = columns; self.maxValue = maxValue; self.height = height; self.onPick = onPick
    }

    public var body: some View {
        let top = maxValue ?? max(columns.compactMap(\.value).max() ?? 1, 0.0001)
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(columns.enumerated()), id: \.element.id) { i, c in
                VStack(spacing: 6) {
                    ZStack(alignment: .bottom) {
                        Capsule().fill(HZ.track).frame(width: 10, height: height)
                        if let v = c.value, v > 0 {
                            Capsule().fill(LinearGradient(colors: [HZ.violet, HZ.rose, HZ.amber], startPoint: .bottom, endPoint: .top))
                                .frame(width: 10, height: grown ? max(10, height * min(1, v / top)) : 10)
                                .opacity(c.selected ? 1 : 0.85)
                                .shadow(color: HZ.amber.opacity(c.selected ? 0.5 : 0), radius: 6)
                                .animation(reduceMotion ? nil : HZMotion.reveal.delay(HZMotion.stagger(i)), value: grown)
                        }
                    }
                    Text(c.label).font(HZFont.label).foregroundStyle(c.selected ? Color.white : HZ.ink3)
                        .frame(width: 22, height: 22)
                        .background { if c.selected { Circle().fill(HZ.arc(.topLeading, .bottomTrailing)) } }
                }
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
                .onTapGesture { onPick?(c.id) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(c.accessibility)
                .accessibilityAddTraits(onPick == nil ? [] : .isButton)
            }
        }
        .onAppear { grown = true }
    }
}

/// A smooth curve with a glowing gradient stroke, a soft fill under it and a dot on the last (or chosen) point
/// ("ENERGY LEVEL", "WEEKLY ANALYTICS"). nil points break the line.
public struct HZCurve: View {
    let points: [Double?]
    let range: ClosedRange<Double>?
    let marker: Int?
    let colors: [Color]
    let showDots: Bool
    @State private var drawn: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ points: [Double?], range: ClosedRange<Double>? = nil, marker: Int? = nil,
                colors: [Color] = [HZ.violet, HZ.rose, HZ.amber], showDots: Bool = false) {
        self.points = points; self.range = range; self.marker = marker; self.colors = colors; self.showDots = showDots
    }

    public var body: some View {
        GeometryReader { g in
            let pts = layout(in: g.size)
            ZStack {
                ForEach(segments(pts).indices, id: \.self) { i in
                    let seg = segments(pts)[i]
                    Self.smooth(seg).appending(close: seg, height: g.size.height)
                        .fill(LinearGradient(colors: [colors.first!.opacity(0.28), .clear], startPoint: .top, endPoint: .bottom))
                        .opacity(Double(drawn))
                    Self.smooth(seg).trim(from: 0, to: drawn)
                        .stroke(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        .shadow(color: colors.first!.opacity(0.6), radius: 6)
                }
                if showDots {
                    ForEach(pts.indices, id: \.self) { i in
                        if let p = pts[i] { Circle().fill(HZ.panel).frame(width: 7, height: 7)
                            .overlay(Circle().stroke(colors[min(1, colors.count - 1)], lineWidth: 2)).position(p).opacity(Double(drawn)) }
                    }
                }
                if let m = marker ?? pts.lastIndex(where: { $0 != nil }), m < pts.count, let p = pts[m] {
                    Circle().fill(.white).frame(width: 10, height: 10)
                        .overlay(Circle().stroke(colors.last!, lineWidth: 3))
                        .shadow(color: colors.last!.opacity(0.8), radius: 6)
                        .position(p).opacity(Double(drawn))
                }
            }
        }
        .onAppear { if reduceMotion { drawn = 1 } else { withAnimation(.easeOut(duration: 0.8).delay(0.1)) { drawn = 1 } } }
        .accessibilityHidden(true)
    }

    private func layout(in size: CGSize) -> [CGPoint?] {
        let vals = points.compactMap { $0 }
        guard !vals.isEmpty else { return points.map { _ in nil } }
        let r = range ?? ((vals.min() ?? 0)...(max((vals.max() ?? 1), (vals.min() ?? 0) + 0.0001)))
        let span = max(r.upperBound - r.lowerBound, 0.0001)
        let n = max(points.count - 1, 1)
        return points.enumerated().map { i, v in
            guard let v else { return nil }
            let x = size.width * CGFloat(i) / CGFloat(n)
            let y = size.height * 0.92 - (size.height * 0.84) * CGFloat((min(max(v, r.lowerBound), r.upperBound) - r.lowerBound) / span)
            return CGPoint(x: x, y: y)
        }
    }

    private func segments(_ pts: [CGPoint?]) -> [[CGPoint]] {
        var out: [[CGPoint]] = []; var cur: [CGPoint] = []
        for p in pts { if let p { cur.append(p) } else if !cur.isEmpty { out.append(cur); cur = [] } }
        if !cur.isEmpty { out.append(cur) }
        return out
    }

    static func smooth(_ pts: [CGPoint]) -> Path {
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: first)
        if pts.count == 1 { p.addLine(to: first); return p }
        for i in 1..<pts.count {
            let p0 = pts[max(i - 2, 0)], p1 = pts[i - 1], p2 = pts[i], p3 = pts[min(i + 1, pts.count - 1)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            p.addCurve(to: p2, control1: c1, control2: c2)
        }
        return p
    }
}

private extension Path {
    func appending(close pts: [CGPoint], height: CGFloat) -> Path {
        guard let first = pts.first, let last = pts.last else { return self }
        var p = self
        p.addLine(to: CGPoint(x: last.x, y: height))
        p.addLine(to: CGPoint(x: first.x, y: height))
        p.closeSubpath()
        return p
    }
}

/// The orbit diagram: the day's centre as a glowing sun, the things around it on tilted orbits. Used where Atlas
/// connects data (an observation's sources) — and, small, as the Atlas mark.
public struct HZOrbits: View {
    /// One body on an orbit: 0…1 position along it, its colour.
    public struct Planet: Identifiable, Sendable {
        public let id: String
        public let orbit: Int
        public let position: Double
        public let color: Color
        public init(id: String, orbit: Int, position: Double, color: Color) {
            self.id = id; self.orbit = orbit; self.position = position; self.color = color
        }
    }
    let bodies: [Planet]
    let rings: Int
    @State private var turn: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(bodies: [Planet], rings: Int = 3) { self.bodies = bodies; self.rings = rings }

    public var body: some View {
        GeometryReader { g in
            let c = CGPoint(x: g.size.width / 2, y: g.size.height / 2)
            let maxR = min(g.size.width, g.size.height * 2.4) / 2 - 6
            ZStack {
                ForEach(0..<rings, id: \.self) { i in
                    let r = maxR * CGFloat(i + 1) / CGFloat(rings)
                    Ellipse().stroke(Color.white.opacity(0.16), lineWidth: 1)
                        .frame(width: r * 2, height: r * 0.8)
                        .position(c)
                }
                Circle().fill(RadialGradient(colors: [HZ.amber, HZ.rose.opacity(0.6), .clear], center: .center,
                                             startRadius: 0, endRadius: 22))
                    .frame(width: 44, height: 44).position(c)
                Circle().fill(LinearGradient(colors: [Color(hex: 0xFFD9A0), HZ.amber], startPoint: .top, endPoint: .bottom))
                    .frame(width: 14, height: 14).position(c)
                ForEach(bodies) { b in
                    let r = maxR * CGFloat(min(b.orbit, rings - 1) + 1) / CGFloat(rings)
                    let a = (b.position + turn) * 2 * .pi
                    Circle().fill(b.color).frame(width: 8, height: 8)
                        .shadow(color: b.color.opacity(0.8), radius: 4)
                        .position(x: c.x + cos(a) * r, y: c.y + sin(a) * r * 0.4)
                }
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 90).repeatForever(autoreverses: false)) { turn = 1 }
        }
        .accessibilityHidden(true)
    }
}

/// A coloured dot with its label and value — the donut's legend row ("● Discipline 82%").
public struct HZLegendRow: View {
    let color: Color
    let label: String
    let value: String
    public init(color: Color, label: String, value: String) { self.color = color; self.label = label; self.value = value }
    public var body: some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label).font(HZFont.subhead).foregroundStyle(HZ.ink2).lineLimit(1)
            Spacer(minLength: 6)
            Text(value).font(HZFont.numberS).foregroundStyle(HZ.ink).contentTransition(.numericText())
        }
        .accessibilityElement(children: .combine)
    }
}
