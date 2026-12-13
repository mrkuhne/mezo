import SwiftUI

/// The five winter windows of Atlas · Zúzmara, drawn in code (mezo-r36n9.439): one family — layered ridges with snow
/// edges, a line of spruce, frost in the foreground — each page its own hour and place. Ma: dawn over the ridges.
/// Étel: a sheltered valley with birches. Napló: dusk over a frozen lake, moon and first stars. Edzés: sharp peaks
/// and the path up. Test: still mist over the lake. Dark mode turns every scene to its night.
public struct ZMDrawnScene: View {
    let scene: ZMScene
    @Environment(\.colorScheme) private var scheme
    public init(scene: ZMScene) { self.scene = scene }

    private var night: Bool { scheme == .dark }

    private var sky: [Color] {
        switch (scene, night) {
        case (.ma, false): [ZM.hex(0x9DB8D0), ZM.hex(0xD9E4EE), ZM.hex(0xF3E9E1)]
        case (.ma, true): [ZM.hex(0x14243A), ZM.hex(0x2C4560), ZM.hex(0x6C6F86)]
        case (.etel, false): [ZM.hex(0xB4C8C4), ZM.hex(0xE1EAE6), ZM.hex(0xF4F2EC)]
        case (.etel, true): [ZM.hex(0x13252A), ZM.hex(0x26403F), ZM.hex(0x4B5C5A)]
        case (.naplo, false): [ZM.hex(0x45557A), ZM.hex(0x8C8FB0), ZM.hex(0xD9C9C9)]
        case (.naplo, true): [ZM.hex(0x0B1222), ZM.hex(0x1D2843), ZM.hex(0x3A3F5E)]
        case (.edzes, false): [ZM.hex(0x6F93B8), ZM.hex(0xBCD0E2), ZM.hex(0xEDF2F6)]
        case (.edzes, true): [ZM.hex(0x0F1C2E), ZM.hex(0x233A57), ZM.hex(0x41566F)]
        case (.test, false): [ZM.hex(0x8AA6B8), ZM.hex(0xCBDCE4), ZM.hex(0xEEF3F5)]
        case (.test, true): [ZM.hex(0x0E1B26), ZM.hex(0x203645), ZM.hex(0x3D5361)]
        }
    }
    private var far: Color { night ? ZM.hex(0x56708A) : ZM.hex(0xC9D7E3) }
    private var mid: Color { night ? ZM.hex(0x2F4760) : ZM.hex(0x93AAC0) }
    private var near: Color { night ? ZM.hex(0x182A3B) : ZM.hex(0x3A5368) }
    private var snow: Color { night ? ZM.hex(0xB9C9D8) : .white }
    private var ground: Color { night ? ZM.hex(0x22364A) : ZM.hex(0xF4F8FB) }

    public var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: sky), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            light(&ctx, w, h)
            switch scene {
            case .ma:
                range(&ctx, w, h, base: 0.56, amp: 0.20, seed: 1, peaks: 5, color: far, cap: true)
                range(&ctx, w, h, base: 0.68, amp: 0.14, seed: 2, peaks: 4, color: mid, cap: true)
                spruces(&ctx, w, h, base: 0.84, count: 16, height: 0.16, seed: 3)
                foreground(&ctx, w, h, base: 0.88)
            case .etel:
                range(&ctx, w, h, base: 0.58, amp: 0.10, seed: 4, peaks: 3, color: far, cap: true)
                hills(&ctx, w, h, base: 0.74, amp: 0.06, color: mid.opacity(0.8))
                birches(&ctx, w, h, base: 0.86, count: 9, seed: 5)
                foreground(&ctx, w, h, base: 0.86)
            case .naplo:
                stars(&ctx, w, h, count: night ? 38 : 16)
                range(&ctx, w, h, base: 0.58, amp: 0.12, seed: 6, peaks: 4, color: mid, cap: false)
                spruces(&ctx, w, h, base: 0.66, count: 22, height: 0.09, seed: 7)
                lake(&ctx, w, h, top: 0.66)
                reflection(&ctx, w, h, line: 0.66, count: 22, height: 0.09, seed: 7)
            case .edzes:
                range(&ctx, w, h, base: 0.50, amp: 0.30, seed: 8, peaks: 3, color: far, cap: true, sharp: true)
                range(&ctx, w, h, base: 0.70, amp: 0.16, seed: 9, peaks: 5, color: mid, cap: true, sharp: true)
                path(&ctx, w, h)
                spruces(&ctx, w, h, base: 0.88, count: 12, height: 0.14, seed: 10)
                foreground(&ctx, w, h, base: 0.90)
            case .test:
                range(&ctx, w, h, base: 0.60, amp: 0.08, seed: 11, peaks: 4, color: far.opacity(0.7), cap: false)
                spruces(&ctx, w, h, base: 0.64, count: 26, height: 0.07, seed: 12)
                lake(&ctx, w, h, top: 0.64)
                reflection(&ctx, w, h, line: 0.64, count: 26, height: 0.07, seed: 12)
                mist(&ctx, w, h)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: pieces

    private func light(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
        let moon = night || scene == .naplo
        let c = CGPoint(x: w * (scene == .edzes ? 0.24 : 0.72), y: h * (scene == .ma ? 0.40 : 0.28))
        let r = h * (moon ? 0.07 : 0.11)
        var halo = ctx
        halo.addFilter(.blur(radius: r * 1.2))
        halo.fill(Path(ellipseIn: CGRect(x: c.x - r * 2.2, y: c.y - r * 2.2, width: r * 4.4, height: r * 4.4)),
                  with: .color(.white.opacity(moon ? 0.18 : 0.45)))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                 with: .color(.white.opacity(moon ? 0.9 : 0.8)))
        if moon {   // a crescent: the sky's colour bites the disc
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.55, y: c.y - r * 1.15, width: r * 2, height: r * 2)),
                     with: .color(sky[0].opacity(0.96)))
        }
    }

    private func noise(_ i: Int, _ seed: Int) -> CGFloat {
        let v = sin(Double(i) * 12.9898 + Double(seed) * 78.233) * 43_758.5453
        return CGFloat(v - v.rounded(.down))
    }

    private func range(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, amp: CGFloat, seed: Int,
                       peaks: Int, color: Color, cap: Bool, sharp: Bool = false) {
        var pts: [CGPoint] = []
        let n = peaks * 2
        for i in 0...n {
            let x = w * CGFloat(i) / CGFloat(n)
            let up = i % 2 == 1
            let k = 0.55 + 0.45 * sin(Double(i * 3 + seed * 5) * 1.3)
            let y = h * (base - (up ? amp * CGFloat(k) : amp * 0.18 * CGFloat(k)))
            pts.append(.init(x: x + (up ? w * 0.02 * CGFloat(sin(Double(seed + i))) : 0), y: y))
        }
        var body = Path()
        body.move(to: .init(x: 0, y: h))
        body.addLine(to: pts[0])
        for i in 1..<pts.count {
            if sharp { body.addLine(to: pts[i]) }
            else {
                let mid = CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2)
                body.addQuadCurve(to: mid, control: pts[i - 1])
                body.addQuadCurve(to: pts[i], control: mid)
            }
        }
        body.addLine(to: .init(x: w, y: h)); body.closeSubpath()
        ctx.fill(body, with: .color(color))
        guard cap else { return }
        // snow on every peak: a small cap below the summit, lighter on the lit side
        for i in stride(from: 1, to: pts.count - 1, by: 2) {
            let p = pts[i], l = pts[i - 1], r = pts[i + 1]
            let t: CGFloat = 0.28
            var capPath = Path()
            capPath.move(to: p)
            capPath.addLine(to: .init(x: p.x + (r.x - p.x) * t, y: p.y + (r.y - p.y) * t))
            capPath.addLine(to: .init(x: p.x + (r.x - p.x) * t * 0.55, y: p.y + (r.y - p.y) * t * 0.8))
            capPath.addLine(to: .init(x: p.x + (l.x - p.x) * t * 0.35, y: p.y + (l.y - p.y) * t * 0.9))
            capPath.addLine(to: .init(x: p.x + (l.x - p.x) * t, y: p.y + (l.y - p.y) * t))
            capPath.closeSubpath()
            ctx.fill(capPath, with: .color(snow.opacity(night ? 0.55 : 0.85)))
        }
    }

    private func hills(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, amp: CGFloat, color: Color) {
        var p = Path()
        p.move(to: .init(x: 0, y: h))
        p.addLine(to: .init(x: 0, y: h * base))
        p.addCurve(to: .init(x: w, y: h * (base + amp * 0.3)),
                   control1: .init(x: w * 0.35, y: h * (base - amp)), control2: .init(x: w * 0.65, y: h * (base + amp)))
        p.addLine(to: .init(x: w, y: h)); p.closeSubpath()
        ctx.fill(p, with: .color(color))
    }

    private func spruces(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, count: Int, height: CGFloat, seed: Int) {
        for i in 0..<count {
            let jitter = noise(i, seed)
            let cx = w * (CGFloat(i) + 0.3 + 0.4 * jitter) / CGFloat(count)
            let tall = h * height * (0.6 + 0.6 * noise(i + 3, seed))
            let b = h * base + h * 0.01 * jitter
            var tree = Path()
            let tiers = 3
            for t in 0..<tiers {   // three stacked tiers: a spruce, not a triangle
                let top = b - tall + tall * CGFloat(t) * 0.26
                let bottom = b - tall * (0.42 - CGFloat(t) * 0.21)
                let half = tall * (0.16 + CGFloat(t) * 0.07)
                tree.move(to: .init(x: cx, y: top))
                tree.addLine(to: .init(x: cx + half, y: bottom))
                tree.addLine(to: .init(x: cx - half, y: bottom))
                tree.closeSubpath()
            }
            tree.addRect(CGRect(x: cx - tall * 0.02, y: b - tall * 0.05, width: tall * 0.04, height: tall * 0.06))
            ctx.fill(tree, with: .color(near.opacity(0.92)))
            // frost on the tiers' upper edges
            var frost = Path()
            frost.move(to: .init(x: cx, y: b - tall))
            frost.addLine(to: .init(x: cx + tall * 0.09, y: b - tall * 0.78))
            ctx.stroke(frost, with: .color(snow.opacity(0.55)), lineWidth: max(1, tall * 0.03))
        }
    }

    private func birches(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat, count: Int, seed: Int) {
        for i in 0..<count {
            let x = w * (0.08 + 0.84 * CGFloat(i) / CGFloat(max(count - 1, 1))) + w * 0.02 * noise(i, seed)
            let top = h * (0.30 + 0.18 * noise(i + 5, seed))
            let trunk = Path(CGRect(x: x, y: top, width: max(1.5, w * 0.006), height: h * base - top))
            ctx.fill(trunk, with: .color(snow.opacity(night ? 0.6 : 0.95)))
            for m in 0..<4 {   // the dark marks of birch bark
                let y = top + (h * base - top) * (0.18 + 0.2 * CGFloat(m)) + 4 * noise(m, i)
                ctx.fill(Path(CGRect(x: x, y: y, width: max(1.5, w * 0.006), height: 2)), with: .color(near.opacity(0.7)))
            }
            var crown = ctx
            crown.addFilter(.blur(radius: 10))
            crown.fill(Path(ellipseIn: CGRect(x: x - w * 0.04, y: top - h * 0.04, width: w * 0.08, height: h * 0.14)),
                       with: .color(mid.opacity(0.16)))
        }
    }

    private func lake(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, top: CGFloat) {
        let rect = CGRect(x: 0, y: h * top, width: w, height: h * (1 - top))
        ctx.fill(Path(rect), with: .linearGradient(Gradient(colors: [sky[1].opacity(0.9), sky[0].opacity(0.95)]),
                                                   startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
        for i in 0..<7 {   // ice lines
            let y = rect.minY + rect.height * (0.15 + 0.12 * CGFloat(i))
            let x0 = w * (0.1 + 0.5 * noise(i, 21)), len = w * (0.15 + 0.3 * noise(i, 22))
            var l = Path(); l.move(to: .init(x: x0, y: y)); l.addLine(to: .init(x: x0 + len, y: y))
            ctx.stroke(l, with: .color(.white.opacity(night ? 0.18 : 0.45)), lineWidth: 1)
        }
        ctx.fill(Path(CGRect(x: 0, y: rect.minY, width: w, height: 1)), with: .color(.white.opacity(0.5)))
    }

    /// The shore's spruces mirrored in the ice, faint.
    private func reflection(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, line: CGFloat, count: Int, height: CGFloat, seed: Int) {
        var m = ctx
        m.opacity = night ? 0.18 : 0.22
        m.translateBy(x: 0, y: h * line * 2)
        m.scaleBy(x: 1, y: -1)
        m.addFilter(.blur(radius: 1.5))
        spruces(&m, w, h, base: line, count: count, height: height, seed: seed)
    }

    private func path(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
        var p = Path()
        p.move(to: .init(x: w * 0.30, y: h))
        p.addCurve(to: .init(x: w * 0.62, y: h * 0.62), control1: .init(x: w * 0.75, y: h * 0.92), control2: .init(x: w * 0.30, y: h * 0.72))
        p.addCurve(to: .init(x: w * 0.78, y: h * 0.40), control1: .init(x: w * 0.86, y: h * 0.56), control2: .init(x: w * 0.68, y: h * 0.46))
        ctx.stroke(p, with: .color(snow.opacity(0.8)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 6]))
    }

    private func foreground(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, base: CGFloat) {
        var p = Path()
        p.move(to: .init(x: 0, y: h))
        p.addLine(to: .init(x: 0, y: h * base))
        p.addCurve(to: .init(x: w, y: h * (base - 0.02)), control1: .init(x: w * 0.3, y: h * (base - 0.05)),
                   control2: .init(x: w * 0.7, y: h * (base + 0.04)))
        p.addLine(to: .init(x: w, y: h)); p.closeSubpath()
        ctx.fill(p, with: .color(ground))
        for i in 0..<18 {   // hoarfrost glints
            let x = w * noise(i, 31), y = h * (base + 0.02 + (1 - base - 0.04) * noise(i, 32))
            let r: CGFloat = 0.8 + 1.4 * noise(i, 33)
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(night ? 0.5 : 0.95)))
        }
    }

    private func stars(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, count: Int) {
        for i in 0..<count {
            let x = w * noise(i, 41), y = h * 0.5 * noise(i, 42)
            let r: CGFloat = 0.5 + 1.1 * noise(i, 43)
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.5 + 0.4 * noise(i, 44))))
        }
    }

    private func mist(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat) {
        var m = ctx
        m.addFilter(.blur(radius: 14))
        for i in 0..<3 {
            let y = h * (0.56 + 0.08 * CGFloat(i))
            m.fill(Path(ellipseIn: CGRect(x: -w * 0.1 + w * 0.2 * CGFloat(i), y: y, width: w * 0.9, height: h * 0.08)),
                   with: .color(.white.opacity(night ? 0.10 : 0.35)))
        }
    }
}
