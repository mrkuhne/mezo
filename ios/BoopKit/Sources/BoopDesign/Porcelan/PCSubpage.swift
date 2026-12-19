import SwiftUI

// MARK: - Inner tabs on a pushed page (row 24 · 24b, `mezo-r36n9.421.16`)

/// A pushed page's own tabs (the Súly page's Ma · Test · Napló, the Alvás page's Ma · Hét · Előzmények): one raised
/// tray, the chosen tab pressed in, in the page's hue, as the bottom menu shows the chosen page (kanon §4). Composed
/// from `PCRaised` and `PCPressed`; it changes the content at once (no page-wide animation, kanon §8).
public struct PCInnerTabs: View {
    let tabs: [String]
    @Binding var selected: String
    var hue: PCHue
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(_ tabs: [String], selected: Binding<String>, hue: PCHue) {
        self.tabs = tabs; self._selected = selected; self.hue = hue
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(tabs, id: \.self) { t in
                let on = t == selected
                Button { selected = t } label: {
                    Text(t).font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(on ? hue.text : PC.ink2)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity).frame(minHeight: 40)
                        .background { if on { PCPressed(radius: 18, tint: hue) } }
                        .contentShape(Capsule())
                        .frame(minHeight: 44)
                }
                .buttonStyle(PCPress(tick: false))
                .sensoryFeedback(.selection, trigger: on)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(4)
        .background { PCRaised(radius: 24) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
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
                            Text(labels[i]).font(PCFont.footnote).foregroundStyle(PC.ink3).lineLimit(1).fixedSize()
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
                    Text(r.label).font(PCFont.bodyStrong).foregroundStyle(PC.ink).frame(minWidth: 64, alignment: .leading)
                    PCBar(fraction: r.share, hue: .sleep, height: 6)
                    Text(r.time).font(PCFont.number(15, .semibold, relativeTo: .subheadline)).foregroundStyle(PC.ink).fixedSize()
                    Text("\(Int((r.share * 100).rounded()))%").font(PCFont.footnote).foregroundStyle(PC.ink3)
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

    public init(values: [Double?], labels: [String], hue: PCHue, average: Double? = nil) {
        self.values = values; self.labels = labels; self.hue = hue; self.average = average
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
                    let lit = i == values.count - 1
                    ctx.fill(Path(roundedRect: rect, cornerRadius: min(w / 2, 8)), with: .color(lit ? hue.strong : hue.strong.opacity(0.42)))
                }
                if let average {
                    var a = Path(); a.move(to: CGPoint(x: 0, y: y(average))); a.addLine(to: CGPoint(x: size.width, y: y(average)))
                    ctx.stroke(a, with: .color(PC.ink3.opacity(0.7)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                }
            }
            HStack(spacing: 0) {
                ForEach(labels.indices, id: \.self) { i in
                    Text(labels[i]).font(PCFont.footnote).foregroundStyle(i == labels.count - 1 ? PC.ink : PC.ink3)
                        .lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
