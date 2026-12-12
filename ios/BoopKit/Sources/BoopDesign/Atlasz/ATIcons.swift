import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// The Living Atlas domain icons (mezo-r36n9.415): fine-line drawings on a 24-unit grid, one family for sleep,
// recovery, strength, sport, food, body, journal and the small things of the day. A line in the page's ink and one
// accent stroke or dot in a controlled colour. They replace the glossy 3D pictures in the Atlas looks.
public enum ATIcon: String, CaseIterable, Sendable {
    case sun, journal, dumbbell, body, bowl, cup, moon, pulse, route, steps, laps, checkin, bed, trend, target, question,
         flame, morning, evening, expert, spark

    /// The vector icon that stands for a 3D picture of the shipped look (`kaja-<name>`); nil = no drawing yet.
    public static func forArt(_ name: String) -> ATIcon? {
        switch name.replacingOccurrences(of: "kaja-", with: "") {
        case "meal-main", "meal-breakfast", "meal-snack": .bowl
        case "meal-drink": .cup
        case "edzes-dumbbell": .dumbbell
        case "edzes-run": .laps
        case "ikon-steps": .steps
        case "ikon-trend": .trend
        case "macro-kcal": .flame
        case "ikon-bed": .bed
        case "ikon-sleep": .moon
        case "ikon-question": .question
        case "ikon-target": .target
        case "ikon-checkin": .checkin
        case "ikon-journal": .journal
        case "ikon-morning": .morning
        case "ikon-evening": .evening
        case "ikon-sleep-time": .moon
        case "ikon-weight": .trend
        case "ikon-caffeine", "water": .cup
        case "ikon-facts": .journal
        case "plants": .bowl
        case "ikon-heart-rate": .pulse
        default: nil
        }
    }

    private static func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
    private static func circle(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
    private static func rrect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r, style: .continuous)
    }
    private static func poly(_ pts: [(Double, Double)]) -> Path {
        var path = Path()
        for (i, q) in pts.enumerated() { i == 0 ? path.move(to: p(q.0, q.1)) : path.addLine(to: p(q.0, q.1)) }
        return path
    }

    /// The ink line of the icon, in 24 × 24 units.
    var line: Path {
        var path = Path()
        switch self {
        case .sun:
            path.addPath(Self.circle(12, 12, 4.2))
            for k in 0..<8 {
                let a = Double(k) * .pi / 4
                path.move(to: Self.p(12 + cos(a) * 6.9, 12 + sin(a) * 6.9))
                path.addLine(to: Self.p(12 + cos(a) * 9.2, 12 + sin(a) * 9.2))
            }
        case .journal:
            path.addPath(Self.rrect(5, 3.5, 14, 17, 2.4))
            path.addPath(Self.poly([(8.6, 3.5), (8.6, 20.5)]))
            path.addPath(Self.poly([(11.6, 8.4), (16, 8.4)]))
            path.addPath(Self.poly([(11.6, 12), (16, 12)]))
        case .dumbbell:
            path.addPath(Self.poly([(8.6, 12), (15.4, 12)]))
            path.addPath(Self.rrect(5.6, 6.6, 3, 10.8, 1.3))
            path.addPath(Self.rrect(15.4, 6.6, 3, 10.8, 1.3))
            path.addPath(Self.rrect(2.8, 8.9, 2.8, 6.2, 1.2))
            path.addPath(Self.rrect(18.4, 8.9, 2.8, 6.2, 1.2))
        case .body:
            path.addPath(Self.circle(12, 5.2, 2.3))
            path.move(to: Self.p(5.4, 11)); path.addQuadCurve(to: Self.p(18.6, 11), control: Self.p(12, 8.2))
            path.addPath(Self.poly([(12, 9.7), (12, 15.2)]))
            path.addPath(Self.poly([(8.6, 21), (12, 15.2), (15.4, 21)]))
        case .bowl:
            path.addPath(Self.poly([(3.4, 11.2), (20.6, 11.2)]))
            path.move(to: Self.p(4.6, 11.2))
            path.addCurve(to: Self.p(19.4, 11.2), control1: Self.p(5, 20.2), control2: Self.p(19, 20.2))
            path.addPath(Self.poly([(9.4, 20.6), (14.6, 20.6)]))
        case .cup:
            path.move(to: Self.p(5.4, 8.2)); path.addLine(to: Self.p(16.4, 8.2)); path.addLine(to: Self.p(16.4, 12.6))
            path.addCurve(to: Self.p(10.9, 18.2), control1: Self.p(16.4, 16), control2: Self.p(14, 18.2))
            path.addCurve(to: Self.p(5.4, 12.6), control1: Self.p(7.8, 18.2), control2: Self.p(5.4, 16))
            path.closeSubpath()
            path.move(to: Self.p(16.4, 9.8)); path.addCurve(to: Self.p(16.2, 14.4), control1: Self.p(20.6, 9.6), control2: Self.p(20.6, 14.4))
            path.addPath(Self.poly([(4.4, 20.8), (17.4, 20.8)]))
        case .moon:
            path.addPath(Self.circle(11.4, 12.6, 8).subtracting(Self.circle(15.6, 9.2, 6.7)))
        case .pulse:
            path.addPath(Self.poly([(2.6, 12.6), (7.4, 12.6), (9.7, 6.4), (13.2, 18.2), (15.6, 12.6), (21.4, 12.6)]))
        case .route:
            path.addPath(Self.circle(6, 18, 2.3))
            path.addPath(Self.circle(18, 6, 2.3))
            path.move(to: Self.p(8.2, 17.4)); path.addCurve(to: Self.p(15.8, 6.6), control1: Self.p(15, 16.6), control2: Self.p(9, 7.8))
        case .steps:
            path.addPath(Self.rrect(4.8, 4.4, 4.8, 8.2, 2.4))
            path.addPath(Self.circle(7.2, 15.6, 1.7))
            path.addPath(Self.rrect(14.4, 8.6, 4.8, 8.2, 2.4))
            path.addPath(Self.circle(16.8, 19.8, 1.7))
        case .laps:
            path.addPath(Self.rrect(2.8, 6.6, 18.4, 10.8, 5.4))
            path.addPath(Self.rrect(6.4, 10, 11.2, 4, 2))
        case .checkin:
            path.addPath(Self.rrect(3.4, 4.2, 17.2, 12.6, 4.2))
            path.addPath(Self.poly([(7.8, 16.8), (7, 20.6), (11.6, 16.8)]))
        case .bed:
            path.addPath(Self.poly([(3, 6.4), (3, 19.2)]))
            path.addPath(Self.poly([(3, 16.6), (21, 16.6)]))
            path.move(to: Self.p(3, 12.8)); path.addLine(to: Self.p(17.6, 12.8))
            path.addCurve(to: Self.p(21, 16.2), control1: Self.p(19.6, 12.8), control2: Self.p(21, 14.2))
            path.addLine(to: Self.p(21, 19.2))
            path.addPath(Self.rrect(5.2, 9, 5.4, 3.2, 1.6))
        case .trend:
            path.addPath(Self.poly([(4, 4), (4, 20), (20, 20)]))
            path.addPath(Self.poly([(7.2, 16), (11, 12.2), (14, 14.6), (19.4, 7.8)]))
        case .target:
            path.addPath(Self.circle(12, 12, 8.6))
            path.addPath(Self.circle(12, 12, 4.8))
        case .question:
            path.addPath(Self.circle(12, 12, 8.8))
            path.move(to: Self.p(9.3, 9.7)); path.addCurve(to: Self.p(14.7, 9.7), control1: Self.p(9.3, 5.9), control2: Self.p(14.7, 5.9))
            path.addCurve(to: Self.p(12, 13.7), control1: Self.p(14.7, 11.9), control2: Self.p(12, 11.5))
        case .flame:
            path.move(to: Self.p(12.2, 3))
            path.addCurve(to: Self.p(17.6, 14.6), control1: Self.p(12.6, 7.2), control2: Self.p(17.6, 9.6))
            path.addCurve(to: Self.p(12, 20.6), control1: Self.p(17.6, 18.2), control2: Self.p(15, 20.6))
            path.addCurve(to: Self.p(6.4, 14.6), control1: Self.p(9, 20.6), control2: Self.p(6.4, 18.2))
            path.addCurve(to: Self.p(9, 9.4), control1: Self.p(6.4, 12.2), control2: Self.p(7.8, 10.8))
            path.addCurve(to: Self.p(12.2, 3), control1: Self.p(10.6, 8.6), control2: Self.p(12.2, 6.2))
        case .morning:
            path.addPath(Self.poly([(3, 17.6), (21, 17.6)]))
            path.addPath(Self.poly([(7.4, 20.8), (16.6, 20.8)]))
            path.addPath(Self.poly([(12, 6.4), (12, 8.8)]))
            path.addPath(Self.poly([(5, 10.4), (6.8, 12.2)]))
            path.addPath(Self.poly([(19, 10.4), (17.2, 12.2)]))
        case .evening:
            path.addPath(Self.circle(10.6, 12.6, 7.2).subtracting(Self.circle(14.4, 9.6, 6)))
        case .expert:
            path.addPath(Self.circle(12, 8.2, 3.4))
            path.move(to: Self.p(5, 20.4)); path.addCurve(to: Self.p(19, 20.4), control1: Self.p(5, 13.6), control2: Self.p(19, 13.6))
        case .spark:
            path.move(to: Self.p(12, 3.4))
            path.addQuadCurve(to: Self.p(20.6, 12), control: Self.p(13, 11))
            path.addQuadCurve(to: Self.p(12, 20.6), control: Self.p(13, 13))
            path.addQuadCurve(to: Self.p(3.4, 12), control: Self.p(11, 13))
            path.addQuadCurve(to: Self.p(12, 3.4), control: Self.p(11, 11))
        }
        return path
    }

    /// The accent of the icon: a stroke (`accentFilled == false`) or a filled dot.
    var accent: Path {
        var path = Path()
        switch self {
        case .sun: path.addPath(Self.circle(12, 12, 1.5))
        case .journal: path.addPath(Self.poly([(11.6, 15.6), (14, 15.6)]))
        case .dumbbell: path.addPath(Self.poly([(10.4, 12), (13.6, 12)]))
        case .body: path.addPath(Self.circle(12, 12.3, 1.3))
        case .bowl:
            path.move(to: Self.p(9.8, 8)); path.addQuadCurve(to: Self.p(9.8, 4), control: Self.p(8.2, 6))
            path.move(to: Self.p(14.2, 8)); path.addQuadCurve(to: Self.p(14.2, 4), control: Self.p(12.6, 6))
        case .cup:
            path.move(to: Self.p(9, 5.6)); path.addQuadCurve(to: Self.p(9, 2.6), control: Self.p(7.8, 4.1))
            path.move(to: Self.p(13, 5.6)); path.addQuadCurve(to: Self.p(13, 2.6), control: Self.p(11.8, 4.1))
        case .moon: path.addPath(Self.circle(18.4, 5.6, 1.2))
        case .pulse: path.addPath(Self.circle(21.4, 12.6, 1.3))
        case .route: path.addPath(Self.circle(18, 6, 1.0))
        case .steps: break
        case .laps: path.addPath(Self.circle(17.4, 6.6, 1.5))
        case .checkin: path.addPath(Self.poly([(8.4, 10.6), (10.9, 13.1), (15.6, 8.2)]))
        case .bed: break
        case .trend: path.addPath(Self.poly([(15.6, 7.4), (19.6, 7.4), (19.6, 11.4)]))
        case .target: path.addPath(Self.circle(12, 12, 1.7))
        case .question: path.addPath(Self.circle(12, 16.7, 1.0))
        case .flame:
            path.move(to: Self.p(12, 13.4))
            path.addCurve(to: Self.p(14.2, 17), control1: Self.p(12.4, 14.8), control2: Self.p(14.2, 15.6))
            path.addCurve(to: Self.p(12, 19), control1: Self.p(14.2, 18.2), control2: Self.p(13.2, 19))
            path.addCurve(to: Self.p(9.8, 17), control1: Self.p(10.8, 19), control2: Self.p(9.8, 18.2))
            path.addCurve(to: Self.p(12, 13.4), control1: Self.p(9.8, 15.6), control2: Self.p(11.6, 14.8))
        case .morning:
            path.addArc(center: Self.p(12, 17.6), radius: 5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        case .evening:
            path.addPath(Self.circle(18.4, 6, 1.1)); path.addPath(Self.circle(20.2, 11.6, 0.8))
        case .expert: path.addPath(Self.circle(18.6, 5, 1.2))
        case .spark: path.addPath(Self.circle(12, 12, 1.4))
        }
        return path
    }

    var accentFilled: Bool {
        switch self {
        case .sun, .body, .moon, .pulse, .route, .laps, .target, .question, .evening, .expert, .spark: true
        default: false
        }
    }
}

struct ATIconShape: Shape {
    let kind: ATIcon
    var accent = false
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let t = CGAffineTransform(translationX: rect.midX - 12 * s, y: rect.midY - 12 * s).scaledBy(x: s, y: s)
        return (accent ? kind.accent : kind.line).applying(t)
    }
}

/// One domain icon: the line in `color`, its accent in `accent`. `drawn` (0…1) draws the line in, for variant B.
public struct ATDomainIcon: View {
    let kind: ATIcon
    var size: CGFloat
    var color: Color
    var accent: Color
    var weight: CGFloat
    var drawn: Double
    public init(_ kind: ATIcon, size: CGFloat = 24, color: Color = VK.ink, accent: Color = AT.sea, weight: CGFloat? = nil, drawn: Double = 1) {
        self.kind = kind; self.size = size; self.color = color; self.accent = accent
        self.weight = weight ?? Swift.max(1.25, size / 15); self.drawn = drawn
    }
    public var body: some View {
        let style = StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round)
        ZStack {
            ATIconShape(kind: kind).trim(from: 0, to: drawn).stroke(color, style: style)
            if kind.accentFilled {
                ATIconShape(kind: kind, accent: true).fill(accent).opacity(drawn)
            } else {
                ATIconShape(kind: kind, accent: true).trim(from: 0, to: drawn).stroke(accent, style: style)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A domain icon on its own small plate — where the shipped look had a glossy 3D picture.
public struct ATIconPlate: View {
    let kind: ATIcon
    var size: CGFloat
    var tint: Color
    public init(_ kind: ATIcon, size: CGFloat = 36, tint: Color = AT.sea) { self.kind = kind; self.size = size; self.tint = tint }
    public var body: some View {
        ATDomainIcon(kind, size: size * 0.6, color: VK.ink, accent: tint)
            .frame(width: size, height: size)
            .background(Circle().fill(tint.opacity(0.13)))
            .overlay(Circle().strokeBorder(tint.opacity(0.22), lineWidth: 1))
            .accessibilityHidden(true)
    }
}

#if canImport(UIKit)
extension ATIcon {
    /// A template image of the icon for bars that only take images (the tab bar).
    @MainActor public func image(size: CGFloat = 26, weight: CGFloat = 1.7) -> Image {
        let s = size / 24
        let t = CGAffineTransform(scaleX: s, y: s)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let ui = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.setLineWidth(weight); cg.setLineCap(.round); cg.setLineJoin(.round)
            cg.setStrokeColor(UIColor.black.cgColor); cg.setFillColor(UIColor.black.cgColor)
            cg.addPath(line.applying(t).cgPath); cg.strokePath()
            cg.addPath(accent.applying(t).cgPath)
            if accentFilled { cg.fillPath() } else { cg.strokePath() }
        }
        return Image(uiImage: ui.withRenderingMode(.alwaysTemplate))
    }
}
#endif
