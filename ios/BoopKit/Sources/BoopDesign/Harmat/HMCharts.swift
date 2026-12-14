import SwiftUI

// The look's data marks. One rule for all of them: pale tracks, one saturated mark. Values fill in once when first
// seen (`HMMotion.fill`), then follow their value with the component spring; Reduce Motion shows them filled.

/// A thin ring with round caps, 0…1. Its centre is the caller's.
public struct HMRing<Center: View>: View {
    let value: Double
    var tone: HMTone
    var width: CGFloat
    @ViewBuilder var center: Center
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduce

    public init(_ value: Double, tone: HMTone = .good, width: CGFloat = 9, @ViewBuilder center: () -> Center) {
        self.value = min(1, max(0, value)); self.tone = tone; self.width = width; self.center = center()
    }

    public var body: some View {
        ZStack {
            Circle().stroke(HM.track, lineWidth: width)
            Circle().trim(from: 0, to: max(0.001, shown))
                .stroke(AngularGradient(colors: [tone.mark.opacity(0.55), tone.mark], center: .center,
                                        startAngle: .degrees(0), endAngle: .degrees(360 * max(0.05, shown))),
                        style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
            center
        }
        .padding(width / 2)
        .onAppear {
            if reduce { shown = value } else { withAnimation(HMMotion.fill.delay(0.12)) { shown = value } }
        }
        .onChange(of: value) { _, v in withAnimation(reduce ? nil : HMMotion.component) { shown = v } }
    }
}

extension HMRing where Center == EmptyView {
    public init(_ value: Double, tone: HMTone = .good, width: CGFloat = 9) {
        self.init(value, tone: tone, width: width) { EmptyView() }
    }
}

/// A capsule meter, 0…1 (a budget, a goal). `over` paints the part past the end in coral.
public struct HMMeter: View {
    let value: Double
    var tone: HMTone
    var height: CGFloat
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(_ value: Double, tone: HMTone = .good, height: CGFloat = 10) {
        self.value = min(1, max(0, value)); self.tone = tone; self.height = height
    }
    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(HM.track)
                Capsule().fill(LinearGradient(colors: [tone.mark.opacity(0.6), tone.mark], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, geo.size.width * shown))
                    .opacity(shown > 0.001 ? 1 : 0)
            }
        }
        .frame(height: height)
        .onAppear {
            if reduce { shown = value } else { withAnimation(HMMotion.fill.delay(0.1)) { shown = value } }
        }
        .onChange(of: value) { _, v in withAnimation(reduce ? nil : HMMotion.component) { shown = v } }
        .accessibilityHidden(true)
    }
}

/// Seven (or any few) capsule bars with **one** highlighted — the week at a glance.
public struct HMBars: View {
    public struct Bar: Identifiable, Sendable, Equatable {
        public var id: Int
        public var value: Double      // 0…1
        public var label: String
        public var highlighted: Bool
        public init(id: Int, value: Double, label: String, highlighted: Bool = false) {
            self.id = id; self.value = min(1, max(0, value)); self.label = label; self.highlighted = highlighted
        }
    }
    let bars: [Bar]
    var tone: HMTone
    var height: CGFloat
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(_ bars: [Bar], tone: HMTone = .good, height: CGFloat = 72) {
        self.bars = bars; self.tone = tone; self.height = height
    }
    public var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(bars) { bar in
                VStack(spacing: 6) {
                    ZStack(alignment: .bottom) {
                        Color.clear.frame(width: 16, height: height)
                        Capsule().fill(bar.highlighted
                                       ? AnyShapeStyle(LinearGradient(colors: [tone.mark.opacity(0.75), tone.mark], startPoint: .top, endPoint: .bottom))
                                       : AnyShapeStyle(HM.barRest))
                            .frame(width: 16, height: max(16, height * (grown ? max(bar.value, 0.06) : 0)))
                    }
                    Text(bar.label).font(.caption2.weight(bar.highlighted ? .bold : .medium))
                        .foregroundStyle(bar.highlighted ? tone.text : HM.ink3)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            if reduce { grown = true } else { withAnimation(HMMotion.fill.delay(0.1)) { grown = true } }
        }
        .accessibilityHidden(true)
    }
}

/// A smooth line with a soft fill and a pin on the last (or the picked) point — a trend at a glance.
public struct HMSpark: View {
    let values: [Double]
    var tone: HMTone
    var pin: Int?
    var fill: Bool
    @State private var drawn: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    /// `pin`: the index that carries the dot; nil = the last point.
    public init(_ values: [Double], tone: HMTone = .good, pin: Int? = nil, fill: Bool = true) {
        self.values = values; self.tone = tone; self.pin = pin; self.fill = fill
    }

    public var body: some View {
        GeometryReader { geo in
            let pts = points(in: geo.size)
            if pts.count > 1 {
                let line = Self.smooth(pts)
                ZStack {
                    if fill {
                        Self.area(line, pts: pts, height: geo.size.height)
                            .fill(LinearGradient(colors: [tone.mark.opacity(0.26), tone.mark.opacity(0)], startPoint: .top, endPoint: .bottom))
                            .opacity(Double(drawn))
                    }
                    line.trim(from: 0, to: drawn)
                        .stroke(tone.mark, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    let p = pts[min(pts.count - 1, max(0, pin ?? pts.count - 1))]
                    Circle().fill(HM.panelEdge).frame(width: 13, height: 13)
                        .overlay(Circle().fill(tone.mark).padding(3))
                        .shadow(color: tone.mark.opacity(0.4), radius: 5)
                        .position(p)
                        .opacity(Double(drawn))
                }
            } else if let only = pts.first {
                Circle().fill(tone.mark).frame(width: 8, height: 8).position(only)
            }
        }
        .onAppear {
            if reduce { drawn = 1 } else { withAnimation(.easeOut(duration: 0.8).delay(0.15)) { drawn = 1 } }
        }
        .accessibilityHidden(true)
    }

    private func points(in size: CGSize) -> [CGPoint] {
        guard !values.isEmpty else { return [] }
        let lo = values.min() ?? 0, hi = values.max() ?? 1
        let span = max(hi - lo, 0.0001)
        let inset: CGFloat = 8
        let h = size.height - inset * 2
        return values.enumerated().map { i, v in
            let x = values.count == 1 ? size.width / 2 : size.width * CGFloat(i) / CGFloat(values.count - 1)
            return CGPoint(x: min(size.width - 6, max(6, x)), y: inset + h * (1 - CGFloat((v - lo) / span)))
        }
    }

    /// Catmull-Rom through the points, as cubic Béziers.
    static func smooth(_ p: [CGPoint]) -> Path {
        var path = Path()
        guard let first = p.first else { return path }
        path.move(to: first)
        for i in 0..<(p.count - 1) {
            let p0 = p[max(0, i - 1)], p1 = p[i], p2 = p[i + 1], p3 = p[min(p.count - 1, i + 2)]
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, control1: c1, control2: c2)
        }
        return path
    }

    static func area(_ line: Path, pts: [CGPoint], height: CGFloat) -> Path {
        var a = line
        guard let first = pts.first, let last = pts.last else { return a }
        a.addLine(to: CGPoint(x: last.x, y: height))
        a.addLine(to: CGPoint(x: first.x, y: height))
        a.closeSubpath()
        return a
    }
}

/// A number with its unit and label: the look's stat.
public struct HMStat: View {
    let value: String
    var unit: String?
    let label: String
    var tone: HMTone
    var font: Font
    public init(_ value: String, unit: String? = nil, label: String, tone: HMTone = .plain, font: Font = .hmNumberM) {
        self.value = value; self.unit = unit; self.label = label; self.tone = tone; self.font = font
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(font).foregroundStyle(tone == .plain ? HM.ink : tone.text)
                    .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.7)
                if let unit { Text(unit).font(.hmCaption).foregroundStyle(HM.ink3) }
            }
            Text(label).font(.hmCaption).foregroundStyle(HM.ink3).lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)\(unit.map { " \($0)" } ?? "")")
    }
}

/// The arch: the look's signature shape — a hero stands in it, a dial sits under it.
public struct HMArch: Shape {
    public init() {}
    public func path(in r: CGRect) -> Path {
        var p = Path()
        let radius = r.width / 2
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + radius))
        p.addArc(center: CGPoint(x: r.midX, y: r.minY + radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Atlas's mark in this look: a dew drop of the two accents with one highlight. It is the AI entry's face.
public struct HMDew: View {
    var size: CGFloat
    var live: Bool
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(size: CGFloat = 28, live: Bool = false) { self.size = size; self.live = live }
    public var body: some View {
        Circle()
            .fill(LinearGradient(colors: [HM.emerald, Color(hm: 0x7FD9B4), HM.coral], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(0.85), .white.opacity(0)], center: .init(x: 0.32, y: 0.28),
                                                  startRadius: 0, endRadius: size * 0.42)))
            .overlay(Circle().strokeBorder(.white.opacity(0.55), lineWidth: max(1, size * 0.04)))
            .frame(width: size, height: size)
            .scaleEffect(breathe ? 1.05 : 1)
            .shadow(color: HM.emerald.opacity(0.35), radius: size * 0.22, y: size * 0.1)
            .onAppear {
                guard live, !reduce else { return }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { breathe = true }
            }
            .accessibilityHidden(true)
    }
}

/// Loading bones in the look's own tint.
public struct HMBone: View {
    var width: CGFloat?
    var height: CGFloat
    public init(_ width: CGFloat? = nil, height: CGFloat = 14) { self.width = width; self.height = height }
    public var body: some View {
        RoundedRectangle(cornerRadius: min(height / 2, 10), style: .continuous).fill(HM.track)
            .frame(width: width, height: height).frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
    }
}

/// A page's loading look: the same panels, bones inside. Announces itself once.
public struct HMSkeleton: View {
    let label: String
    var heights: [CGFloat]
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(_ label: String, heights: [CGFloat] = [170, 120, 120]) { self.label = label; self.heights = heights }
    public var body: some View {
        VStack(spacing: HM.gap) {
            ForEach(Array(heights.enumerated()), id: \.offset) { _, h in
                VStack(alignment: .leading, spacing: 12) {
                    HMBone(120, height: 16)
                    HMBone(height: 12)
                    HMBone(180, height: 12)
                    Spacer(minLength: 0)
                }
                .frame(height: h - 36)
                .hmPanel()
            }
        }
        .padding(.horizontal, HM.margin)
        .opacity(pulse ? 0.55 : 1)
        .onAppear {
            guard !reduce else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// An empty or failed block: what is missing, why, and the one thing to do about it.
public struct HMNotice: View {
    let symbol: String
    let title: String
    let line: String
    var tone: HMTone
    var actionTitle: String?
    var action: (() -> Void)?
    public init(symbol: String, title: String, line: String, tone: HMTone = .good, actionTitle: String? = nil,
                action: (() -> Void)? = nil) {
        self.symbol = symbol; self.title = title; self.line = line; self.tone = tone
        self.actionTitle = actionTitle; self.action = action
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                HMIcon(symbol, tone: tone, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.hmHeadline).foregroundStyle(HM.ink)
                    Text(line).font(.subheadline).foregroundStyle(HM.ink2).fixedSize(horizontal: false, vertical: true)
                }
            }
            if let actionTitle, let action {
                HMPillButton(actionTitle, symbol: "arrow.right", kind: tone == .warm ? .warm : .go, action: action)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hmPanel()
    }
}
