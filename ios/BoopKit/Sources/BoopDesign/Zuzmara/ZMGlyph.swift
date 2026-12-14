import SwiftUI

/// The Zúzmara glyph family: thin-stroke line icons drawn on a 24 × 24 grid, round caps, one stroke weight.
/// Our own drawings (the five tabs, the Atlas frost-crystal mark, the chrome actions, the day's domains).
public enum ZMGlyph: String, CaseIterable, Sendable {
    case ma, etel, naplo, edzes, test
    case atlas, plus, calendar, person, mic, chevron, back, close, check, settings
    case sleep, water, weight, heart, pulse, steps, flame, leaf, spark, clock, book, coffee, glass, pill, run, search, list, target, wave
    case camera, pen, barcode, wallet, bell
    case play
}

public struct ZMGlyphView: View {
    let glyph: ZMGlyph
    let size: CGFloat
    let weight: CGFloat
    public init(_ glyph: ZMGlyph, size: CGFloat = 22, weight: CGFloat = 1.6) {
        self.glyph = glyph; self.size = size; self.weight = weight
    }
    public var body: some View {
        ZMGlyphShape(glyph: glyph)
            .stroke(style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

public struct ZMGlyphShape: Shape {
    let glyph: ZMGlyph
    public init(glyph: ZMGlyph) { self.glyph = glyph }

    public func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let o = CGPoint(x: rect.midX - 12 * s, y: rect.midY - 12 * s)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * s, y: o.y + y * s) }
        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: o.x + (x - r) * s, y: o.y + (y - r) * s, width: 2 * r * s, height: 2 * r * s))
        }
        func line(_ pts: [(CGFloat, CGFloat)]) -> Path {
            var q = Path(); guard let f = pts.first else { return q }
            q.move(to: p(f.0, f.1)); for t in pts.dropFirst() { q.addLine(to: p(t.0, t.1)) }; return q
        }
        func rrect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: o.x + x * s, y: o.y + y * s, width: w * s, height: h * s), cornerRadius: r * s)
        }
        var path = Path()
        switch glyph {
        case .ma:   // a sun on the horizon
            path.addPath(line([(3, 17), (21, 17)]))
            path.addArc(center: p(12, 17), radius: 5 * s, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            path.addPath(line([(12, 5), (12, 7.5)])); path.addPath(line([(5.6, 9.6), (7.4, 11.2)]))
            path.addPath(line([(18.4, 9.6), (16.6, 11.2)])); path.addPath(line([(8, 20.5), (16, 20.5)]))
        case .etel:   // a bowl with a sprig
            var b = Path(); b.move(to: p(3.5, 12)); b.addLine(to: p(20.5, 12))
            b.addQuadCurve(to: p(12, 20.5), control: p(20, 20.5)); b.addQuadCurve(to: p(3.5, 12), control: p(4, 20.5))
            path.addPath(b)
            var l = Path(); l.move(to: p(12, 12)); l.addQuadCurve(to: p(15.5, 4), control: p(11, 6.5))
            l.addQuadCurve(to: p(12, 12), control: p(17.5, 9)); path.addPath(l)
        case .naplo:   // an open page with lines
            var b = Path(); b.move(to: p(12, 6.5)); b.addQuadCurve(to: p(3, 5), control: p(8, 4.5))
            b.addLine(to: p(3, 18.5)); b.addQuadCurve(to: p(12, 20), control: p(8, 18)); b.addQuadCurve(to: p(21, 18.5), control: p(16, 18))
            b.addLine(to: p(21, 5)); b.addQuadCurve(to: p(12, 6.5), control: p(16, 4.5)); b.addLine(to: p(12, 20))
            path.addPath(b)
            path.addPath(line([(6, 9.5), (9.5, 10)])); path.addPath(line([(6, 13), (9.5, 13.5)])); path.addPath(line([(14.5, 10), (18, 9.5)]))
        case .edzes:   // a dumbbell
            path.addPath(line([(7, 12), (17, 12)]))
            path.addPath(rrect(4.2, 7.5, 2.8, 9, 1.2)); path.addPath(rrect(17, 7.5, 2.8, 9, 1.2))
            path.addPath(line([(2.2, 10), (2.2, 14)])); path.addPath(line([(21.8, 10), (21.8, 14)]))
        case .test:   // a figure: head and shoulders over a pulse
            path.addPath(circle(12, 6.5, 3))
            var b = Path(); b.move(to: p(5, 21)); b.addQuadCurve(to: p(12, 12), control: p(5.5, 12.5))
            b.addQuadCurve(to: p(19, 21), control: p(18.5, 12.5)); path.addPath(b)
            path.addPath(line([(8.5, 17), (10.5, 17), (11.7, 15), (13, 19), (14, 17), (15.5, 17)]))
        case .atlas:   // the frost crystal: six arms, each with a pair of small branches
            for i in 0..<6 {
                let a = Double(i) * .pi / 3 - .pi / 2
                let c = CGPoint(x: 12, y: 12)
                func at(_ r: Double, _ da: Double = 0) -> (CGFloat, CGFloat) {
                    (c.x + CGFloat(cos(a + da) * r), c.y + CGFloat(sin(a + da) * r))
                }
                path.addPath(line([at(1.6), at(9.5)]))
                path.addPath(line([at(6), at(8.4, 0.42)])); path.addPath(line([at(6), at(8.4, -0.42)]))
            }
            path.addPath(circle(12, 12, 1.6))
        case .plus:
            path.addPath(line([(12, 5), (12, 19)])); path.addPath(line([(5, 12), (19, 12)]))
        case .calendar:
            path.addPath(rrect(3.5, 5.5, 17, 15, 3.5)); path.addPath(line([(3.5, 10), (20.5, 10)]))
            path.addPath(line([(8, 3.5), (8, 7)])); path.addPath(line([(16, 3.5), (16, 7)])); path.addPath(circle(12, 15, 1.2))
        case .person:
            path.addPath(circle(12, 8.5, 3.8))
            var b = Path(); b.move(to: p(4.5, 20.5)); b.addQuadCurve(to: p(19.5, 20.5), control: p(12, 11)); path.addPath(b)
        case .mic:
            path.addPath(rrect(9, 3.5, 6, 11, 3))
            var b = Path(); b.move(to: p(5.5, 11.5)); b.addQuadCurve(to: p(18.5, 11.5), control: p(12, 22)); path.addPath(b)
            path.addPath(line([(12, 17.5), (12, 20.5)]))
        case .chevron: path.addPath(line([(9, 5), (16, 12), (9, 19)]))
        case .back: path.addPath(line([(15, 5), (8, 12), (15, 19)]))
        case .close: path.addPath(line([(6, 6), (18, 18)])); path.addPath(line([(18, 6), (6, 18)]))
        case .check: path.addPath(line([(5, 12.5), (10, 17.5), (19.5, 7)]))
        case .play: path.addPath(line([(8, 5), (19, 12), (8, 19), (8, 5)]))
        case .settings:
            path.addPath(line([(4, 7), (20, 7)])); path.addPath(line([(4, 17), (20, 17)]))
            path.addPath(circle(9, 7, 2.2)); path.addPath(circle(15, 17, 2.2))
        case .sleep:   // a crescent
            var m = Path(); m.addArc(center: p(12, 12), radius: 8 * s, startAngle: .degrees(-60), endAngle: .degrees(200), clockwise: false)
            m.addQuadCurve(to: p(16, 5.1), control: p(11, 13)); path.addPath(m)
        case .water:
            var b = Path(); b.move(to: p(12, 3.5)); b.addCurve(to: p(12, 20.5), control1: p(3, 13), control2: p(5.5, 20.5))
            b.addCurve(to: p(12, 3.5), control1: p(18.5, 20.5), control2: p(21, 13)); path.addPath(b)
        case .weight:
            path.addPath(rrect(3.5, 5, 17, 15, 4)); path.addPath(circle(12, 11.5, 3.5)); path.addPath(line([(12, 11.5), (13.6, 9.5)]))
        case .heart:
            var b = Path(); b.move(to: p(12, 20)); b.addCurve(to: p(12, 7), control1: p(1, 13), control2: p(5, 2))
            b.addCurve(to: p(12, 20), control1: p(19, 2), control2: p(23, 13)); path.addPath(b)
        case .pulse: path.addPath(line([(2.5, 13), (7, 13), (9, 8), (12, 18), (14.5, 5.5), (17, 13), (21.5, 13)]))
        case .steps:
            path.addPath(rrect(5, 4, 5, 9, 2.5)); path.addPath(rrect(14, 9, 5, 9, 2.5))
            path.addPath(line([(6, 16.5), (9, 16.5)])); path.addPath(line([(15, 21), (18, 21)]))
        case .flame:
            var b = Path(); b.move(to: p(12, 21)); b.addCurve(to: p(11, 3), control1: p(4, 21), control2: p(3, 11))
            b.addCurve(to: p(12, 21), control1: p(17, 8), control2: p(21, 18)); path.addPath(b)
        case .leaf:
            var b = Path(); b.move(to: p(5, 19)); b.addQuadCurve(to: p(19, 5), control: p(4, 6)); b.addQuadCurve(to: p(5, 19), control: p(20, 18))
            path.addPath(b); path.addPath(line([(5, 19), (13, 11)]))
        case .spark:
            var b = Path(); b.move(to: p(12, 3)); b.addQuadCurve(to: p(21, 12), control: p(13, 11)); b.addQuadCurve(to: p(12, 21), control: p(13, 13))
            b.addQuadCurve(to: p(3, 12), control: p(11, 13)); b.addQuadCurve(to: p(12, 3), control: p(11, 11)); path.addPath(b)
        case .clock:
            path.addPath(circle(12, 12, 8.5)); path.addPath(line([(12, 7), (12, 12), (15.5, 14)]))
        case .book:
            path.addPath(rrect(5, 3.5, 14, 17, 2.5)); path.addPath(line([(9, 3.5), (9, 20.5)])); path.addPath(line([(12, 8), (16, 8)]))
        case .coffee:
            path.addPath(rrect(4, 9, 12, 10, 3)); var h = Path(); h.addArc(center: p(16.5, 13), radius: 2.8 * s, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            path.addPath(h); path.addPath(line([(8, 3.5), (8, 6)])); path.addPath(line([(12, 3.5), (12, 6)]))
        case .glass:
            path.addPath(line([(6, 3.5), (18, 3.5), (12.5, 12.5), (12.5, 20)])); path.addPath(line([(6, 3.5), (11.5, 12.5), (11.5, 20)]))
            path.addPath(line([(8, 20.5), (16, 20.5)]))
        case .pill:
            path.addPath(rrect(3.5, 8, 17, 8, 4)); path.addPath(line([(12, 8), (12, 16)]))
        case .run:
            path.addPath(circle(14.5, 4.5, 2))
            path.addPath(line([(5, 11), (9, 8.5), (13, 9), (11, 14), (15, 17), (13.5, 21)]))
            path.addPath(line([(11, 14), (7, 17), (4, 16.5)])); path.addPath(line([(13, 9), (16, 12), (19.5, 11.5)]))
        case .search: path.addPath(circle(10.5, 10.5, 6)); path.addPath(line([(15, 15), (20, 20)]))
        case .camera:
            path.addPath(rrect(3, 7, 18, 12.5, 3)); path.addPath(circle(12, 13.2, 3.6))
            path.addPath(line([(8.5, 7), (10, 4.5), (14, 4.5), (15.5, 7)]))
        case .pen:
            path.addPath(line([(5, 19), (6, 15), (16, 5), (19, 8), (9, 18), (5, 19)])); path.addPath(line([(14, 7), (17, 10)]))
        case .barcode:
            for x: CGFloat in [5, 8, 10.5, 13.5, 16, 19] { path.addPath(line([(x, 5), (x, 19)])) }
        case .wallet:
            path.addPath(rrect(3.5, 6.5, 17, 12.5, 3)); path.addPath(line([(5, 6.5), (16, 3.5), (17, 6.5)]))
            path.addPath(rrect(14.5, 11, 6, 4, 2))
        case .bell:
            var b = Path(); b.move(to: p(6, 16.5)); b.addLine(to: p(6, 11)); b.addCurve(to: p(18, 11), control1: p(6, 4), control2: p(18, 4))
            b.addLine(to: p(18, 16.5)); b.addLine(to: p(19.5, 18)); b.addLine(to: p(4.5, 18)); b.closeSubpath(); path.addPath(b)
            path.addPath(line([(10.5, 20.5), (13.5, 20.5)]))
        case .list:
            for y in [7.0, 12.0, 17.0] { path.addPath(line([(9, y), (20, y)])); path.addPath(circle(5, y, 0.9)) }
        case .target: path.addPath(circle(12, 12, 8.5)); path.addPath(circle(12, 12, 4.5)); path.addPath(circle(12, 12, 0.8))
        case .wave:
            var b = Path(); b.move(to: p(2.5, 12)); b.addCurve(to: p(12, 12), control1: p(5, 5), control2: p(9.5, 5))
            b.addCurve(to: p(21.5, 12), control1: p(14.5, 19), control2: p(19, 19)); path.addPath(b)
        }
        return path
    }
}
