import SwiftUI
import BoopDesign

// MARK: - Macros

/// Each macro's share of the kcal (4 · 4 · 9), in the fixed order protein · carbs · fat; nil when a macro is missing.
func etelMacroShares(_ p: Int?, _ c: Int?, _ f: Int?) -> [(macro: DayMacro, share: Double)]? {
    guard let p, let c, let f else { return nil }
    let parts: [(DayMacro, Double)] = [(.protein, Double(p) * 4), (.carbs, Double(c) * 4), (.fat, Double(f) * 9)]
    let total = parts.reduce(0) { $0 + $1.1 }
    return total > 0 ? parts.map { (macro: $0.0, share: $0.1 / total) } : nil
}

/// „● Fehérje ● Szénhidrát ● Zsír": what the colours on a split bar mean.
struct EtelMacroLegend: View {
    var body: some View {
        NKFlowRow(spacing: 14, rowSpacing: 6) {
            mark("Fehérje", .protein); mark("Szénhidrát", .carbs); mark("Zsír", .fat)
        }
    }

    private func mark(_ name: String, _ macro: DayMacro) -> some View {
        HStack(spacing: 6) {
            Circle().fill(EtelPalette.dayMacro(macro)).frame(width: 9, height: 9)
            Text(name).nkFont(12).foregroundStyle(.etelSoft)
        }
    }
}

/// A level bar in one colour, or split by macro share. Never red: over is just a full bar.
struct EtelLevelBar: View {
    let level: Double
    var color = EtelTone.base.bright
    var shares: [(macro: DayMacro, share: Double)]? = nil
    /// A kímélő day: the bar is only an outline.
    var hollow = false
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { g in
            let w = max(height, g.size.width * min(1, max(0, level)))
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.28))
                if level > 0 {
                    if hollow {
                        Capsule().strokeBorder(.white.opacity(0.85), lineWidth: 1.5).frame(width: w)
                    } else if let shares {
                        HStack(spacing: 2) {
                            ForEach(shares, id: \.macro) { s in
                                Rectangle().fill(EtelPalette.dayMacro(s.macro)).frame(width: max(0, (w - 4) * s.share))
                            }
                        }
                        .frame(width: w, alignment: .leading).clipShape(Capsule())
                    } else {
                        Capsule().fill(color).frame(width: w)
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// „F 22 · Sz 62 · Zs 9": the three macros in three equal columns, so the dots stand under each other row after row.
/// A dark ring keeps each dot apart from the card's own tone.
struct EtelMacroLine: View {
    let p: Double, c: Double, f: Double
    @ScaledMetric(relativeTo: .caption) private var column: CGFloat = 66

    /// Equal columns; where they do not fit, closer together; at the largest text sizes under each other.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) { parts(column) }
            HStack(spacing: 12) { parts(0) }
            VStack(alignment: .leading, spacing: 3) { parts(0) }
        }
    }

    @ViewBuilder private func parts(_ width: CGFloat) -> some View {
        part("F", p, .protein, width); part("Sz", c, .carbs, width); part("Zs", f, .fat, width)
    }

    private func part(_ label: String, _ g: Double, _ macro: DayMacro, _ width: CGFloat) -> some View {
        HStack(spacing: 5) {
            Circle().fill(EtelPalette.dayMacro(macro)).frame(width: 8, height: 8)
                .background(Circle().fill(.black.opacity(0.3)).padding(-1.5))
            Text("\(label) \(Int(g.rounded()))").nkFont(12, .medium).foregroundStyle(.white.opacity(0.95)).monospacedDigit().fixedSize()
        }
        .padding(.leading, 2)
        .frame(minWidth: width, alignment: .leading)
    }
}

// MARK: - Processing and score

/// How processed a food is: one blue-violet scale of its own (no meal or macro wears it), lightest = least processed.
/// Always with its words.
func etelNovaTone(_ level: Int) -> Color {
    switch level {
    case ...1: Color(hex: 0xE3F5FF)
    case 2: Color(hex: 0xC4E4FB)
    case 3: Color(hex: 0x93C0F7)
    default: Color(hex: 0xB09DF8)
    }
}

/// Boop's score of a meal: its own icon and the number (the row's VoiceOver label says „82 pont").
struct EtelPoints: View {
    let points: Int
    @ScaledMetric(relativeTo: .title3) private var side: CGFloat = 30

    var body: some View {
        HStack(spacing: 6) {
            EtelScoreIcon(level: Double(points) / 100).frame(width: side, height: side)
            Text("\(points)").font(.custom(Lagy.outfitFamily, size: 23, relativeTo: .title3).weight(.medium)).foregroundStyle(.white).monospacedDigit()
        }
        .fixedSize()
    }
}

/// The score's icon, drawn flat so it stays clear this small: Boop's orb with a spark, filled to the score
/// (the owner's pick, 2026-11-29). The outlined icon family's 64 grid and round stroke.
struct EtelScoreIcon: View {
    let level: Double

    var body: some View {
        Canvas { ctx, s in
            let t = CGAffineTransform(scaleX: s.width / 64, y: s.height / 64)
            let ink = GraphicsContext.Shading.color(Color(hex: 0xC6F5B8))
            let line = StrokeStyle(lineWidth: 5 * s.width / 64, lineCap: .round, lineJoin: .round)
            func spark(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
                var p = Path()
                let tips = [CGPoint(x: x, y: y - r), CGPoint(x: x + r, y: y), CGPoint(x: x, y: y + r), CGPoint(x: x - r, y: y)]
                p.move(to: tips[0])
                for i in 1...4 { p.addQuadCurve(to: tips[i % 4], control: CGPoint(x: x, y: y)) }
                p.closeSubpath()
                return p
            }
            let orb = CGRect(x: 4, y: 12, width: 48, height: 48)
            // Open at the top right, where the spark sits.
            var rim = Path()
            rim.addArc(center: CGPoint(x: 28, y: 36), radius: 23, startAngle: .degrees(-8), endAngle: .degrees(-82), clockwise: false)
            ctx.stroke(rim.applying(t), with: ink, style: line)
            ctx.drawLayer { c in
                c.clip(to: Path(ellipseIn: orb.insetBy(dx: 6, dy: 6)).applying(t))
                let top = 54 - 36 * min(1, max(0, level))
                var water = Path()
                water.move(to: CGPoint(x: 4, y: top + 1.5))
                water.addCurve(to: CGPoint(x: 52, y: top), control1: CGPoint(x: 20, y: top - 5), control2: CGPoint(x: 36, y: top + 6))
                water.addLine(to: CGPoint(x: 52, y: 62)); water.addLine(to: CGPoint(x: 4, y: 62)); water.closeSubpath()
                c.fill(water.applying(t), with: .color(Color(hex: 0x57C785)))
            }
            ctx.fill(spark(50, 14, 13).applying(t), with: ink)
        }
        .accessibilityHidden(true)
    }
}
