import SwiftUI

// Horizont's own glyph family: one 1.7 pt rounded line on a 24 pt grid, every glyph built from the horizon line, the
// orbit and the circle. SF Symbols only for the system affordances (chevrons, arrows, plus, mic, play).

/// The tab glyphs and a few page glyphs.
public enum HZGlyph: String, CaseIterable, Sendable {
    case ma, etel, naplo, edzes, test, calendar, account, settings, spark, moon, flame, drop, scale, heart

    @MainActor public func view(size: CGFloat = 24, weight: CGFloat = 1.7) -> some View {
        HZGlyphShape(glyph: self)
            .stroke(style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

public struct HZGlyphShape: Shape {
    let glyph: HZGlyph
    public init(glyph: HZGlyph) { self.glyph = glyph }

    public func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height) / 24
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * s, y: r.minY + y * s) }
        var p = Path()
        switch glyph {
        case .ma:   // the sun on the horizon, two rays
            p.move(to: pt(3, 17)); p.addLine(to: pt(21, 17))
            p.addArc(center: pt(12, 17), radius: 5 * s, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            p.move(to: pt(12, 6.5)); p.addLine(to: pt(12, 8.5))
            p.move(to: pt(5.6, 10.3)); p.addLine(to: pt(7, 11.7))
            p.move(to: pt(18.4, 10.3)); p.addLine(to: pt(17, 11.7))
            p.move(to: pt(7, 20.5)); p.addLine(to: pt(17, 20.5))
        case .etel:   // a bowl with a leaf rising from it
            p.move(to: pt(3.5, 12)); p.addLine(to: pt(20.5, 12))
            p.addArc(center: pt(12, 12), radius: 8.5 * s, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            p.move(to: pt(9.5, 21.5)); p.addLine(to: pt(14.5, 21.5))
            p.move(to: pt(12, 10)); p.addQuadCurve(to: pt(16.5, 3.5), control: pt(11.5, 5))
            p.addQuadCurve(to: pt(12, 10), control: pt(17.5, 8.5))
        case .naplo:   // a notebook with its ribbon
            p.addRoundedRect(in: CGRect(origin: pt(5, 3.5), size: CGSize(width: 14 * s, height: 17 * s)),
                             cornerSize: CGSize(width: 3 * s, height: 3 * s))
            p.move(to: pt(14, 3.5)); p.addLine(to: pt(14, 9.5)); p.addLine(to: pt(15.6, 8.1))
            p.addLine(to: pt(17.2, 9.5)); p.addLine(to: pt(17.2, 3.5))
            p.move(to: pt(8.5, 8.5)); p.addLine(to: pt(11.5, 8.5))
            p.move(to: pt(8.5, 13)); p.addLine(to: pt(15.5, 13))
            p.move(to: pt(8.5, 16.5)); p.addLine(to: pt(13.5, 16.5))
        case .edzes:   // the dumbbell
            p.move(to: pt(8, 12)); p.addLine(to: pt(16, 12))
            p.addRoundedRect(in: CGRect(origin: pt(5, 7.5), size: CGSize(width: 3 * s, height: 9 * s)), cornerSize: CGSize(width: 1.2 * s, height: 1.2 * s))
            p.addRoundedRect(in: CGRect(origin: pt(16, 7.5), size: CGSize(width: 3 * s, height: 9 * s)), cornerSize: CGSize(width: 1.2 * s, height: 1.2 * s))
            p.move(to: pt(2.5, 10)); p.addLine(to: pt(2.5, 14))
            p.move(to: pt(21.5, 10)); p.addLine(to: pt(21.5, 14))
        case .test:   // a figure in an orbit
            p.addEllipse(in: CGRect(origin: pt(9.8, 3.5), size: CGSize(width: 4.4 * s, height: 4.4 * s)))
            p.move(to: pt(7, 20)); p.addQuadCurve(to: pt(12, 10.5), control: pt(7, 11))
            p.addQuadCurve(to: pt(17, 20), control: pt(17, 11))
            p.addEllipse(in: CGRect(origin: pt(2.5, 13), size: CGSize(width: 19 * s, height: 5 * s)))
        case .calendar:
            p.addRoundedRect(in: CGRect(origin: pt(4, 5.5), size: CGSize(width: 16 * s, height: 14.5 * s)),
                             cornerSize: CGSize(width: 3.5 * s, height: 3.5 * s))
            p.move(to: pt(4, 10)); p.addLine(to: pt(20, 10))
            p.move(to: pt(8.5, 3.5)); p.addLine(to: pt(8.5, 7))
            p.move(to: pt(15.5, 3.5)); p.addLine(to: pt(15.5, 7))
            p.addEllipse(in: CGRect(origin: pt(11, 13.5), size: CGSize(width: 2 * s, height: 2 * s)))
        case .account:   // a helmet with its visor
            p.addEllipse(in: CGRect(origin: pt(4, 3.5), size: CGSize(width: 16 * s, height: 16 * s)))
            p.addRoundedRect(in: CGRect(origin: pt(7, 8.5), size: CGSize(width: 10 * s, height: 6 * s)),
                             cornerSize: CGSize(width: 3 * s, height: 3 * s))
            p.move(to: pt(8, 21)); p.addLine(to: pt(16, 21))
        case .settings:   // a gear: the hub, the wheel and eight short teeth
            p.addEllipse(in: CGRect(origin: pt(9.2, 9.2), size: CGSize(width: 5.6 * s, height: 5.6 * s)))
            p.addEllipse(in: CGRect(origin: pt(5.5, 5.5), size: CGSize(width: 13 * s, height: 13 * s)))
            for k in 0..<8 {
                let a = CGFloat(k) * .pi / 4
                p.move(to: pt(12 + 6.5 * cos(a), 12 + 6.5 * sin(a)))
                p.addLine(to: pt(12 + 9.3 * cos(a), 12 + 9.3 * sin(a)))
            }
        case .spark:   // the four-point star of Atlas
            p.move(to: pt(12, 2.5))
            p.addQuadCurve(to: pt(21.5, 12), control: pt(13.2, 10.8))
            p.addQuadCurve(to: pt(12, 21.5), control: pt(13.2, 13.2))
            p.addQuadCurve(to: pt(2.5, 12), control: pt(10.8, 13.2))
            p.addQuadCurve(to: pt(12, 2.5), control: pt(10.8, 10.8))
            p.closeSubpath()
        case .moon:
            p.addArc(center: pt(12, 12), radius: 8 * s, startAngle: .degrees(70), endAngle: .degrees(290), clockwise: false)
            p.addQuadCurve(to: pt(14.7, 19.5), control: pt(8, 12))
        case .flame:
            p.move(to: pt(12, 3))
            p.addQuadCurve(to: pt(18.5, 14.5), control: pt(18.5, 9))
            p.addQuadCurve(to: pt(5.5, 14.5), control: pt(12, 25))
            p.addQuadCurve(to: pt(12, 3), control: pt(5.5, 9))
        case .drop:
            p.move(to: pt(12, 3.5))
            p.addQuadCurve(to: pt(18, 14.5), control: pt(18, 10))
            p.addArc(center: pt(12, 14.5), radius: 6 * s, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            p.addQuadCurve(to: pt(12, 3.5), control: pt(6, 10))
        case .scale:
            p.addRoundedRect(in: CGRect(origin: pt(3.5, 5), size: CGSize(width: 17 * s, height: 15 * s)),
                             cornerSize: CGSize(width: 4 * s, height: 4 * s))
            p.addArc(center: pt(12, 13), radius: 4 * s, startAngle: .degrees(200), endAngle: .degrees(340), clockwise: false)
            p.move(to: pt(12, 13)); p.addLine(to: pt(13.6, 10.2))
        case .heart:
            p.move(to: pt(12, 20))
            p.addCurve(to: pt(3.5, 9.5), control1: pt(6, 16), control2: pt(3.5, 13))
            p.addArc(center: pt(7.75, 8.5), radius: 4.25 * s, startAngle: .degrees(180), endAngle: .degrees(330), clockwise: false)
            p.addLine(to: pt(12, 8))
            p.addArc(center: pt(16.25, 8.5), radius: 4.25 * s, startAngle: .degrees(210), endAngle: .degrees(0), clockwise: false)
            p.addCurve(to: pt(12, 20), control1: pt(20.5, 13), control2: pt(18, 16))
        }
        return p
    }
}

/// The filled four-point star (the Atlas AI's face in the dock and the prompt pill).
public struct HZSpark: View {
    public init() {}
    public var body: some View {
        HZGlyphShape(glyph: .spark).fill()
            .accessibilityHidden(true)
    }
}

/// The Atlas mark: a planet with its tilted orbit.
public struct HZOrbitMark: View {
    let size: CGFloat
    public init(size: CGFloat = 20) { self.size = size }
    public var body: some View {
        ZStack {
            Circle().fill(HZ.arc(.topLeading, .bottomTrailing)).frame(width: size * 0.5, height: size * 0.5)
            Ellipse().stroke(HZ.ink, lineWidth: max(1.2, size * 0.07))
                .frame(width: size, height: size * 0.36)
                .rotationEffect(.degrees(-22))
            Circle().fill(HZ.amber).frame(width: size * 0.16, height: size * 0.16)
                .offset(x: size * 0.42, y: -size * 0.12)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// „A T L A S” — the wordmark with its mark; always visible in the header.
public struct HZWordmark: View {
    public init() {}
    public var body: some View {
        HStack(spacing: 8) {
            HZOrbitMark(size: 22)
            Text("ATLAS").font(HZFont.wordmark).tracking(5).foregroundStyle(HZ.ink)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }
}
