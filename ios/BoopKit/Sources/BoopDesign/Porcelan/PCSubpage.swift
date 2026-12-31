import SwiftUI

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

// MARK: - A week as bars

/// Seven days as soft bars in the hue, a missing day a dotted stub (never a zero bar), the last day lit, the average a
/// dashed line; the day labels under it.
public struct PCWeekBars: View {
    let values: [Double?]
    let labels: [String]
    var hue: PCHue
    var average: Double?
    var lit: Int?
    var valueText: ((Double) -> String)?

    /// `lit`: the day drawn solid (default the last). `valueText`: when given, each bar carries its number on top
    /// (owner 2026-12-19: a chart is read by its numbers, not by guessing heights).
    public init(values: [Double?], labels: [String], hue: PCHue, average: Double? = nil, lit: Int? = nil,
                valueText: ((Double) -> String)? = nil) {
        self.values = values; self.labels = labels; self.hue = hue; self.average = average; self.lit = lit
        self.valueText = valueText
    }

    public var body: some View {
        VStack(spacing: 6) {
            Canvas { ctx, size in
                guard !values.isEmpty else { return }
                let hi = max((values.compactMap { $0 } + (average.map { [$0] } ?? [])).max() ?? 1, 1) * 1.12
                let room: CGFloat = valueText == nil ? 0 : 24   // the numbers' row above the tallest bar
                func y(_ v: Double) -> CGFloat { room + (size.height - room) * CGFloat(1 - v / hi) }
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
                    if let valueText {
                        ctx.draw(Text(valueText(v)).font(PCFont.number(14, lit ? .semibold : .regular, relativeTo: .footnote))
                                    .foregroundStyle(lit ? PC.ink : PC.ink2),
                                 at: CGPoint(x: x + w / 2, y: y(v) - 4), anchor: .bottom)
                    }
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
