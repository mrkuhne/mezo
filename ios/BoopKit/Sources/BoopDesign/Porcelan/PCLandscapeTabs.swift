import SwiftUI

// ATLAS · Porcelán — the landscapes of the four other tabs (owner, 2026-12-31: „ezt a hero stylet át kéne vinni az étel,
// napló, edzés, test oldalra is"). Drawn here, in the app; Ma's and the score pages' come from `tajak.js`
// (`PCLandscapeDrawings.swift`). The same rules: every farthest line stays above the lead's first line, the small things
// stand at the edges and between the words and the figure, no flowers.

extension PCLandscapeDrawing {
    // MARK: Étel — ploughed fields and an orchard in the late, honey-coloured light
    static let fields = PCLandscapeDrawing(
        height: 640,
        sky: [(0, 0x131A2A), (80, 0x2A2C3E), (118, 0x574340), (150, 0x8A6240), (178, 0xB98A4C), (240, 0x6A5A3C), (640, 0x16262A)],
        light: Light(x: 0.42, y: 174, radius: 170, color: 0xFFD48A, strength: 0.5),
        sun: Light(x: 0.42, y: 176, radius: 19, color: 0xFFEBB4, strength: 0.9),
        clouds: [Cloud(x: 0.20, y: 122, width: 78, height: 4, strength: 0.2),
                 Cloud(x: 0.86, y: 134, width: 58, height: 4, strength: 0.18)], cloud: 0xFFD7A0,
        birds: [(0.53, 142, 5), (0.565, 134, 4), (0.505, 132, 3.5)],
        haze: 0xF0D29A,
        ridges: [
            Ridge(y: 178, waves: [Wave(height: 12, turns: 4.6, from: 1.4), Wave(height: 5, turns: 10.4, from: 0.2)],
                  color: 0x6B6A44, mist: 0.10, rim: 0xFFE2A4, rimAt: 0.42),
            Ridge(y: 212, waves: [Wave(height: 14, turns: 3.4, from: 3.6), Wave(height: 4, turns: 9.2, from: 1.1)],
                  color: 0x5D6B3A, mist: 0.05, rim: 0xF4E3A0, rimAt: 0.42, furrows: 0xD9C86A,
                  trees: [(0.50, 17), (0.545, 20), (0.59, 17), (0.94, 19), (0.985, 22)], crown: 0x3F5A34, house: 0.40),
            Ridge(y: 268, waves: [Wave(height: 18, turns: 3.0, from: 0.7), Wave(height: 5, turns: 8.6, from: 2.4)],
                  color: 0x3C5A3A, mist: 0.03, rim: 0xCFE0A0, furrows: 0x9CC07A,
                  trees: [(0.012, 28), (0.965, 32)], crown: 0x29482F),
            Ridge(y: 344, waves: [Wave(height: 14, turns: 2.8, from: 2.2), Wave(height: 4, turns: 9.9, from: 0.5)],
                  color: 0x22433A, mist: 0.03, rim: 0xA6D0A8),
        ])

    // MARK: Napló — blue hills after sunset, the first stars (no moon and no house: the
    // beads, the buttons and the writing leave them no free place)
    static let valley = PCLandscapeDrawing(
        height: 760,
        sky: [(0, 0x101828), (70, 0x17284A), (120, 0x274A78), (165, 0x4A7CA6), (195, 0x86B0C4), (260, 0x35597A), (760, 0x142A3C)],
        light: Light(x: 0.35, y: 170, radius: 150, color: 0xD8ECFF, strength: 0.34),
        stars: 26, starsTo: 140,
        clouds: [Cloud(x: 0.24, y: 146, width: 80, height: 4, strength: 0.16),
                 Cloud(x: 0.60, y: 160, width: 60, height: 3.5, strength: 0.16)], cloud: 0xC8E2F4,
        haze: 0xBCD8EC,
        ridges: [
            Ridge(y: 176, waves: [Wave(height: 14, turns: 5.4, from: 2.2), Wave(height: 6, turns: 12.1, from: 0.6)],
                  color: 0x44709A, mist: 0.12, rim: 0xD6ECFA, rimAt: 0.7),
            Ridge(y: 232, waves: [Wave(height: 20, turns: 3.9, from: 0.3), Wave(height: 6, turns: 9.6, from: 2.0)],
                  color: 0x30587F, mist: 0.08, pines: [(0.02, 13), (0.045, 17), (0.07, 12), (0.93, 14), (0.955, 18), (0.985, 15)], pine: 0x284B70),
            Ridge(y: 312, waves: [Wave(height: 22, turns: 3.3, from: 3.9), Wave(height: 6, turns: 10.2, from: 0.9)],
                  color: 0x214667, mist: 0.06, rim: 0xA8D0E8),
            Ridge(y: 392, waves: [Wave(height: 16, turns: 3.0, from: 1.0), Wave(height: 5, turns: 9.4, from: 2.7)],
                  color: 0x183852, mist: 0.04, rim: 0x90BCD4,
                  pines: [(0.97, 36)], pine: 0x102A40),
        ])

    // MARK: Edzés — red table mountains at sunrise
    static let canyon = PCLandscapeDrawing(
        height: 660,
        sky: [(0, 0x141A2A), (74, 0x34264A), (112, 0x6E3450), (146, 0xA8484C), (176, 0xDB7A50), (240, 0x6E3E48), (660, 0x1A2234)],
        light: Light(x: 0.345, y: 178, radius: 160, color: 0xFFC080, strength: 0.5),
        sun: Light(x: 0.345, y: 168, radius: 20, color: 0xFFE0A6, strength: 0.92),
        stars: 10, starsTo: 100,
        clouds: [Cloud(x: 0.16, y: 128, width: 66, height: 4, strength: 0.2),
                 Cloud(x: 0.66, y: 116, width: 80, height: 4, strength: 0.18)], cloud: 0xFFB08C,
        haze: 0xF0A48C,
        ridges: [
            Ridge(y: 190, waves: [Wave(height: 4, turns: 6.0, from: 1.0)], color: 0x7E3F50, mist: 0.10, rim: 0xFFC896, rimAt: 0.345,
                  tables: [Table(x: 0.09, width: 0.17, height: 40), Table(x: 0.215, width: 0.05, height: 25), Table(x: 0.60, width: 0.12, height: 32),
                           Table(x: 0.93, width: 0.22, height: 46)], face: 0xFFA878),
            Ridge(y: 260, waves: [Wave(height: 12, turns: 4.2, from: 2.6), Wave(height: 4, turns: 11, from: 0.4)],
                  color: 0x63344C, mist: 0.06, rim: 0xFFB68E, rimAt: 0.42),
            Ridge(y: 310, waves: [Wave(height: 16, turns: 3.5, from: 5.0), Wave(height: 5, turns: 9.8, from: 1.7)],
                  color: 0x482D48, mist: 0.05, pines: [(0.02, 22), (0.05, 16), (0.97, 24)], pine: 0x2F2138),
            Ridge(y: 362, waves: [Wave(height: 14, turns: 2.9, from: 1.9), Wave(height: 4, turns: 9.1, from: 0.2)],
                  color: 0x2F2A42, mist: 0.04),
        ])

    // MARK: Test — northern lights over snowy hills
    static let aurora = PCLandscapeDrawing(
        height: 820,
        sky: [(0, 0x101728), (80, 0x1C2148), (130, 0x37377A), (175, 0x625CA6), (210, 0x4E4A8C), (300, 0x34386A), (820, 0x171E34)],
        light: Light(x: 0.30, y: 180, radius: 190, color: 0x9C8CFF, strength: 0.26),
        stars: 34, starsTo: 150,
        haze: 0xC4BCF4,
        curtains: [Curtain(from: 0.02, to: 0.62, y: 146, tall: 96, color: 0x6FE8C4, strength: 0.42, seed: 1.1),
                   Curtain(from: 0.36, to: 1.04, y: 118, tall: 96, color: 0xB58CFF, strength: 0.42, seed: 3.0)],
        ridges: [
            // the snowy peak stands between the mark and the header's buttons
            Ridge(y: 172, waves: [Wave(height: 24, turns: 13.0, from: 2.52), Wave(height: 8, turns: 29, from: 2.25), Wave(height: 3, turns: 61, from: 1.7)],
                  color: 0x3D3A74, mist: 0.06, sharp: true, snow: 0xE2DEFA, snowTo: 163),
            Ridge(y: 254, waves: [Wave(height: 20, turns: 3.8, from: 2.4), Wave(height: 6, turns: 10, from: 0.7)],
                  color: 0x413F76, mist: 0.07, rim: 0xD8D2FF,
                  pines: [(0.94, 16), (0.97, 21)], pine: 0x2E2F5C),
            Ridge(y: 350, waves: [Wave(height: 20, turns: 3.2, from: 0.4), Wave(height: 6, turns: 9.0, from: 1.9)],
                  color: 0x302F5E, mist: 0.06, rim: 0xA6E8DC),
            Ridge(y: 470, waves: [Wave(height: 16, turns: 2.9, from: 2.8), Wave(height: 5, turns: 9.7, from: 0.6)],
                  color: 0x232748, mist: 0.04, rim: 0xB4ACE8, pines: [(0.975, 34)], pine: 0x1A1D3A),
        ])
}

// MARK: - What only these landscapes have

extension PCLandscapeDrawing {
    /// A flat-topped mountain; `x` is its middle, `width` a share of the page.
    struct Table: Sendable { let x, width, height: Double }
    /// One curtain of northern light; `y` is its lower edge.
    struct Curtain: Sendable { let from, to, y, tall: Double; let color: UInt32; let strength, seed: Double }

    func paintCurtain(_ ctx: inout GraphicsContext, _ c: Curtain, _ w: Double) {
        let color = PC.hex(c.color), n = 60
        ctx.drawLayer { layer in
            layer.addFilter(.blur(radius: 5))
            layer.blendMode = .plusLighter
            for i in 0...n {
                let t = Double(i) / Double(n)
                let x = (c.from + (c.to - c.from) * t) * w
                let foot = c.y + sin(t * 7.2 + c.seed) * 15 + sin(t * 15 + c.seed * 2) * 5
                let tall = c.tall * (0.62 + 0.38 * sin(t * 11 + c.seed * 3))
                let ends = min(1, min(t, 1 - t) * 5)
                let ray = CGRect(x: x, y: foot - tall, width: (c.to - c.from) * w / Double(n) + 1.5, height: tall + 7)
                let light = c.strength * ends * (0.62 + 0.38 * Self.scatter(i, 31))
                let fade = Gradient(stops: [.init(color: color.opacity(0), location: 0), .init(color: color.opacity(light * 0.45), location: 0.55),
                                            .init(color: color.opacity(light), location: 0.92), .init(color: color.opacity(0), location: 1)])
                layer.fill(Path(ray), with: .linearGradient(fade, startPoint: CGPoint(x: x, y: ray.minY), endPoint: CGPoint(x: x, y: ray.maxY)))
            }
        }
    }

    /// The flat tops stand behind the ridge's own line, lit on the sun's side.
    func paintTable(_ ctx: inout GraphicsContext, _ t: Table, _ ridge: Ridge, _ w: Double) {
        let foot = ridge.top(t.x) + 14, top = ridge.top(t.x) - t.height, x = t.x * w, half = t.width * w / 2
        let slope = min(half * 0.3, 11), waist = top + t.height * 0.42
        var shape = Path()
        shape.addLines([CGPoint(x: x - half - slope * 1.6, y: foot), CGPoint(x: x - half, y: waist), CGPoint(x: x - half + 2, y: top + 2),
                        CGPoint(x: x - half * 0.35, y: top), CGPoint(x: x + half - 3, y: top + 1.5), CGPoint(x: x + half, y: waist),
                        CGPoint(x: x + half + slope * 1.6, y: foot)])
        shape.closeSubpath()
        ctx.fill(shape, with: .color(PC.hex(ridge.color)))
        let sunX = (sun?.x ?? 0.5) * w, glow = PC.hex(ridge.face), near = x < sunX ? x + half : x - half, far = x < sunX ? x - half : x + half
        var lit = ctx
        lit.clip(to: shape)
        lit.fill(shape, with: .linearGradient(Gradient(colors: [glow.opacity(0.46), glow.opacity(0.05)]),
                                              startPoint: CGPoint(x: near, y: top), endPoint: CGPoint(x: far, y: foot)))
        for k in 1...3 {   // the layers of the rock
            let y = top + t.height * (0.16 + 0.2 * Double(k))
            lit.fill(Path(CGRect(x: x - half * 1.6, y: y, width: half * 3.2, height: 1.4)), with: .color(PC.hex(0x3A1C34, 0.2)))
        }
    }

    /// Snow on whatever stands above `line`, with a jagged lower edge.
    func paintSnow(_ ctx: inout GraphicsContext, _ hill: Path, _ w: Double, line: Double, _ color: UInt32) {
        var cap = Path()
        cap.move(to: CGPoint(x: 0, y: 0))
        var x = 0.0, k = 0
        while x < w * 0.62 {   // the header's buttons stand on the right: a white tip between them looks like a fault
            cap.addLine(to: CGPoint(x: x, y: line + (k.isMultiple(of: 2) ? -5 : 3) * (0.6 + 0.8 * Self.scatter(k, 17))))
            x += 5 + 5 * Self.scatter(k, 23); k += 1
        }
        cap.addLine(to: CGPoint(x: x, y: 0))
        cap.closeSubpath()
        var top = ctx
        top.clip(to: hill)
        top.fill(cap, with: .color(PC.hex(color, 0.62)))
    }

    /// Rows of a field, running together towards a point behind the hill.
    func paintFurrows(_ ctx: inout GraphicsContext, _ ridge: Ridge, _ hill: Path, _ w: Double, _ color: UInt32) {
        var field = ctx
        field.clip(to: hill)
        let away = CGPoint(x: w * 0.42, y: ridge.y - 60), reach = 150.0
        let fade = Gradient(stops: [.init(color: PC.hex(color, 0), location: 0), .init(color: PC.hex(color, 0.24), location: 0.25),
                                    .init(color: PC.hex(color, 0), location: 1)])
        for i in -13...13 {
            let x = away.x + Double(i) * w * 0.11
            var row = Path()
            row.move(to: CGPoint(x: away.x + Double(i) * w * 0.028, y: ridge.y - 30))
            row.addQuadCurve(to: CGPoint(x: x, y: ridge.y + reach), control: CGPoint(x: away.x + Double(i) * w * 0.05, y: ridge.y + 34))
            field.stroke(row, with: .linearGradient(fade, startPoint: CGPoint(x: 0, y: ridge.y - 24), endPoint: CGPoint(x: 0, y: ridge.y + 86)),
                         style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        }
    }

    /// A round orchard tree, lit from the side of the sun.
    func paintTree(_ ctx: inout GraphicsContext, x: Double, foot: Double, h: Double, _ crown: UInt32, _ w: Double) {
        ctx.fill(Path(CGRect(x: x - h * 0.045, y: foot - h * 0.4, width: h * 0.09, height: h * 0.4)), with: .color(PC.hex(0x3B2E26)))
        let side: Double = x < (sun?.x ?? 0.5) * w ? 1 : -1
        var round = Path()
        for (dx, dy, r) in [(0.0, 0.70, 0.30), (-0.20, 0.52, 0.23), (0.20, 0.52, 0.23)] {
            round.addEllipse(in: CGRect(x: x + h * (dx - r), y: foot - h * (dy + r), width: 2 * h * r, height: 2 * h * r))
        }
        ctx.fill(round, with: .color(PC.hex(crown)))
        var lit = ctx
        lit.clip(to: round)
        lit.fill(round, with: .radialGradient(Gradient(colors: [PC.hex(0xFFE09A, 0.42), PC.hex(0xFFE09A, 0)]),
                                              center: CGPoint(x: x + side * h * 0.24, y: foot - h * 0.86), startRadius: 0, endRadius: h * 0.55))
    }
}
