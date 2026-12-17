import SwiftUI

// MARK: - text pieces

/// The micro label: uppercase, tracked, small.
public struct ZMLabel: View {
    let text: String
    let ink: ZMInk
    public init(_ text: String, ink: ZMInk = .tertiary) { self.text = text; self.ink = ink }
    public var body: some View {
        Text(text.uppercased(with: Locale(identifier: "hu_HU")))
            .font(.zmLabel).tracking(1.4).lineLimit(1).minimumScaleFactor(0.8)
            .zmInk(ink)
    }
}

/// The thin numeral: light weight, monospaced digits, scales with Dynamic Type, animates as text when it changes.
public struct ZMNumeral: View {
    let text: String
    let unit: String?
    @ScaledMetric private var size: CGFloat
    public init(_ text: String, unit: String? = nil, size: CGFloat = 52) {
        self.text = text; self.unit = unit; _size = ScaledMetric(wrappedValue: size, relativeTo: .largeTitle)
    }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(text)
                .font(.system(size: size, weight: .light).monospacedDigit())
                .contentTransition(.numericText())
                .zmInk(.primary)
            if let unit {
                Text(unit).font(.subheadline.weight(.medium)).zmInk(.secondary)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.55)
        .animation(ZMMotion.numeric, value: text)
    }
}

/// Atlas's own interpretation: a serif italic line with the frost mark (one per tile at most).
public struct ZMVoice: View {
    let text: String
    let large: Bool
    public init(_ text: String, large: Bool = false) { self.text = text; self.large = large }
    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            ZMGlyphView(.atlas, size: large ? 16 : 13, weight: 1.3).zmInk(.accent)
                .alignmentGuide(.firstTextBaseline) { d in d[.bottom] - 2 }
            Text(text).font(large ? .zmVoiceLarge : .zmVoice).zmInk(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - coin

/// The signature instrument: a round number coin with an optional progress ring and a label under it.
public struct ZMCoin: View {
    public enum Style: Sendable { case outline, filled, accent }
    let value: String
    let label: String?
    let progress: Double?
    let style: Style
    let size: CGFloat
    let ringColor: Color?
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    public init(_ value: String, label: String? = nil, progress: Double? = nil, style: Style = .outline,
                size: CGFloat = 64, ring: Color? = nil) {
        self.value = value; self.label = label; self.progress = progress; self.style = style; self.size = size
        self.ringColor = ring
    }

    public var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(fill)
                Circle().strokeBorder(stroke, lineWidth: 1)
                if let progress {
                    Circle().inset(by: 3)
                        .trim(from: 0, to: shown ? min(max(progress, 0), 1) : 0)
                        .stroke(ringColor ?? ZM.accent(onSlate: onSlate, topic: topic),
                                style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                Text(value)
                    .font(.system(size: size * 0.36, weight: .light).monospacedDigit())
                    .foregroundStyle(text)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .padding(.horizontal, size * 0.14)
                    .contentTransition(.numericText())
            }
            .frame(width: size, height: size)
            if let label {
                Text(label).font(.caption2.weight(.medium)).zmInk(.secondary).lineLimit(2)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { shown = true } }
        .animation(ZMMotion.numeric, value: value)
        .animation(ZMMotion.component, value: progress)
    }

    private var fill: Color {
        switch style {
        case .outline: onSlate ? .white.opacity(0.06) : ZM.sunk.opacity(0.6)
        case .filled: onSlate ? ZM.onSlate.opacity(0.12) : ZM.slateA
        case .accent: ZM.glacier
        }
    }
    private var stroke: Color {
        switch style {
        case .outline: onSlate ? ZM.onSlate2.opacity(0.5) : ZM.frost
        case .filled, .accent: .clear
        }
    }
    private var text: Color {
        switch style {
        case .outline: ZM.ink(.primary, onSlate: onSlate)
        case .filled: onSlate ? ZM.onSlate : ZM.onSlate
        case .accent: ZM.onSlate
        }
    }
}

// MARK: - tick dial

/// A 0…max tick dial (the reference's clock face): 48 ticks round, lit up to the value, an optional target band as a
/// thin outer arc, the value as a thin numeral in the middle. `over` lights a marker past the end.
public struct ZMDial: View {
    let value: Double?
    let max: Double
    let band: ClosedRange<Double>?
    let text: String
    let word: String?
    let size: CGFloat
    let tint: Color?
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    public init(value: Double?, max: Double = 100, band: ClosedRange<Double>? = nil, text: String? = nil,
                word: String? = nil, size: CGFloat = 140, tint: Color? = nil) {
        self.value = value; self.max = max; self.band = band
        self.text = text ?? value.map { "\(Int($0.rounded()))" } ?? "–"
        self.word = word; self.size = size; self.tint = tint
    }

    private var fraction: Double { guard let value, max > 0 else { return 0 }; return Swift.min(Swift.max(value / max, 0), 1) }
    private var lit: Color { tint ?? ZM.accent(onSlate: onSlate, topic: topic) }
    private var dim: Color { onSlate ? ZM.onSlate2.opacity(0.35) : ZM.frost }

    public var body: some View {
        ZStack {
            ZMTickRing(count: 48, fraction: 1).stroke(dim, style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            ZMTickRing(count: 48, fraction: shown ? fraction : 0).stroke(lit, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            if let band, max > 0 {
                Circle().inset(by: -4)
                    .trim(from: Swift.min(band.lowerBound / max, 1), to: Swift.min(band.upperBound / max, 1))
                    .stroke(lit.opacity(0.55), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            if let value, value > max {
                Circle().fill(ZM.watch).frame(width: 7, height: 7).offset(y: -(size / 2 + 4))
            }
            VStack(spacing: 0) {
                Text(text)
                    .font(.system(size: size * 0.30, weight: .light).monospacedDigit())
                    .zmInk(.primary).contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.5)
                if let word { Text(word).font(.caption2.weight(.medium)).zmInk(.secondary).lineLimit(1) }
            }
            .padding(size * 0.18)
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { shown = true } }
        .animation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce), value: fraction)
        .animation(ZMMotion.numeric, value: text)
    }
}

/// Radial ticks on a ring, drawn up to `fraction` (animatable).
public struct ZMTickRing: Shape {
    var count: Int
    var fraction: Double
    public init(count: Int, fraction: Double) { self.count = count; self.fraction = fraction }
    public var animatableData: Double { get { fraction } set { fraction = newValue } }
    public func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let n = Int((Double(count) * fraction).rounded(.up))
        for i in 0..<min(n, count) {
            let a = Double(i) / Double(count) * 2 * .pi - .pi / 2
            let long = i % 4 == 0
            let r0 = r - (long ? 9 : 6)
            p.move(to: CGPoint(x: c.x + cos(a) * r0, y: c.y + sin(a) * r0))
            p.addLine(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        return p
    }
}

// MARK: - line chart

/// A hairline line chart: values left→right (nil = a gap), an optional band, the last point as a dot. Draws in once.
public struct ZMSpark: View {
    let values: [Double?]
    let band: ClosedRange<Double>?
    let tint: Color?
    let dashedFrom: Int?
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var drawn = false

    public init(_ values: [Double?], band: ClosedRange<Double>? = nil, tint: Color? = nil, dashedFrom: Int? = nil) {
        self.values = values; self.band = band; self.tint = tint; self.dashedFrom = dashedFrom
    }

    private var range: ClosedRange<Double> {
        var xs = values.compactMap { $0 }
        if let band { xs += [band.lowerBound, band.upperBound] }
        guard let lo = xs.min(), let hi = xs.max() else { return 0...1 }
        return lo == hi ? (lo - 1)...(hi + 1) : lo...hi
    }

    public var body: some View {
        GeometryReader { g in
            let r = range
            let w = g.size.width, h = g.size.height
            let n = max(values.count - 1, 1)
            let x = { (i: Int) in CGFloat(i) / CGFloat(n) * w }
            let y = { (v: Double) in h - CGFloat((v - r.lowerBound) / (r.upperBound - r.lowerBound)) * (h - 6) - 3 }
            let color = tint ?? ZM.accent(onSlate: onSlate, topic: topic)
            ZStack(alignment: .topLeading) {
                if let band {
                    Rectangle().fill(color.opacity(0.10))
                        .frame(height: max(y(band.lowerBound) - y(band.upperBound), 1))
                        .offset(y: y(band.upperBound))
                }
                Path { p in
                    var pen = false
                    for (i, v) in values.enumerated() {
                        guard let v else { pen = false; continue }
                        let pt = CGPoint(x: x(i), y: y(v))
                        if pen { p.addLine(to: pt) } else { p.move(to: pt); pen = true }
                    }
                }
                .trim(from: 0, to: drawn ? 1 : 0)
                .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                if let i = values.lastIndex(where: { $0 != nil }), let v = values[i] {
                    Circle().fill(color).frame(width: 7, height: 7)
                        .position(x: x(i), y: y(v)).opacity(drawn ? 1 : 0)
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { drawn = true } }
    }
}

/// Thin vertical bars (a week, a block): fractions 0…1, one highlighted index, optional labels under.
public struct ZMBars: View {
    let values: [Double]
    let highlight: Int?
    let labels: [String]?
    let dashed: Set<Int>
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var grown = false
    public init(_ values: [Double], highlight: Int? = nil, labels: [String]? = nil, dashed: Set<Int> = []) {
        self.values = values; self.highlight = highlight; self.labels = labels; self.dashed = dashed
    }
    public var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(values.indices, id: \.self) { i in
                VStack(spacing: 4) {
                    GeometryReader { g in
                        VStack { Spacer(minLength: 0)
                            Group {
                                if dashed.contains(i) {
                                    Capsule().strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                                        .foregroundStyle(ZM.ink(.tertiary, onSlate: onSlate))
                                } else {
                                    Capsule().fill(i == highlight ? ZM.accent(onSlate: onSlate, topic: topic)
                                                   : ZM.ink(.secondary, onSlate: onSlate).opacity(i < (highlight ?? values.count) ? 0.45 : 0.18))
                                }
                            }
                            .frame(height: max(6, g.size.height * (grown ? min(max(values[i], 0), 1) : 0.05)))
                        }
                    }
                    if let labels, labels.indices.contains(i) {
                        Text(labels[i]).font(.caption2.weight(i == highlight ? .bold : .regular))
                            .zmInk(i == highlight ? .primary : .tertiary).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { grown = true } }
    }
}

/// A row of small ticks lit up to `fraction` (steps, macros, a level).
public struct ZMTicks: View {
    let fraction: Double
    let count: Int
    let tint: Color?
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    public init(_ fraction: Double, count: Int = 24, tint: Color? = nil) { self.fraction = fraction; self.count = count; self.tint = tint }
    public var body: some View {
        let lit = Int((min(max(fraction, 0), 1) * Double(count)).rounded())
        HStack(spacing: 2.5) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(i < lit ? (tint ?? ZM.accent(onSlate: onSlate, topic: topic))
                               : (onSlate ? ZM.onSlate2.opacity(0.3) : ZM.frost))
                    .frame(width: 2.5)
            }
        }
        .frame(height: 14)
        .animation(ZMMotion.component, value: lit)
        .accessibilityHidden(true)
    }
}

/// A thin horizontal meter with an optional limit tick (goals: reach / do-not-exceed).
public struct ZMMeter: View {
    let fraction: Double
    let limit: Double?
    let tint: Color?
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    public init(_ fraction: Double, limit: Double? = nil, tint: Color? = nil) { self.fraction = fraction; self.limit = limit; self.tint = tint }
    public var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(onSlate ? ZM.onSlate2.opacity(0.3) : ZM.frost)
                Capsule().fill(tint ?? ZM.accent(onSlate: onSlate, topic: topic))
                    .frame(width: max(4, g.size.width * min(max(fraction, 0), 1)))
                if let limit {
                    Rectangle().fill(ZM.ink(.primary, onSlate: onSlate)).frame(width: 1.5, height: 10)
                        .offset(x: g.size.width * min(max(limit, 0), 1))
                }
            }
        }
        .frame(height: 5)
        .animation(ZMMotion.component, value: fraction)
        .accessibilityHidden(true)
    }
}

// MARK: - controls

/// Capsule buttons: primary (glacier), quiet (outline), onSlate (milk on a slate tile).
public struct ZMButton: View {
    public enum Kind: Sendable { case primary, quiet, onSlate }
    let title: String
    let glyph: ZMGlyph?
    let kind: Kind
    let busy: Bool
    let action: () -> Void
    public init(_ title: String, glyph: ZMGlyph? = nil, kind: Kind = .primary, busy: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.glyph = glyph; self.kind = kind; self.busy = busy; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if busy { ProgressView().controlSize(.small).tint(fg) }
                else if let glyph { ZMGlyphView(glyph, size: 16, weight: 1.8) }
                Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(fg)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background { bg }
            .contentShape(Capsule())
        }
        .buttonStyle(ZMPressStyle())
        .disabled(busy)
    }
    private var fg: Color {
        switch kind { case .primary: ZM.onSlate; case .quiet: ZM.ink; case .onSlate: ZM.slateA }
    }
    @ViewBuilder private var bg: some View {
        switch kind {
        case .primary: Capsule().fill(ZM.glacier)
        case .quiet: Capsule().strokeBorder(ZM.frost, lineWidth: 1).background(Capsule().fill(ZM.milk.opacity(0.6)))
        case .onSlate: Capsule().fill(ZM.onSlate)
        }
    }
}

/// A small chip (a tag or a toggle).
public struct ZMChip: View {
    let text: String
    let on: Bool
    let dot: Color?
    public init(_ text: String, on: Bool = false, dot: Color? = nil) { self.text = text; self.on = on; self.dot = dot }
    @Environment(\.zmOnSlate) private var onSlate
    public var body: some View {
        HStack(spacing: 6) {
            if let dot { Circle().fill(dot).frame(width: 6, height: 6) }
            Text(text).font(.caption.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(on ? ZM.onSlate : ZM.ink(.secondary, onSlate: onSlate))
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(on ? ZM.glacier : (onSlate ? Color.white.opacity(0.10) : ZM.sunk)))
    }
}

/// A two-way pill toggle (g / %, Hét / Hónap …).
public struct ZMPillToggle: View {
    let options: [String]
    @Binding var selection: Int
    public init(_ options: [String], selection: Binding<Int>) { self.options = options; _selection = selection }
    @Namespace private var ns
    public var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { i in
                Button { withAnimation(ZMMotion.component) { selection = i } } label: {
                    Text(options[i]).font(.caption.weight(.semibold))
                        .foregroundStyle(i == selection ? ZM.onSlate : ZM.ink2)
                        .padding(.horizontal, 12).frame(minHeight: 30)
                        .background {
                            if i == selection { Capsule().fill(ZM.glacier).matchedGeometryEffect(id: "pill", in: ns) }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(i == selection ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(ZM.sunk))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// A list row that opens something: glyph · title · value · chevron (only where a list is the right shape).
public struct ZMRowLink: View {
    let glyph: ZMGlyph?
    let title: String
    let value: String?
    let action: () -> Void
    public init(_ title: String, value: String? = nil, glyph: ZMGlyph? = nil, action: @escaping () -> Void) {
        self.title = title; self.value = value; self.glyph = glyph; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let glyph { ZMGlyphView(glyph, size: 20).zmInk(.accent) }
                Text(title).font(.subheadline.weight(.medium)).zmInk(.primary)
                Spacer(minLength: 8)
                if let value { Text(value).font(.subheadline).zmInk(.secondary).lineLimit(1) }
                ZMGlyphView(.chevron, size: 14, weight: 1.8).zmInk(.tertiary)
            }
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(ZMPressStyle(tick: false))
        .accessibilityElement(children: .combine)
    }
}

/// The section head of a board: a label on the left, an optional action on the right.
public struct ZMSectionHead: View {
    let title: String
    let action: (title: String, run: () -> Void)?
    public init(_ title: String, action: (title: String, run: () -> Void)? = nil) { self.title = title; self.action = action }
    public var body: some View {
        HStack {
            Text(title).font(.headline.weight(.semibold)).zmInk(.primary).accessibilityAddTraits(.isHeader)
            Spacer()
            if let action {
                Button(action: action.run) {
                    HStack(spacing: 4) {
                        Text(action.title).font(.subheadline.weight(.medium))
                        ZMGlyphView(.chevron, size: 12, weight: 1.8)
                    }
                    .zmInk(.accent).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 8)
    }
}
