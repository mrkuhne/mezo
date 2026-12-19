import SwiftUI

// MARK: - The goal's road (row 24, `mezo-r36n9.421.16`)

/// Where he started, where he is, where he goes, on one track: the way done filled in the hue, a bead at now, a ring at
/// the goal. Holding a weight draws the band on the track and the bead inside or outside it. The numbers sit under the
/// track's two ends; the bead's own number is the page's big trend figure, never repeated here. Native vector.
public struct PCGoalRoad: View {
    public enum Kind: Sendable, Equatable {
        case toward(start: Double, now: Double, target: Double)
        case band(low: Double, high: Double, now: Double)
    }
    let kind: Kind
    var hue: PCHue
    var now: String?
    var nowWord: String?
    var startLabel: String
    var endLabel: String

    /// `now`: the bead's own number, written over the bead (the card's one big figure); the two ends' numbers sit
    /// under the track.
    public init(_ kind: Kind, hue: PCHue, now: String? = nil, nowWord: String? = nil, startLabel: String, endLabel: String) {
        self.kind = kind; self.hue = hue; self.now = now; self.nowWord = nowWord; self.startLabel = startLabel; self.endLabel = endLabel
    }

    /// The bead's place on the track, 0…1 (pure, tested).
    public static func position(_ kind: Kind) -> (bead: Double, from: Double, to: Double) {
        switch kind {
        case let .toward(start, now, target):
            guard abs(start - target) > 0.05 else { return (1, 0, 1) }
            let f = min(max((start - now) / (start - target), 0), 1)
            return (f, 0, f)
        case let .band(low, high, now):
            let margin = max((high - low) * 0.8, abs(now - (low + high) / 2) - (high - low) / 2 + 0.4)
            let lo = low - margin, span = (high + margin) - lo
            func at(_ v: Double) -> Double { min(max((v - lo) / span, 0), 1) }
            return (at(now), at(low), at(high))
        }
    }

    public var body: some View {
        let p = Self.position(kind)
        VStack(spacing: 8) {
            if let now {
                GeometryReader { g in
                    let r: CGFloat = 11
                    let x = r + (g.size.width - 2 * r) * CGFloat(p.bead)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(now).font(PCFont.number(30, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                        if let nowWord { Text(nowWord).font(PCFont.number(16, .regular, relativeTo: .subheadline)).foregroundStyle(PC.ink3) }
                    }
                    .lineLimit(1).fixedSize()
                        .position(x: min(max(x, 80), g.size.width - 80), y: g.size.height / 2)
                }
                .frame(height: 40)
            }
            track(p)
            HStack(alignment: .firstTextBaseline) {
                Text(startLabel); Spacer(minLength: 8); Text(endLabel).foregroundStyle(hue.text)
            }
            .font(PCFont.number(15, .medium, relativeTo: .subheadline)).foregroundStyle(PC.ink3).lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityHidden(true)
    }

    private func track(_ p: (bead: Double, from: Double, to: Double)) -> some View {
        Canvas { ctx, size in
            let r: CGFloat = 11, track: CGFloat = 10
            let x0 = r, w = size.width - 2 * r, mid = size.height / 2
            func x(_ f: Double) -> CGFloat { x0 + w * CGFloat(f) }
            let base = CGRect(x: x0 - track / 2, y: mid - track / 2, width: w + track, height: track)
            ctx.fill(Path(roundedRect: base, cornerRadius: track / 2), with: .color(PC.ink3.opacity(0.18)))
            let lit = CGRect(x: x(p.from) - track / 2, y: mid - track / 2, width: max(x(p.to) - x(p.from) + track, track), height: track)
            let fill: GraphicsContext.Shading = {
                if case .band = kind { return .color(hue.strong.opacity(0.38)) }
                return .linearGradient(Gradient(colors: [hue.strong.opacity(0.45), hue.strong]),
                                       startPoint: CGPoint(x: lit.minX, y: 0), endPoint: CGPoint(x: lit.maxX, y: 0))
            }()
            ctx.fill(Path(roundedRect: lit, cornerRadius: track / 2), with: fill)
            if case .toward = kind {
                let goal = CGRect(x: x(1) - 8, y: mid - 8, width: 16, height: 16)
                ctx.stroke(Path(ellipseIn: goal), with: .color(hue.strong), style: StrokeStyle(lineWidth: 2, dash: [2.5, 2.5]))
            }
            let bead = CGRect(x: x(p.bead) - r, y: mid - r, width: 2 * r, height: 2 * r)
            ctx.fill(Path(ellipseIn: bead.offsetBy(dx: 0, dy: 2)), with: .color(PC.shade(0.18)))
            ctx.fill(Path(ellipseIn: bead), with: .color(PC.tile))
            ctx.stroke(Path(ellipseIn: bead.insetBy(dx: 1.5, dy: 1.5)), with: .color(hue.strong), lineWidth: 3)
        }
        .frame(height: 28)
    }
}

// MARK: - Weigh-ins over weeks

/// Every weigh-in as a quiet dot, the smoothed trend as the line, the goal dashed with its number; three soft grid
/// lines with their kilograms on the left, the dates under it. `x` runs 0…1 over the span. Native vector.
public struct PCWeighChart: View {
    public struct Point: Sendable, Equatable {
        public let x: Double, kg: Double
        public init(x: Double, kg: Double) { self.x = x; self.kg = kg }
    }
    let dots: [Point]
    let line: [Point]
    var target: Double?
    var hue: PCHue
    let marks: [String]

    public init(dots: [Point], line: [Point], target: Double? = nil, hue: PCHue, marks: [String]) {
        self.dots = dots; self.line = line; self.target = target; self.hue = hue; self.marks = marks
    }

    public var body: some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                let all = dots.map(\.kg) + line.map(\.kg) + (target.map { [$0] } ?? [])
                guard let lo0 = all.min(), let hi0 = all.max() else { return }
                let lo = (lo0 - 0.4).rounded(.down)
                var hi = max((hi0 + 0.4).rounded(.up), lo + 2)
                if Int(hi - lo) % 2 == 1 { hi += 1 }   // the middle line on a whole kilogram
                let left: CGFloat = 34, top: CGFloat = 8, bottom: CGFloat = 6
                let w = size.width - left - 6, h = size.height - top - bottom
                func y(_ v: Double) -> CGFloat { top + h * CGFloat(1 - (v - lo) / (hi - lo)) }
                func x(_ f: Double) -> CGFloat { left + w * CGFloat(f) }
                for k in 0..<3 {
                    let v = lo + (hi - lo) * Double(k) / 2
                    var g = Path(); g.move(to: CGPoint(x: left, y: y(v))); g.addLine(to: CGPoint(x: size.width, y: y(v)))
                    ctx.stroke(g, with: .color(PC.shade(0.08)), lineWidth: 1)
                    let t = String(format: "%.0f", v)
                    ctx.draw(Text(t).font(PCFont.number(12, .medium, relativeTo: .caption2)).foregroundColor(PC.ink3),
                             at: CGPoint(x: left - 8, y: y(v)), anchor: .trailing)
                }
                if let target {
                    var t = Path(); t.move(to: CGPoint(x: left, y: y(target))); t.addLine(to: CGPoint(x: size.width, y: y(target)))
                    ctx.stroke(t, with: .color(hue.text.opacity(0.7)), style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                }
                for d in dots {
                    let c = CGPoint(x: x(d.x), y: y(d.kg))
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)), with: .color(hue.strong.opacity(0.35)))
                }
                if line.count > 1 {
                    var p = Path(); p.move(to: CGPoint(x: x(line[0].x), y: y(line[0].kg)))
                    for pt in line.dropFirst() { p.addLine(to: CGPoint(x: x(pt.x), y: y(pt.kg))) }
                    ctx.stroke(p, with: .color(hue.strong), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
                    if let last = line.last {
                        let c = CGPoint(x: x(last.x), y: y(last.kg))
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(PC.tile))
                        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(hue.strong), lineWidth: 2.5)
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(marks.indices, id: \.self) { i in
                    Text(marks[i]).font(PCFont.number(14, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink3).lineLimit(1).fixedSize()
                    if i < marks.count - 1 { Spacer(minLength: 4) }
                }
            }
            .padding(.leading, 34)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - A week's energy

/// A week read by day: the weight as beads joined by a line on top (its number over each bead), and under it two
/// bars a day, what he ate (the food hue) beside what he burned (the training hue, its workout part solid). A day
/// without data is a dotted stub, never a zero bar. Native vector.
public struct PCEnergyWeek: View {
    public struct Day: Sendable, Equatable {
        public let label: String, weight: Double?, eaten: Double?, burned: Double?, workout: Double?, lit: Bool
        public init(label: String, weight: Double?, eaten: Double?, burned: Double?, workout: Double?, lit: Bool) {
            self.label = label; self.weight = weight; self.eaten = eaten; self.burned = burned; self.workout = workout
            self.lit = lit
        }
    }
    let days: [Day]
    var hue: PCHue

    public init(days: [Day], hue: PCHue) { self.days = days; self.hue = hue }

    public var body: some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                guard !days.isEmpty else { return }
                let slot = size.width / CGFloat(days.count)
                let topH = size.height * 0.34, gap: CGFloat = 14
                let barTop = topH + gap, barH = size.height - barTop
                // weight beads
                let ws = days.compactMap(\.weight)
                if let lo = ws.min(), let hi = ws.max() {
                    let span = max(hi - lo, 0.6)
                    let floor = (lo + hi - span) / 2
                    let room: CGFloat = topH - 34
                    func wy(_ v: Double) -> CGFloat {
                        let f: Double = 1 - (v - floor) / span
                        return 26 + room * CGFloat(f)
                    }
                    var path = Path(); var started = false
                    for (i, d) in days.enumerated() {
                        guard let v = d.weight else { continue }
                        let c = CGPoint(x: slot * (CGFloat(i) + 0.5), y: wy(v))
                        if started { path.addLine(to: c) } else { path.move(to: c); started = true }
                    }
                    ctx.stroke(path, with: .color(hue.strong.opacity(0.5)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    for (i, d) in days.enumerated() {
                        guard let v = d.weight else { continue }
                        let c = CGPoint(x: slot * (CGFloat(i) + 0.5), y: wy(v))
                        let r: CGFloat = d.lit ? 5.5 : 4.5
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(PC.tile))
                        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(hue.strong), lineWidth: 2.2)
                        let t = String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
                        ctx.draw(Text(t).font(PCFont.number(13, .semibold, relativeTo: .caption2)).foregroundColor(PC.ink2),
                                 at: CGPoint(x: c.x, y: c.y - 9), anchor: .bottom)
                    }
                }
                // energy bars
                let hi = max(days.flatMap { [$0.eaten ?? 0, $0.burned ?? 0] }.max() ?? 1, 1) * 1.08
                func bh(_ v: Double) -> CGFloat { barH * CGFloat(v / hi) }
                let bw = min(max(slot * 0.26, 5), 14)
                for (i, d) in days.enumerated() {
                    let cx = slot * (CGFloat(i) + 0.5)
                    func bar(_ v: Double?, at x: CGFloat, color: Color, part: Double? = nil, partColor: Color = .clear) {
                        guard let v, v > 0 else {
                            ctx.stroke(Path { p in
                                p.move(to: CGPoint(x: x + bw / 2, y: size.height - 2)); p.addLine(to: CGPoint(x: x + bw / 2, y: size.height - 10))
                            }, with: .color(PC.ink3), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3]))
                            return
                        }
                        let r = CGRect(x: x, y: size.height - bh(v), width: bw, height: max(bh(v), 2))
                        ctx.fill(Path(roundedRect: r, cornerRadius: min(bw / 2, 5)), with: .color(color))
                        if let part, part > 0 {
                            let pr = CGRect(x: x, y: size.height - bh(min(part, v)), width: bw, height: max(bh(min(part, v)), 2))
                            ctx.fill(Path(roundedRect: pr, cornerRadius: min(bw / 2, 5)), with: .color(partColor))
                        }
                    }
                    bar(d.eaten, at: cx - bw - 1.5, color: PCHue.food.strong.opacity(d.lit ? 0.95 : 0.7))
                    bar(d.burned, at: cx + 1.5, color: PCHue.load.strong.opacity(d.lit ? 0.5 : 0.36),
                        part: d.workout, partColor: PCHue.load.strong.opacity(d.lit ? 1 : 0.8))
                }
            }
            HStack(spacing: 0) {
                ForEach(days.indices, id: \.self) { i in
                    Text(days[i].label).font(days[i].lit ? PCFont.number(13, .semibold, relativeTo: .caption) : PCFont.number(14, .regular, relativeTo: .footnote))
                        .foregroundStyle(days[i].lit ? PC.ink : PC.ink3)
                        .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The energy chart's key: a swatch and a word each (evett · mozgás · edzés).
public struct PCEnergyKey: View {
    public init() {}
    public var body: some View {
        HStack(spacing: 14) {
            key(PCHue.food.strong.opacity(0.85), "bevitt")
            key(PCHue.load.strong.opacity(0.4), "elégetett")
            key(PCHue.load.strong, "ebből edzés")
        }
        .font(PCFont.number(14, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink2)
        .accessibilityHidden(true)
    }
    private func key(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 5) { RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 10, height: 10); Text(t) }
    }
}

// MARK: - The plan curve

/// A weight course drawn: the line so far with a soft fill, the plan after „now" dashed, the goal as a dashed line,
/// the now point as a bead; quiet labels under it (empty labels leave a gap). Native vector, never a picture.
public struct PCPlanCurve: View {
    let values: [Double]
    let labels: [String]
    var hue: PCHue
    var target: Double?
    var now: Int?
    var planAfterNow: Bool

    public init(values: [Double], labels: [String], hue: PCHue, target: Double? = nil, now: Int? = nil, planAfterNow: Bool = false) {
        self.values = values; self.labels = labels; self.hue = hue; self.target = target; self.now = now
        self.planAfterNow = planAfterNow
    }

    public var body: some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                guard values.count > 1 else { return }
                var all = values
                if let target { all.append(target) }
                let lo = all.min() ?? 0
                let hi = max(all.max() ?? 1, lo + 0.5)
                let pad = (hi - lo) * 0.12
                let inset: CGFloat = 8
                let span = hi - lo + pad * 2
                let h = size.height - inset * 2, w = size.width - inset * 2
                let last = CGFloat(values.count - 1)
                func y(_ v: Double) -> CGFloat { inset + h * CGFloat(1 - (v - lo + pad) / span) }
                func x(_ i: Int) -> CGFloat { inset + w * CGFloat(i) / last }
                if let target {
                    var t = Path(); t.move(to: CGPoint(x: 0, y: y(target))); t.addLine(to: CGPoint(x: size.width, y: y(target)))
                    ctx.stroke(t, with: .color(PC.ink3.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                }
                let cut = planAfterNow ? min(max(now ?? values.count - 1, 0), values.count - 1) : values.count - 1
                if cut < values.count - 1 {
                    var plan = Path()
                    plan.move(to: CGPoint(x: x(cut), y: y(values[cut])))
                    for i in (cut + 1)..<values.count { plan.addLine(to: CGPoint(x: x(i), y: y(values[i]))) }
                    ctx.stroke(plan, with: .color(hue.strong.opacity(0.55)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 5]))
                }
                if cut > 0 {
                    var line = Path()
                    line.move(to: CGPoint(x: x(0), y: y(values[0])))
                    for i in 1...cut { line.addLine(to: CGPoint(x: x(i), y: y(values[i]))) }
                    var fill = line
                    fill.addLine(to: CGPoint(x: x(cut), y: size.height)); fill.addLine(to: CGPoint(x: x(0), y: size.height))
                    fill.closeSubpath()
                    ctx.fill(fill, with: .linearGradient(Gradient(colors: [hue.strong.opacity(0.26), hue.strong.opacity(0)]),
                                                         startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                    ctx.stroke(line, with: .color(hue.strong), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                }
                if let n = now, values.indices.contains(n) {
                    let c = CGPoint(x: x(n), y: y(values[n]))
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(PC.tile))
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)), with: .color(hue.strong), lineWidth: 2.5)
                }
            }
            if labels.contains(where: { !$0.isEmpty }) {
                HStack(spacing: 0) {
                    ForEach(labels.indices, id: \.self) { i in
                        if !labels[i].isEmpty || i == 0 || i == labels.count - 1 {
                            Text(labels[i]).font(PCFont.number(14, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink3).lineLimit(1).fixedSize()
                        }
                        if i < labels.count - 1, !labels[i + 1].isEmpty || i + 1 == labels.count - 1 { Spacer(minLength: 0) }
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The night's stages

/// Stage 0 awake · 1 REM · 2 light · 3 deep, from the lightest to the deepest violet (Alvás's own hue).
public func pcStageColor(_ stage: Int) -> Color {
    switch min(3, max(0, stage)) {
    case 0: PC.ink3.opacity(0.55)
    case 1: PC.sleep.opacity(0.45)
    case 2: PC.sleep.opacity(0.72)
    default: PC.violetText
    }
}

/// The night as a step chart: one rounded bar per stage segment on its own row (awake on top, deep at the bottom),
/// joined by hairlines. Native vector.
public struct PCHypnogram: View {
    let segments: [(stage: Int, minutes: Double)]
    public init(segments: [(stage: Int, minutes: Double)]) { self.segments = segments }

    public var body: some View {
        Canvas { ctx, s in
            let total = segments.map(\.minutes).reduce(0, +)
            guard total > 0 else { return }
            let row = s.height / 4
            var x: CGFloat = 0
            var prevMid: CGFloat?
            for seg in segments {
                let st = min(3, max(0, seg.stage))
                let w = s.width * seg.minutes / total
                let r = CGRect(x: x, y: CGFloat(st) * row + row * 0.2, width: max(w, 1), height: row * 0.6)
                if let pm = prevMid {
                    var l = Path(); l.move(to: CGPoint(x: x, y: pm)); l.addLine(to: CGPoint(x: x, y: r.midY))
                    ctx.stroke(l, with: .color(PC.ink3.opacity(0.35)), lineWidth: 1)
                }
                ctx.fill(Path(roundedRect: r, cornerRadius: min(4, r.height / 2)), with: .color(pcStageColor(st)))
                prevMid = r.midY
                x += w
            }
        }
        .accessibilityHidden(true)
    }
}

/// The stages' legend: a swatch, the name, a bar as long as the share, the time and the percent.
public struct PCStageLegend: View {
    public struct Row: Sendable {
        public let stage: Int, label: String, time: String, share: Double
        public init(stage: Int, label: String, time: String, share: Double) {
            self.stage = stage; self.label = label; self.time = time; self.share = share
        }
    }
    let rows: [Row]
    public init(rows: [Row]) { self.rows = rows }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(rows.indices, id: \.self) { i in
                let r = rows[i]
                HStack(spacing: 10) {
                    Circle().fill(pcStageColor(r.stage)).frame(width: 10, height: 10)
                    Text(r.label).font(PCFont.number(17, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink).frame(minWidth: 64, alignment: .leading)
                    PCBar(fraction: r.share, hue: .sleep, height: 6)
                    Text(r.time).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink).fixedSize()
                    Text("\(Int((r.share * 100).rounded()))%").font(PCFont.number(14, .regular, relativeTo: .footnote)).foregroundStyle(PC.ink3)
                        .frame(minWidth: 34, alignment: .trailing).fixedSize()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(r.label): \(r.time), \(Int((r.share * 100).rounded())) százalék")
            }
        }
    }
}

// MARK: - A week as bars

/// Seven days as soft bars in the hue, a missing day a dotted stub (never a zero bar), the last day lit, the average a
/// dashed line; the day labels under it.
public struct PCWeekBars: View {
    let values: [Double?]
    let labels: [String]
    var hue: PCHue
    var average: Double?
    var lit: Int?

    /// `lit`: the day drawn solid (default the last).
    public init(values: [Double?], labels: [String], hue: PCHue, average: Double? = nil, lit: Int? = nil) {
        self.values = values; self.labels = labels; self.hue = hue; self.average = average; self.lit = lit
    }

    public var body: some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                guard !values.isEmpty else { return }
                let hi = max((values.compactMap { $0 } + (average.map { [$0] } ?? [])).max() ?? 1, 1) * 1.12
                func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - v / hi) }
                let slot = size.width / CGFloat(values.count)
                let w = max(slot * 0.5, 4)
                for (i, v) in values.enumerated() {
                    let x = slot * CGFloat(i) + (slot - w) / 2
                    guard let v else {
                        ctx.stroke(Path { p in
                            p.move(to: CGPoint(x: x + w / 2, y: size.height - 2)); p.addLine(to: CGPoint(x: x + w / 2, y: size.height - 12))
                        }, with: .color(PC.ink3), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3]))
                        continue
                    }
                    let rect = CGRect(x: x, y: y(v), width: w, height: max(size.height - y(v), 2))
                    let lit = i == (self.lit ?? values.count - 1)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: min(w / 2, 8)), with: .color(lit ? hue.strong : hue.strong.opacity(0.42)))
                }
                if let average {
                    var a = Path(); a.move(to: CGPoint(x: 0, y: y(average))); a.addLine(to: CGPoint(x: size.width, y: y(average)))
                    ctx.stroke(a, with: .color(PC.ink3.opacity(0.7)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                }
            }
            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { i in
                    Text(labels[i]).font(PCFont.number(14, .regular, relativeTo: .footnote)).foregroundStyle(i == (lit ?? labels.count - 1) ? PC.ink : PC.ink3)
                        .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
