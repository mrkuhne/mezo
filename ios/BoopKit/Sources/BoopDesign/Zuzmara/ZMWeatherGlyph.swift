import SwiftUI

/// The weather marks of Atlas · Zúzmara (round 2 §1, mezo-r36n9.439): a day's composite weather and the week's load
/// forecast as weather (laza = clear, rendben = haze, szoros = wind, túl sok = drift).
public enum ZMWeatherKind: String, CaseIterable, Sendable {
    case clear, haze, wind, drift, fog, snow, night

    /// The Hungarian word, for a VoiceOver label or a caption.
    public var word: String {
        switch self {
        case .clear: "Derült"
        case .haze: "Fátyolfelhő"
        case .wind: "Szél"
        case .drift: "Hófúvás"
        case .fog: "Köd"
        case .snow: "Havazás"
        case .night: "Csillagos éj"
        }
    }
}

/// A weather mark in the kit's line family: drawn on the 24 × 24 grid, round caps, the same stroke as `ZMGlyphView`.
/// Decorative (the caller labels it, e.g. with `kind.word`).
public struct ZMWeatherGlyph: View {
    let kind: ZMWeatherKind
    let size: CGFloat
    let weight: CGFloat
    public init(_ kind: ZMWeatherKind, size: CGFloat = 22, weight: CGFloat = 1.6) {
        self.kind = kind; self.size = size; self.weight = weight
    }
    public var body: some View {
        ZMWeatherGlyphShape(kind: kind)
            .stroke(style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

public struct ZMWeatherGlyphShape: Shape {
    let kind: ZMWeatherKind
    public init(kind: ZMWeatherKind) { self.kind = kind }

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
        /// Rays around (cx, cy) at the given angles (degrees; 0 = right, 90 = down).
        func rays(_ cx: CGFloat, _ cy: CGFloat, from r0: CGFloat, to r1: CGFloat, at angles: [Double]) -> Path {
            var q = Path()
            for a in angles {
                let c = CGFloat(cos(a * .pi / 180)), n = CGFloat(sin(a * .pi / 180))
                q.move(to: p(cx + c * r0, cy + n * r0)); q.addLine(to: p(cx + c * r1, cy + n * r1))
            }
            return q
        }
        /// A wind line from x0 to x1 at y, ending in a curl of radius r (up: above the line, else below).
        func gust(_ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat, curl r: CGFloat, up: Bool) -> Path {
            var q = Path()
            q.move(to: p(x0, y)); q.addLine(to: p(x1, y))
            if up {
                q.addArc(center: p(x1, y - r), radius: r * s, startAngle: .degrees(90), endAngle: .degrees(-180), clockwise: true)
            } else {
                q.addArc(center: p(x1, y + r), radius: r * s, startAngle: .degrees(-90), endAngle: .degrees(180), clockwise: false)
            }
            return q
        }
        /// A cloud whose bottom runs from x0 to x1 at y (about 9.5 units tall at scale 1).
        func cloud(_ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat, _ k: CGFloat = 1) -> Path {
            var c = Path()
            let w = x1 - x0
            c.move(to: p(x0, y))
            c.addLine(to: p(x1, y))
            c.addCurve(to: p(x1 + 0.05 * w, y - 6 * k), control1: p(x1 + 0.36 * w, y), control2: p(x1 + 0.38 * w, y - 5.4 * k))
            c.addCurve(to: p(x0 + 0.2 * w, y - 6.6 * k), control1: p(x1 - 0.08 * w, y - 10.4 * k), control2: p(x0 + 0.33 * w, y - 10.6 * k))
            c.addCurve(to: p(x0, y), control1: p(x0 - 0.26 * w, y - 6.4 * k), control2: p(x0 - 0.33 * w, y))
            return c
        }

        var path = Path()
        switch kind {
        case .clear:   // a full sun with eight rays
            path.addPath(circle(12, 12, 4.2))
            path.addPath(rays(12, 12, from: 6.9, to: 9.4, at: [0, 45, 90, 135, 180, 225, 270, 315]))
        case .haze:   // a sun behind a thin cloud
            path.addArc(center: p(15.2, 9), radius: 3.4 * s, startAngle: .degrees(165), endAngle: .degrees(375), clockwise: false)
            path.addPath(rays(15.2, 9, from: 5.4, to: 7.2, at: [205, 250, 295, 340]))
            path.addPath(cloud(6.8, 15.6, 19.5, 0.9))
        case .wind:   // three gusts, two of them curling
            path.addPath(gust(3, 14, 8, curl: 2.6, up: true))
            path.addPath(line([(3, 12.5), (20.5, 12.5)]))
            path.addPath(gust(3, 16, 17, curl: 2.6, up: false))
        case .drift:   // gusts with snow racing low
            path.addPath(gust(3, 15, 7.5, curl: 2.6, up: true))
            path.addPath(line([(3, 12), (20, 12)]))
            for (x, y) in [(5.0, 17.0), (11.0, 16.0), (17.0, 17.5), (8.0, 21.0), (14.5, 21.0)] as [(CGFloat, CGFloat)] {
                path.addPath(line([(x, y + 0.6), (x + 2.6, y - 0.4)]))
            }
        case .fog:   // banks of mist, staggered
            path.addPath(line([(3, 6.5), (17, 6.5)]))
            path.addPath(line([(6.5, 10.5), (21, 10.5)]))
            path.addPath(line([(3, 14.5), (10.5, 14.5)])); path.addPath(line([(13.5, 14.5), (19, 14.5)]))
            path.addPath(line([(7, 18.5), (21, 18.5)]))
        case .snow:   // a heavy cloud letting snow fall
            path.addPath(cloud(6.3, 16.4, 13.5))
            for (x, y) in [(7.5, 17.6), (12, 19.8), (16.5, 17.6), (9.8, 22.2), (14.2, 22.2)] as [(CGFloat, CGFloat)] {
                path.addPath(circle(x, y, 0.55))
            }
        case .night:   // a crescent moon and two stars
            var m = Path()
            m.addArc(center: p(10.5, 13.5), radius: 7 * s, startAngle: .degrees(-60), endAngle: .degrees(200), clockwise: false)
            m.addQuadCurve(to: p(14, 7.44), control: p(9.5, 14.2))
            path.addPath(m)
            path.addPath(line([(18.5, 3), (18.5, 8)])); path.addPath(line([(16, 5.5), (21, 5.5)]))
            path.addPath(line([(20, 11), (20, 14)])); path.addPath(line([(18.5, 12.5), (21.5, 12.5)]))
        }
        return path
    }
}
