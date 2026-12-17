import SwiftUI

// The Test page's own instruments in Atlas · Zúzmara (mezo-r36n9.439, the Codex round): the night as one large
// 24-hour ring over the night window, the line with a soft area under it, the tick badge of the health watch, the
// stage lanes of a night and the dotted share bars. Drawn in code; every one is decoration for VoiceOver (the tile
// that holds it carries the words).

// MARK: - the 24-hour sleep ring

/// One large 24-hour ring: 96 quarter-hour ticks (hours longer), the numerals 0 · 6 · 12 · 18 inside, the night as a
/// thick arc from falling asleep to waking (it may cross midnight) with a glowing dot on the wake time, and whatever
/// the caller puts in the centre. Meant for a dark picture: everything is white. Hours are fractional (23:05 → 23.08).
/// nil times = the ticks and the empty track only (no night to draw). Draws in once; still under Reduce Motion.
public struct ZMSleepClock<Center: View>: View {
    let bed: Double?
    let wake: Double?
    let size: CGFloat
    /// The dial's colour on a light tile; nil = white on a night window, with a dark well under the numbers.
    let ink: Color?
    let center: Center
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false
    private var tone: Color { ink ?? .white }

    public init(bed: Double?, wake: Double?, size: CGFloat = 210, ink: Color? = nil, @ViewBuilder center: () -> Center) {
        self.bed = bed; self.wake = wake; self.size = size; self.ink = ink; self.center = center()
    }

    private var inset: CGFloat { 17 }
    private var track: CGFloat { size / 2 - inset }
    private var stroke: CGFloat { max(6, size * 0.036) }
    private func point(_ hour: Double, _ r: CGFloat) -> CGPoint {
        let a = hour / 24 * 2 * .pi - .pi / 2
        return CGPoint(x: size / 2 + cos(a) * r, y: size / 2 + sin(a) * r)
    }

    public var body: some View {
        ZStack {
            // a soft dark well so the centre numbers read over snow, fog or a bright moon
            if ink == nil { Circle()
                .fill(RadialGradient(colors: [ZM.hex(0x07131F, 0.62), ZM.hex(0x07131F, 0.40), ZM.hex(0x07131F, 0)],
                                     center: .center, startRadius: 0, endRadius: size / 2)) }
            ZMSleepClockTicks().stroke(tone.opacity(0.5), style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
            ZMSleepClockTicks(hoursOnly: true).stroke(tone.opacity(0.9), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            Circle().stroke(tone.opacity(0.14), lineWidth: stroke).padding(inset)
            if let bed, let wake {
                ZMSleepArc(from: bed / 24, to: wake / 24, progress: shown ? 1 : 0)
                    .stroke(tone, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    .padding(inset)
                    .shadow(color: ZM.hex(0xBFDDFF, ink == nil ? 0.5 : 0), radius: 6)
                Circle().fill(.white.opacity(0.9)).frame(width: stroke * 0.5, height: stroke * 0.5)
                    .position(point(bed, track)).opacity(shown ? 1 : 0)
                ZStack {
                    Circle().fill(ZM.hex(0xA8D6FF, 0.35)).frame(width: stroke * 2.7, height: stroke * 2.7)
                    Circle().fill(ZM.hex(0xB9DEFF)).frame(width: stroke * 1.5, height: stroke * 1.5)
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                }
                .position(point(wake, track)).opacity(shown ? 1 : 0)
            }
            ForEach([0, 6, 12, 18], id: \.self) { h in
                Text("\(h)").font(.system(size: max(10, size * 0.056), weight: .semibold).monospacedDigit())
                    .foregroundStyle(tone.opacity(0.8))
                    .position(point(Double(h), track - stroke / 2 - size * 0.07))
            }
            .accessibilityHidden(true)
            center
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(ZMMotion.resolve(.easeOut(duration: 0.9), reduce: reduce)) { shown = true } }
    }
}

private struct ZMSleepClockTicks: Shape {
    var hoursOnly = false
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2 - 1
        for i in 0..<96 {
            let hour = i % 4 == 0
            guard hour == hoursOnly else { continue }
            let a = Double(i) / 96 * 2 * .pi - .pi / 2
            let len: CGFloat = hour ? (i % 24 == 0 ? 8 : 6) : 3.5
            p.move(to: CGPoint(x: c.x + cos(a) * (r - len), y: c.y + sin(a) * (r - len)))
            p.addLine(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        return p
    }
}

private struct ZMSleepArc: Shape {
    var from: Double
    var to: Double
    var progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let start = from * 360 - 90
        var sweep = (to - from) * 360
        if sweep <= 0 { sweep += 360 }
        var p = Path()
        p.addArc(center: c, radius: r, startAngle: .degrees(start), endAngle: .degrees(start + sweep * progress), clockwise: false)
        return p
    }
}

// MARK: - the line with a soft area

/// A line chart with a soft area under it and the latest point as a dot with a halo: values left → right (nil = a
/// gap), an optional band of your usual. The colour defaults to the kit's accent (white on slate). Draws in once.
public struct ZMAreaSpark: View {
    let values: [Double?]
    let band: ClosedRange<Double>?
    let tint: Color?
    @Environment(\.zmOnSlate) private var onSlate
    @Environment(\.zmTopic) private var topic
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var drawn = false

    public init(_ values: [Double?], band: ClosedRange<Double>? = nil, tint: Color? = nil) {
        self.values = values; self.band = band; self.tint = tint
    }

    private var range: ClosedRange<Double> {
        var xs = values.compactMap { $0 }
        if let band { xs += [band.lowerBound, band.upperBound] }
        guard let lo = xs.min(), let hi = xs.max() else { return 0...1 }
        let pad = (hi - lo) * 0.08
        return lo == hi ? (lo - 1)...(hi + 1) : (lo - pad)...(hi + pad)
    }

    public var body: some View {
        GeometryReader { g in
            let r = range
            let w = g.size.width - 6, h = g.size.height
            let n = max(values.count - 1, 1)
            let x = { (i: Int) in CGFloat(i) / CGFloat(n) * w }
            let y = { (v: Double) in h - CGFloat((v - r.lowerBound) / (r.upperBound - r.lowerBound)) * (h - 10) - 5 }
            let color = tint ?? ZM.accent(onSlate: onSlate, topic: topic)
            let runs = runs()
            ZStack(alignment: .topLeading) {
                if let band {
                    Rectangle().fill(color.opacity(0.09))
                        .frame(width: w, height: max(y(band.lowerBound) - y(band.upperBound), 1))
                        .offset(y: y(band.upperBound))
                }
                Path { p in
                    for run in runs where run.count > 1 {
                        p.move(to: CGPoint(x: x(run[0]), y: h))
                        for i in run { p.addLine(to: CGPoint(x: x(i), y: y(values[i]!))) }
                        p.addLine(to: CGPoint(x: x(run.last!), y: h))
                        p.closeSubpath()
                    }
                }
                .fill(LinearGradient(colors: [color.opacity(onSlate ? 0.30 : 0.24), color.opacity(0)],
                                     startPoint: .top, endPoint: .bottom))
                .opacity(drawn ? 1 : 0)
                Path { p in
                    for run in runs {
                        p.move(to: CGPoint(x: x(run[0]), y: y(values[run[0]]!)))
                        for i in run.dropFirst() { p.addLine(to: CGPoint(x: x(i), y: y(values[i]!))) }
                    }
                }
                .trim(from: 0, to: drawn ? 1 : 0)
                .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                if let i = values.lastIndex(where: { $0 != nil }), let v = values[i] {
                    ZStack {
                        Circle().fill(color.opacity(0.22)).frame(width: 14, height: 14)
                        Circle().fill(color).frame(width: 7, height: 7)
                    }
                    .position(x: x(i), y: y(v)).opacity(drawn ? 1 : 0)
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { drawn = true } }
    }

    /// The unbroken stretches of values (index runs between nils).
    private func runs() -> [[Int]] {
        var out: [[Int]] = [], cur: [Int] = []
        for (i, v) in values.enumerated() {
            if v != nil { cur.append(i) } else if !cur.isEmpty { out.append(cur); cur = [] }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }
}

// MARK: - the tick badge

/// A round badge of radial ticks: the `lit` share in the accent, the `off` share after it in the watch colour, the
/// rest dim, a short text in the middle („9/9").
public struct ZMTickBadge: View {
    let text: String
    let lit: Double
    let off: Double
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    public init(_ text: String, lit: Double, off: Double = 0, size: CGFloat = 72) {
        self.text = text; self.lit = lit; self.off = off; self.size = size
    }

    public var body: some View {
        let n = 40
        ZStack {
            ZMBadgeTicks(count: n, from: 0, to: 1).stroke(ZM.frost, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            ZMBadgeTicks(count: n, from: 0, to: shown ? lit : 0)
                .stroke(ZM.glacier, style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
            if off > 0 {
                ZMBadgeTicks(count: n, from: lit, to: shown ? min(1, lit + off) : lit)
                    .stroke(ZM.watch, style: StrokeStyle(lineWidth: 2.3, lineCap: .round))
            }
            Text(text).font(.system(size: size * 0.25, weight: .regular).monospacedDigit())
                .foregroundStyle(ZM.ink).lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, size * 0.2)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(ZMMotion.chart, reduce: reduce)) { shown = true } }
    }
}

private struct ZMBadgeTicks: Shape {
    let count: Int
    var from: Double
    var to: Double
    var animatableData: AnimatablePair<Double, Double> {
        get { .init(from, to) }
        set { from = newValue.first; to = newValue.second }
    }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2 - 1
        let a0 = Int((from * Double(count)).rounded()), a1 = Int((to * Double(count)).rounded())
        guard a1 > a0 else { return p }
        for i in a0..<min(a1, count) {
            let a = Double(i) / Double(count) * 2 * .pi - .pi / 2
            let len: CGFloat = r * 0.2
            p.move(to: CGPoint(x: c.x + cos(a) * (r - len), y: c.y + sin(a) * (r - len)))
            p.addLine(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        return p
    }
}

// MARK: - the stage lanes

/// A night's stages as four lanes (top to bottom: awake, light, deep, REM), every stretch a rounded block in its lane,
/// neighbours joined by a thin vertical line, hour marks under it. Stage numbers follow the app's hypnogram:
/// 0 awake · 1 REM · 2 light · 3 deep. `startHour` (fractional) places the hour marks; nil = none. For a slate tile.
public struct ZMStageLanes: View {
    public struct Stretch: Sendable {
        public let stage: Int
        public let minutes: Double
        public init(stage: Int, minutes: Double) { self.stage = stage; self.minutes = minutes }
    }
    let stretches: [Stretch]
    let startHour: Double?
    let names: [String]
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    /// Lane (top → bottom) of a stage number.
    public static func lane(_ stage: Int) -> Int { [0: 0, 2: 1, 3: 2, 1: 3][min(3, max(0, stage))] ?? 1 }
    /// Colour of a lane: awake warm, light pale ice, deep blue, REM lavender.
    public static let laneColors: [Color] = [ZM.hex(0xEDAA7E), ZM.hex(0xA3D0F2), ZM.hex(0x4E86C6), ZM.hex(0xA9A7EC)]

    public init(_ stretches: [Stretch], startHour: Double?, names: [String] = ["Ébren", "Könnyű", "Mély", "REM"]) {
        self.stretches = stretches; self.startHour = startHour; self.names = names
    }

    public var body: some View {
        let total = max(stretches.map(\.minutes).reduce(0, +), 1)
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(names.indices, id: \.self) { i in
                        Text(names[i]).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .frame(maxHeight: .infinity, alignment: .center)
                    }
                }
                .frame(width: 48, alignment: .leading)
                Canvas { ctx, s in
                    let lane = s.height / 4
                    for i in 0..<4 {
                        var l = Path(); l.move(to: CGPoint(x: 0, y: lane * (CGFloat(i) + 0.5)))
                        l.addLine(to: CGPoint(x: s.width, y: lane * (CGFloat(i) + 0.5)))
                        ctx.stroke(l, with: .color(.white.opacity(0.10)), lineWidth: 1)
                    }
                    var x: CGFloat = 0
                    var prevY: CGFloat?
                    let bh = min(lane * 0.6, 14)
                    for st in stretches {
                        let li = Self.lane(st.stage)
                        let w = s.width * st.minutes / total
                        let mid = lane * (CGFloat(li) + 0.5)
                        if let prevY, prevY != mid {
                            var c = Path(); c.move(to: CGPoint(x: x, y: prevY)); c.addLine(to: CGPoint(x: x, y: mid))
                            ctx.stroke(c, with: .color(.white.opacity(0.32)), lineWidth: 1)
                        }
                        let r = CGRect(x: x + 0.5, y: mid - bh / 2, width: max(w - 1, 3), height: bh)
                        ctx.fill(Path(roundedRect: r, cornerRadius: min(bh / 2, r.width / 2)), with: .color(Self.laneColors[li]))
                        prevY = mid
                        x += w
                    }
                }
                .mask(alignment: .leading) {
                    GeometryReader { g in Rectangle().frame(width: g.size.width * (shown ? 1 : 0)) }
                }
            }
            if let startHour {
                HStack(spacing: 8) {
                    Color.clear.frame(width: 48, height: 1)
                    GeometryReader { g in
                        ForEach(hourMarks(start: startHour, total: total), id: \.hour) { m in
                            Text(String(format: "%02d", m.hour)).font(.caption2.weight(.medium).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.62))
                                .fixedSize()
                                .position(x: g.size.width * m.at, y: 7)
                        }
                    }
                    .frame(height: 14)
                }
            }
        }
        .accessibilityHidden(true)
        .onAppear { withAnimation(ZMMotion.resolve(.easeOut(duration: 0.8), reduce: reduce)) { shown = true } }
    }

    /// Every second whole hour inside the night, at its share of the width (kept off the very edges).
    private func hourMarks(start: Double, total: Double) -> [(hour: Int, at: CGFloat)] {
        let end = start + total / 60
        var h = Int(start.rounded(.up))
        var out: [(hour: Int, at: CGFloat)] = []
        while Double(h) <= end {
            let at = CGFloat((Double(h) - start) * 60 / total)
            if h % 2 == 1, at > 0.04, at < 0.96 { out.append((hour: (h % 24 + 24) % 24, at: at)) }
            h += 1
        }
        return out
    }
}

// MARK: - dotted share bar

/// A share as a row of small rounded dots: `fraction` of them lit in `tint`, the rest dim (a stage's part of the night).
public struct ZMDotBar: View {
    let fraction: Double
    let tint: Color
    let count: Int
    public init(_ fraction: Double, tint: Color, count: Int = 32) { self.fraction = fraction; self.tint = tint; self.count = count }
    public var body: some View {
        let lit = Int((min(max(fraction, 0), 1) * Double(count)).rounded())
        HStack(spacing: 2.5) {
            ForEach(0..<count, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.5).fill(i < lit ? tint : Color.white.opacity(0.14))
            }
        }
        .frame(height: 7)
        .accessibilityHidden(true)
    }
}
