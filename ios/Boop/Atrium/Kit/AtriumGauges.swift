import SwiftUI
import BoopDesign

// The Atrium's instruments: the arch dial (the signature gauge), a thin ring, arch-topped columns (the arcade), a
// spark line and a level bar. One language: thin strokes, a quiet track, one hue, the number in Outfit Light.
// A value always comes with its label and unit; colour never says it alone.

/// A half-ring dial under an arch of fine ticks. `fraction` nil = no value yet (the dial shows a dash).
struct ATArchDial: View {
    let fraction: Double?
    let value: String
    var unit: String?
    let label: String
    var hue: ATHue = .sage
    var width: CGFloat = 96
    /// An optional band on the track (for example the optimal range), 0…1.
    var band: ClosedRange<Double>?
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let stroke = max(4, width * 0.062)
        VStack(spacing: 6) {
            ZStack(alignment: .bottom) {
                ATDialTicks().stroke(AT.gold.opacity(0.7), lineWidth: 0.8)
                    .frame(width: width, height: width / 2)
                ZStack(alignment: .bottom) {
                    ATHalfRing().stroke(AT.track, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                    if let band {
                        ATHalfBand(from: band.lowerBound, to: band.upperBound)
                            .stroke(hue.color.opacity(0.28), style: StrokeStyle(lineWidth: stroke, lineCap: .butt))
                    }
                    ATHalfRing(fraction: shown).stroke(hue.color, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                        .opacity(fraction == nil ? 0 : 1)
                }
                .padding(.horizontal, width * 0.11).padding(.top, width * 0.11)
                .frame(width: width, height: width / 2)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value).font(.atNumber(width * 0.30, relativeTo: .title2)).monospacedDigit()
                        .foregroundStyle(AT.ink).contentTransition(.numericText())
                    if let unit { Text(unit).font(.caption2.weight(.medium)).foregroundStyle(AT.ink3) }
                }
                .offset(y: width * 0.07)
            }
            .frame(width: width, height: width / 2 + width * 0.07)
            Text(label).atLabel(hue.text).lineLimit(1).minimumScaleFactor(0.8)
        }
        .onAppear { settle() }
        .onChange(of: fraction) { settle() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)\(unit.map { " \($0)" } ?? "")")
    }

    private func settle() {
        let target = max(0, min(1, fraction ?? 0))
        if reduceMotion { shown = target } else { withAnimation(ATMotion.reveal) { shown = target } }
    }
}

/// Fine ticks around the dial: every tenth, a longer one at the ends and the middle.
struct ATDialTicks: Shape {
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width / 2, rect.height)
        let c = CGPoint(x: rect.midX, y: rect.minY + r)
        var p = Path()
        for i in 0...10 {
            let a = CGFloat.pi + CGFloat(i) / 10 * .pi
            let long = i % 5 == 0
            let r0 = r - (long ? 5 : 3)
            p.move(to: CGPoint(x: c.x + cos(a) * r0, y: c.y + sin(a) * r0))
            p.addLine(to: CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r))
        }
        return p
    }
}

/// A slice of the half ring between two fractions.
struct ATHalfBand: Shape {
    let from: Double, to: Double
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width / 2, rect.height)
        var p = Path()
        p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + r), radius: r,
                 startAngle: .degrees(180 + 180 * max(0, min(1, from))), endAngle: .degrees(180 + 180 * max(0, min(1, to))),
                 clockwise: false)
        return p
    }
}

/// A thin full ring with whatever stands in its middle.
struct ATRing<Center: View>: View {
    let fraction: Double?
    var hue: ATHue = .sage
    var size: CGFloat = 54
    var line: CGFloat = 4
    @ViewBuilder var center: () -> Center
    @State private var shown: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(AT.track, lineWidth: line)
            Circle().trim(from: 0, to: shown)
                .stroke(hue.color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            center()
        }
        .frame(width: size, height: size)
        .onAppear { settle() }
        .onChange(of: fraction) { settle() }
    }

    private func settle() {
        let target = max(0, min(1, fraction ?? 0))
        if reduceMotion { shown = target } else { withAnimation(ATMotion.reveal) { shown = target } }
    }
}

/// A level between two ends: how much of something, against its goal.
struct ATLevel: View {
    let fraction: Double?
    var hue: ATHue = .sage
    /// Where the goal sits on the bar (0…1), if the bar's end is not the goal.
    var goal: Double?
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(AT.track)
                Capsule().fill(hue.color)
                    .frame(width: max(height, geo.size.width * CGFloat(max(0, min(1, fraction ?? 0)))))
                    .opacity(fraction == nil ? 0 : 1)
                if let goal {
                    Rectangle().fill(AT.ink.opacity(0.55)).frame(width: 1.5, height: height + 6)
                        .offset(x: geo.size.width * CGFloat(max(0, min(1, goal))) - 0.75)
                }
            }
            .animation(ATMotion.reveal, value: fraction)
        }
        .frame(height: height + 6)
        .accessibilityHidden(true)
    }
}

/// The arcade: thin columns with arched tops, one per value; one of them can be lit.
struct ATArcade: View {
    /// 0…1 per column; nil = no value for that slot.
    let values: [Double?]
    var lit: Int?
    var hue: ATHue = .sage
    var height: CGFloat = 56
    var spacing: CGFloat = 5
    @State private var grown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .bottom, spacing: spacing) {
            ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                let h = max(4, height * CGFloat(max(0, min(1, v ?? 0))))
                ATArch()
                    .fill(v == nil ? AT.track : (i == lit ? hue.color : hue.color.opacity(lit == nil ? 0.75 : 0.34)))
                    .frame(maxWidth: 14)
                    .frame(height: grown || reduceMotion ? h : 4)
                    .animation(reduceMotion ? nil : ATMotion.stagger(i), value: grown)
            }
        }
        .frame(height: height, alignment: .bottom)
        .onAppear { grown = true }
        .accessibilityHidden(true)
    }
}

/// A spark line with its last point marked.
struct ATSpark: View {
    let values: [Double]
    var hue: ATHue = .sage
    var fill = true
    var body: some View {
        Canvas { ctx, size in
            guard values.count > 1, let lo = values.min(), let hi = values.max() else { return }
            let span = max(hi - lo, 0.0001)
            let pts = values.enumerated().map { i, v in
                CGPoint(x: size.width * CGFloat(i) / CGFloat(values.count - 1),
                        y: 3 + (size.height - 6) * CGFloat(1 - (v - lo) / span))
            }
            var line = Path()
            line.move(to: pts[0])
            for i in 1..<pts.count {
                let mid = CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2)
                line.addQuadCurve(to: mid, control: pts[i - 1])
                if i == pts.count - 1 { line.addLine(to: pts[i]) }
            }
            if fill {
                var area = line
                area.addLine(to: CGPoint(x: size.width, y: size.height))
                area.addLine(to: CGPoint(x: 0, y: size.height))
                area.closeSubpath()
                ctx.fill(area, with: .linearGradient(Gradient(colors: [hue.color.opacity(0.22), hue.color.opacity(0)]),
                                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            }
            ctx.stroke(line, with: .color(hue.color), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            if let last = pts.last {
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - 3.5, y: last.y - 3.5, width: 7, height: 7)), with: .color(hue.color))
                ctx.stroke(Path(ellipseIn: CGRect(x: last.x - 3.5, y: last.y - 3.5, width: 7, height: 7)), with: .color(AT.floor), lineWidth: 1.5)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A measurement in open type: the label, the number with its unit, and an optional change or note under it.
struct ATFigure: View {
    let label: String
    let value: String
    var unit: String?
    var note: String?
    var noteHue: ATHue?
    var size: CGFloat = 30
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).atLabel()
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.atNumber(size)).monospacedDigit().foregroundStyle(AT.ink).contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.7)
                if let unit { Text(unit).font(.footnote.weight(.medium)).foregroundStyle(AT.ink3) }
            }
            if let note { Text(note).font(.footnote).foregroundStyle(noteHue?.text ?? AT.ink3).lineLimit(2) }
        }
        .accessibilityElement(children: .combine)
    }
}
