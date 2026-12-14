import SwiftUI

// ATLAS · Fényasztal: the instruments — arc dial, ring, bars, spark line, progress, stat, check row, dots.
// All of them are cyan light on a faint track; a tone other than `.normal` is a signal.

/// The tick marks around a dial (270°, opening at the bottom).
struct FATicks: Shape {
    var count: Int = 27
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
        for i in 0...count {
            let a = (135 + 270 * Double(i) / Double(count)) * .pi / 180
            let long = i % 9 == 0
            let r0 = R - (long ? 5 : 3)
            p.move(to: CGPoint(x: c.x + cos(a) * r0, y: c.y + sin(a) * r0))
            p.addLine(to: CGPoint(x: c.x + cos(a) * R, y: c.y + sin(a) * R))
        }
        return p
    }
}

/// The arc dial: a 270° track, the value as a lit arc sweeping in, an optional target band on the rim, and
/// whatever stands in the middle (a big thin number).
public struct FAGauge<Center: View>: View {
    var value: Double?
    var band: ClosedRange<Double>?
    var tone: FATone
    var lineWidth: CGFloat
    var ticks: Bool
    @ViewBuilder var center: Center
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(value: Double?, band: ClosedRange<Double>? = nil, tone: FATone = .normal, lineWidth: CGFloat = 6,
                ticks: Bool = true, @ViewBuilder center: () -> Center) {
        self.value = value; self.band = band; self.tone = tone; self.lineWidth = lineWidth; self.ticks = ticks
        self.center = center()
    }

    private var target: Double { min(max(value ?? 0, 0), 1) }

    public var body: some View {
        let inset: CGFloat = ticks ? 8 : lineWidth / 2
        ZStack {
            if ticks { FATicks().stroke(FA.line, lineWidth: 1) }
            Circle().trim(from: 0, to: 0.75)
                .stroke(FA.track, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(135)).padding(inset)
            if let band {
                Circle().trim(from: 0.75 * min(max(band.lowerBound, 0), 1), to: 0.75 * min(max(band.upperBound, 0), 1))
                    .stroke(FA.ok.opacity(0.8), style: StrokeStyle(lineWidth: 2, lineCap: .butt))
                    .rotationEffect(.degrees(135)).padding(inset + lineWidth / 2 + 3)
            }
            if value != nil {
                Circle().trim(from: 0, to: max(0.75 * shown, 0.0001))
                    .stroke(LinearGradient(colors: [FA.lightDeep, tone.color, tone == .normal ? FA.lightHi : tone.color],
                                           startPoint: .bottomLeading, endPoint: .topTrailing),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(135)).padding(inset)
                    .shadow(color: tone == .normal ? FA.glow(0.55) : tone.color.opacity(0.4), radius: 4)
            }
            center
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { withAnimation(reduceMotion ? nil : FAMotion.gauge) { shown = target } }
        .onChange(of: target) { _, v in withAnimation(reduceMotion ? nil : FAMotion.gauge) { shown = v } }
    }
}

/// A thin full ring: n of m, or a share.
public struct FARing<Center: View>: View {
    var value: Double?
    var tone: FATone
    var lineWidth: CGFloat
    @ViewBuilder var center: Center
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(value: Double?, tone: FATone = .normal, lineWidth: CGFloat = 3, @ViewBuilder center: () -> Center) {
        self.value = value; self.tone = tone; self.lineWidth = lineWidth; self.center = center()
    }
    private var target: Double { min(max(value ?? 0, 0), 1) }
    public var body: some View {
        ZStack {
            Circle().stroke(FA.track, lineWidth: lineWidth)
            Circle().trim(from: 0, to: max(shown, 0.0001))
                .stroke(tone.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: tone == .normal ? FA.glow(0.5) : tone.color.opacity(0.35), radius: 3)
                .opacity(value == nil ? 0 : 1)
            center
        }
        .padding(lineWidth / 2)
        .aspectRatio(1, contentMode: .fit)
        .onAppear { withAnimation(reduceMotion ? nil : FAMotion.gauge) { shown = target } }
        .onChange(of: target) { _, v in withAnimation(reduceMotion ? nil : FAMotion.gauge) { shown = v } }
    }
}

/// The concentric rings around a state glyph (the reference's lock): calm rings, the inner one lit by the tone.
public struct FAHalo: View {
    let icon: String
    var tone: FATone
    public init(icon: String, tone: FATone = .normal) { self.icon = icon; self.tone = tone }
    public var body: some View {
        ZStack {
            Circle().stroke(FA.lineSoft, lineWidth: 1)
            Circle().stroke(FA.line, lineWidth: 1).padding(7)
            Circle().stroke(tone.color.opacity(0.9), lineWidth: 1.6).padding(14)
                .shadow(color: tone == .nodata ? .clear : tone.color.opacity(0.5), radius: 5)
            Circle().fill(tone.color.opacity(0.10)).padding(15)
            Image(systemName: icon).font(.system(size: 20, weight: .light)).foregroundStyle(tone.color)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Rising bars. `nil` is a missing value (a faint stub); the highlighted bar is the lit one.
public struct FABars: View {
    var values: [Double?]
    var highlight: Int?
    var dashed: Set<Int>
    var maxValue: Double?
    var tone: FATone
    var spacing: CGFloat
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(_ values: [Double?], highlight: Int? = nil, dashed: Set<Int> = [], maxValue: Double? = nil,
                tone: FATone = .normal, spacing: CGFloat = 3) {
        self.values = values; self.highlight = highlight; self.dashed = dashed; self.maxValue = maxValue
        self.tone = tone; self.spacing = spacing
    }
    public var body: some View {
        let top = max(maxValue ?? values.compactMap { $0 }.max() ?? 1, 0.0001)
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: spacing) {
                ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                    let h = v.map { max(geo.size.height * min($0 / top, 1), 2) } ?? 2
                    let lit = highlight == nil || highlight == i
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(dashed.contains(i) ? AnyShapeStyle(tone.color.opacity(0.18))
                              : AnyShapeStyle(LinearGradient(colors: [FA.lightDeep.opacity(lit ? 0.9 : 0.45),
                                                                      tone.color.opacity(lit ? 1 : 0.5)],
                                                             startPoint: .bottom, endPoint: .top)))
                        .overlay {
                            if dashed.contains(i) {
                                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                    .strokeBorder(tone.color.opacity(0.8), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                            }
                        }
                        .frame(height: grown || reduceMotion ? h : 2)
                        .opacity(v == nil ? 0.35 : 1)
                        .shadow(color: highlight == i ? FA.glow(0.6) : .clear, radius: 4)
                        .animation(reduceMotion ? nil : FAMotion.gauge.delay(Double(i) * 0.018), value: grown)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .onAppear { grown = true }
        .accessibilityHidden(true)
    }
}

/// A spark line over the reader's own usual band, the last point lit.
public struct FASpark: View {
    var values: [Double]
    var band: ClosedRange<Double>?
    var tone: FATone
    var dashedFrom: Int?
    public init(_ values: [Double], band: ClosedRange<Double>? = nil, tone: FATone = .normal, dashedFrom: Int? = nil) {
        self.values = values; self.band = band; self.tone = tone; self.dashedFrom = dashedFrom
    }
    public var body: some View {
        Canvas { ctx, size in
            guard values.count > 1 else { return }
            var lo = values.min() ?? 0, hi = values.max() ?? 1
            if let band { lo = min(lo, band.lowerBound); hi = max(hi, band.upperBound) }
            let span = max(hi - lo, 0.0001), pad: CGFloat = 4
            func pt(_ i: Int) -> CGPoint {
                CGPoint(x: pad + (size.width - 2 * pad) * CGFloat(i) / CGFloat(values.count - 1),
                        y: pad + (size.height - 2 * pad) * CGFloat(1 - (values[i] - lo) / span))
            }
            if let band {
                let y0 = pad + (size.height - 2 * pad) * CGFloat(1 - (band.upperBound - lo) / span)
                let y1 = pad + (size.height - 2 * pad) * CGFloat(1 - (band.lowerBound - lo) / span)
                ctx.fill(Path(CGRect(x: 0, y: y0, width: size.width, height: max(y1 - y0, 1))), with: .color(FA.track))
            }
            let split = dashedFrom.map { min(max($0, 1), values.count - 1) } ?? values.count - 1
            var solid = Path(); solid.move(to: pt(0))
            for i in 1...split { solid.addLine(to: pt(i)) }
            ctx.stroke(solid, with: .color(tone.color), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            if split < values.count - 1 {
                var dash = Path(); dash.move(to: pt(split))
                for i in (split + 1)..<values.count { dash.addLine(to: pt(i)) }
                ctx.stroke(dash, with: .color(tone.color.opacity(0.7)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [3, 3]))
            }
            let last = pt(split)
            ctx.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(tone.color.opacity(0.25)))
            ctx.fill(Path(ellipseIn: CGRect(x: last.x - 2.5, y: last.y - 2.5, width: 5, height: 5)), with: .color(tone.color))
        }
        .accessibilityHidden(true)
    }
}

/// A thin level: the lit part of a track, with an optional marker (a target).
public struct FAProgress: View {
    var value: Double
    var marker: Double?
    var band: ClosedRange<Double>?
    var tone: FATone
    var color: Color?
    var height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// `band` is the zone the value should sit in, drawn on the track with a tick at each end — it replaces a
    /// written goal such as „Mai cél 20–40 %".
    public init(_ value: Double, marker: Double? = nil, band: ClosedRange<Double>? = nil, tone: FATone = .normal,
                color: Color? = nil, height: CGFloat = 4) {
        self.value = value; self.marker = marker; self.band = band; self.tone = tone; self.color = color; self.height = height
    }
    public var body: some View {
        let c = color ?? tone.color
        GeometryReader { geo in
            let w = geo.size.width
            let lo = min(max(band?.lowerBound ?? 0, 0), 1), hi = min(max(band?.upperBound ?? 0, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(FA.track)
                if band != nil {
                    Capsule().fill(FA.light.opacity(0.22)).frame(width: max(w * (hi - lo), height)).offset(x: w * lo)
                }
                Capsule().fill(c).frame(width: max(w * min(max(value, 0), 1), value > 0 ? height : 0))
                    .shadow(color: c.opacity(0.5), radius: 3)
                if band != nil {
                    ForEach([lo, hi], id: \.self) { x in
                        Capsule().fill(FA.ink.opacity(0.75)).frame(width: 1.2, height: height + 5).offset(x: w * x - 0.6)
                    }
                }
                if let marker {
                    Rectangle().fill(FA.ink).frame(width: 1.5, height: height + 6)
                        .offset(x: geo.size.width * min(max(marker, 0), 1) - 0.75)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: height + 6)
        .animation(reduceMotion ? nil : FAMotion.gauge, value: value)
        .accessibilityHidden(true)
    }
}

/// A label over a value with its unit (the reference's „Сутки 12.6 кВт·ч").
public struct FAStat: View {
    let label: String
    let value: String
    var unit: String?
    var tone: FATone
    var size: CGFloat
    public init(_ label: String, _ value: String, unit: String? = nil, tone: FATone = .normal, size: CGFloat = 17) {
        self.label = label; self.value = value; self.unit = unit; self.tone = tone; self.size = size
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).faMicro().lineLimit(1).minimumScaleFactor(0.7)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(FAFont.num(size, .regular, relativeTo: .body)).monospacedDigit()
                    .foregroundStyle(tone == .normal ? FA.ink : tone.color)
                    .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
                if let unit { Text(unit).font(FAFont.caption).foregroundStyle(FA.ink3).lineLimit(1) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value) \(unit ?? "")")
    }
}

/// A big thin readout with its unit.
public struct FAReadout: View {
    let value: String
    var unit: String?
    var size: CGFloat
    var tone: FATone
    public init(_ value: String, unit: String? = nil, size: CGFloat = 34, tone: FATone = .normal) {
        self.value = value; self.unit = unit; self.size = size; self.tone = tone
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value).font(FAFont.num(size, .light, relativeTo: .largeTitle)).monospacedDigit()
                .foregroundStyle(tone == .normal ? FA.ink : tone.color)
                .lineLimit(1).minimumScaleFactor(0.5).contentTransition(.numericText())
            if let unit { Text(unit).font(FAFont.num(size * 0.42, .regular, relativeTo: .body)).foregroundStyle(FA.light).lineLimit(1) }
        }
    }
}

/// One line of state: a mark and what it says (the reference's „Дом под охраной").
public struct FACheckRow: View {
    public enum Mark: Sendable { case ok, warn, alert, idle, now }
    let text: String
    var mark: Mark
    var trailing: String?
    public init(_ text: String, mark: Mark = .ok, trailing: String? = nil) {
        self.text = text; self.mark = mark; self.trailing = trailing
    }
    private var symbol: String {
        switch mark {
        case .ok: "checkmark.circle.fill"
        case .warn: "exclamationmark.circle.fill"
        case .alert: "xmark.circle.fill"
        case .idle: "circle"
        case .now: "circle.dotted.circle"
        }
    }
    private var color: Color {
        switch mark {
        case .ok: FA.ok
        case .warn: FA.warm
        case .alert: FA.alert
        case .idle: FA.ink3
        case .now: FA.light
        }
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).font(.system(size: 14, weight: .regular)).foregroundStyle(color).accessibilityHidden(true)
            Text(text).font(FAFont.body).foregroundStyle(mark == .idle ? FA.ink2 : FA.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let trailing { Text(trailing).font(FAFont.caption).foregroundStyle(FA.ink2).monospacedDigit().lineLimit(1) }
        }
    }
}

/// A row of dots: so many of so many lit; an optional second series in the second light.
public struct FADots: View {
    var total: Int
    var lit: Int
    var second: Int
    var current: Int?
    var size: CGFloat
    public init(total: Int, lit: Int, second: Int = 0, current: Int? = nil, size: CGFloat = 6) {
        self.total = total; self.lit = lit; self.second = second; self.current = current; self.size = size
    }
    public var body: some View {
        HStack(spacing: size * 0.6) {
            ForEach(0..<max(total, 0), id: \.self) { i in
                Circle()
                    .fill(i < lit ? FA.light : i < lit + second ? FA.second : FA.track)
                    .frame(width: size, height: size)
                    .overlay { if current == i { Circle().stroke(FA.lightHi, lineWidth: 1.2).padding(-2.5) } }
                    .shadow(color: i < lit ? FA.glow(0.5) : .clear, radius: 2)
            }
        }
        .accessibilityHidden(true)
    }
}
