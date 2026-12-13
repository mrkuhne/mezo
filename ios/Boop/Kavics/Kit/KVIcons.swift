import SwiftUI
import BoopDesign

/// The look's own line glyphs: thin, round-capped, drawn on a 24-unit box. Only what carries the identity is
/// drawn here (the five pages, the six food doors' family marks); utility glyphs stay system symbols at light weight.
enum KVGlyph: String, Sendable {
    case ma, etel, naplo, edzes, test
    case leaf, moon, drop

    func path(in r: CGRect) -> Path {
        let u = min(r.width, r.height) / 24
        let o = CGPoint(x: r.midX - 12 * u, y: r.midY - 12 * u)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x * u, y: o.y + y * u) }
        var path = Path()
        switch self {
        case .ma:   // the sun over a pebble's horizon
            path.move(to: p(3, 17)); path.addLine(to: p(21, 17))
            path.addArc(center: p(12, 17), radius: 5 * u, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            path.move(to: p(12, 6)); path.addLine(to: p(12, 8.4))
            path.move(to: p(5.2, 9.6)); path.addLine(to: p(6.9, 11.3))
            path.move(to: p(18.8, 9.6)); path.addLine(to: p(17.1, 11.3))
            path.move(to: p(7, 20.5)); path.addLine(to: p(17, 20.5))
        case .etel: // a bowl with a sprig
            path.move(to: p(3.5, 12)); path.addLine(to: p(20.5, 12))
            path.move(to: p(4.5, 12))
            path.addCurve(to: p(19.5, 12), control1: p(5, 21.5), control2: p(19, 21.5))
            path.move(to: p(12, 12))
            path.addCurve(to: p(15.5, 4.5), control1: p(12, 8.5), control2: p(13.2, 5.8))
            path.addCurve(to: p(12.6, 9), control1: p(15.8, 7.2), control2: p(14.4, 8.6))
        case .naplo: // an open page with a bookmark
            path.addRoundedRect(in: CGRect(origin: p(5, 3.5), size: CGSize(width: 14 * u, height: 17 * u)),
                                cornerSize: CGSize(width: 3 * u, height: 3 * u))
            path.move(to: p(8.5, 9)); path.addLine(to: p(15.5, 9))
            path.move(to: p(8.5, 12.5)); path.addLine(to: p(15.5, 12.5))
            path.move(to: p(8.5, 16)); path.addLine(to: p(12.5, 16))
        case .edzes: // a dumbbell
            path.move(to: p(8, 12)); path.addLine(to: p(16, 12))
            path.addRoundedRect(in: CGRect(origin: p(5, 7), size: CGSize(width: 3 * u, height: 10 * u)),
                                cornerSize: CGSize(width: 1.4 * u, height: 1.4 * u))
            path.addRoundedRect(in: CGRect(origin: p(16, 7), size: CGSize(width: 3 * u, height: 10 * u)),
                                cornerSize: CGSize(width: 1.4 * u, height: 1.4 * u))
            path.move(to: p(2.5, 10)); path.addLine(to: p(2.5, 14))
            path.move(to: p(21.5, 10)); path.addLine(to: p(21.5, 14))
        case .test: // a heart with a pulse
            path.move(to: p(12, 20))
            path.addCurve(to: p(3.5, 9.5), control1: p(7, 16.5), control2: p(3.5, 13.5))
            path.addCurve(to: p(12, 7.2), control1: p(3.5, 4.5), control2: p(9.8, 3.8))
            path.addCurve(to: p(20.5, 9.5), control1: p(14.2, 3.8), control2: p(20.5, 4.5))
            path.addCurve(to: p(12, 20), control1: p(20.5, 13.5), control2: p(17, 16.5))
            path.move(to: p(7.5, 12.2)); path.addLine(to: p(10, 12.2)); path.addLine(to: p(11.4, 9.8))
            path.addLine(to: p(13, 14.4)); path.addLine(to: p(14.2, 12.2)); path.addLine(to: p(16.5, 12.2))
        case .leaf:
            path.move(to: p(5, 19))
            path.addCurve(to: p(19, 5), control1: p(5, 10), control2: p(11, 5))
            path.addCurve(to: p(5, 19), control1: p(19, 13), control2: p(14, 19))
            path.move(to: p(5, 19)); path.addLine(to: p(13.5, 10.5))
        case .moon:
            path.move(to: p(19, 14.5))
            path.addCurve(to: p(9.5, 5), control1: p(13.5, 15.5), control2: p(8.5, 10.5))
            path.addCurve(to: p(19, 14.5), control1: p(2.5, 8), control2: p(10, 21.5))
        case .drop:
            path.move(to: p(12, 3.5))
            path.addCurve(to: p(5.5, 14), control1: p(9.5, 7.5), control2: p(5.5, 10.5))
            path.addCurve(to: p(18.5, 14), control1: p(5.5, 22.5), control2: p(18.5, 22.5))
            path.addCurve(to: p(12, 3.5), control1: p(18.5, 10.5), control2: p(14.5, 7.5))
        }
        return path
    }
}

/// A Kavics line glyph at a size, stroked in the current foreground style.
struct KVIcon: View {
    let glyph: KVGlyph
    var size: CGFloat = 24
    var weight: CGFloat = 1.7

    var body: some View {
        GlyphShape(glyph: glyph)
            .stroke(style: StrokeStyle(lineWidth: weight * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private struct GlyphShape: Shape {
        let glyph: KVGlyph
        func path(in rect: CGRect) -> Path { glyph.path(in: rect) }
    }
}

extension VKTab {
    var kvGlyph: KVGlyph {
        switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
}

/// ATLAS's own mark: one matte sage pebble, lit from the top left. It is the face of the assistant everywhere
/// (the bar's entry, the daily message, the chat) and never a sparkle.
struct KVAtlasMark: View {
    var size: CGFloat = 28
    /// A slow breath while ATLAS is working on an answer; still otherwise and under Reduce Motion.
    var thinking = false
    @State private var breath = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            PebbleShape()
                .fill(LinearGradient(colors: [KVHue.sage.soft, KVHue.sage.strong],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            PebbleShape()
                .fill(RadialGradient(colors: [Color.white.opacity(0.55), .clear],
                                     center: UnitPoint(x: 0.3, y: 0.24), startRadius: 0, endRadius: size * 0.5))
            PebbleShape().stroke(Color.white.opacity(0.25), lineWidth: 0.8)
        }
        .frame(width: size, height: size * 0.86)
        .rotationEffect(.degrees(-8))
        .scaleEffect(breath ? 1.07 : 1)
        .shadow(color: KV.liftShade.opacity(0.8), radius: size * 0.12, x: size * 0.05, y: size * 0.1)
        .onChange(of: thinking, initial: true) { _, on in
            guard !reduceMotion else { return }
            if on {
                withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { breath = true }
            } else {
                withAnimation(KVMotion.component) { breath = false }
            }
        }
        .accessibilityHidden(true)
    }

    /// A river pebble: an ellipse that is a little heavier on one side.
    private struct PebbleShape: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            let w = r.width, h = r.height
            p.move(to: CGPoint(x: r.minX + w * 0.5, y: r.minY))
            p.addCurve(to: CGPoint(x: r.maxX, y: r.minY + h * 0.52),
                       control1: CGPoint(x: r.minX + w * 0.82, y: r.minY), control2: CGPoint(x: r.maxX, y: r.minY + h * 0.2))
            p.addCurve(to: CGPoint(x: r.minX + w * 0.46, y: r.maxY),
                       control1: CGPoint(x: r.maxX, y: r.minY + h * 0.86), control2: CGPoint(x: r.minX + w * 0.76, y: r.maxY))
            p.addCurve(to: CGPoint(x: r.minX, y: r.minY + h * 0.5),
                       control1: CGPoint(x: r.minX + w * 0.16, y: r.maxY), control2: CGPoint(x: r.minX, y: r.minY + h * 0.82))
            p.addCurve(to: CGPoint(x: r.minX + w * 0.5, y: r.minY),
                       control1: CGPoint(x: r.minX, y: r.minY + h * 0.18), control2: CGPoint(x: r.minX + w * 0.2, y: r.minY))
            p.closeSubpath()
            return p
        }
    }
}

/// The still life of a page head: a matte ceramic object with a sage sprig (`KavicsArt.xcassets`). When the picture
/// is missing the look draws its own pebbles, so a page is never without its object.
struct KVHeroArt: View {
    let name: String
    var hue: KVHue = .sage
    var height: CGFloat = 120
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if UIImage(named: name) != nil {
                Image(name).resizable().scaledToFit()
                    // the ceramic is lit for the ivory page; on the dark page it sits back a little
                    .brightness(scheme == .dark ? -0.14 : 0)
                    .saturation(scheme == .dark ? 0.9 : 1)
                    .shadow(color: KV.liftShade.opacity(scheme == .dark ? 0.5 : 0.35), radius: 10, x: 4, y: 10)
            } else {
                KVPebbleStack(hue: hue)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// The drawn fallback of a hero still life: three stacked pebbles and a sprig.
struct KVPebbleStack: View {
    var hue: KVHue = .sage

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Ellipse().fill(KV.liftShade.opacity(0.5)).frame(width: w * 0.8, height: h * 0.1)
                    .blur(radius: 6).position(x: w * 0.48, y: h * 0.95)
                pebble(w * 0.74, h * 0.34).position(x: w * 0.46, y: h * 0.78)
                pebble(w * 0.56, h * 0.27).position(x: w * 0.44, y: h * 0.52)
                pebble(w * 0.38, h * 0.2).position(x: w * 0.46, y: h * 0.32)
                KVIcon(glyph: .leaf, size: h * 0.46, weight: 1.3).foregroundStyle(hue.strong)
                    .rotationEffect(.degrees(18)).position(x: w * 0.8, y: h * 0.36)
            }
        }
        .aspectRatio(1.1, contentMode: .fit)
    }

    private func pebble(_ w: CGFloat, _ h: CGFloat) -> some View {
        Ellipse()
            .fill(LinearGradient(colors: [KV.surfaceHi, KV.sand], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(Ellipse().stroke(KV.rimHi, lineWidth: 1))
            .frame(width: w, height: h)
            .shadow(color: KV.liftShade.opacity(0.6), radius: 5, x: 2, y: 4)
    }
}
