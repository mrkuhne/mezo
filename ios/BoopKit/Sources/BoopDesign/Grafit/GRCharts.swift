import SwiftUI

// Atlas — Graphite & Living Forms: frameless charts (mezo-r36n9.419). A line with its points over a pale reference
// band, slim bars, and the routine's wave drawn of fine hatch lines. They draw the numbers they are given and leave a
// gap where a value is missing; the accessible reading is the caller's label.

/// A line chart without a frame: the series, its points, an optional reference band, quiet grid lines and labels.
public struct GRLineChart: View {
    private let values: [Double?]
    private let band: ClosedRange<Double>?
    private let tone: GRTone
    private let yLabels: Int
    private let xLabels: [String]
    private let format: (Double) -> String
    private let dots: Bool
    public init(values: [Double?], band: ClosedRange<Double>? = nil, tone: GRTone = .forest, yLabels: Int = 0,
                xLabels: [String] = [], dots: Bool = true, format: @escaping (Double) -> String = { String(format: "%.0f", $0) }) {
        self.values = values; self.band = band; self.tone = tone; self.yLabels = yLabels; self.xLabels = xLabels
        self.dots = dots; self.format = format
    }

    /// The drawn range: the data and the band, padded a little.
    static func range(_ values: [Double?], band: ClosedRange<Double>?) -> ClosedRange<Double>? {
        var all = values.compactMap { $0 }
        if let band { all += [band.lowerBound, band.upperBound] }
        guard let lo = all.min(), let hi = all.max() else { return nil }
        let pad = max((hi - lo) * 0.14, abs(hi) * 0.004, 0.0001)
        return (lo - pad)...(hi + pad)
    }

    public var body: some View {
        let range = Self.range(values, band: band)
        VStack(spacing: 5) {
            HStack(alignment: .top, spacing: 6) {
                if yLabels > 1, let range {
                    VStack(alignment: .trailing) {
                        ForEach(0..<yLabels, id: \.self) { i in
                            let v = range.upperBound - (range.upperBound - range.lowerBound) * Double(i) / Double(yLabels - 1)
                            Text(format(v)).font(.caption2).foregroundStyle(GR.ink2).lineLimit(1).fixedSize()
                            if i < yLabels - 1 { Spacer(minLength: 0) }
                        }
                    }
                }
                Canvas { ctx, size in
                    guard let range, size.width > 2, size.height > 2 else { return }
                    let span = range.upperBound - range.lowerBound
                    func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - (v - range.lowerBound) / span) }
                    func x(_ i: Int) -> CGFloat { values.count > 1 ? size.width * CGFloat(i) / CGFloat(values.count - 1) : size.width / 2 }
                    let lines = max(yLabels, 3)
                    for i in 0..<lines {
                        let gy = size.height * CGFloat(i) / CGFloat(lines - 1)
                        var g = Path(); g.move(to: CGPoint(x: 0, y: gy)); g.addLine(to: CGPoint(x: size.width, y: gy))
                        ctx.stroke(g, with: .color(GR.rule.opacity(0.7)), lineWidth: 0.6)
                    }
                    if let band {
                        let r = CGRect(x: 0, y: y(band.upperBound), width: size.width, height: y(band.lowerBound) - y(band.upperBound))
                        ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(tone.pale.opacity(0.30)))
                    }
                    // runs of present values: a gap in the data is a gap in the line
                    var run: [CGPoint] = []
                    var runs: [[CGPoint]] = []
                    for (i, v) in values.enumerated() {
                        if let v { run.append(CGPoint(x: x(i), y: y(v))) } else if !run.isEmpty { runs.append(run); run = [] }
                    }
                    if !run.isEmpty { runs.append(run) }
                    for pts in runs {
                        if pts.count > 1 {
                            var area = Path(); area.move(to: CGPoint(x: pts[0].x, y: size.height))
                            pts.forEach { area.addLine(to: $0) }
                            area.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: size.height)); area.closeSubpath()
                            ctx.fill(area, with: .linearGradient(Gradient(colors: [tone.color.opacity(0.16), tone.color.opacity(0.0)]),
                                                                 startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                            var line = Path(); line.move(to: pts[0]); pts.dropFirst().forEach { line.addLine(to: $0) }
                            ctx.stroke(line, with: .color(tone.color), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                        }
                        if dots {
                            let every = max(1, pts.count / 16)
                            for (i, p) in pts.enumerated() where i % every == 0 || i == pts.count - 1 {
                                let last = i == pts.count - 1
                                let r: CGFloat = last ? 3.4 : 2.2
                                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(tone.color))
                            }
                        }
                    }
                }
            }
            if !xLabels.isEmpty {
                HStack {
                    ForEach(Array(xLabels.enumerated()), id: \.offset) { i, s in
                        if i > 0 { Spacer(minLength: 4) }
                        Text(s).font(.caption2).foregroundStyle(GR.ink2).lineLimit(1)
                    }
                }
                .padding(.leading, yLabels > 1 ? 28 : 0)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityHidden(true)
    }
}

/// Slim bars over an optional reference band (the nights of two weeks).
public struct GRBars: View {
    private let values: [Double?]
    private let range: ClosedRange<Double>
    private let band: ClosedRange<Double>?
    private let tone: GRTone
    private let yLabels: [String]
    public init(values: [Double?], range: ClosedRange<Double>, band: ClosedRange<Double>? = nil, tone: GRTone = .petrol, yLabels: [String] = []) {
        self.values = values; self.range = range; self.band = band; self.tone = tone; self.yLabels = yLabels
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if !yLabels.isEmpty {
                VStack(alignment: .trailing) {
                    ForEach(Array(yLabels.enumerated()), id: \.offset) { i, s in
                        Text(s).font(.caption2).foregroundStyle(GR.ink2).lineLimit(1).fixedSize()
                        if i < yLabels.count - 1 { Spacer(minLength: 0) }
                    }
                }
            }
            Canvas { ctx, size in
                let span = range.upperBound - range.lowerBound
                guard span > 0, !values.isEmpty, size.width > 2 else { return }
                func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - (min(max(v, range.lowerBound), range.upperBound) - range.lowerBound) / span) }
                if let band {
                    let r = CGRect(x: 0, y: y(band.upperBound), width: size.width, height: y(band.lowerBound) - y(band.upperBound))
                    ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(GR.washGreen))
                }
                let slot = size.width / CGFloat(values.count)
                let w = min(max(slot * 0.42, 3), 11)
                for (i, v) in values.enumerated() {
                    let cx = slot * (CGFloat(i) + 0.5)
                    if let v {
                        let top = y(v)
                        let r = CGRect(x: cx - w / 2, y: top, width: w, height: max(size.height - top, 2))
                        ctx.fill(Path(roundedRect: r, cornerRadius: 2), with: .color(i == values.count - 1 ? tone.color : tone.pale))
                    } else {
                        let r = CGRect(x: cx - 1.5, y: size.height - 3, width: 3, height: 3)
                        ctx.fill(Path(ellipseIn: r), with: .color(GR.track))
                    }
                }
                var base = Path(); base.move(to: CGPoint(x: 0, y: size.height)); base.addLine(to: CGPoint(x: size.width, y: size.height))
                ctx.stroke(base, with: .color(GR.rule), lineWidth: 0.8)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityHidden(true)
    }
}

/// A relief drawn of fine vertical hatch lines whose heights follow a series (the weeks of a routine).
public struct GRWaveHatch: View {
    private let values: [Double]
    private let mark: Int?
    private let tone: GRTone
    /// `values`: any scale; `mark`: the index the page stands at (drawn in full colour up to it).
    public init(values: [Double], mark: Int? = nil, tone: GRTone = .petrol) { self.values = values; self.mark = mark; self.tone = tone }

    /// The series resampled to `count` points, linear between the given ones, normalised to 0…1.
    static func resample(_ values: [Double], count: Int) -> [Double] {
        guard count > 0, let lo = values.min(), let hi = values.max(), values.count > 1 else {
            return Array(repeating: values.isEmpty ? 0 : 0.5, count: max(count, 0))
        }
        let span = hi - lo
        return (0..<count).map { i in
            let t = Double(i) / Double(max(count - 1, 1)) * Double(values.count - 1)
            let a = Int(t.rounded(.down)), b = min(a + 1, values.count - 1)
            let v = values[a] + (values[b] - values[a]) * (t - Double(a))
            return span > 0 ? (v - lo) / span : 0.5
        }
    }

    public var body: some View {
        Canvas { ctx, size in
            guard size.width > 4, size.height > 4 else { return }
            let n = max(Int(size.width / 4.2), 8)
            let pts = Self.resample(values, count: n)
            let markX = mark.map { values.count > 1 ? size.width * CGFloat($0) / CGFloat(values.count - 1) : 0 } ?? size.width
            var top = Path()
            for (i, v) in pts.enumerated() {
                let x = size.width * CGFloat(i) / CGFloat(n - 1)
                let y = size.height * (1 - CGFloat(0.14 + 0.82 * v))
                var line = Path(); line.move(to: CGPoint(x: x, y: size.height)); line.addLine(to: CGPoint(x: x, y: y))
                ctx.stroke(line, with: .color(x <= markX + 1 ? tone.color.opacity(0.62) : tone.pale.opacity(0.55)), lineWidth: 0.9)
                if i == 0 { top.move(to: CGPoint(x: x, y: y)) } else { top.addLine(to: CGPoint(x: x, y: y)) }
            }
            ctx.stroke(top, with: .color(tone.color.opacity(0.8)), style: StrokeStyle(lineWidth: 1.1, lineJoin: .round))
            var base = Path(); base.move(to: CGPoint(x: 0, y: size.height)); base.addLine(to: CGPoint(x: size.width, y: size.height))
            ctx.stroke(base, with: .color(GR.rule), lineWidth: 0.8)
        }
        .accessibilityHidden(true)
    }
}
