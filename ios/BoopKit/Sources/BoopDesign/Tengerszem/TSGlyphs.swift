import SwiftUI

// Round 4 (owner 2026-12-14: "túl sok a bloating szöveg"): the parts that let a card say its one thing with a graphic
// instead of sentences — a gauge with its target band, a theme-specific attention mark, an icon + value cell that
// lines up in rows, and the macro icons.

/// A soft open-ring gauge (a 270° arc, open at the bottom): the value fills the arc in its tint, the optional target
/// band is drawn as a lighter arc under it, and the figure sits inside. Replaces "Mai cél 20–40 %"-style captions.
public struct TSGauge<Center: View>: View {
    private let value: Double?
    private let range: ClosedRange<Double>
    private let band: ClosedRange<Double>?
    private let tint: Color
    private let size: CGFloat
    private let line: CGFloat
    private let center: Center
    @Environment(\.accessibilityReduceMotion) private var still

    public init(value: Double?, range: ClosedRange<Double> = 0...100, band: ClosedRange<Double>? = nil,
                tint: Color = TS.sage, size: CGFloat = 64, line: CGFloat? = nil,
                @ViewBuilder center: () -> Center) {
        self.value = value; self.range = range; self.band = band; self.tint = tint; self.size = size
        self.line = line ?? max(4, size / 11); self.center = center()
    }

    private static var sweep: Double { 0.75 }
    private func unit(_ v: Double) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max((v - range.lowerBound) / span, 0), 1)
    }

    public var body: some View {
        ZStack {
            arc(0, 1).stroke(TS.track, style: StrokeStyle(lineWidth: line, lineCap: .round))
            if let band {
                arc(unit(band.lowerBound), unit(band.upperBound))
                    .stroke(tint.opacity(0.28), style: StrokeStyle(lineWidth: line, lineCap: .butt))
            }
            if let value {
                arc(0, unit(value))
                    .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .animation(still ? nil : TSMotion.component, value: value)
            }
            center
                .padding(line + 4)
                .frame(width: size, height: size)
        }
        .frame(width: size, height: size)
    }

    private func arc(_ from: Double, _ to: Double) -> some Shape {
        TSArc(from: from * Self.sweep, to: max(from, to) * Self.sweep).inset(by: line / 2)
    }
}

public extension TSGauge where Center == TSGaugeFigure {
    /// The common case: the figure (and an optional small unit or symbol under it) inside the ring.
    init(value: Double?, range: ClosedRange<Double> = 0...100, band: ClosedRange<Double>? = nil,
         tint: Color = TS.sage, size: CGFloat = 64, figure: String, unit: String? = nil, symbol: String? = nil) {
        self.init(value: value, range: range, band: band, tint: tint, size: size) {
            TSGaugeFigure(figure: figure, unit: unit, symbol: symbol, size: size)
        }
    }
}

/// The figure inside a `TSGauge`: number in the number face, a tiny unit or symbol under it.
public struct TSGaugeFigure: View {
    let figure: String
    let unit: String?
    let symbol: String?
    let size: CGFloat
    public var body: some View {
        VStack(spacing: 0) {
            Text(figure)
                .font(.system(size: size * 0.30, weight: .semibold, design: .rounded))
                .foregroundStyle(TS.ink).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5)
                .contentTransition(.numericText())
            if let symbol {
                Image(systemName: symbol).font(.system(size: size * 0.15, weight: .regular)).foregroundStyle(TS.ink2)
            } else if let unit {
                Text(unit).font(.system(size: max(9, size * 0.13), weight: .medium)).foregroundStyle(TS.ink2)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

/// An arc of the open ring, as a fraction of the full circle, starting at the lower left (135°).
struct TSArc: InsettableShape {
    var from: Double
    var to: Double
    var inset: CGFloat = 0
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2 - inset
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var p = Path()
        p.addArc(center: c, radius: max(r, 0), startAngle: .degrees(135 + from * 360),
                 endAngle: .degrees(135 + to * 360), clockwise: false)
        return p
    }
    func inset(by amount: CGFloat) -> TSArc { var a = self; a.inset += amount; return a }
}

/// A theme-specific attention mark: a small glass pebble with the topic's own symbol (a moon for sleep, a heart for
/// the pulse, a flame for food…), never one generic red dot on every card. `nil` draws nothing.
public struct TSMark: View {
    private let symbol: String
    private let tint: Color
    private let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var breathe = false

    public init(_ symbol: String, tint: Color = TS.sageText, size: CGFloat = 24) {
        self.symbol = symbol; self.tint = tint; self.size = size
    }

    public var body: some View {
        ZStack {
            Circle().fill(tint.opacity(0.18)).scaleEffect(breathe ? 1.35 : 1).opacity(breathe ? 0 : 0.9)
            Color.clear.tsGlass(in: Circle(), .inner)
            Image(systemName: symbol).font(.system(size: size * 0.48, weight: .semibold)).foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear {
            guard !still else { return }
            withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { breathe = true }
        }
    }
}

public extension View {
    /// Puts a `TSMark` on the top trailing corner when `symbol` is set (attention needed), nothing otherwise.
    func tsMark(_ symbol: String?, tint: Color = TS.sageText, size: CGFloat = 24) -> some View {
        overlay(alignment: .topTrailing) {
            if let symbol { TSMark(symbol, tint: tint, size: size).offset(x: size * 0.3, y: -size * 0.3) }
        }
    }
}

/// An icon + value cell with a fixed icon column, so a row of them (macros, workout facts) lines up on one grid.
/// An optional thin track under the value shows how far it is toward its goal.
public struct TSIconValue: View {
    private let symbol: String
    private let value: String
    private let unit: String?
    private let tint: Color
    private let progress: Double?
    private let label: String

    public init(_ symbol: String, _ value: String, unit: String? = nil, tint: Color = TS.ink2, progress: Double? = nil,
                label: String) {
        self.symbol = symbol; self.value = value; self.unit = unit; self.tint = tint; self.progress = progress
        self.label = label
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: symbol).font(.subheadline.weight(.regular)).foregroundStyle(tint)
                    .frame(width: 20, alignment: .center)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value).font(TSType.numberS).foregroundStyle(TS.ink).monospacedDigit()
                    if let unit { Text(unit).font(TSType.small).foregroundStyle(TS.ink2) }
                }
                .lineLimit(1).minimumScaleFactor(0.7)
            }
            if let progress {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(TS.track)
                        Capsule().fill(tint).frame(width: geo.size.width * min(max(progress, 0), 1))
                    }
                }
                .frame(height: 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)\(unit.map { " \($0)" } ?? "")")
    }
}

/// The macro icons (one set for every page): fehérje a fish, szénhidrát a carrot, zsír a drop.
public enum TSMacro: String, CaseIterable, Sendable {
    case protein, carbs, fat
    public var symbol: String {
        switch self { case .protein: "fish"; case .carbs: "carrot"; case .fat: "drop" }
    }
    public var tint: Color {
        switch self { case .protein: TS.dusk; case .carbs: TS.ochre; case .fat: TS.rose }
    }
    public var title: String {
        switch self { case .protein: "Fehérje"; case .carbs: "Szénhidrát"; case .fat: "Zsír" }
    }
}

/// A segmented track, one segment per unit (a Rutin's weeks): the done ones in the tint, the current one half-tinted,
/// the rest as track. Owner round 5: „progress bar legyen annyi szelet, ahány hét”.
public struct TSSegments: View {
    private let total: Int
    private let done: Int
    private let tint: Color
    private let height: CGFloat
    public init(total: Int, done: Int, tint: Color = TS.sage, height: CGFloat = 8) {
        self.total = max(total, 1); self.done = min(max(done, 0), max(total, 1)); self.tint = tint; self.height = height
    }
    public var body: some View {
        HStack(spacing: total > 16 ? 2 : 4) {
            ForEach(0..<total, id: \.self) { i in
                Capsule()
                    .fill(i < done - 1 ? tint : (i == done - 1 ? tint.opacity(0.55) : TS.track))
                    .frame(height: height)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done). hét a \(total)-ból")
    }
}

/// A goal track that says its kind with colour instead of words (owner round 5: no „Érd el” / „Ne lépd túl”):
/// `.reach` fills from ochre toward sage and ends in a small flag — reaching it is green; `.limit` fills from sage
/// toward rose and ends in a cap line — getting near it turns red, past it is fully rose. `progress` is value / goal.
public struct TSGoalBar: View {
    public enum Kind: Sendable { case reach, limit }
    private let progress: Double?
    private let kind: Kind
    private let height: CGFloat

    public init(progress: Double?, kind: Kind, height: CGFloat = 6) {
        self.progress = progress; self.kind = kind; self.height = height
    }

    /// The fill colour for a progress, so callers can tint the number beside the bar the same way.
    public static func tint(_ progress: Double?, _ kind: Kind) -> Color {
        guard let p = progress else { return TS.ink3 }
        switch kind {
        case .reach: return p >= 1 ? TS.sage : (p >= 0.6 ? TS.sage.opacity(0.75) : TS.ochre)
        case .limit: return p > 1 ? TS.rose : (p >= 0.85 ? TS.ochre : TS.sage)
        }
    }

    public var body: some View {
        HStack(spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(TS.track)
                    if let p = progress {
                        Capsule().fill(Self.tint(p, kind))
                            .frame(width: geo.size.width * min(max(p, 0), 1))
                    }
                }
            }
            .frame(height: height)
            switch kind {
            case .reach:
                Image(systemName: (progress ?? 0) >= 1 ? "checkmark.circle.fill" : "flag.fill")
                    .font(.system(size: height + 6, weight: .semibold))
                    .foregroundStyle((progress ?? 0) >= 1 ? TS.sage : TS.ink3)
            case .limit:
                Capsule().fill((progress ?? 0) > 1 ? TS.rose : TS.ink3).frame(width: 3, height: height + 8)
            }
        }
        .accessibilityHidden(true)
    }
}
