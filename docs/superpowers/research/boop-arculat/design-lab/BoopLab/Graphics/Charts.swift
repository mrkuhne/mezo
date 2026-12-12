import SwiftUI

// Data graphics drawn in code, shared by the five concepts. Every one takes its colours as parameters and
// draws from real fixture values; none is tappable or announces itself (the caller labels the row for VoiceOver).

/// A trend line over the "your usual" band, the latest point marked.
struct Sparkline: View {
    var values: [Double]
    var band: ClosedRange<Double>? = nil
    var color: Color
    var bandColor: Color = .clear
    var lineWidth: CGFloat = 1.5
    var dot = true
    /// Draws each value as a grain instead of a line (the "graphite speck as data point" look).
    var scatter = false

    var body: some View {
        Canvas { ctx, size in
            guard values.count > 1 else { return }
            var lo = values.min() ?? 0, hi = values.max() ?? 1
            if let band { lo = min(lo, band.lowerBound); hi = max(hi, band.upperBound) }
            let span = max(hi - lo, 0.0001)
            let pad = lineWidth + 4
            func y(_ v: Double) -> CGFloat { pad + (size.height - 2 * pad) * CGFloat(1 - (v - lo) / span) }
            func pt(_ i: Int) -> CGPoint {
                CGPoint(x: pad + (size.width - 2 * pad) * CGFloat(i) / CGFloat(values.count - 1), y: y(values[i]))
            }
            if let band {
                let top = y(band.upperBound), bottom = y(band.lowerBound)
                ctx.fill(Path(CGRect(x: 0, y: top, width: size.width, height: bottom - top)), with: .color(bandColor))
            }
            if scatter {
                for i in values.indices {
                    let p = pt(i), r: CGFloat = i == values.count - 1 ? 3.5 : 1.6
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
                }
                return
            }
            var path = Path()
            path.move(to: pt(0))
            for i in 1..<values.count { path.addLine(to: pt(i)) }
            ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            if dot {
                let p = pt(values.count - 1)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A thin horizontal scale: hairline track, the target band as a thicker tinted run, the value as a marker.
struct RangeBar: View {
    var value: Double
    var band: ClosedRange<Double>? = nil
    var top: Double
    var color: Color
    var track: Color
    var bandColor: Color
    /// Fills from zero to the value instead of drawing only a marker.
    var filled = true
    var weight: CGFloat = 6

    var body: some View {
        Canvas { ctx, size in
            let mid = size.height / 2
            func x(_ v: Double) -> CGFloat { size.width * CGFloat(max(0, min(1, v / top))) }
            ctx.fill(Path(CGRect(x: 0, y: mid - 0.5, width: size.width, height: 1)), with: .color(track))
            if let band {
                ctx.fill(Path(CGRect(x: x(band.lowerBound), y: mid - weight / 2, width: x(band.upperBound) - x(band.lowerBound), height: weight)),
                         with: .color(bandColor))
            }
            if filled {
                ctx.fill(Path(CGRect(x: 0, y: mid - weight / 4, width: x(value), height: weight / 2)), with: .color(color))
            }
            ctx.fill(Path(CGRect(x: x(value) - 1, y: mid - weight - 2, width: 2, height: 2 * weight + 4)), with: .color(color))
        }
        .frame(height: max(20, 2 * weight + 8))
        .accessibilityHidden(true)
    }
}

/// An open arc gauge (270°): track, the optimal band on the rim, the value as an arc with an end dot.
struct ArcGauge: View {
    var value: Double
    var band: ClosedRange<Double>? = nil
    var top: Double
    var color: Color
    var track: Color
    var bandColor: Color
    var lineWidth: CGFloat = 5

    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) / 2 - lineWidth - 3
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let start = Angle.degrees(135), sweep = 270.0
            func angle(_ v: Double) -> Angle { .degrees(135 + sweep * max(0, min(1, v / top))) }
            func arc(_ a: Angle, _ b: Angle, radius: CGFloat) -> Path {
                var p = Path()
                p.addArc(center: c, radius: radius, startAngle: a, endAngle: b, clockwise: false)
                return p
            }
            ctx.stroke(arc(start, .degrees(405), radius: r), with: .color(track), style: StrokeStyle(lineWidth: 1))
            if let band {
                ctx.stroke(arc(angle(band.lowerBound), angle(band.upperBound), radius: r + lineWidth / 2 + 2), with: .color(bandColor),
                           style: StrokeStyle(lineWidth: lineWidth))
            }
            ctx.stroke(arc(start, angle(value), radius: r), with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
            let end = angle(value).radians
            let p = CGPoint(x: c.x + r * CGFloat(cos(end)), y: c.y + r * CGFloat(sin(end)))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - lineWidth, y: p.y - lineWidth, width: 2 * lineWidth, height: 2 * lineWidth)), with: .color(color))
        }
        .accessibilityHidden(true)
    }
}

/// The weeks of a training block: past weeks muted, the current one solid, a deload week outlined, the future as track.
struct WeekBars: View {
    var loads: [Double]
    /// 1-based.
    var current: Int
    var color: Color
    var track: Color
    var corner: CGFloat = 2
    var spacing: CGFloat = 6

    var body: some View {
        Canvas { ctx, size in
            let n = CGFloat(loads.count)
            let w = (size.width - spacing * (n - 1)) / n
            for (i, load) in loads.enumerated() {
                let h = max(6, size.height * CGFloat(load))
                let rect = CGRect(x: CGFloat(i) * (w + spacing), y: size.height - h, width: w, height: h)
                let shape = Path(roundedRect: rect, cornerRadius: corner)
                let week = i + 1
                if load <= 0.3 {
                    ctx.stroke(Path(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: corner), with: .color(week <= current ? color : track),
                               style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                } else if week < current {
                    ctx.fill(shape, with: .color(color.opacity(0.42)))
                } else if week == current {
                    ctx.fill(shape, with: .color(color))
                } else {
                    ctx.fill(shape, with: .color(track))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Night lengths: the usual band behind, a missing night as a dotted stub, the last night lit.
struct NightBars: View {
    var nights: [Int?]
    var band: ClosedRange<Int>
    var color: Color
    var quiet: Color
    var bandColor: Color
    var corner: CGFloat = 1.5

    var body: some View {
        Canvas { ctx, size in
            let lo = 300.0, hi = 480.0
            func y(_ m: Double) -> CGFloat { size.height * CGFloat(1 - (m - lo) / (hi - lo)) }
            ctx.fill(Path(CGRect(x: 0, y: y(Double(band.upperBound)), width: size.width, height: y(Double(band.lowerBound)) - y(Double(band.upperBound)))),
                     with: .color(bandColor))
            let n = CGFloat(nights.count), gap: CGFloat = 5
            let w = (size.width - gap * (n - 1)) / n
            for (i, night) in nights.enumerated() {
                let x = CGFloat(i) * (w + gap)
                guard let night else {
                    var p = Path()
                    p.move(to: CGPoint(x: x + w / 2, y: size.height))
                    p.addLine(to: CGPoint(x: x + w / 2, y: size.height - 18))
                    ctx.stroke(p, with: .color(quiet), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    continue
                }
                let top = y(Double(night))
                let rect = CGRect(x: x, y: top, width: w, height: size.height - top)
                ctx.fill(Path(roundedRect: rect, cornerRadius: corner), with: .color(i == nights.count - 1 ? color : quiet))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Ten pills: the gym part solid, the sport part hatched (never colour alone), the rest as track.
struct SegmentBar: View {
    var gym: Int
    var sport: Int
    var gymColor: Color
    var sportColor: Color
    var track: Color
    var corner: CGFloat = 1

    var body: some View {
        Canvas { ctx, size in
            let gap: CGFloat = 3
            let w = (size.width - gap * 9) / 10
            for i in 0..<10 {
                let rect = CGRect(x: CGFloat(i) * (w + gap), y: 0, width: w, height: size.height)
                let shape = Path(roundedRect: rect, cornerRadius: corner)
                if i < gym {
                    ctx.fill(shape, with: .color(gymColor))
                } else if i < gym + sport {
                    ctx.stroke(Path(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: corner), with: .color(sportColor), lineWidth: 1)
                    var inner = ctx
                    inner.clip(to: shape)
                    var x = rect.minX - size.height
                    while x < rect.maxX {
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: size.height))
                        p.addLine(to: CGPoint(x: x + size.height, y: 0))
                        inner.stroke(p, with: .color(sportColor), lineWidth: 1)
                        x += 3
                    }
                } else {
                    ctx.fill(shape, with: .color(track))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The day as a ruler from 00 to 24: hour ticks, the moments as marks (filled = done), "now" as a line.
struct DayRuler: View {
    /// (hour as a fraction of the day, done)
    var marks: [(at: Double, done: Bool)]
    var now: Double
    var color: Color
    var quiet: Color
    var accent: Color

    static func fraction(_ time: String) -> Double {
        let parts = time.split(separator: ":").compactMap { Double($0) }
        guard parts.count == 2 else { return 0 }
        return (parts[0] + parts[1] / 60) / 24
    }

    var body: some View {
        Canvas { ctx, size in
            let base = size.height - 14
            ctx.fill(Path(CGRect(x: 0, y: base, width: size.width, height: 1)), with: .color(color))
            for hour in 0...24 {
                let x = size.width * CGFloat(hour) / 24
                let h: CGFloat = hour % 6 == 0 ? 8 : 4
                ctx.fill(Path(CGRect(x: min(x, size.width - 1), y: base - h, width: 1, height: h)), with: .color(hour % 6 == 0 ? color : quiet))
                if hour % 6 == 0 {
                    let text = Text(String(format: "%02d", hour)).font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundColor(quiet)
                    ctx.draw(text, at: CGPoint(x: min(max(x, 7), size.width - 7), y: size.height - 5), anchor: .center)
                }
            }
            for mark in marks {
                let x = size.width * CGFloat(mark.at)
                let rect = CGRect(x: x - 3.5, y: base - 20, width: 7, height: 7)
                if mark.done {
                    ctx.fill(Path(ellipseIn: rect), with: .color(color))
                } else {
                    ctx.stroke(Path(ellipseIn: rect.insetBy(dx: 0.5, dy: 0.5)), with: .color(color), lineWidth: 1)
                }
            }
            let x = size.width * CGFloat(now)
            ctx.fill(Path(CGRect(x: x - 0.75, y: 0, width: 1.5, height: base)), with: .color(accent))
        }
        .frame(height: 46)
        .accessibilityHidden(true)
    }
}

/// Sleep stages as one layered strip: deeper sleep is denser. Order and minutes come from the caller.
struct SleepStrata: View {
    var stages: [(name: String, minutes: Int)]
    var color: Color
    var corner: CGFloat = 1

    var body: some View {
        Canvas { ctx, size in
            let total = CGFloat(stages.reduce(0) { $0 + $1.minutes })
            guard total > 0 else { return }
            let strengths: [Double] = [1.0, 0.62, 0.34, 0.14]
            var x: CGFloat = 0
            for (i, stage) in stages.enumerated() {
                let w = size.width * CGFloat(stage.minutes) / total
                let rect = CGRect(x: x, y: 0, width: max(0, w - 2), height: size.height)
                ctx.fill(Path(roundedRect: rect, cornerRadius: corner), with: .color(color.opacity(strengths[min(i, 3)])))
                x += w
            }
        }
        .accessibilityHidden(true)
    }
}

/// Small dots for a count out of a total (habit chains, check-ins, the Rutin road).
struct StepDots: View {
    var total: Int
    var done: Int
    /// 1-based index of the step that is "now"; drawn as a ring.
    var current: Int? = nil
    var color: Color
    var track: Color
    var size: CGFloat = 7
    var spacing: CGFloat = 5
    var square = false

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(0..<total, id: \.self) { i in
                Group {
                    if square {
                        Rectangle().fill(i < done ? color : track)
                    } else if current == i + 1 {
                        Circle().strokeBorder(color, lineWidth: 1.5)
                    } else {
                        Circle().fill(i < done ? color : track)
                    }
                }
                .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}
