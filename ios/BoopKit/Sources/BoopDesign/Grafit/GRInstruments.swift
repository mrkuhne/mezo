import SwiftUI

// Atlas — Graphite & Living Forms: the precision instruments (mezo-r36n9.419). Open arcs, rings, segment bars, dot
// lines and the week strip. Each draws a value it is given; none invents one. A missing value draws the bare groove.

/// The open gauge of the Ma page: an arc open at the bottom, the figure in its middle.
public struct GROpenGauge: View {
    private let value: Double?
    private let figure: String
    private let tone: GRTone
    private let size: CGFloat
    private static let start = 142.0, sweep = 256.0
    /// `value`: 0…1, nil while there is nothing to show.
    public init(value: Double?, figure: String, tone: GRTone, size: CGFloat = 104) {
        self.value = value; self.figure = figure; self.tone = tone; self.size = size
    }
    public var body: some View {
        let width = size * 0.085
        ZStack {
            GRArc(start: Self.start, sweep: Self.sweep)
                .stroke(GR.track, style: StrokeStyle(lineWidth: width, lineCap: .round))
            if let v = value.map({ min(max($0, 0), 1) }), v > 0.005 {
                GRArc(start: Self.start, sweep: Self.sweep * v)
                    .stroke(AngularGradient(colors: [tone.pale, tone.color], center: .center,
                                            startAngle: .degrees(Self.start), endAngle: .degrees(Self.start + Self.sweep * max(v, 0.15))),
                            style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            Text(figure).font(ATType.fixed(size * 0.36, .medium)).foregroundStyle(GR.ink)
                .minimumScaleFactor(0.6).lineLimit(1)
                .offset(y: size * 0.03)
        }
        .padding(width / 2)
        .frame(width: size, height: size * 0.86, alignment: .top)
        .accessibilityHidden(true)
    }
}

/// A half-circle instrument with a neutral range and a tick at the value.
public struct GRHalfGauge: View {
    private let value: Double?
    private let band: ClosedRange<Double>?
    private let figure: String
    private let tone: GRTone
    private let width: CGFloat
    /// `value` and `band` on the same 0…1 scale.
    public init(value: Double?, band: ClosedRange<Double>? = nil, figure: String, tone: GRTone, width: CGFloat = 132) {
        self.value = value; self.band = band; self.figure = figure; self.tone = tone; self.width = width
    }
    public var body: some View {
        let line = width * 0.105
        ZStack(alignment: .bottom) {
            GRArc(start: 180, sweep: 180).stroke(tone.pale.opacity(0.38), style: StrokeStyle(lineWidth: line, lineCap: .butt))
            if let band {
                GRArc(start: 180 + 180 * band.lowerBound, sweep: 180 * (band.upperBound - band.lowerBound))
                    .stroke(tone.pale, style: StrokeStyle(lineWidth: line, lineCap: .butt))
            }
            if let v = value.map({ min(max($0, 0), 1) }) {
                GRArc(start: 180, sweep: 180 * v).stroke(tone.color, style: StrokeStyle(lineWidth: line, lineCap: .butt))
                // the tick: a graphite needle mark across the groove
                GRArc(start: 180 + 180 * v - 0.9, sweep: 1.8)
                    .stroke(GR.ink, style: StrokeStyle(lineWidth: line + 7, lineCap: .butt))
            }
            Text(figure).font(ATType.fixed(width * 0.27, .demi)).foregroundStyle(GR.ink).lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.horizontal, line / 2).padding(.top, line / 2)
        .frame(width: width, height: width * 0.56)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// An arc on a circle inscribed in the frame's width; angles in degrees, 0° at three o'clock, growing clockwise.
struct GRArc: Shape {
    var start: Double
    var sweep: Double
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = rect.width / 2
        p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + r), radius: r,
                 startAngle: .degrees(start), endAngle: .degrees(start + sweep), clockwise: false)
        return p
    }
}

/// A small ring that fills with a share.
public struct GRRing: View {
    private let value: Double?
    private let tone: GRTone
    private let size: CGFloat
    private let line: CGFloat
    public init(value: Double?, tone: GRTone = .forest, size: CGFloat = 30, line: CGFloat = 4) {
        self.value = value; self.tone = tone; self.size = size; self.line = line
    }
    public var body: some View {
        ZStack {
            Circle().stroke(GR.track, lineWidth: line)
            if let v = value.map({ min(max($0, 0), 1) }), v > 0.005 {
                Circle().trim(from: 0, to: v)
                    .stroke(tone.color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .padding(line / 2)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The weeks of a block as segments: done, the running one, the ones to come; numbers under them.
public struct GRSegmentBar: View {
    private let count: Int
    private let current: Int
    private let numbers: Bool
    private let levels: [Double]
    private let rest: Set<Int>
    /// `current`: 1-based; segments before it are done. `levels` (0…1 per segment, optional) lets a segment stand
    /// taller for a heavier week; `rest` (1-based) marks the lighter weeks with a dashed edge.
    public init(count: Int, current: Int, numbers: Bool = true, levels: [Double] = [], rest: Set<Int> = []) {
        self.count = count; self.current = current; self.numbers = numbers; self.levels = levels; self.rest = rest
    }
    private func height(_ i: Int) -> CGFloat {
        guard levels.indices.contains(i - 1) else { return 15 }
        return 9 + 13 * min(max(levels[i - 1], 0), 1)
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 7) {
            ForEach(1...max(count, 1), id: \.self) { i in
                VStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(i < current ? AnyShapeStyle(GR.forest)
                              : i == current ? AnyShapeStyle(LinearGradient(colors: [GR.forest, GRTone.forest.pale, GR.forest], startPoint: .leading, endPoint: .trailing))
                              : AnyShapeStyle(GR.washGreen))
                        .overlay {
                            if rest.contains(i) && i != current {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(GR.ink3, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            } else if i > current {
                                RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(GR.rule, lineWidth: 0.6)
                            }
                        }
                        .frame(height: height(i))
                        .frame(height: levels.isEmpty ? 15 : 22, alignment: .bottom)
                    if numbers {
                        Text("\(i)").font(i == current ? .footnote.weight(.bold) : .footnote)
                            .foregroundStyle(i == current ? GR.ink : GR.ink2)
                            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A line of stations: the first `filled` are solid and joined by a solid line, the rest are open rings.
public struct GRDotLine: View {
    private let count: Int
    private let filled: Int
    private let tone: GRTone
    private let check: Bool
    private let dot: CGFloat
    public init(count: Int, filled: Int, tone: GRTone = .forest, check: Bool = false, dot: CGFloat = 11) {
        self.count = count; self.filled = filled; self.tone = tone; self.check = check; self.dot = dot
    }
    public var body: some View {
        GeometryReader { geo in
            let n = max(count, 1)
            let step = n > 1 ? (geo.size.width - dot) / CGFloat(n - 1) : 0
            let y = geo.size.height / 2
            ZStack(alignment: .topLeading) {
                Path { p in p.move(to: CGPoint(x: dot / 2, y: y)); p.addLine(to: CGPoint(x: geo.size.width - dot / 2, y: y)) }
                    .stroke(GR.track, lineWidth: 1.4)
                if filled > 1 {
                    Path { p in p.move(to: CGPoint(x: dot / 2, y: y)); p.addLine(to: CGPoint(x: dot / 2 + step * CGFloat(min(filled, n) - 1), y: y)) }
                        .stroke(tone.color, lineWidth: 2)
                }
                ForEach(0..<n, id: \.self) { i in
                    ZStack {
                        if i < filled {
                            Circle().fill(tone.color)
                            if check { Image(systemName: "checkmark").font(.system(size: dot * 0.5, weight: .bold)).foregroundStyle(GR.onGo) }
                        } else {
                            Circle().fill(GR.canvas)
                            Circle().strokeBorder(GR.ink3.opacity(0.75), lineWidth: 1.2)
                        }
                    }
                    .frame(width: dot, height: dot)
                    .position(x: dot / 2 + step * CGFloat(i), y: y)
                }
            }
        }
        .frame(height: dot + 2)
        .accessibilityHidden(true)
    }
}

/// One day of a week strip.
public struct GRWeekDay: Identifiable, Sendable, Equatable {
    public let id: Int
    public let letter: String
    public let number: String
    public let label: String
    public let enabled: Bool
    public init(id: Int, letter: String, number: String, label: String, enabled: Bool = true) {
        self.id = id; self.letter = letter; self.number = number; self.label = label; self.enabled = enabled
    }
}

/// The week as seven columns: the day's letter, its number and a mark the page supplies; the picked day sits on a tint.
public struct GRWeekStrip<Mark: View>: View {
    public enum Pick: Sendable { case tint, pill }
    private let days: [GRWeekDay]
    private let selected: Int?
    private let pick: Pick
    private let onPick: (GRWeekDay) -> Void
    private let mark: (GRWeekDay) -> Mark
    public init(days: [GRWeekDay], selected: Int?, pick: Pick = .tint, onPick: @escaping (GRWeekDay) -> Void,
                @ViewBuilder mark: @escaping (GRWeekDay) -> Mark) {
        self.days = days; self.selected = selected; self.pick = pick; self.onPick = onPick; self.mark = mark
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(days) { day in
                let on = day.id == selected
                Button { onPick(day) } label: {
                    VStack(spacing: 7) {
                        Text(day.letter).font(.footnote).foregroundStyle(on ? GR.ink : GR.ink2)
                        Text(day.number).font(ATType.display(16, on ? .bold : .medium, relativeTo: .subheadline))
                            .foregroundStyle(on && pick == .pill ? GR.onGo : GR.ink)
                            .padding(.horizontal, pick == .pill ? 9 : 0).padding(.vertical, pick == .pill ? 4 : 0)
                            .background { if on && pick == .pill { Capsule().fill(GR.go) } }
                        mark(day)
                    }
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background {
                        if on && pick == .tint { RoundedRectangle(cornerRadius: 13, style: .continuous).fill(GR.washGreen) }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(GRPress())
                .disabled(!day.enabled)
                .opacity(day.enabled ? 1 : 0.45)
                .accessibilityLabel(day.label)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

extension GRWeekStrip where Mark == EmptyView {
    public init(days: [GRWeekDay], selected: Int?, pick: Pick = .tint, onPick: @escaping (GRWeekDay) -> Void) {
        self.init(days: days, selected: selected, pick: pick, onPick: onPick) { _ in EmptyView() }
    }
}

/// A two-colour share bar (gym · sport), scaled by a total share of the track.
public struct GRSplitBar: View {
    private let total: Double
    private let first: Double
    private let height: CGFloat
    /// `total`: 0…1 of the track's width; `first`: the first colour's share of the filled part, 0…1.
    public init(total: Double, first: Double, height: CGFloat = 12) { self.total = total; self.first = first; self.height = height }
    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width * min(max(total, 0), 1)
            let a = w * min(max(first, 0), 1)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(GR.track.opacity(0.6))
                HStack(spacing: 0) {
                    Rectangle().fill(GR.ocean).frame(width: a)
                    Rectangle().fill(GRTone.forest.pale).overlay { Rectangle().fill(GR.forest.opacity(0.35)) }.frame(width: max(w - a, 0))
                }
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
