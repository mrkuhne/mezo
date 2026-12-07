import SwiftUI

/// Which side of the usual band lights the curve.
public enum VKHighlight: Sendable { case above, below, outside }

/// The kit's curve (spec §11 „the orange striping"): a quiet blue-grey base line, the usual band as a faint strip in the
/// hue, and wherever the line leaves the band it is redrawn in the hue over a soft glow. The last point is a lit dot.
/// Gaps stay gaps. `band` nil draws the line without a strip or highlights.
public struct VKGlowLine: View {
    let values: [Double?]
    let band: ClosedRange<Double>?
    let hue: Color
    var highlight: VKHighlight
    var lineWidth: CGFloat
    public init(values: [Double?], band: ClosedRange<Double>?, hue: Color, highlight: VKHighlight = .outside,
                lineWidth: CGFloat = 2.2) {
        self.values = values; self.band = band; self.hue = hue; self.highlight = highlight; self.lineWidth = lineWidth
    }

    public var body: some View {
        Canvas { ctx, size in
            let vs = values.compactMap { $0 }
            guard vs.count > 1 else { return }
            let vmin = vs.min() ?? 0, vmax = vs.max() ?? 1
            let b = band ?? vmin...max(vmax, vmin + 1)
            let w = max(b.upperBound - b.lowerBound, (vmax - vmin) * 0.2, 0.0001)
            let lo = min(b.lowerBound - w * 0.9, vmin - w * 0.1)
            let hi = max(b.upperBound + w * 0.9, vmax + w * 0.1)
            let inset: CGFloat = 6
            func y(_ v: Double) -> CGFloat { inset + (size.height - inset * 2) * CGFloat(1 - (v - lo) / (hi - lo)) }
            func x(_ i: Int) -> CGFloat { inset + (size.width - inset * 2) * CGFloat(i) / CGFloat(max(values.count - 1, 1)) }
            let top = y(b.upperBound), bottom = y(b.lowerBound)
            if band != nil {
                ctx.fill(Path(roundedRect: CGRect(x: 0, y: top, width: size.width, height: max(bottom - top, 1)), cornerRadius: 5),
                         with: .color(hue.opacity(0.13)))
            }
            var segs: [[CGPoint]] = [[]]
            for (i, v) in values.enumerated() {
                if let v { segs[segs.count - 1].append(CGPoint(x: x(i), y: y(v))) }
                else if !segs[segs.count - 1].isEmpty { segs.append([]) }
            }
            let paths = segs.filter { $0.count > 1 }.map(vkSmoothPath)
            let style = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            for p in paths { ctx.stroke(p, with: .color(VK.curveBase), style: style) }
            if band != nil {
                var region = Path()
                if highlight != .below { region.addRect(CGRect(x: 0, y: 0, width: size.width, height: top)) }
                if highlight != .above { region.addRect(CGRect(x: 0, y: bottom, width: size.width, height: size.height - bottom)) }
                var glow = ctx
                glow.clip(to: region)
                glow.addFilter(.blur(radius: 6))
                for p in paths { glow.stroke(p, with: .color(hue.opacity(0.9)), style: StrokeStyle(lineWidth: lineWidth * 3, lineCap: .round)) }
                var crisp = ctx
                crisp.clip(to: region)
                for p in paths { crisp.stroke(p, with: .color(hue), style: style) }
            }
            if values.last.flatMap({ $0 }) != nil, let last = segs.last(where: { !$0.isEmpty })?.last {
                var halo = ctx
                halo.addFilter(.blur(radius: 5))
                halo.fill(Path(ellipseIn: CGRect(x: last.x - 9, y: last.y - 9, width: 18, height: 18)), with: .color(hue.opacity(0.7)))
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(hue))
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - 2.2, y: last.y - 2.2, width: 4.4, height: 4.4)), with: .color(.white))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A smooth path through the points (midpoint quadratic curves).
public func vkSmoothPath(_ pts: [CGPoint]) -> Path {
    var p = Path()
    guard pts.count > 1 else { return p }
    p.move(to: pts[0])
    for i in 1..<pts.count {
        let a = pts[i - 1], b = pts[i]
        p.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
    }
    p.addLine(to: pts[pts.count - 1])
    return p
}

/// A trend card: today's value and its status on the left, the curve with your usual band on the right.
/// Fewer than two values → no curve, „Még nincs elég adat".
public struct VKTrendCard: View {
    let icon: String
    let title: String
    let value: String?
    let unit: String
    let status: (text: String, color: Color, icon: String)?
    let series: [Double?]
    let band: ClosedRange<Double>?
    let hue: Color
    let accessibility: String
    public init(icon: String, title: String, value: String?, unit: String,
                status: (text: String, color: Color, icon: String)?, series: [Double?], band: ClosedRange<Double>?,
                hue: Color, accessibility: String) {
        self.icon = icon; self.title = title; self.value = value; self.unit = unit; self.status = status
        self.series = series; self.band = band; self.hue = hue; self.accessibility = accessibility
    }
    private var enough: Bool { series.compactMap { $0 }.count > 1 }
    public var body: some View {
        VKCard {
            VStack(alignment: .leading, spacing: 8) {
                VKCardHead(icon: icon, title: title, arrow: false)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 10) {
                        figures.fixedSize()
                        Spacer(minLength: 0)
                        chart.frame(width: 150, height: 70)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        figures
                        chart.frame(height: 70)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
    }

    @ViewBuilder private var figures: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let value {
                VKNumber(value, unit: unit)
            } else {
                Text("Nincs mai adat").font(.title2.weight(.semibold)).foregroundStyle(VK.ink3)
            }
            if let status { VKStatus(status.text, color: status.color, icon: status.icon) }
        }
    }

    @ViewBuilder private var chart: some View {
        if enough {
            VKGlowLine(values: series, band: band, hue: hue)
        } else {
            Text("Még nincs elég adat").font(.footnote).foregroundStyle(VK.ink3)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// A small value card of a score page: glyph + title, a hairline, the value, how it sits against your normal, and
/// what your normal is.
public struct VKValueCard: View {
    let icon: String
    let title: String
    let value: String?
    let unit: String
    let delta: String?
    let deltaColor: Color
    let note: String
    public init(icon: String, title: String, value: String?, unit: String, delta: String?, deltaColor: Color, note: String) {
        self.icon = icon; self.title = title; self.value = value; self.unit = unit; self.delta = delta
        self.deltaColor = deltaColor; self.note = note
    }
    public var body: some View {
        VKCard(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: icon).font(.footnote.weight(.semibold)).foregroundStyle(VK.ink3).accessibilityHidden(true)
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(VK.ink2).lineLimit(2).minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                Rectangle().fill(VK.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(value ?? "–").font(.system(.title, design: .rounded).weight(.semibold)).monospacedDigit()
                            .foregroundStyle(value == nil ? VK.ink3 : VK.ink).lineLimit(1).minimumScaleFactor(0.6)
                        Text(unit).font(.headline).foregroundStyle(VK.ink3)
                    }
                    if let delta {
                        Text(delta).font(.caption.weight(.semibold)).foregroundStyle(deltaColor)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(note).font(.caption).foregroundStyle(VK.ink3).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
