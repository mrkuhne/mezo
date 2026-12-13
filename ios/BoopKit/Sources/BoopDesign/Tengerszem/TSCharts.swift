import SwiftUI

// Data as landscape. A series is a ridge line with fog under it; a usual range is a band of mist; a score is a
// tarn seen from above whose pool grows with the value. Hand-drawn (no Charts), like the rest of the app.

/// A ridge chart: a smooth line over a fading fill. Missing values break the line. Tap a point or long-press and
/// drag to read a value; the callout says what `valueText` returns.
public struct TSRidge: View {
    private let values: [Double?]
    private let tint: Color
    private let band: ClosedRange<Double>?
    private let range: ClosedRange<Double>?
    private let highlight: Int?
    private let labels: [String]
    private let valueText: ((Int) -> String)?
    private let behind: [Double?]?
    private let height: CGFloat

    @State private var drawn = false
    @State private var picked: Int?
    @Environment(\.accessibilityReduceMotion) private var still

    public init(_ values: [Double?], tint: Color = TS.sage, band: ClosedRange<Double>? = nil,
                range: ClosedRange<Double>? = nil, highlight: Int? = nil, labels: [String] = [],
                behind: [Double?]? = nil, height: CGFloat = 120, valueText: ((Int) -> String)? = nil) {
        self.values = values; self.tint = tint; self.band = band; self.range = range; self.highlight = highlight
        self.labels = labels; self.behind = behind; self.height = height; self.valueText = valueText
    }

    public var body: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let size = geo.size
                let scale = TSRidgeScale(values: values + (behind ?? []), band: band, range: range, size: size)
                ZStack(alignment: .topLeading) {
                    if let band {
                        // the usual range: a band of mist
                        let top = scale.y(band.upperBound), bottom = scale.y(band.lowerBound)
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(tint.opacity(0.10))
                            .frame(height: max(bottom - top, 2)).offset(y: top)
                    }
                    if let behind {
                        TSRidgeLine(values: behind, scale: scale, closed: false)
                            .stroke(TS.ink3.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 5]))
                    }
                    TSRidgeLine(values: values, scale: scale, closed: true)
                        .fill(LinearGradient(colors: [tint.opacity(0.34), tint.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .opacity(drawn ? 1 : 0)
                    TSRidgeLine(values: values, scale: scale, closed: false)
                        .trim(from: 0, to: drawn ? 1 : 0)
                        .stroke(tint, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    if let i = picked ?? highlight, values.indices.contains(i), let v = values[i] {
                        let p = CGPoint(x: scale.x(i, of: values.count), y: scale.y(v))
                        Circle().fill(TS.shore).frame(width: 12, height: 12)
                            .overlay { Circle().strokeBorder(tint, lineWidth: 2.5) }
                            .position(p)
                            .opacity(drawn ? 1 : 0)
                        if picked != nil, let valueText {
                            Text(valueText(i)).font(.caption.weight(.semibold)).foregroundStyle(TS.ink)
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background { Capsule().fill(TS.shore).shadow(color: .black.opacity(0.12), radius: 6, y: 2) }
                                .fixedSize()
                                .position(x: min(max(p.x, 40), size.width - 40), y: max(p.y - 22, 12))
                                .transition(.opacity)
                        }
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { location in pick(at: location.x, width: size.width) }
                .gesture(
                    LongPressGesture(minimumDuration: 0.16)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .onChanged { v in
                            if case .second(true, let drag?) = v { pick(at: drag.location.x, width: size.width) }
                        }
                        .onEnded { _ in withAnimation(TSMotion.micro) { picked = nil } }
                )
            }
            .frame(height: height)
            if !labels.isEmpty {
                HStack(spacing: 0) {
                    ForEach(Array(labels.enumerated()), id: \.offset) { i, l in
                        Text(l).font(.caption2).foregroundStyle((picked ?? highlight) == i ? TS.ink : TS.ink3)
                            .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .sensoryFeedback(.selection, trigger: picked)
        .onAppear {
            if still { drawn = true } else { withAnimation(TSMotion.draw) { drawn = true } }
        }
        // VoiceOver: one element that speaks the newest value (or the picked one) and steps through the points with
        // a swipe up/down. A page names the series with its own `.accessibilityLabel` on the ridge.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Grafikon")
        .accessibilityValue(spoken)
        .accessibilityAdjustableAction { step($0) }
    }

    private var lastIndex: Int? { values.lastIndex { $0 != nil } }

    private var spoken: String {
        guard let valueText, let i = picked ?? lastIndex else { return "" }
        return valueText(i)
    }

    private func step(_ direction: AccessibilityAdjustmentDirection) {
        let points = values.indices.filter { values[$0] != nil }
        guard let current = picked ?? lastIndex, let at = points.firstIndex(of: current) else { return }
        switch direction {
        case .increment: picked = points[min(at + 1, points.count - 1)]
        case .decrement: picked = points[max(at - 1, 0)]
        @unknown default: break
        }
    }

    private func pick(at x: CGFloat, width: CGFloat) {
        guard valueText != nil, values.count > 1 else { return }
        let i = Int((x / max(width, 1) * CGFloat(values.count - 1)).rounded())
        let c = min(max(i, 0), values.count - 1)
        guard values[c] != nil else { return }
        if picked != c { withAnimation(TSMotion.micro) { picked = c } }
    }
}

struct TSRidgeScale {
    let lo: Double, hi: Double
    let size: CGSize
    init(values: [Double?], band: ClosedRange<Double>?, range: ClosedRange<Double>?, size: CGSize) {
        self.size = size
        if let range { lo = range.lowerBound; hi = range.upperBound; return }
        var all = values.compactMap { $0 }
        if let band { all += [band.lowerBound, band.upperBound] }
        let mn = all.min() ?? 0, mx = all.max() ?? 1
        let pad = max((mx - mn) * 0.18, 0.0001)
        lo = mn - pad; hi = mx + pad
    }
    func x(_ i: Int, of n: Int) -> CGFloat { n <= 1 ? size.width / 2 : size.width * CGFloat(i) / CGFloat(n - 1) }
    func y(_ v: Double) -> CGFloat {
        let t = (v - lo) / max(hi - lo, 0.0001)
        return size.height * (1 - CGFloat(min(max(t, 0), 1))) * 0.92 + size.height * 0.04
    }
}

/// The smoothed line (Catmull–Rom through the points), optionally closed down to the baseline for the fill.
struct TSRidgeLine: Shape {
    let values: [Double?]
    let scale: TSRidgeScale
    let closed: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var run: [CGPoint] = []
        func flush() {
            guard !run.isEmpty else { return }
            if run.count == 1 {
                if !closed { path.addEllipse(in: CGRect(x: run[0].x - 1.5, y: run[0].y - 1.5, width: 3, height: 3)) }
            } else {
                path.move(to: run[0])
                for i in 0..<(run.count - 1) {
                    let p0 = run[max(i - 1, 0)], p1 = run[i], p2 = run[i + 1], p3 = run[min(i + 2, run.count - 1)]
                    let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
                    let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
                    path.addCurve(to: p2, control1: c1, control2: c2)
                }
                if closed {
                    path.addLine(to: CGPoint(x: run[run.count - 1].x, y: rect.maxY))
                    path.addLine(to: CGPoint(x: run[0].x, y: rect.maxY))
                    path.closeSubpath()
                }
            }
            run = []
        }
        for (i, v) in values.enumerated() {
            if let v { run.append(CGPoint(x: scale.x(i, of: values.count), y: scale.y(v))) } else { flush() }
        }
        flush()
        return path
    }
}

/// Thin rounded bars, one per day: the calm bar chart. `band` draws the usual range as mist behind them.
public struct TSBars: View {
    private let values: [Double?]
    private let tint: Color
    private let highlight: Int?
    private let band: ClosedRange<Double>?
    private let range: ClosedRange<Double>?
    private let height: CGFloat
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var still

    public init(_ values: [Double?], tint: Color = TS.sage, highlight: Int? = nil, band: ClosedRange<Double>? = nil,
                range: ClosedRange<Double>? = nil, height: CGFloat = 96) {
        self.values = values; self.tint = tint; self.highlight = highlight; self.band = band; self.range = range
        self.height = height
    }

    public var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack(alignment: .bottomLeading) {
                if let band {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(tint.opacity(0.10))
                        .frame(height: max(y(band.upperBound, h) - y(band.lowerBound, h), 2))
                        .offset(y: -y(band.lowerBound, h))
                }
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                        Capsule()
                            .fill(v == nil ? TS.track : (highlight == nil || highlight == i ? tint : tint.opacity(0.42)))
                            .frame(width: min(10, geo.size.width / CGFloat(max(values.count, 1)) * 0.5),
                                   height: v.map { max(y($0, h), 6) * (grown ? 1 : 0.05) } ?? 6)
                            .frame(maxWidth: .infinity)
                            .animation(still ? nil : TSMotion.component.delay(Double(i) * 0.02), value: grown)
                    }
                }
            }
        }
        .frame(height: height)
        .onAppear { grown = true }
        .accessibilityHidden(true)
    }

    private func y(_ v: Double, _ h: CGFloat) -> CGFloat {
        let all = values.compactMap { $0 } + (band.map { [$0.lowerBound, $0.upperBound] } ?? [])
        let lo = range?.lowerBound ?? 0
        let hi = range?.upperBound ?? max((all.max() ?? 1) * 1.08, 0.0001)
        return h * CGFloat(min(max((v - lo) / max(hi - lo, 0.0001), 0), 1))
    }
}

/// The depth gauge — the look's signature meter. A tarn on a map: fine contour rings as the scale, and a pool
/// that reaches from the deepest point toward the shore as the value grows. `value` is 0…1; `nil` draws the
/// empty tarn (no data yet).
public struct TSDepthGauge<Label: View>: View {
    private let value: Double?
    private let tint: Color
    private let rings: Int
    private let seed: Double
    private let size: CGFloat
    private let label: Label
    /// A gauge that follows a finger: the quick spring instead of the settling one.
    private let quick: Bool
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var still

    public init(value: Double?, tint: Color = TS.sage, rings: Int = 4, seed: Double = 0, size: CGFloat = 132,
                quick: Bool = false, @ViewBuilder label: () -> Label) {
        self.value = value; self.tint = tint; self.rings = rings; self.seed = seed; self.size = size; self.quick = quick
        self.label = label()
    }

    public var body: some View {
        ZStack {
            // the pool
            TSContour(inset: CGFloat(1 - shown), seed: seed)
                .fill(RadialGradient(colors: [tint.opacity(0.62), tint.opacity(0.26)],
                                     center: .center, startRadius: 0, endRadius: size / 2))
                .opacity(value == nil ? 0 : 1)
            // the depth lines
            ForEach(0..<rings, id: \.self) { i in
                let inset = CGFloat(i) / CGFloat(rings)
                TSContour(inset: inset, seed: seed)
                    .stroke(i == 0 ? tint.opacity(0.75) : TS.ink.opacity(0.16),
                            style: StrokeStyle(lineWidth: i == 0 ? 1.6 : 1, dash: value == nil ? [3, 4] : []))
            }
            label
        }
        .frame(width: size, height: size)
        .onAppear { settle(animated: !still) }
        .onChange(of: value) { _, _ in settle(animated: !still) }
    }

    private func settle(animated: Bool) {
        let target = min(max(value ?? 0, 0), 1)
        if animated {
            withAnimation(quick ? .spring(response: 0.15, dampingFraction: 0.95) : .spring(response: 0.7, dampingFraction: 0.82)) { shown = target }
        } else { shown = target }
    }
}

/// A share of a whole as three (or more) waters in one channel: macros, time in zones, sources of a load.
public struct TSSplit: View {
    public struct Part: Identifiable, Sendable {
        public let id: String
        public let value: Double
        public let color: Color
        public init(id: String, value: Double, color: Color) { self.id = id; self.value = value; self.color = color }
    }
    private let parts: [Part]
    private let height: CGFloat
    public init(_ parts: [Part], height: CGFloat = 10) { self.parts = parts; self.height = height }
    public var body: some View {
        GeometryReader { geo in
            let total = max(parts.reduce(0) { $0 + max($1.value, 0) }, 0.0001)
            HStack(spacing: 3) {
                ForEach(parts) { p in
                    Capsule().fill(p.color)
                        .frame(width: max((geo.size.width - CGFloat(parts.count - 1) * 3) * CGFloat(max(p.value, 0) / total), 4))
                }
            }
            .animation(TSMotion.component, value: parts.map(\.value))
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
