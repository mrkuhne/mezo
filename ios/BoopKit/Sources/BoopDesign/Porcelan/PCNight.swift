import SwiftUI

// ATLAS · Porcelán — the night's charts (`mezo-r36n9.595`): the stepped night, its stages, its pulse, the nights beside
// each other and the bed-to-wake rhythm. All of them are native vectors in Alvás's own violet, silent for VoiceOver:
// the caller says the numbers.

/// Stage 0 awake · 1 REM · 2 light · 3 deep: the deeper the sleep, the deeper the violet. One hue in four even steps,
/// each at least 3:1 against the card.
public func pcStageColor(_ stage: Int) -> Color {
    switch min(3, max(0, stage)) {
    case 0: PC.hex(0xEFE9FB)
    case 1: PC.hex(0xCDB8F5)
    case 2: PC.hex(0xA586E6)
    default: PC.hex(0x8060D2)
    }
}

/// The night as steps: awake on top, deep at the bottom, one rounded bar for each stretch, joined by thin lines that
/// pass from one stage's colour into the next. `marks`: faint upright lines at the hours of the axis under it.
public struct PCHypnogram: View {
    let segments: [(stage: Int, minutes: Double)]
    var marks: [Double]
    public init(segments: [(stage: Int, minutes: Double)], marks: [Double] = []) {
        // two steps in the same stage are one stretch
        var out: [(stage: Int, minutes: Double)] = []
        for s in segments where s.minutes > 0 {
            let st = min(3, max(0, s.stage))
            if let last = out.last, last.stage == st { out[out.count - 1].minutes += s.minutes } else { out.append((st, s.minutes)) }
        }
        self.segments = out; self.marks = marks
    }

    public var body: some View {
        Canvas { ctx, s in
            let total = segments.map(\.minutes).reduce(0, +)
            guard total > 0 else { return }
            pcHourMarks(marks, ctx, s)
            let row = s.height / 4, bar = min(row * 0.62, 26)
            var bars: [(CGRect, Int)] = []
            var x: CGFloat = 0
            for seg in segments {
                let w = s.width * seg.minutes / total
                bars.append((CGRect(x: min(x, s.width - 2), y: (CGFloat(seg.stage) + 0.5) * row - bar / 2, width: max(w, 2), height: bar), seg.stage))
                x += w
            }
            for (a, b) in zip(bars, bars.dropFirst()) {
                var l = Path()
                l.move(to: CGPoint(x: b.0.minX, y: a.0.midY)); l.addLine(to: CGPoint(x: b.0.minX, y: b.0.midY))
                ctx.stroke(l, with: .linearGradient(Gradient(colors: [pcStageColor(a.1).opacity(0.65), pcStageColor(b.1).opacity(0.65)]),
                                                    startPoint: CGPoint(x: 0, y: a.0.midY), endPoint: CGPoint(x: 0, y: b.0.midY)),
                           lineWidth: 1.5)
            }
            for (r, stage) in bars {
                ctx.fill(Path(roundedRect: r, cornerRadius: min(5, r.width / 2, r.height / 2)), with: .color(pcStageColor(stage)))
            }
        }
        .accessibilityHidden(true)
    }
}

private func pcHourMarks(_ marks: [Double], _ ctx: GraphicsContext, _ s: CGSize) {
    for m in marks {
        var l = Path(); l.move(to: CGPoint(x: s.width * m, y: 0)); l.addLine(to: CGPoint(x: s.width * m, y: s.height))
        ctx.stroke(l, with: .color(PC.hairline), lineWidth: 1)
    }
}

/// The night's pulse as a line on the same axis as the steps above it. Round numbers stand on its scale at the right, and
/// its lowest and highest points carry their own (owner, 2027-01-02).
/// `points`: where in the night (0…1) and beats per minute; `ticks`: the scale's numbers, all within `low…high`.
public struct PCNightPulse: View {
    /// The room the scale's numbers take at the right: what shares this chart's axis keeps the same room free.
    public static let scaleWidth: CGFloat = 32

    let points: [(at: Double, bpm: Double)]
    let low, high: Double
    let ticks: [Int]
    var marks: [Double]
    public init(points: [(at: Double, bpm: Double)], low: Double, high: Double, ticks: [Int], marks: [Double] = []) {
        self.points = points; self.low = low; self.high = high; self.ticks = ticks; self.marks = marks
    }

    public var body: some View {
        Canvas { ctx, all in
            guard points.count > 1, high > low else { return }
            let s = CGSize(width: all.width - Self.scaleWidth, height: all.height)
            pcHourMarks(marks, ctx, s)
            // the two ends' numbers stand over and under the line
            let head: CGFloat = 20, foot: CGFloat = 20
            func y(_ bpm: Double) -> CGFloat { head + (s.height - head - foot) * (1 - (bpm - low) / (high - low)) }
            func at(_ p: (at: Double, bpm: Double)) -> CGPoint { CGPoint(x: s.width * p.at, y: y(p.bpm)) }
            for t in ticks {
                var l = Path(); l.move(to: CGPoint(x: 0, y: y(Double(t)))); l.addLine(to: CGPoint(x: s.width, y: y(Double(t))))
                ctx.stroke(l, with: .color(PC.hairline), lineWidth: 1)
                ctx.draw(Text("\(t)").font(PCFont.number(13, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink3),
                         at: CGPoint(x: all.width, y: y(Double(t))), anchor: .trailing)
            }
            var line = Path()
            for (i, p) in points.enumerated() {
                // a gap of half an hour or more stays a gap
                if i == 0 || p.at - points[i - 1].at > 0.075 { line.move(to: at(p)) } else { line.addLine(to: at(p)) }
            }
            ctx.stroke(line, with: .color(PC.ink2), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            func end(_ p: (at: Double, bpm: Double), over: Bool) {
                // a whole dot at the very edge of the night too
                let c = CGPoint(x: min(max(at(p).x, 6), s.width - 6), y: at(p).y), dot = CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)
                ctx.fill(Path(ellipseIn: dot.insetBy(dx: -2, dy: -2)), with: .color(PC.tileLow))
                ctx.fill(Path(ellipseIn: dot), with: .color(PC.ink))
                let text = ctx.resolve(Text("\(Int(p.bpm.rounded()))").font(PCFont.number(13, .semibold, relativeTo: .footnote)).foregroundStyle(PC.ink))
                let half = text.measure(in: s).width / 2
                ctx.draw(text, at: CGPoint(x: min(max(c.x, half), s.width - half), y: c.y + (over ? -6 : 6)), anchor: over ? .bottom : .top)
            }
            guard let least = points.min(by: { $0.bpm < $1.bpm }), let most = points.max(by: { $0.bpm < $1.bpm }) else { return }
            end(least, over: false)
            if Int(most.bpm.rounded()) != Int(least.bpm.rounded()) { end(most, over: true) }
        }
        .accessibilityHidden(true)
    }
}

/// The stages by length: a bar in the stage's own colour, its name, its time and its share of the time asleep.
public struct PCStageLegend: View {
    public struct Row: Sendable {
        public let stage: Int, label: String, time: String, share: Double
        /// The share is written out too: not for the time awake, which is no part of the sleep.
        public let writesShare: Bool
        public init(stage: Int, label: String, time: String, share: Double, writesShare: Bool = true) {
            self.stage = stage; self.label = label; self.time = time; self.share = share; self.writesShare = writesShare
        }
        var percent: String { "\(Int((share * 100).rounded())) %" }
        var spoken: String { "\(label): \(time)" + (writesShare ? ", az alvásod \(Int((share * 100).rounded())) százaléka" : "") }
    }
    let rows: [Row]
    @Environment(\.dynamicTypeSize) private var typeSize
    public init(rows: [Row]) { self.rows = rows }

    public var body: some View {
        VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 20 : 14) {
            ForEach(rows.indices, id: \.self) { i in
                let r = rows[i]
                VStack(alignment: .leading, spacing: 7) {
                    words(r)
                    GeometryReader { geo in
                        Capsule().fill(.white.opacity(0.07))
                        Capsule().fill(pcStageColor(r.stage)).frame(width: max(geo.size.width * min(max(r.share, 0), 1), 8))
                    }
                    .frame(height: 8)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(r.spoken)
            }
        }
    }

    @ViewBuilder private func words(_ r: Row) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                Text(r.label).font(PCCalm.says).foregroundStyle(PC.ink)
                Text(r.time).font(PCFont.number(17, .semibold, relativeTo: .body)).foregroundStyle(PC.ink)
                if r.writesShare { Text(r.percent).font(PCFont.number(15, .regular, relativeTo: .subheadline)).foregroundStyle(PC.ink2) }
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(r.label).font(.system(.subheadline, design: .rounded).weight(.medium)).foregroundStyle(PC.ink)
                Spacer(minLength: 8)
                Text(r.time).font(PCFont.number(16, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink)
                if r.writesShare {
                    Text(r.percent).font(PCFont.number(14, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink2)
                        .frame(minWidth: 40, alignment: .trailing)
                }
            }
            .lineLimit(1)
        }
    }
}

/// One place for every day under each other's charts: the hour names on the left, the columns, „cél" on the right.
public enum PCNightGrid {
    static let left: CGFloat = 46, right: CGFloat = 28
    static let axis = PCFont.number(13, .regular, relativeTo: .footnote)

    static func side(_ marks: [(at: Double, label: String)], height: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(marks.indices, id: \.self) { i in
                Text(marks[i].label).font(axis).foregroundStyle(PC.ink3).lineLimit(1).fixedSize()
                    .frame(width: left, height: 16, alignment: .leading).offset(y: height * marks[i].at - 8)
            }
        }
        .frame(width: left, height: height, alignment: .topLeading)
    }
    static func goal(_ at: Double?, height: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            Color.clear
            if let at {
                Text("cél").font(PCFont.number(13, .semibold, relativeTo: .footnote)).foregroundStyle(PC.ink).lineLimit(1).fixedSize()
                    .frame(height: 16).offset(y: height * at - 8)
            }
        }
        .frame(width: right, height: height)
    }
    static func lines(_ marks: [Double], goal: Double?) -> some View {
        Canvas { ctx, s in
            for m in marks {
                var l = Path(); l.move(to: CGPoint(x: 0, y: s.height * m)); l.addLine(to: CGPoint(x: s.width, y: s.height * m))
                ctx.stroke(l, with: .color(PC.hairline), lineWidth: 1)
            }
            if let goal {
                var l = Path(); l.move(to: CGPoint(x: 0, y: s.height * goal)); l.addLine(to: CGPoint(x: s.width, y: s.height * goal))
                ctx.stroke(l, with: .color(PC.ink2), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 5]))
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
    static func days(_ labels: [String]) -> some View {
        HStack(spacing: 0) {
            ForEach(labels.indices, id: \.self) { i in
                Text(labels[i]).font(PCFont.number(13, i == labels.count - 1 ? .semibold : .regular, relativeTo: .footnote))
                    .foregroundStyle(i == labels.count - 1 ? PC.ink : PC.ink3)
                    .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
            }
        }
        .padding(.leading, left).padding(.trailing, right).accessibilityHidden(true)
    }
    /// A day without a night: a dotted stub, never an empty bar.
    static var stub: some View {
        Path { p in p.move(to: CGPoint(x: 1, y: 0)); p.addLine(to: CGPoint(x: 1, y: 12)) }
            .stroke(PC.ink3, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3])).frame(width: 2, height: 12)
    }
}

/// The nights beside each other, each built of its stages (deep at the bottom), against the goal. A tap opens a night.
public struct PCNightStack: View {
    public struct Column: Identifiable, Sendable {
        public let id: String, label: String, spoken: String
        /// Minutes asleep; nil = no night that day.
        public let total: Int?
        /// REM, light, deep; nil for a night without stages.
        public let stages: [Int]?
        public init(id: String, label: String, spoken: String, total: Int?, stages: [Int]?) {
            self.id = id; self.label = label; self.spoken = spoken; self.total = total; self.stages = stages
        }
    }
    let columns: [Column]
    let goal: Int?
    var height: CGFloat
    let onPick: (String) -> Void
    public init(columns: [Column], goal: Int?, height: CGFloat = 170, onPick: @escaping (String) -> Void) {
        self.columns = columns; self.goal = goal; self.height = height; self.onPick = onPick
    }

    /// Minutes at the top of the chart: a whole hour over everything drawn.
    private var top: Double { (Double(max(columns.compactMap(\.total).max() ?? 0, goal ?? 0, 480)) / 60 + 0.4).rounded(.up) * 60 }
    private func y(_ minutes: Double) -> Double { 1 - minutes / top }

    public var body: some View {
        let marks: [(at: Double, label: String)] = [4, 8].map { (y($0 * 60), "\(Int($0)) óra") }
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                PCNightGrid.side(marks, height: height)
                ZStack {
                    PCNightGrid.lines(marks.map(\.at), goal: nil)
                    HStack(alignment: .bottom, spacing: 0) { ForEach(columns) { c in column(c) } }
                    PCNightGrid.lines([], goal: goal.map { y(Double($0)) })
                }
                PCNightGrid.goal(goal.map { y(Double($0)) }, height: height)
            }
            .frame(height: height)
            PCNightGrid.days(columns.map(\.label))
        }
    }

    @ViewBuilder private func column(_ c: Column) -> some View {
        if let total = c.total {
            Button { onPick(c.id) } label: {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    bar(c, height: max(height * Double(total) / top, 4))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
            }
            .buttonStyle(PCPress()).accessibilityLabel(c.spoken)
        } else {
            VStack { Spacer(minLength: 0); PCNightGrid.stub }.frame(maxWidth: .infinity).accessibilityHidden(true)
        }
    }

    private func bar(_ c: Column, height h: CGFloat) -> some View {
        let parts = zip([1, 2, 3], c.stages ?? []).filter { $0.1 > 0 }
        let sum = Double(max(parts.map(\.1).reduce(0, +), 1)), room = h - CGFloat(max(parts.count - 1, 0)) * 2
        return VStack(spacing: 2) {
            if parts.isEmpty {
                Rectangle().fill(pcStageColor(2).opacity(0.5))
            } else {
                ForEach(parts, id: \.0) { stage, minutes in
                    Rectangle().fill(pcStageColor(stage)).frame(height: max(room * Double(minutes) / sum, 1))
                }
            }
        }
        .frame(width: 13, height: h)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 2, bottomTrailingRadius: 2, topTrailingRadius: 4, style: .continuous))
    }
}

/// From lying down to getting up, night by night: floating bars on one evening-to-morning scale, tonight's bedtime as
/// the goal line. Read, never tapped.
public struct PCNightSpans: View {
    public struct Bar: Sendable {
        /// 0 = the top of the chart, 1 = its bottom.
        public let from: Double, to: Double
        public init(from: Double, to: Double) { self.from = from; self.to = to }
    }
    let bars: [Bar?], labels: [String]
    let marks: [(at: Double, label: String)]
    let goal: Double?
    var height: CGFloat
    public init(bars: [Bar?], labels: [String], marks: [(at: Double, label: String)], goal: Double?, height: CGFloat = 170) {
        self.bars = bars; self.labels = labels; self.marks = marks; self.goal = goal; self.height = height
    }

    public var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 0) {
                PCNightGrid.side(marks, height: height)
                ZStack {
                    PCNightGrid.lines(marks.map(\.at), goal: nil)
                    HStack(spacing: 0) {
                        ForEach(bars.indices, id: \.self) { i in
                            ZStack(alignment: .top) {
                                Color.clear
                                if let b = bars[i] {
                                    Capsule().fill(PC.sleep.opacity(i == bars.count - 1 ? 1 : 0.45))
                                        .frame(width: 11, height: max(height * (b.to - b.from), 11)).offset(y: height * b.from)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    PCNightGrid.lines([], goal: goal)
                }
                PCNightGrid.goal(goal, height: height)
            }
            .frame(height: height)
            PCNightGrid.days(labels)
        }
        .accessibilityHidden(true)
    }
}
