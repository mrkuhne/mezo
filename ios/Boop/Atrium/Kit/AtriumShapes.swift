import SwiftUI

// The Atrium's own geometry: the arch (the signature shape), and the thin-stroke glyph family of the five pages.

/// A doorway: a rectangle whose top is a full half-circle. The hero window, the selected day, the gauges' frame.
struct ATArch: InsettableShape {
    /// Radius of the two bottom corners.
    var foot: CGFloat = 0
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        guard r.width > 0, r.height > 0 else { return Path() }
        let crown = min(r.width / 2, r.height)
        let f = max(0, min(foot - inset, r.width / 2, r.height - crown))
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY - f))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + crown))
        p.addArc(center: CGPoint(x: r.midX, y: r.minY + crown), radius: crown,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - f))
        if f > 0 {
            p.addArc(center: CGPoint(x: r.maxX - f, y: r.maxY - f), radius: f,
                     startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
            p.addLine(to: CGPoint(x: r.minX + f, y: r.maxY))
            p.addArc(center: CGPoint(x: r.minX + f, y: r.maxY - f), radius: f,
                     startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        } else {
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        }
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> ATArch { ATArch(foot: foot, inset: inset + amount) }
}

/// The upper half of a ring, as a stroke path: the arch dial's track. `fraction` 0…1 fills it from the left foot.
struct ATHalfRing: Shape {
    var fraction: Double = 1
    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width / 2, rect.height)
        let center = CGPoint(x: rect.midX, y: rect.minY + radius)
        var p = Path()
        let f = max(0, min(1, fraction))
        p.addArc(center: center, radius: radius, startAngle: .degrees(180),
                 endAngle: .degrees(180 + 180 * f), clockwise: false)
        return p
    }
}

/// The five pages and the few own marks, drawn on a 24-pt grid with one round stroke.
enum ATGlyph: String, Sendable {
    case ma, etel, naplo, edzes, test
    case plus, spark

    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var p = Path()
        switch self {
        case .ma:
            // the sun standing in the arch
            p.move(to: pt(5, 20.5))
            p.addLine(to: pt(5, 11))
            p.addArc(center: pt(12, 11), radius: 7 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: pt(19, 20.5))
            p.addEllipse(in: CGRect(x: ox + 9.4 * s, y: oy + 10.2 * s, width: 5.2 * s, height: 5.2 * s))
            p.move(to: pt(3, 20.5)); p.addLine(to: pt(21, 20.5))
        case .etel:
            // a leaf on its stem
            p.move(to: pt(6, 19))
            p.addCurve(to: pt(18.5, 4.5), control1: pt(4.5, 10.5), control2: pt(10.5, 4.5))
            p.addCurve(to: pt(6, 19), control1: pt(19.5, 13), control2: pt(14, 19.5))
            p.move(to: pt(4, 21)); p.addCurve(to: pt(14, 9.5), control1: pt(7, 16.5), control2: pt(10.5, 12.5))
        case .naplo:
            // an open book
            p.move(to: pt(12, 6.8))
            p.addCurve(to: pt(3.5, 5.6), control1: pt(9.6, 5.2), control2: pt(6.4, 4.9))
            p.addLine(to: pt(3.5, 17.8))
            p.addCurve(to: pt(12, 19.2), control1: pt(6.4, 17.1), control2: pt(9.6, 17.5))
            p.addCurve(to: pt(20.5, 17.8), control1: pt(14.4, 17.5), control2: pt(17.6, 17.1))
            p.addLine(to: pt(20.5, 5.6))
            p.addCurve(to: pt(12, 6.8), control1: pt(17.6, 4.9), control2: pt(14.4, 5.2))
            p.addLine(to: pt(12, 19.2))
        case .edzes:
            // a dumbbell
            p.move(to: pt(8.2, 12)); p.addLine(to: pt(15.8, 12))
            p.addRoundedRect(in: CGRect(x: ox + 5.2 * s, y: oy + 6.5 * s, width: 3 * s, height: 11 * s),
                             cornerSize: CGSize(width: 1.4 * s, height: 1.4 * s))
            p.addRoundedRect(in: CGRect(x: ox + 15.8 * s, y: oy + 6.5 * s, width: 3 * s, height: 11 * s),
                             cornerSize: CGSize(width: 1.4 * s, height: 1.4 * s))
            p.move(to: pt(2.6, 9.6)); p.addLine(to: pt(2.6, 14.4))
            p.move(to: pt(21.4, 9.6)); p.addLine(to: pt(21.4, 14.4))
        case .test:
            // a figure with open arms
            p.addEllipse(in: CGRect(x: ox + 9.6 * s, y: oy + 2.6 * s, width: 4.8 * s, height: 4.8 * s))
            p.move(to: pt(4.5, 10.2))
            p.addCurve(to: pt(19.5, 10.2), control1: pt(9, 11.6), control2: pt(15, 11.6))
            p.move(to: pt(12, 11.2)); p.addLine(to: pt(12, 15.4))
            p.move(to: pt(8.4, 21.4)); p.addLine(to: pt(12, 15.4)); p.addLine(to: pt(15.6, 21.4))
        case .plus:
            p.move(to: pt(12, 5)); p.addLine(to: pt(12, 19))
            p.move(to: pt(5, 12)); p.addLine(to: pt(19, 12))
        case .spark:
            // a four-point glint: Atlas noticed something
            p.move(to: pt(12, 3))
            p.addQuadCurve(to: pt(21, 12), control: pt(12.8, 11.2))
            p.addQuadCurve(to: pt(12, 21), control: pt(12.8, 12.8))
            p.addQuadCurve(to: pt(3, 12), control: pt(11.2, 12.8))
            p.addQuadCurve(to: pt(12, 3), control: pt(11.2, 11.2))
        }
        return p
    }
}

/// One glyph, stroked.
struct ATGlyphView: View {
    let glyph: ATGlyph
    var size: CGFloat = 24
    var weight: CGFloat = 1.7
    var color: Color = AT.ink
    var body: some View {
        Canvas { ctx, sz in
            let path = glyph.path(in: CGRect(origin: .zero, size: sz))
            let style = StrokeStyle(lineWidth: weight * sz.width / 24, lineCap: .round, lineJoin: .round)
            if glyph == .spark { ctx.fill(path, with: .color(color)) } else { ctx.stroke(path, with: .color(color), style: style) }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A thin horizontal rule of the floor.
struct ATRule: View {
    var body: some View { Rectangle().fill(AT.hairline).frame(height: 1).accessibilityHidden(true) }
}
