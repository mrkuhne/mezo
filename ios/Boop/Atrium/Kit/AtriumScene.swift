import SwiftUI
import BoopDesign

// The room. One persistent backdrop behind all five pages: an ivory wall, an arched window with that page's view,
// and the champagne orbit around it. Drawn natively (resolution-free, two times of day, no asset weight); a generated
// picture can later replace the window's view without touching anything else. Static: it is painted once per
// (room, light, size) and never while the page scrolls.

/// The five main pages, in bar order.
enum ATRoom: String, CaseIterable, Identifiable, Sendable {
    case ma, etel, naplo, edzes, test
    var id: String { rawValue }
    var title: String {
        switch self { case .ma: "Ma"; case .etel: "Étel"; case .naplo: "Napló"; case .edzes: "Edzés"; case .test: "Test" }
    }
    var glyph: ATGlyph {
        switch self { case .ma: .ma; case .etel: .etel; case .naplo: .naplo; case .edzes: .edzes; case .test: .test }
    }
    var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

/// Where the arch stands on the screen; the pages lay their instruments out against the same numbers.
struct ATSceneMetrics: Equatable, Sendable {
    let width: CGFloat
    let topInset: CGFloat

    /// Height of the pinned header's first row (wordmark, title, date).
    static let headerRow: CGFloat = 50
    /// Height of the week strip under it.
    static let weekStrip: CGFloat = 74

    var archWidth: CGFloat { min(width * 0.60, 256) }
    var archHeight: CGFloat { archWidth * 1.32 }
    /// The arch's top edge, in the scene's (full-screen) coordinates.
    var archTop: CGFloat { topInset + Self.headerRow + Self.weekStrip + 18 }
    var archRect: CGRect { CGRect(x: (width - archWidth) / 2, y: archTop, width: archWidth, height: archHeight) }
    /// Height of a page's hero zone, measured from the top of its scroll content (which starts under the header).
    var heroHeight: CGFloat { 18 + archHeight + 26 }
}

struct AtriumScene: View {
    let room: ATRoom
    let metrics: ATSceneMetrics
    /// 0…1 along the day's arc (dawn → dusk) for the light's marker; nil parks it at the room's own place.
    var sun: Double?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas(opaque: true, rendersAsynchronously: false) { ctx, size in
            var painter = ATScenePainter(room: room, m: metrics, sun: sun, dark: scheme == .dark, size: size)
            painter.draw(&ctx)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The painting itself. Plain value code, no state.
struct ATScenePainter {
    let room: ATRoom
    let m: ATSceneMetrics
    let sun: Double?
    let dark: Bool
    let size: CGSize

    private func c(_ light: UInt32, _ night: UInt32, _ a: Double = 1) -> Color { Color(hex: dark ? night : light).opacity(a) }

    mutating func draw(_ ctx: inout GraphicsContext) {
        let full = CGRect(origin: .zero, size: size)
        let arch = m.archRect

        // the wall, lit from the upper left
        ctx.fill(Path(full), with: .linearGradient(
            Gradient(colors: [c(0xF9F5ED, 0x151B18), c(0xF1EBDF, 0x0E1210)]),
            startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: size.width * 0.6, y: min(size.height, arch.maxY + 260))))
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 70))
            l.fill(Path(ellipseIn: CGRect(x: -size.width * 0.35, y: -80, width: size.width * 0.95, height: 420)),
                   with: .color(c(0xFFFFFF, 0x24332C, dark ? 0.55 : 0.85)))
            l.fill(Path(ellipseIn: CGRect(x: size.width * 0.55, y: arch.midY - 40, width: size.width * 0.7, height: 380)),
                   with: .color(c(0xE4DCCB, 0x090C0B, 0.55)))
        }
        // leaf shadows on the wall, upper right: the garden is behind us too
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 9))
            l.opacity = dark ? 0.5 : 0.16
            var leaves = Path()
            let base = CGPoint(x: size.width + 8, y: m.topInset + 6)
            for i in 0..<7 {
                let t = CGFloat(i) / 6
                let at = CGPoint(x: base.x - 26 - t * 118, y: base.y + 30 + t * 96 + sin(t * 5) * 10)
                leaves.addPath(Self.leaf(at: at, angle: .degrees(205 + Double(i) * 17), length: 46 + t * 12, width: 15))
            }
            l.fill(leaves, with: .color(c(0x4C6247, 0x000000)))
        }

        let orbit = orbitPath(arch)
        // the far half of the orbit: behind the window
        ctx.stroke(orbit.back, with: .color(c(0xC2A56B, 0xD9BE86, dark ? 0.55 : 0.7)),
                   style: StrokeStyle(lineWidth: 1.2, lineCap: .round))

        // the opening's own shadow on the wall
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 18))
            l.fill(ATArch(foot: 4).path(in: arch.insetBy(dx: -4, dy: -4).offsetBy(dx: 5, dy: 12)),
                   with: .color(c(0x39402F, 0x000000, dark ? 0.6 : 0.22)))
        }

        // the view through the arch
        let opening = ATArch(foot: 3).path(in: arch)
        ctx.drawLayer { l in
            l.clip(to: opening)
            view(&l, arch)
            // the wall's thickness: shade inside the left jamb, light on the right
            l.drawLayer { s in
                s.addFilter(.blur(radius: 10))
                s.stroke(opening, with: .linearGradient(
                    Gradient(colors: [c(0x39402F, 0x000000, dark ? 0.75 : 0.34), c(0xFFFFFF, 0x7C8F78, dark ? 0.10 : 0.5)]),
                    startPoint: CGPoint(x: arch.minX, y: arch.midY), endPoint: CGPoint(x: arch.maxX, y: arch.midY)),
                         lineWidth: 16)
            }
        }
        // a champagne hairline frames the opening
        ctx.stroke(ATArch(foot: 6).path(in: arch.insetBy(dx: -5, dy: -5)),
                   with: .color(c(0xC2A56B, 0xD9BE86, dark ? 0.5 : 0.75)), lineWidth: 1)
        ctx.stroke(opening, with: .color(c(0xFFFFFF, 0xF2EEE4, dark ? 0.12 : 0.8)), lineWidth: 1)

        // the near half of the orbit, in front of the window's foot
        ctx.stroke(orbit.front, with: .color(c(0xC2A56B, 0xD9BE86, dark ? 0.7 : 0.85)),
                   style: StrokeStyle(lineWidth: 1.3, lineCap: .round))

        // the light's marker rides the far half
        let at = orbit.point(sun ?? parked)
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 12))
            l.fill(Path(ellipseIn: CGRect(x: at.x - 20, y: at.y - 20, width: 40, height: 40)),
                   with: .color(c(0xF3D48B, 0xF2EEE4, dark ? 0.35 : 0.8)))
        }
        let disc = CGRect(x: at.x - 7, y: at.y - 7, width: 14, height: 14)
        ctx.fill(Path(ellipseIn: disc), with: .radialGradient(
            Gradient(colors: dark ? [Color(hex: 0xFFFFFF), Color(hex: 0xD8D5C8)] : [Color(hex: 0xFFF3CF), Color(hex: 0xD9B565)]),
            center: CGPoint(x: disc.minX + 5, y: disc.minY + 4), startRadius: 0, endRadius: 10))
        ctx.stroke(Path(ellipseIn: disc), with: .color(.white.opacity(dark ? 0.5 : 0.9)), lineWidth: 0.8)

        // the floor's edge fades in under the scene, so the content panel always meets something calm
        ctx.fill(Path(CGRect(x: 0, y: arch.maxY - 30, width: size.width, height: size.height - arch.maxY + 30)),
                 with: .linearGradient(Gradient(colors: [c(0xF4EFE6, 0x101513, 0), c(0xEFE8DB, 0x0D110F, 1)]),
                                       startPoint: CGPoint(x: 0, y: arch.maxY - 30), endPoint: CGPoint(x: 0, y: arch.maxY + 90)))
    }

    private var parked: Double {
        switch room { case .ma: 0.5; case .etel: 0.30; case .naplo: 0.78; case .edzes: 0.42; case .test: 0.64 }
    }

    // MARK: The orbit

    struct Orbit {
        let back: Path, front: Path
        let center: CGPoint, rx: CGFloat, ry: CGFloat, tilt: CGFloat
        /// 0 = the left end of the far half, 1 = the right end.
        func point(_ t: Double) -> CGPoint {
            let a = CGFloat.pi + CGFloat(max(0, min(1, t))) * .pi       // π … 2π: over the top
            let x = rx * cos(a), y = ry * sin(a)
            return CGPoint(x: center.x + x * cos(tilt) - y * sin(tilt), y: center.y + x * sin(tilt) + y * cos(tilt))
        }
    }

    private func orbitPath(_ arch: CGRect) -> Orbit {
        let center = CGPoint(x: arch.midX, y: arch.minY + arch.width * 0.60)
        let rx = arch.width * 0.80, ry = arch.width * 0.66
        let tilt = CGFloat(-10 * Double.pi / 180)
        func half(_ from: CGFloat, _ to: CGFloat) -> Path {
            var p = Path()
            let steps = 48
            for i in 0...steps {
                let a = from + (to - from) * CGFloat(i) / CGFloat(steps)
                let x = rx * cos(a), y = ry * sin(a)
                let pt = CGPoint(x: center.x + x * cos(tilt) - y * sin(tilt), y: center.y + x * sin(tilt) + y * cos(tilt))
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            return p
        }
        // far: over the top, a little short of the ends; near: under, with a gap on the right like the ring's clasp
        return Orbit(back: half(.pi * 0.98, .pi * 2.02), front: half(.pi * 0.10, .pi * 0.92),
                     center: center, rx: rx, ry: ry, tilt: tilt)
    }

    // MARK: The view through the window

    private func view(_ l: inout GraphicsContext, _ arch: CGRect) {
        let horizon = arch.minY + arch.height * 0.64
        // sky
        l.fill(Path(arch), with: .linearGradient(
            Gradient(stops: [
                .init(color: c(0xD3E2D9, 0x0C181D), location: 0),
                .init(color: c(0xEAF0E4, 0x16292D), location: 0.55),
                .init(color: c(0xF8F0DA, 0x2A3F3A), location: 1),
            ]), startPoint: CGPoint(x: arch.midX, y: arch.minY), endPoint: CGPoint(x: arch.midX, y: horizon)))
        if dark {
            for (i, s) in [(0.22, 0.12), (0.71, 0.09), (0.55, 0.22), (0.34, 0.30), (0.80, 0.27), (0.14, 0.33)].enumerated() {
                let r: CGFloat = i % 2 == 0 ? 1.1 : 0.8
                l.fill(Path(ellipseIn: CGRect(x: arch.minX + arch.width * s.0, y: arch.minY + arch.height * s.1, width: r * 2, height: r * 2)),
                       with: .color(.white.opacity(0.7)))
            }
        }
        // the light in the sky
        l.drawLayer { g in
            g.addFilter(.blur(radius: 26))
            g.fill(Path(ellipseIn: CGRect(x: arch.midX - arch.width * 0.42, y: horizon - arch.width * 0.62,
                                          width: arch.width * 0.84, height: arch.width * 0.74)),
                   with: .color(c(0xFFF6DC, 0x4F7A72, dark ? 0.35 : 0.9)))
        }
        // the far arcade: two openings receding, soft with distance
        l.drawLayer { g in
            g.addFilter(.blur(radius: 1.6))
            let far = CGRect(x: arch.midX - arch.width * 0.33, y: horizon - arch.width * 0.60, width: arch.width * 0.30, height: arch.width * 0.60)
            let far2 = far.offsetBy(dx: arch.width * 0.36, dy: 0)
            g.fill(Path(CGRect(x: arch.minX, y: horizon - arch.width * 0.74, width: arch.width, height: arch.width * 0.74)),
                   with: .color(c(0xEFE9DB, 0x1A2421, dark ? 0.9 : 0.86)))
            for r in [far, far2] {
                g.fill(ATArch().path(in: r), with: .linearGradient(
                    Gradient(colors: [c(0xDCE8DC, 0x10262A), c(0xF9F3E0, 0x2C4640)]),
                    startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY)))
                g.stroke(ATArch().path(in: r), with: .color(c(0xFFFFFF, 0x7C8F78, dark ? 0.18 : 0.7)), lineWidth: 0.8)
            }
        }
        // the floor of the room beyond
        l.fill(Path(CGRect(x: arch.minX, y: horizon, width: arch.width, height: arch.maxY - horizon)),
               with: .linearGradient(Gradient(colors: [c(0xE9E1D0, 0x1B2421), c(0xDAD0BB, 0x121816)]),
                                     startPoint: CGPoint(x: arch.midX, y: horizon), endPoint: CGPoint(x: arch.midX, y: arch.maxY)))
        l.stroke(Path { p in p.move(to: CGPoint(x: arch.minX, y: horizon)); p.addLine(to: CGPoint(x: arch.maxX, y: horizon)) },
                 with: .color(c(0xFFFFFF, 0xF2EEE4, dark ? 0.10 : 0.6)), lineWidth: 0.8)

        switch room {
        case .ma: pool(&l, arch, horizon, rings: 0); tree(&l, arch, horizon, side: 1)
        case .etel: branch(&l, arch); bowl(&l, arch, horizon)
        case .naplo: pool(&l, arch, horizon, rings: 3); reed(&l, arch, horizon)
        case .edzes: steps(&l, arch, horizon)
        case .test: plinth(&l, arch, horizon); tree(&l, arch, horizon, side: -1)
        }
    }

    /// A round pool, seen low: an ellipse of jade water with the sky in it.
    private func pool(_ l: inout GraphicsContext, _ arch: CGRect, _ horizon: CGFloat, rings: Int) {
        let r = CGRect(x: arch.midX - arch.width * 0.36, y: horizon + (arch.maxY - horizon) * 0.34,
                       width: arch.width * 0.72, height: (arch.maxY - horizon) * 0.46)
        l.fill(Path(ellipseIn: r.insetBy(dx: -5, dy: -3)), with: .color(c(0xF6F1E6, 0x2A3531)))
        l.fill(Path(ellipseIn: r), with: .linearGradient(
            Gradient(colors: [c(0xB9D6CC, 0x2D5A55), c(0x86B4A7, 0x1C3D3B)]),
            startPoint: CGPoint(x: r.midX, y: r.minY), endPoint: CGPoint(x: r.midX, y: r.maxY)))
        l.drawLayer { g in
            g.clip(to: Path(ellipseIn: r))
            g.addFilter(.blur(radius: 5))
            g.fill(Path(ellipseIn: CGRect(x: r.minX + r.width * 0.12, y: r.minY + 2, width: r.width * 0.5, height: r.height * 0.36)),
                   with: .color(.white.opacity(dark ? 0.16 : 0.6)))
        }
        for i in 0..<rings {
            let k = CGFloat(i + 1) / CGFloat(rings + 1)
            l.stroke(Path(ellipseIn: r.insetBy(dx: r.width * 0.5 * (1 - k), dy: r.height * 0.5 * (1 - k))),
                     with: .color(.white.opacity(dark ? 0.22 : 0.65)), lineWidth: 0.8)
        }
    }

    /// An olive tree: a leaning trunk and a canopy of soft discs with a few sharp leaves in front.
    private func tree(_ l: inout GraphicsContext, _ arch: CGRect, _ horizon: CGFloat, side: CGFloat) {
        let foot = CGPoint(x: arch.midX + side * arch.width * 0.30, y: horizon + (arch.maxY - horizon) * 0.30)
        let top = CGPoint(x: foot.x - side * arch.width * 0.07, y: horizon - arch.width * 0.36)
        var trunk = Path()
        trunk.move(to: foot)
        trunk.addQuadCurve(to: top, control: CGPoint(x: foot.x + side * 9, y: (foot.y + top.y) / 2))
        l.stroke(trunk, with: .color(c(0x8D7C5E, 0x3A3A2E)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
        l.drawLayer { g in
            g.addFilter(.blur(radius: 3.5))
            let w = arch.width
            for (dx, dy, r, tone) in [(-0.02, -0.06, 0.17, 0), (0.09, 0.01, 0.13, 1), (-0.11, 0.02, 0.12, 2), (0.02, -0.17, 0.11, 1)] as [(CGFloat, CGFloat, CGFloat, Int)] {
                let col = [c(0x7E9573, 0x27382C), c(0x93A886, 0x324636), c(0x6B8262, 0x1E2C22)][tone]
                g.fill(Path(ellipseIn: CGRect(x: top.x + side * dx * w - r * w, y: top.y + dy * w - r * w * 0.8, width: r * w * 2, height: r * w * 1.6)),
                       with: .color(col))
            }
        }
        var leaves = Path()
        for i in 0..<6 {
            let a = Double(i) * 58 + 20
            let at = CGPoint(x: top.x + CGFloat(cos(a * .pi / 180)) * arch.width * 0.12, y: top.y + CGFloat(sin(a * .pi / 180)) * arch.width * 0.09)
            leaves.addPath(Self.leaf(at: at, angle: .degrees(a + 30), length: 15, width: 5))
        }
        l.fill(leaves, with: .color(c(0xA9BC9B, 0x3F5743, 0.9)))
        // its pot
        let pot = CGRect(x: foot.x - 11, y: foot.y - 3, width: 22, height: 17)
        l.fill(Path(roundedRect: pot, cornerSize: CGSize(width: 5, height: 5)), with: .color(c(0xD9CDB6, 0x2B332F)))
    }

    /// A leafy branch reaching in from the upper left.
    private func branch(_ l: inout GraphicsContext, _ arch: CGRect) {
        let from = CGPoint(x: arch.minX - 6, y: arch.minY + arch.height * 0.30)
        let to = CGPoint(x: arch.midX + arch.width * 0.16, y: arch.minY + arch.height * 0.47)
        var stem = Path()
        stem.move(to: from)
        stem.addQuadCurve(to: to, control: CGPoint(x: arch.midX - arch.width * 0.10, y: arch.minY + arch.height * 0.26))
        l.stroke(stem, with: .color(c(0x7C8C66, 0x33473A)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        var leaves = Path()
        for i in 0..<8 {
            let t = CGFloat(i + 1) / 9
            let x = from.x + (to.x - from.x) * t
            let y = from.y + (to.y - from.y) * t - sin(t * .pi) * arch.height * 0.06
            leaves.addPath(Self.leaf(at: CGPoint(x: x, y: y), angle: .degrees(i % 2 == 0 ? -42 : 62), length: 26 - t * 6, width: 9))
        }
        l.fill(leaves, with: .linearGradient(Gradient(colors: [c(0x93A886, 0x3F5743), c(0x6B8262, 0x263A2C)]),
                                             startPoint: from, endPoint: to))
    }

    /// A shallow bowl with three fruits on a low table.
    private func bowl(_ l: inout GraphicsContext, _ arch: CGRect, _ horizon: CGFloat) {
        let w = arch.width
        let table = CGRect(x: arch.midX - w * 0.40, y: horizon + (arch.maxY - horizon) * 0.42, width: w * 0.80, height: 7)
        let cx = arch.midX - w * 0.04, rim = table.minY - w * 0.13
        for (dx, r, col) in [(-0.09, 0.062, c(0xD9B565, 0x8F7A45)), (0.03, 0.07, c(0xB9674A, 0x7A4534)), (0.13, 0.055, c(0x93A886, 0x3F5743))] as [(CGFloat, CGFloat, Color)] {
            l.fill(Path(ellipseIn: CGRect(x: cx + dx * w - r * w, y: rim - r * w * 1.25, width: r * w * 2, height: r * w * 2)), with: .color(col))
        }
        var b = Path()
        b.move(to: CGPoint(x: cx - w * 0.24, y: rim))
        b.addQuadCurve(to: CGPoint(x: cx + w * 0.24, y: rim), control: CGPoint(x: cx, y: rim + w * 0.30))
        b.closeSubpath()
        l.fill(b, with: .linearGradient(Gradient(colors: [c(0xFFFFFF, 0x3A4641), c(0xDDD5C3, 0x232C28)]),
                                        startPoint: CGPoint(x: cx - w * 0.2, y: rim), endPoint: CGPoint(x: cx + w * 0.2, y: rim + w * 0.14)))
        l.fill(Path(roundedRect: table, cornerSize: CGSize(width: 3, height: 3)), with: .color(c(0xCDBF9F, 0x2B332F)))
        l.fill(Path(CGRect(x: table.minX + 14, y: table.maxY, width: 4, height: arch.maxY - table.maxY)), with: .color(c(0xCDBF9F, 0x2B332F)))
        l.fill(Path(CGRect(x: table.maxX - 18, y: table.maxY, width: 4, height: arch.maxY - table.maxY)), with: .color(c(0xCDBF9F, 0x2B332F)))
    }

    /// Tall reeds by the water.
    private func reed(_ l: inout GraphicsContext, _ arch: CGRect, _ horizon: CGFloat) {
        let base = CGPoint(x: arch.midX + arch.width * 0.30, y: horizon + (arch.maxY - horizon) * 0.40)
        for i in 0..<5 {
            let lean = CGFloat(i - 2) * 9
            let top = CGPoint(x: base.x + lean, y: horizon - arch.width * (0.22 + CGFloat(i % 3) * 0.07))
            var s = Path()
            s.move(to: CGPoint(x: base.x + CGFloat(i - 2) * 2, y: base.y))
            s.addQuadCurve(to: top, control: CGPoint(x: base.x + lean * 0.2, y: (base.y + top.y) / 2))
            l.stroke(s, with: .color(c(0x7E9573, 0x324636)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            l.fill(Self.leaf(at: top, angle: .degrees(-90 + Double(lean)), length: 20, width: 6), with: .color(c(0x93A886, 0x3F5743)))
        }
    }

    /// A flight of steps rising to the right: effort, one level at a time.
    private func steps(_ l: inout GraphicsContext, _ arch: CGRect, _ horizon: CGFloat) {
        let n = 5
        let w = arch.width * 0.78, x0 = arch.midX - w / 2
        let stepH = (arch.maxY - horizon + arch.width * 0.16) / CGFloat(n)
        for i in 0..<n {
            let x = x0 + w * CGFloat(i) / CGFloat(n)
            let top = arch.maxY - stepH * CGFloat(i + 1)
            let r = CGRect(x: x, y: top, width: arch.maxX - x + 4, height: arch.maxY - top)
            l.fill(Path(r), with: .linearGradient(
                Gradient(colors: [c(0xF7F2E7, 0x2A3531), c(0xE0D7C4, 0x1A2320)]),
                startPoint: CGPoint(x: r.minX, y: r.minY), endPoint: CGPoint(x: r.minX, y: r.maxY)))
            l.stroke(Path { p in p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)) },
                     with: .color(c(0xFFFFFF, 0xF2EEE4, dark ? 0.16 : 0.9)), lineWidth: 1)
        }
        // a sphere resting on the third step: the weight
        let s = arch.width * 0.085
        let at = CGPoint(x: x0 + w * 2.5 / CGFloat(n), y: arch.maxY - stepH * 3 - s)
        l.fill(Path(ellipseIn: CGRect(x: at.x - s, y: at.y - s, width: s * 2, height: s * 2)), with: .radialGradient(
            Gradient(colors: [c(0xFFFFFF, 0xC9D3BF), c(0x8FA584, 0x4C6247)]),
            center: CGPoint(x: at.x - s * 0.35, y: at.y - s * 0.4), startRadius: 0, endRadius: s * 1.5))
    }

    /// A plinth with a smooth standing stone: the body as a calm object of study (the figure itself lives on the page).
    private func plinth(_ l: inout GraphicsContext, _ arch: CGRect, _ horizon: CGFloat) {
        let w = arch.width
        let base = CGRect(x: arch.midX - w * 0.17, y: horizon + (arch.maxY - horizon) * 0.36, width: w * 0.34, height: (arch.maxY - horizon) * 0.5)
        l.fill(Path(base), with: .linearGradient(Gradient(colors: [c(0xF7F2E7, 0x2A3531), c(0xDDD4C0, 0x1A2320)]),
                                                 startPoint: CGPoint(x: base.minX, y: base.minY), endPoint: CGPoint(x: base.maxX, y: base.maxY)))
        l.fill(Path(CGRect(x: base.minX - 5, y: base.minY - 5, width: base.width + 10, height: 6)), with: .color(c(0xFFFFFF, 0x3A4641)))
        let stone = CGRect(x: arch.midX - w * 0.10, y: base.minY - 5 - w * 0.42, width: w * 0.20, height: w * 0.42)
        l.fill(Path(ellipseIn: stone), with: .radialGradient(
            Gradient(colors: [c(0xFFFFFF, 0xDDE5D3), c(0xC9C2B0, 0x5E6F5A)]),
            center: CGPoint(x: stone.minX + stone.width * 0.35, y: stone.minY + stone.height * 0.25),
            startRadius: 0, endRadius: stone.height * 0.8))
    }

    /// An almond leaf from `at`, pointing along `angle`.
    static func leaf(at: CGPoint, angle: Angle, length: CGFloat, width: CGFloat) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addQuadCurve(to: CGPoint(x: length, y: 0), control: CGPoint(x: length * 0.5, y: -width))
        p.addQuadCurve(to: .zero, control: CGPoint(x: length * 0.5, y: width))
        return p.applying(CGAffineTransform(translationX: at.x, y: at.y).rotated(by: CGFloat(angle.radians)))
    }
}
