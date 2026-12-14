import SwiftUI
import BoopCore
import BoopDesign

// ATLAS · Porcelán — the Test page's pieces (experiment mezo-r36n9.438). Pure faces over `TestState`: no store, no
// logic of their own; the old `TestState` colours are mapped onto the Porcelán data hues here.

/// The old status colour/glyph → a Porcelán hue (good = recovery, off = load, anything quiet = neutral).
func ptHue(_ s: TestStatus?) -> PCHue {
    switch s?.icon {
    case "checkmark.circle.fill", "arrow.up.circle.fill": .recovery
    case "exclamationmark.circle.fill": .load
    default: .neutral
    }
}

/// A metric's hue by what it is (the old hues were hard-coded per id).
func ptMetricHue(_ id: String) -> PCHue {
    switch id {
    case "restingHr", "wristTemp": .load
    case "respRate", "spo2": .sleep
    default: .recovery
    }
}

/// A status word as a soft capsule.
struct PTStatusPill: View {
    let status: TestStatus
    var body: some View { PCStatusPill(status.text, hue: ptHue(status)) }
}

/// A status as a small tinted glyph — the colour and the shape carry it, the words go to VoiceOver.
struct PTStatusIcon: View {
    let status: TestStatus
    var body: some View {
        Image(systemName: status.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(ptHue(status).text)
            .accessibilityLabel(status.text)
    }
}

/// One key reading under the figure: a small icon, a one-word label, the value, a state dot. The full label and the
/// status words live in the accessibility label.
struct PTReading<Icon: View>: View {
    let label: String
    let value: String
    var unit: String? = nil
    var status: TestStatus? = nil
    var arrow: (up: Bool, color: Color)? = nil
    var fullLabel: String? = nil
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        let hue = status.map(ptHue)
        HStack(alignment: .center, spacing: 10) {
            icon().frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).pcLabel().lineLimit(1).minimumScaleFactor(0.8)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value).font(PCFont.number(24, .semibold, relativeTo: .title3)).foregroundStyle(hue?.text ?? PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if let unit { Text(unit).font(.system(.footnote, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3).lineLimit(1) }
                    if let hue, status?.icon == "exclamationmark.circle.fill" || status?.icon == "checkmark.circle.fill" {
                        Circle().fill(hue.strong).frame(width: 7, height: 7).accessibilityHidden(true)
                    }
                    if let arrow {
                        Image(systemName: arrow.up ? "arrow.up.right" : "arrow.down.right").font(.footnote.weight(.bold))
                            .foregroundStyle(arrow.color).accessibilityHidden(true)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(fullLabel ?? label): \(value)" + (unit.map { " \($0)" } ?? "") + (status.map { ", \($0.text)" } ?? ""))
    }
}

/// Fourteen nights as soft bars in the sleep hue, the usual length as a faint strip, the last night lit. A missing
/// night is a dotted stub, never a zero bar.
struct PTNightBars: View {
    let nights: [Double?]
    let band: ClosedRange<Double>?

    var body: some View {
        Canvas { ctx, size in
            guard !nights.isEmpty else { return }
            let vs = nights.compactMap { $0 } + (band.map { [$0.lowerBound, $0.upperBound] } ?? [])
            let hi = (vs.max() ?? 480) * 1.12
            func y(_ v: Double) -> CGFloat { size.height * CGFloat(1 - v / max(hi, 1)) }
            let slot = size.width / CGFloat(nights.count)
            let w = max(slot * 0.56, 3)
            if let band {
                let top = y(band.upperBound), bottom = y(band.lowerBound)
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: max(bottom - top, 1)), cornerRadius: 4),
                         with: .color(PC.sleep.opacity(0.16)))
            }
            for (i, v) in nights.enumerated() {
                let x = slot * CGFloat(i) + (slot - w) / 2
                guard let v else {
                    ctx.stroke(Path { p in
                        p.move(to: CGPoint(x: x + w / 2, y: size.height - 2)); p.addLine(to: CGPoint(x: x + w / 2, y: size.height - 12))
                    }, with: .color(PC.ink3), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1.5, 3]))
                    continue
                }
                let rect = CGRect(x: x, y: y(v), width: w, height: size.height - y(v))
                let last = i == nights.count - 1
                ctx.fill(Path(roundedRect: rect, cornerRadius: w / 2), with: .color(last ? PC.sleep : PC.sleep.opacity(0.42)))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A read-only reading card for one metric of a group: glyph seat and title, the value, its status, a quiet trend.
struct PTMetricTile: View {
    let metric: TestState.Metric

    var body: some View {
        let hue = ptMetricHue(metric.id)
        PCWell(padding: 16, radius: PC.tileRadius) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    PCGlyphSeat(metric.icon, hue: hue, size: 34)
                    Text(metric.title).font(PCFont.bodyStrong).foregroundStyle(PC.ink2).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(metric.value ?? "–").font(PCFont.number(34, .semibold, relativeTo: .title)).foregroundStyle(PC.ink)
                        .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                    if metric.value != nil {
                        Text(metric.unit).font(.system(.footnote, design: .rounded).weight(.medium)).foregroundStyle(PC.ink3)
                    }
                }
                if let s = metric.status { PTStatusIcon(status: s) }
                if metric.series.compactMap({ $0 }).count > 1 {
                    PCSpark(values: metric.series, hue: hue).frame(height: 56)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metric.accessibility)
    }
}

/// One group of measurements: a bare head, a free carousel of reading cards — or one quiet line when nothing was measured.
struct PTMetricGroup: View {
    let group: TestState.Group

    var body: some View {
        VStack(alignment: .leading, spacing: PC.gap) {
            PCGroupHead(group.title)
            if group.metrics.contains(where: \.measured) {
                PCCarousel(items: group.metrics, pageWidthFraction: 0.78) { PTMetricTile(metric: $0) }
            } else {
                PCWell {
                    Text(group.empty).font(PCFont.body).foregroundStyle(PC.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
