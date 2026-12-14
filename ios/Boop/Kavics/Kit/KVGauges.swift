import SwiftUI
import BoopDesign

/// Inlaid gauges (spec §2, signature 4): a groove pressed into the paper with the value inlaid in the hue.
/// A nil value is „no data”, never zero: the groove stays empty.

/// The ring gauge. `value` 0…1.
struct KVRing<Center: View>: View {
    let value: Double?
    var hue: KVHue = .sage
    var size: CGFloat = 96
    var line: CGFloat = 10
    /// The good zone (0…1 of the ring), painted into the groove in the hue's soft colour: the scale is read from the
    /// ring itself, so no „cél 20–40 %” line is needed under it.
    var band: ClosedRange<Double>? = nil
    @ViewBuilder var center: () -> Center
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(KV.well, lineWidth: line)
            Circle().stroke(KV.wellShade.opacity(0.35), lineWidth: 1).padding(-line / 2 + 0.5)
            if let band {
                Circle().trim(from: max(0, band.lowerBound), to: min(1, band.upperBound))
                    .stroke(hue.soft, style: StrokeStyle(lineWidth: line - 1, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
            Circle().trim(from: 0, to: max(0.001, min(1, shown)))
                .stroke(hue.strong, style: StrokeStyle(lineWidth: line - 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(value == nil ? 0 : 1)
            center()
        }
        .padding(line / 2)
        .frame(width: size, height: size)
        .onAppear { animate(to: value ?? 0) }
        .onChange(of: value) { _, v in animate(to: v ?? 0) }
    }

    private func animate(to v: Double) {
        withAnimation(KVMotion.pick(KVMotion.settle, reduce: reduceMotion)) { shown = v }
    }
}

/// The track gauge: a capsule groove with the value inlaid.
struct KVTrack: View {
    let value: Double?
    var hue: KVHue = .sage
    var height: CGFloat = 8
    /// An optional second value drawn in the hue's soft colour behind the first (a target, a second lane).
    var second: Double? = nil
    /// A target (0…1) marked by a short notch across the groove: „cél 150 g” without the words.
    var target: Double? = nil
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                KVWellShape(radius: height / 2)
                if let second {
                    Capsule().fill(hue.soft).frame(width: max(height, geo.size.width * min(1, max(0, second))))
                }
                Capsule().fill(hue.strong)
                    .frame(width: max(height, geo.size.width * min(1, max(0, shown))))
                    .opacity(value == nil || (value ?? 0) <= 0 ? 0 : 1)
                if let target, target > 0 {
                    Capsule().fill(KV.ink2.opacity(0.75))
                        .frame(width: 2, height: height + 6)
                        .offset(x: min(geo.size.width - 2, max(0, geo.size.width * min(1, target) - 1)))
                }
            }
        }
        .frame(height: height)
        .onAppear { withAnimation(KVMotion.pick(KVMotion.settle, reduce: reduceMotion)) { shown = value ?? 0 } }
        .onChange(of: value) { _, v in
            withAnimation(KVMotion.pick(KVMotion.settle, reduce: reduceMotion)) { shown = v ?? 0 }
        }
        .accessibilityHidden(true)
    }
}

/// A row of pills, lit from the left in up to two colours (the ten-pill muscle bar: terem / sport).
struct KVPills: View {
    let count: Int
    let first: Int
    var second: Int = 0
    var hue: KVHue = .clay
    var secondHue: KVHue = .mist

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i < first ? hue.strong : (i < first + second ? secondHue.strong : KV.well))
                    .frame(height: 7)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A trend line with the person's own usual band behind it. Gaps (nil) break the line.
struct KVSparkline: View {
    let values: [Double?]
    var band: ClosedRange<Double>? = nil
    var hue: KVHue = .sage
    var line: CGFloat = 2
    var dotLast = true

    var body: some View {
        GeometryReader { geo in
            let real = values.compactMap { $0 }
            let lo = min(real.min() ?? 0, band?.lowerBound ?? .infinity)
            let hi = max(real.max() ?? 1, band?.upperBound ?? -.infinity)
            let span = max(hi - lo, 0.0001)
            let w = geo.size.width, h = geo.size.height
            let x: (Int) -> CGFloat = { i in values.count <= 1 ? w / 2 : w * CGFloat(i) / CGFloat(values.count - 1) }
            let y: (Double) -> CGFloat = { v in h - 4 - (h - 8) * CGFloat((v - lo) / span) }

            ZStack(alignment: .topLeading) {
                if let band {
                    RoundedRectangle(cornerRadius: 4, style: .continuous).fill(hue.tint)
                        .frame(height: max(4, y(band.lowerBound) - y(band.upperBound)))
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
                .stroke(hue.strong, style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
                if dotLast, let lastIndex = values.lastIndex(where: { $0 != nil }), let v = values[lastIndex] {
                    Circle().fill(KV.surfaceHi).frame(width: 9, height: 9)
                        .overlay(Circle().stroke(hue.strong, lineWidth: 2.5))
                        .position(x: x(lastIndex), y: y(v))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Small bars for a short series (nights, weeks); one bar can be marked as „this one”.
struct KVMiniBars: View {
    let values: [Double?]
    var highlight: Int? = nil
    var hue: KVHue = .sage
    /// Bars drawn dashed (a lighter week, a missing night).
    var dashed: Set<Int> = []

    var body: some View {
        GeometryReader { geo in
            let top = max(values.compactMap { $0 }.max() ?? 1, 0.0001)
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                    let h = v.map { max(4, geo.size.height * CGFloat($0 / top)) } ?? 4
                    Group {
                        if v == nil || dashed.contains(i) {
                            Capsule().strokeBorder(hue.soft, style: StrokeStyle(lineWidth: 1.2, dash: [2.5, 2.5]))
                        } else {
                            Capsule().fill(i == highlight || highlight == nil ? hue.strong : hue.soft)
                        }
                    }
                    .frame(height: h)
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// A number that rolls to its new value instead of jumping.
struct KVNumber: View {
    let text: String
    var font: Font = KVType.numL
    var color: Color = KV.ink

    var body: some View {
        Text(text).font(font).foregroundStyle(color)
            .contentTransition(.numericText())
            .animation(KVMotion.component, value: text)
            .lineLimit(1).minimumScaleFactor(0.6)
    }
}

/// Which way a value went, as a small arrow coloured by whether that is good: the direction without a sentence.
struct KVTrend: View {
    enum Way { case up, down, flat }
    let way: Way
    /// true = this way is good (sage), false = bad (brick), nil = neutral (ink2).
    var good: Bool? = nil
    var size: CGFloat = 12

    var body: some View {
        Image(systemName: way == .up ? "arrow.up.right" : way == .down ? "arrow.down.right" : "arrow.right")
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(good == true ? KVHue.sage.strong : good == false ? KVHue.brick.strong : KV.ink2)
            .accessibilityHidden(true)
    }
}
