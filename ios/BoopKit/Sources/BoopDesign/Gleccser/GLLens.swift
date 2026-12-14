import SwiftUI

// Gleccser data forms. The lens is the gauge: a thin ring whose arc fills, around a disc of frosted glass that
// holds the number. Trends are fine lines and small bars — never a second accent colour.

/// The lens: a value from 0 to 1 as an arc, and what it means in the middle. `value == nil` = no data: an empty
/// ring and whatever `text` says („–”), never a zero.
public struct GLLens: View {
    let value: Double?
    let text: String
    var unit: String?
    var caption: String?
    var tint: GLTint
    var size: CGFloat
    var line: CGFloat
    /// A target range on the same 0…1 scale: a fine arc just inside the ring.
    var band: ClosedRange<Double>?
    /// The value ran past the scale's end: the glint turns red.
    var over: Bool
    /// Which way is good: the arc runs from the tint toward green (a goal) or red (a limit).
    var aim: GLAim
    @State private var drawn: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.colorScheme) private var scheme

    public init(value: Double?, text: String, unit: String? = nil, caption: String? = nil, tint: GLTint = .ma,
                size: CGFloat = 120, line: CGFloat? = nil, band: ClosedRange<Double>? = nil, over: Bool = false,
                aim: GLAim = .none) {
        self.value = value; self.text = text; self.unit = unit; self.caption = caption; self.tint = tint
        self.size = size; self.line = line ?? max(5, size * 0.062); self.band = band ?? aim.range; self.over = over
        self.aim = aim
    }

    /// An open gauge: the arc spans `sweep` of the circle with the opening at the bottom.
    private let sweep = 0.8
    private var start: Double { 90 + 360 * (1 - sweep) / 2 }

    public var body: some View {
        let v = min(max(value ?? 0, 0), 1)
        ZStack {
            // the glass disc
            Circle().fill(GL.frostHigh)
                .overlay(Circle().fill(RadialGradient(colors: [Color.white.opacity(scheme == .dark ? 0.16 : 0.9), .clear],
                                                      center: .init(x: 0.3, y: 0.22), startRadius: 0, endRadius: size * 0.5)))
                .overlay(Circle().strokeBorder(LinearGradient(colors: [GL.rimTop, GL.rimLow], startPoint: .top, endPoint: .bottom),
                                               lineWidth: 1))
                .padding(line + size * 0.07)
                .shadow(color: GL.shadow, radius: size * 0.09, x: 0, y: size * 0.05)
            // the target range, a fine arc between the ring and the glass
            if let band {
                Circle().trim(from: min(max(band.lowerBound, 0), 1) * sweep, to: min(max(band.upperBound, 0), 1) * sweep)
                    .stroke(GL.ink.opacity(0.32), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                    .rotationEffect(.degrees(start))
                    .padding(line + size * 0.028)
            }
            // track and arc
            Circle().trim(from: 0, to: sweep).stroke(GL.track, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(start)).padding(line / 2)
            Circle().trim(from: 0, to: drawn * sweep)
                .stroke(AngularGradient(colors: [tint.soft, over ? GL.worse : aim.end(value ?? 0, tint: tint)], center: .center,
                                        startAngle: .degrees(0), endAngle: .degrees(360 * sweep * max(drawn, 0.02))),
                        style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(start))
                .padding(line / 2)
            // the glint at the arc's end
            if value != nil, drawn > 0.03 {
                Circle().fill(over ? GL.worse : .white).frame(width: line * (over ? 0.7 : 0.46), height: line * (over ? 0.7 : 0.46))
                    .offset(y: -(size / 2 - line / 2))
                    .rotationEffect(.degrees(start + 90 + 360 * sweep * drawn))
                    .opacity(0.9)
            }
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(text).font(GLType.display(size * 0.30, .medium, relativeTo: .title))
                        .monospacedDigit().contentTransition(.numericText())
                        .foregroundStyle(value == nil ? GL.ink3 : GL.ink)
                    if let unit { Text(unit).font(GLType.text(size * 0.11, .bold, relativeTo: .caption)).foregroundStyle(GL.ink3) }
                }
                .lineLimit(1).minimumScaleFactor(0.5)
                if let caption {
                    Text(caption).font(GLType.text(max(10, size * 0.095), .bold, relativeTo: .caption2)).foregroundStyle(GL.ink3)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .padding(.horizontal, line + size * 0.12)
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(GLMotion.pick(.spring(response: 0.9, dampingFraction: 0.86), reduce: reduce).delay(0.12)) { drawn = v } }
        .onChange(of: v) { _, new in withAnimation(GLMotion.pick(GLMotion.component, reduce: reduce)) { drawn = new } }
        .accessibilityHidden(true)
    }
}

/// A fine trend line with a soft fall of light under it and a bead on the last value. Gaps (nil) break the line.
public struct GLSparkline: View {
    let values: [Double?]
    var tint: GLTint
    var area: Bool
    public init(_ values: [Double?], tint: GLTint = .ma, area: Bool = true) {
        self.values = values; self.tint = tint; self.area = area
    }
    public var body: some View {
        GeometryReader { geo in
            let pts = points(in: geo.size)
            ZStack {
                if area, pts.count > 1 {
                    areaPath(pts, height: geo.size.height)
                        .fill(LinearGradient(colors: [tint.strong.opacity(0.22), tint.strong.opacity(0)], startPoint: .top, endPoint: .bottom))
                }
                linePath(pts).stroke(LinearGradient(colors: [tint.soft, tint.strong], startPoint: .leading, endPoint: .trailing),
                                     style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                if let last = pts.last {
                    Circle().fill(tint.strong).frame(width: 8, height: 8)
                        .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.5))
                        .position(last)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func points(in size: CGSize) -> [CGPoint] {
        let known = values.compactMap { $0 }
        guard let lo = known.min(), let hi = known.max(), values.count > 1 else {
            return known.isEmpty ? [] : [CGPoint(x: size.width, y: size.height / 2)]
        }
        let span = max(hi - lo, 0.0001)
        return values.enumerated().compactMap { i, v in
            guard let v else { return nil }
            let x = size.width * CGFloat(i) / CGFloat(values.count - 1)
            let y = 5 + (size.height - 10) * (1 - CGFloat((v - lo) / span))
            return CGPoint(x: x, y: y)
        }
    }
    private func linePath(_ pts: [CGPoint]) -> Path {
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: first)
        for (a, b) in zip(pts, pts.dropFirst()) {
            let mid = (a.x + b.x) / 2
            p.addCurve(to: b, control1: CGPoint(x: mid, y: a.y), control2: CGPoint(x: mid, y: b.y))
        }
        return p
    }
    private func areaPath(_ pts: [CGPoint], height: CGFloat) -> Path {
        var p = linePath(pts)
        guard let first = pts.first, let last = pts.last else { return p }
        p.addLine(to: CGPoint(x: last.x, y: height)); p.addLine(to: CGPoint(x: first.x, y: height)); p.closeSubpath()
        return p
    }
}

/// Small bars (a week, fourteen nights): the picked one is filled, the rest are frost-blue. nil = a stub.
public struct GLBars: View {
    let values: [Double?]
    var picked: Int?
    var tint: GLTint
    var spacing: CGFloat
    public init(_ values: [Double?], picked: Int? = nil, tint: GLTint = .ma, spacing: CGFloat = 5) {
        self.values = values; self.picked = picked; self.tint = tint; self.spacing = spacing
    }
    public var body: some View {
        let hi = max(values.compactMap { $0 }.max() ?? 1, 0.0001)
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: spacing) {
                ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                    let h = v.map { max(4, geo.size.height * CGFloat($0 / hi)) } ?? 4
                    Capsule()
                        .fill(v == nil ? AnyShapeStyle(GL.track)
                              : (picked == nil || picked == i)
                                ? AnyShapeStyle(LinearGradient(colors: [tint.strong, tint.soft], startPoint: .top, endPoint: .bottom))
                                : AnyShapeStyle(tint.strong.opacity(0.28)))
                        .frame(maxWidth: .infinity).frame(height: h)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// A straight level: how far along a range a value is (a budget, a goal).
public struct GLLevel: View {
    let value: Double?
    var tint: GLTint
    var height: CGFloat
    var over: Bool
    var aim: GLAim
    public init(_ value: Double?, tint: GLTint = .ma, height: CGFloat = 8, over: Bool = false, aim: GLAim = .none) {
        self.value = value; self.tint = tint; self.height = height; self.over = over; self.aim = aim
    }
    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(GL.track)
                // the good range, faint on the track
                if let r = aim.range {
                    Capsule().fill(GL.ink.opacity(0.14))
                        .frame(width: geo.size.width * CGFloat(min(r.upperBound, 1) - max(r.lowerBound, 0)))
                        .offset(x: geo.size.width * CGFloat(max(r.lowerBound, 0)))
                }
                Capsule()
                    .fill(over ? AnyShapeStyle(GL.worse)
                          : AnyShapeStyle(LinearGradient(colors: [tint.soft, aim.end(value ?? 0, tint: tint)],
                                                         startPoint: .leading, endPoint: .trailing)))
                    .frame(width: max(height, geo.size.width * CGFloat(min(max(value ?? 0, 0), 1))))
                    .opacity(value == nil ? 0 : 1)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A label, a number and its unit stacked — the plain way to show one value.
public struct GLStat: View {
    let label: String
    let value: String
    var unit: String?
    var note: String?
    var big: Bool
    public init(_ label: String, value: String, unit: String? = nil, note: String? = nil, big: Bool = false) {
        self.label = label; self.value = value; self.unit = unit; self.note = note; self.big = big
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).glLabel()
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(big ? GLType.numberL : GLType.numberM).monospacedDigit()
                    .contentTransition(.numericText()).foregroundStyle(GL.ink)
                if let unit { Text(unit).font(GLType.caption).foregroundStyle(GL.ink3) }
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            if let note { Text(note).font(GLType.caption).foregroundStyle(GL.ink3).lineLimit(2) }
        }
        .accessibilityElement(children: .combine)
    }
}
