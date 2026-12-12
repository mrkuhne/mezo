import SwiftUI
import BoopCore
import BoopDesign

/// Boop's mood after a check-in (mezo-r36n9.340 spec §5.7, from the approved spike): the sun-with-eyes face acting out
/// the state the answers add up to (`CheckinMood.pick`).

extension CheckinMood {
    /// The hero band's tone (the Ma page's top band, owner: „mint a Ma oldalon").
    var heroTone: VKHeroTone {
        switch self {
        case .ragyogo, .lenduletes, .elegedett, .izomlazas: .terheles
        case .nyugodt, .kapcsolodo, .kiegyensulyozott: .regeneracio
        case .kimerult, .almos, .kodos, .lehangolt: .alvas
        case .feszult, .fajos: .naplo
        case .ehes, .sovargo: .kaja
        }
    }

    var tint: (Color, Color) {
        switch self {
        case .fajos: (Color(red: 1, green: 0.78, blue: 0.7), Color(red: 0.93, green: 0.42, blue: 0.36))
        case .feszult: (Color(red: 1, green: 0.72, blue: 0.55), Color(red: 0.95, green: 0.36, blue: 0.22))
        case .kimerult, .almos: (Color(red: 0.92, green: 0.86, blue: 0.75), Color(red: 0.78, green: 0.62, blue: 0.45))
        case .kodos: (Color(red: 0.9, green: 0.9, blue: 0.92), Color(red: 0.66, green: 0.68, blue: 0.78))
        case .lehangolt: (Color(red: 0.82, green: 0.86, blue: 1), Color(red: 0.5, green: 0.58, blue: 0.9))
        default: (Color(red: 1, green: 0.93, blue: 0.76), VK.terheles)
        }
    }

}

struct BoopMoodView: View {
    let mood: CheckinMood
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { ctx in
            let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
            ZStack {
                props(t, behind: true)
                face(t)
                    .offset(x: motion(t).x, y: motion(t).y)
                    .rotationEffect(.degrees(motion(t).r))
                    .scaleEffect(motion(t).s)
                props(t, behind: false)
            }
            .frame(width: size * 1.9, height: size * 1.6)
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: mood)
        .accessibilityElement()
        .accessibilityLabel("Atlas: \(mood.title)")
    }

    private func motion(_ t: Double) -> (x: CGFloat, y: CGFloat, r: Double, s: CGFloat) {
        switch mood {
        case .ragyogo: (0, -CGFloat(abs(sin(t * 3.2))) * size * 0.16, 0, 1 + 0.03 * CGFloat(sin(t * 6.4)))
        case .lenduletes: (CGFloat(sin(t * 2.4)) * size * 0.06, -CGFloat(abs(sin(t * 4.8))) * size * 0.08, sin(t * 2.4) * 6, 1)
        case .feszult: (CGFloat(sin(t * 31)) * 1.6, 0, 0, 0.94)
        case .kimerult, .almos: (0, size * 0.06, sin(t * 0.7) * 4, 0.97 + 0.02 * CGFloat(sin(t * 0.9)))
        case .lehangolt: (0, size * 0.05 + CGFloat(sin(t * 0.8)) * 2, -4, 0.96)
        case .nyugodt, .kapcsolodo: (0, CGFloat(sin(t * 1.1)) * size * 0.05, sin(t * 0.55) * 3, 1)
        case .ehes, .sovargo: (CGFloat(sin(t * 5)) * 3, 0, sin(t * 2.5) * 5, 1)
        case .kodos: (CGFloat(sin(t * 0.9)) * 4, 0, sin(t * 0.9) * 7, 1)
        case .fajos: (0, 0, -3, 0.97 + 0.015 * CGFloat(sin(t * 2)))
        case .izomlazas: (0, 0, sin(t * 1.3) * 10, 1)
        case .elegedett: (0, CGFloat(sin(t * 1.4)) * 3, sin(t * 1.4) * 4, 1 + 0.02 * CGFloat(sin(t * 2.8)))
        case .kiegyensulyozott: (0, CGFloat(sin(t * 1.2)) * 2, 0, 1 + 0.02 * CGFloat(sin(t * 1.6)))
        }
    }

    private func face(_ t: Double) -> some View {
        let (light, strong) = mood.tint
        return ZStack {
            Circle().fill(strong.opacity(0.35)).blur(radius: size * 0.28).frame(width: size * 1.35, height: size * 1.35)
            Circle().fill(RadialGradient(colors: [light, strong.opacity(0.85), strong], center: .init(x: 0.32, y: 0.26),
                                         startRadius: 1, endRadius: size * 0.8))
                .frame(width: size, height: size)
            eyes(t).offset(y: -size * 0.04)
            mouth.offset(y: size * 0.2)
            if [.ragyogo, .lenduletes, .elegedett, .kapcsolodo].contains(mood) {
                HStack(spacing: size * 0.5) {
                    Circle().fill(Color(red: 1, green: 0.5, blue: 0.5).opacity(0.45))
                    Circle().fill(Color(red: 1, green: 0.5, blue: 0.5).opacity(0.45))
                }
                .frame(width: size * 0.78, height: size * 0.14).offset(y: size * 0.1)
            }
            Ellipse().fill(.white.opacity(0.55)).frame(width: size * 0.3, height: size * 0.14).blur(radius: 2)
                .offset(x: -size * 0.2, y: -size * 0.3)
        }
    }

    private var ink: Color { VK.onHue.opacity(0.88) }

    @ViewBuilder private func eyes(_ t: Double) -> some View {
        let w = size * 0.12, h = size * 0.2, gap = size * 0.22
        let blink = (t.truncatingRemainder(dividingBy: 4.2)) < 0.14 && !reduceMotion
        HStack(spacing: gap) {
            ForEach(0..<2, id: \.self) { k in
                switch mood {
                case .ragyogo, .elegedett, .kapcsolodo, .nyugodt:
                    Arc(up: true).stroke(ink, style: StrokeStyle(lineWidth: size * 0.05, lineCap: .round)).frame(width: w * 1.6, height: h * 0.5)
                case .kimerult, .almos:
                    Capsule().fill(ink).frame(width: w * 1.5, height: size * 0.04)
                case .feszult:
                    ZStack {
                        Capsule().fill(ink).frame(width: w, height: h * (blink ? 0.1 : 0.85))
                        Capsule().fill(ink).frame(width: w * 1.7, height: size * 0.035)
                            .rotationEffect(.degrees(k == 0 ? 18 : -18)).offset(y: -h * 0.75)
                    }
                case .lehangolt, .fajos:
                    ZStack {
                        Capsule().fill(ink).frame(width: w, height: h * (blink ? 0.1 : 0.8))
                        Capsule().fill(ink).frame(width: w * 1.6, height: size * 0.035)
                            .rotationEffect(.degrees(k == 0 ? -16 : 16)).offset(y: -h * 0.72)
                    }
                case .kodos:
                    SpiralEye(t: t).stroke(ink, style: StrokeStyle(lineWidth: size * 0.03, lineCap: .round)).frame(width: w * 1.8, height: w * 1.8)
                case .ehes, .sovargo:
                    Circle().fill(ink).frame(width: w * 1.3, height: w * 1.3)
                        .overlay(Circle().fill(.white).frame(width: w * 0.45).offset(x: w * 0.2, y: -w * 0.2))
                        .offset(x: size * 0.05 * CGFloat(sin(t * 1.6)))
                case .izomlazas:
                    Arc(up: false).stroke(ink, style: StrokeStyle(lineWidth: size * 0.045, lineCap: .round)).frame(width: w * 1.5, height: h * 0.4)
                default:
                    Capsule().fill(ink).frame(width: w, height: blink ? h * 0.1 : h)
                }
            }
        }
    }

    @ViewBuilder private var mouth: some View {
        switch mood {
        case .ragyogo, .lenduletes, .elegedett, .kapcsolodo:
            Arc(up: false).fill(ink).frame(width: size * 0.3, height: size * 0.14)
        case .nyugodt, .kiegyensulyozott:
            Arc(up: false).stroke(ink, style: StrokeStyle(lineWidth: size * 0.04, lineCap: .round)).frame(width: size * 0.22, height: size * 0.07)
        case .lehangolt, .fajos:
            Arc(up: true).stroke(ink, style: StrokeStyle(lineWidth: size * 0.04, lineCap: .round)).frame(width: size * 0.2, height: size * 0.06)
        case .feszult:
            Wave().stroke(ink, style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round)).frame(width: size * 0.26, height: size * 0.05)
        case .kimerult, .almos, .ehes, .sovargo:
            Ellipse().fill(ink).frame(width: size * 0.12, height: size * 0.14)
        case .kodos, .izomlazas:
            Capsule().fill(ink).frame(width: size * 0.18, height: size * 0.035)
        }
    }

    // MARK: props around the face

    @ViewBuilder private func props(_ t: Double, behind: Bool) -> some View {
        switch (mood, behind) {
        case (.ragyogo, true):
            ForEach(0..<10, id: \.self) { k in
                Capsule().fill(Color(red: 1, green: 0.82, blue: 0.35).opacity(0.85)).frame(width: size * 0.05, height: size * 0.16)
                    .offset(y: -size * 0.7).rotationEffect(.degrees(Double(k) * 36 + t * 25))
            }
        case (.ragyogo, false), (.elegedett, false):
            ForEach(0..<4, id: \.self) { k in
                Sparkle().fill(.white).frame(width: size * 0.16, height: size * 0.16)
                    .offset(x: CGFloat([-0.75, 0.78, -0.6, 0.66][k]) * size, y: CGFloat([-0.45, -0.55, 0.42, 0.36][k]) * size)
                    .scaleEffect(0.6 + 0.4 * abs(sin(t * 2.2 + Double(k))))
            }
        case (.lenduletes, false):
            ForEach(0..<3, id: \.self) { k in
                Capsule().fill(.white.opacity(0.7)).frame(width: size * (0.3 - CGFloat(k) * 0.06), height: size * 0.04)
                    .offset(x: -size * 0.85 - CGFloat(sin(t * 6 + Double(k))) * 6, y: CGFloat(k - 1) * size * 0.18)
            }
        case (.feszult, false):
            Drop().fill(Color(red: 0.6, green: 0.8, blue: 1)).frame(width: size * 0.12, height: size * 0.18)
                .offset(x: size * 0.5, y: -size * 0.3 + CGFloat((t * 0.8).truncatingRemainder(dividingBy: 1)) * size * 0.25)
        case (.kimerult, false), (.almos, false):
            ForEach(0..<3, id: \.self) { k in
                let phase = (t * 0.35 + Double(k) * 0.33).truncatingRemainder(dividingBy: 1)
                Text("z").font(.system(size: size * (0.14 + 0.06 * CGFloat(k)), weight: .heavy, design: .rounded))
                    .foregroundStyle(.white.opacity(1 - phase))
                    .offset(x: size * (0.5 + 0.3 * CGFloat(phase)), y: -size * (0.35 + 0.5 * CGFloat(phase)))
            }
        case (.kodos, false):
            ForEach(0..<3, id: \.self) { k in
                Circle().fill(.white.opacity(0.75)).frame(width: size * 0.42, height: size * 0.42).blur(radius: 9)
                    .offset(x: CGFloat(sin(t * 0.7 + Double(k) * 2)) * size * 0.4, y: -size * 0.45 + CGFloat(k) * 6)
            }
        case (.lehangolt, false):
            ZStack {
                ZStack {
                    Circle().frame(width: size * 0.3).offset(x: -size * 0.12)
                    Circle().frame(width: size * 0.38).offset(x: size * 0.08, y: -size * 0.05)
                    Capsule().frame(width: size * 0.62, height: size * 0.22).offset(y: size * 0.06)
                }
                .foregroundStyle(Color(white: 0.78))
                ForEach(0..<3, id: \.self) { k in
                    let phase = (t * 1.1 + Double(k) * 0.33).truncatingRemainder(dividingBy: 1)
                    Capsule().fill(Color(red: 0.55, green: 0.7, blue: 1)).frame(width: 3, height: 9)
                        .offset(x: CGFloat(k - 1) * size * 0.16, y: size * 0.2 + CGFloat(phase) * size * 0.28).opacity(1 - phase)
                }
            }
            .offset(x: CGFloat(sin(t * 0.6)) * 6, y: -size * 0.78)
        case (.ehes, false):
            Capsule().fill(Color(white: 0.92)).frame(width: size * 0.07, height: size * 0.5)
                .rotationEffect(.degrees(-20 + sin(t * 6) * 8)).offset(x: size * 0.66, y: size * 0.12)
        case (.sovargo, false):
            ZStack {
                Circle().fill(Color(red: 0.8, green: 0.55, blue: 0.3)).frame(width: size * 0.38)
                ForEach(0..<4, id: \.self) { k in
                    Circle().fill(Color(red: 0.32, green: 0.18, blue: 0.1)).frame(width: size * 0.06)
                        .offset(x: CGFloat(cos(Double(k) * 1.6)) * size * 0.09, y: CGFloat(sin(Double(k) * 1.6)) * size * 0.09)
                }
            }
            .offset(x: size * 0.72, y: -size * 0.35 + CGFloat(sin(t * 2)) * 5)
            .rotationEffect(.degrees(sin(t * 3) * 6))
        case (.fajos, false):
            ZStack {
                RoundedRectangle(cornerRadius: 4).fill(Color(red: 1, green: 0.9, blue: 0.8)).frame(width: size * 0.36, height: size * 0.12)
                RoundedRectangle(cornerRadius: 4).fill(Color(red: 1, green: 0.9, blue: 0.8)).frame(width: size * 0.12, height: size * 0.36)
            }
            .rotationEffect(.degrees(35)).offset(x: size * 0.3, y: -size * 0.34)
        case (.izomlazas, false):
            ForEach([-1.0, 1.0], id: \.self) { side in
                Capsule().fill(Color(red: 1, green: 0.85, blue: 0.5)).frame(width: size * 0.09, height: size * 0.38)
                    .rotationEffect(.degrees(side * (35 + sin(t * 1.3) * 12)))
                    .offset(x: CGFloat(side) * size * 0.62, y: -size * 0.2)
            }
        case (.kapcsolodo, false):
            Circle().fill(RadialGradient(colors: [Color(red: 0.7, green: 0.95, blue: 0.8), VK.regen], center: .topLeading,
                                         startRadius: 1, endRadius: size * 0.3))
                .frame(width: size * 0.42, height: size * 0.42)
                .offset(x: size * 0.78 + CGFloat(sin(t * 1.1)) * 4, y: size * 0.2 + CGFloat(cos(t * 1.1)) * 4)
        case (.nyugodt, false):
            ForEach(0..<2, id: \.self) { k in
                Capsule().fill(.white.opacity(0.35)).frame(width: size * 1.6, height: size * 0.05)
                    .offset(x: CGFloat(sin(t * 0.5 + Double(k))) * 10, y: size * (0.62 + 0.1 * CGFloat(k)))
            }
        default:
            EmptyView()
        }
    }
}

// MARK: - small shapes

struct Arc: Shape {
    let up: Bool
    func path(in r: CGRect) -> Path {
        var p = Path()
        if up {
            p.move(to: CGPoint(x: r.minX, y: r.maxY)); p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height))
        } else {
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY + r.height))
        }
        return p
    }
}

struct Wave: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        for k in 1...4 {
            let x = r.minX + r.width * CGFloat(k) / 4
            p.addQuadCurve(to: CGPoint(x: x, y: r.midY), control: CGPoint(x: x - r.width / 8, y: k % 2 == 0 ? r.maxY : r.minY))
        }
        return p
    }
}

struct Drop: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY), control: CGPoint(x: r.maxX + r.width * 0.3, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.minY), control: CGPoint(x: r.minX - r.width * 0.3, y: r.maxY))
        return p
    }
}

struct Sparkle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        p.move(to: CGPoint(x: c.x, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: r.maxY), control: c)
        p.addQuadCurve(to: CGPoint(x: r.minX, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: r.minY), control: c)
        return p
    }
}

struct SpiralEye: Shape {
    let t: Double
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY)
        for k in 0...60 {
            let a = Double(k) / 60 * .pi * 4 + t * 2
            let rad = CGFloat(k) / 60 * r.width / 2
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * rad, y: c.y + CGFloat(sin(a)) * rad)
            if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
}
