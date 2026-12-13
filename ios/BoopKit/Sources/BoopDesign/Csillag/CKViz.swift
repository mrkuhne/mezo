import SwiftUI

// The data-visualisation family. One grammar: a thin quiet track, the value as light, a star where the value stands.

// MARK: - orbit

/// An arc of a circle from 12 o'clock, clockwise. `to` animates.
public struct CKArc: Shape {
    var from: Double
    var to: Double
    public init(from: Double = 0, to: Double) { self.from = from; self.to = to }
    public var animatableData: AnimatablePair<Double, Double> {
        get { .init(from, to) }
        set { from = newValue.first; to = newValue.second }
    }
    public func path(in rect: CGRect) -> Path {
        var p = Path()
        guard to > from else { return p }
        p.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: min(rect.width, rect.height) / 2,
                 startAngle: .degrees(-90 + 360 * from), endAngle: .degrees(-90 + 360 * to), clockwise: false)
        return p
    }
}

/// The dot at an arc's end: it rides the orbit while the value animates.
public struct CKArcEnd: Shape {
    var at: Double
    var radius: CGFloat
    public init(at: Double, radius: CGFloat) { self.at = at; self.radius = radius }
    public var animatableData: Double {
        get { at }
        set { at = newValue }
    }
    public func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2, a = (-90 + 360 * at) * .pi / 180
        let c = CGPoint(x: rect.midX + cos(a) * r, y: rect.midY + sin(a) * r)
        return Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2))
    }
}

/// **The orbit** — the kit's dial. A hairline track, an optional target band, the value as a lit arc, and a star at
/// its end. `value` nil draws the empty orbit (no data is never zero).
public struct CKOrbit<Center: View>: View {
    let value: Double?
    let band: ClosedRange<Double>?
    let hue: Color
    let line: CGFloat
    let center: Center
    @State private var shown: Double = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(value: Double?, band: ClosedRange<Double>? = nil, hue: Color, line: CGFloat = 4,
                @ViewBuilder center: () -> Center) {
        self.value = value; self.band = band; self.hue = hue; self.line = line; self.center = center()
    }

    public var body: some View {
        ZStack {
            Circle().stroke(CK.track, lineWidth: 1.5)
            if let band {
                CKArc(from: band.lowerBound, to: band.upperBound)
                    .stroke(hue.opacity(0.24), style: StrokeStyle(lineWidth: line + 6, lineCap: .butt))
            }
            if value != nil {
                CKArc(to: shown)
                    .stroke(AngularGradient(colors: [hue.opacity(0.35), hue], center: .center,
                                            startAngle: .degrees(-90), endAngle: .degrees(270)),
                            style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .shadow(color: hue.opacity(scheme == .dark ? 0.55 : 0), radius: line * 1.6)
                CKArcEnd(at: shown, radius: line * 0.95)
                    .fill(scheme == .dark ? Color.white : hue)
                    .shadow(color: hue.opacity(scheme == .dark ? 0.9 : 0.35), radius: line * 1.4)
                    .overlay { if scheme != .dark { CKArcEnd(at: shown, radius: line * 0.95).stroke(Color.white, lineWidth: 1.5) } }
            }
            center
        }
        .padding(line / 2 + 3)
        .onAppear { settle(animated: true) }
        .onChange(of: value) { settle(animated: true) }
    }

    private func settle(animated: Bool) {
        let target = min(max(value ?? 0, 0), 1)
        withAnimation(CK.motion(CK.draw, reduce: reduce)) { shown = target }
    }
}

public extension CKOrbit where Center == EmptyView {
    init(value: Double?, band: ClosedRange<Double>? = nil, hue: Color, line: CGFloat = 4) {
        self.init(value: value, band: band, hue: hue, line: line) { EmptyView() }
    }
}

// MARK: - spark line

/// A series as a line with a star on its latest point. Missing days are gaps bridged by dots, the usual range is a
/// faint strip behind. Never fills a gap with zero.
public struct CKSpark: View {
    let values: [Double?]
    let band: ClosedRange<Double>?
    let hue: Color
    let fill: Bool
    @State private var drawn: CGFloat = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(values: [Double?], band: ClosedRange<Double>? = nil, hue: Color, fill: Bool = true) {
        self.values = values; self.band = band; self.hue = hue; self.fill = fill
    }

    public var body: some View {
        GeometryReader { geo in
            let g = Geometry(values: values, band: band, size: geo.size)
            ZStack {
                if let strip = g.bandRect {
                    RoundedRectangle(cornerRadius: 3).fill(hue.opacity(0.10))
                        .frame(width: strip.width, height: max(strip.height, 2))
                        .position(x: strip.midX, y: strip.midY)
                }
                if fill, let area = g.area {
                    area.fill(LinearGradient(colors: [hue.opacity(scheme == .dark ? 0.22 : 0.14), hue.opacity(0)],
                                             startPoint: .top, endPoint: .bottom))
                        .opacity(Double(drawn))
                }
                g.bridges.stroke(hue.opacity(0.45), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [1, 4]))
                g.line.trim(from: 0, to: drawn)
                    .stroke(hue, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .shadow(color: hue.opacity(scheme == .dark ? 0.5 : 0), radius: 4)
                if let last = g.last {
                    Circle().fill(scheme == .dark ? Color.white : hue).frame(width: 6, height: 6)
                        .shadow(color: hue.opacity(0.9), radius: 5)
                        .position(last).opacity(Double(drawn))
                }
            }
        }
        .onAppear { withAnimation(CK.motion(.easeOut(duration: 0.8), reduce: reduce)) { drawn = 1 } }
        .accessibilityHidden(true)
    }

    private struct Geometry {
        var line = Path()
        var bridges = Path()
        var area: Path?
        var last: CGPoint?
        var bandRect: CGRect?

        init(values: [Double?], band: ClosedRange<Double>?, size: CGSize) {
            let real = values.compactMap { $0 }
            guard !real.isEmpty, size.width > 0, size.height > 0 else { return }
            var lo = real.min()!, hi = real.max()!
            if let band { lo = min(lo, band.lowerBound); hi = max(hi, band.upperBound) }
            if hi - lo < 0.0001 { hi += 1; lo -= 1 }
            let pad: CGFloat = 5, h = size.height - pad * 2
            let step = values.count > 1 ? size.width / CGFloat(values.count - 1) : 0
            func y(_ v: Double) -> CGFloat { pad + h * (1 - CGFloat((v - lo) / (hi - lo))) }
            if let band {
                bandRect = CGRect(x: 0, y: y(band.upperBound), width: size.width, height: y(band.lowerBound) - y(band.upperBound))
            }
            var runs: [[CGPoint]] = [], run: [CGPoint] = []
            for (i, v) in values.enumerated() {
                if let v { run.append(CGPoint(x: values.count > 1 ? CGFloat(i) * step : size.width / 2, y: y(v))) }
                else if !run.isEmpty { runs.append(run); run = [] }
            }
            if !run.isEmpty { runs.append(run) }
            for (k, r) in runs.enumerated() {
                line.move(to: r[0]); r.dropFirst().forEach { line.addLine(to: $0) }
                if r.count == 1 { line.addEllipse(in: CGRect(x: r[0].x - 0.9, y: r[0].y - 0.9, width: 1.8, height: 1.8)) }
                if k > 0, let prev = runs[k - 1].last { bridges.move(to: prev); bridges.addLine(to: r[0]) }
            }
            last = runs.last?.last
            if runs.count == 1, let r = runs.first, r.count > 1 {
                var a = Path()
                a.move(to: CGPoint(x: r[0].x, y: size.height)); r.forEach { a.addLine(to: $0) }
                a.addLine(to: CGPoint(x: r[r.count - 1].x, y: size.height)); a.closeSubpath()
                area = a
            }
        }
    }
}

// MARK: - bars, ticks, meter

/// A short run of values as thin capsules (a week, fourteen nights). One of them may be lit.
public struct CKBars: View {
    let values: [Double?]
    let lit: Int?
    let hue: Color
    let band: ClosedRange<Double>?
    public init(values: [Double?], lit: Int? = nil, hue: Color, band: ClosedRange<Double>? = nil) {
        self.values = values; self.lit = lit; self.hue = hue; self.band = band
    }
    public var body: some View {
        GeometryReader { geo in
            let top = max(values.compactMap { $0 }.max() ?? 1, band?.upperBound ?? 0, 0.0001)
            ZStack(alignment: .bottom) {
                if let band {
                    let y0 = geo.size.height * CGFloat(band.lowerBound / top), y1 = geo.size.height * CGFloat(band.upperBound / top)
                    Rectangle().fill(hue.opacity(0.10)).frame(height: max(y1 - y0, 1)).offset(y: -y0)
                }
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                        Group {
                            if let v {
                                Capsule().fill(i == lit ? AnyShapeStyle(hue) : AnyShapeStyle(hue.opacity(0.38)))
                                    .frame(width: 5, height: max(geo.size.height * CGFloat(v / top), 5))
                                    .shadow(color: i == lit ? hue.opacity(0.7) : .clear, radius: 4)
                            } else {
                                Circle().fill(CK.track).frame(width: 4, height: 4)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .bottom)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A count out of a few as ticks (10 pills of load, 4 check-ins, goals met).
public struct CKTicks: View {
    let count: Int
    let filled: Int
    let hue: Color
    public init(count: Int, filled: Int, hue: Color) { self.count = count; self.filled = filled; self.hue = hue }
    public var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<max(count, 0), id: \.self) { i in
                Capsule().fill(i < filled ? AnyShapeStyle(hue) : AnyShapeStyle(CK.track)).frame(height: 4)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A value against its goal on one line: the track, the light, a tick at the goal when the value may pass it.
public struct CKMeter: View {
    let value: Double
    let hue: Color
    let height: CGFloat
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    /// `value` is the share of the goal (1 = reached; above 1 is drawn full and tinted by the caller).
    public init(value: Double, hue: Color, height: CGFloat = 4) { self.value = value; self.hue = hue; self.height = height }
    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(CK.track)
                Capsule().fill(LinearGradient(colors: [hue.opacity(0.45), hue], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(geo.size.width * CGFloat(shown), shown > 0 ? height : 0))
            }
        }
        .frame(height: height)
        .onAppear { settle() }
        .onChange(of: value) { settle() }
        .accessibilityHidden(true)
    }
    private func settle() { withAnimation(CK.motion(CK.draw, reduce: reduce)) { shown = min(max(value, 0), 1) } }
}

// MARK: - path

/// One station on a `CKPathLine`.
public struct CKNode: View {
    public enum State: Sendable, Equatable { case done, now, planned, missed, none }
    let state: State
    let hue: Color
    let size: CGFloat
    @Environment(\.colorScheme) private var scheme
    public init(_ state: State, hue: Color, size: CGFloat = 12) { self.state = state; self.hue = hue; self.size = size }
    public var body: some View {
        ZStack {
            switch state {
            case .done:
                Circle().fill(hue).shadow(color: hue.opacity(scheme == .dark ? 0.8 : 0.3), radius: 5)
            case .now:
                Circle().fill(CK.ground0)
                Circle().strokeBorder(CK.light, lineWidth: 2)
                Circle().fill(CK.cyan).padding(size * 0.3)
            case .planned:
                Circle().fill(CK.ground0)
                Circle().strokeBorder(hue.opacity(0.8), lineWidth: 1.4)
            case .missed:
                Circle().fill(CK.ground0)
                Circle().strokeBorder(CK.ink3, style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
            case .none:
                Circle().fill(CK.track).padding(size * 0.3)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
