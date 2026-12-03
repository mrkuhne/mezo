// Every living place (mezo-r36n9.247.2 spike): what stands where, what glows, who walks which round.
// Coordinates are art pixels: x across 220, y down; things stand on their base line (the y of their feet).
import SwiftUI
import simd

enum LivingID: String, CaseIterable, Identifiable {
    case kantin, vaskoho, otthon, torony, palya, kert, tabor, volgy
    var id: String { rawValue }
    var open: Bool { [.palya, .kert, .tabor, .volgy].contains(self) }
    /// Where the floor or the ground starts.
    var wall: Float {
        switch self { case .torony: 150; case .palya: 120; case .kert: 132; case .tabor: 126; case .volgy: 70; default: 142 }
    }
    var houses: Bool { self == .tabor }
    var name: String {
        switch self {
        case .kantin: "A Kantin"; case .vaskoho: "A Vaskohó"; case .otthon: "Az Otthon"; case .torony: "A Hajnaltorony"
        case .palya: "A Homokpálya"; case .kert: "A Kert"; case .tabor: "A Tábortűz"; case .volgy: "A völgy"
        }
    }
    var actors: [Actor] {
        switch self {
        case .kantin: Actor.canteen; case .vaskoho: Actor.gym; case .otthon: Actor.home; case .torony: Actor.tower
        case .palya: Actor.court; case .kert: Actor.garden; case .tabor: Actor.camp; case .volgy: Actor.valley
        }
    }
    @MainActor func paint(_ p: Painter) {
        switch self {
        case .kantin: Scenes.kantin(p); case .vaskoho: Scenes.vaskoho(p); case .otthon: Scenes.otthon(p); case .torony: Scenes.torony(p)
        case .palya: Scenes.palya(p); case .kert: Scenes.kert(p); case .tabor: Scenes.tabor(p); case .volgy: Scenes.volgy(p)
        }
    }
    init?(place: Place) {
        switch place {
        case .kantin: self = .kantin; case .vaskoho: self = .vaskoho; case .otthon: self = .otthon; case .torony: self = .torony
        case .palya: self = .palya; case .kert: self = .kert; case .tabor: self = .tabor; case .piac, .csillag: return nil
        }
    }
}

/// Collects one frame: pieces, light sources and the boxes that block the sun.
@MainActor final class Painter {
    let rects: [String: F4], t: Float, still: Bool, wall: Float, cam: SIMD2<Float>, now: Moment, wind: SIMD2<Float>, top: Float, size: SIMD2<Float>
    let windows: [F4]
    var quads: [Quad] = [], lights: [Pair] = [], boxes: [Pair] = [], people: [(WhoID?, CGPoint)] = []
    private var things: [(Float, () -> Void)] = []
    init(rects: [String: F4], t: Float, still: Bool, wall: Float, cam: SIMD2<Float>, now: Moment, wind: SIMD2<Float>, top: Float, size: SIMD2<Float>, windows: [F4]) {
        (self.rects, self.t, self.still, self.wall, self.cam, self.now, self.wind, self.top, self.size, self.windows) = (rects, t, still, wall, cam, now, wind, top, size, windows)
    }
    func k(_ base: Float) -> Float { (base - wall - 40) / 90 }
    func flicker(_ n: Float) -> Float { still ? 1 : 1 + 0.10 * sin(t * 7.3 + n) * sin(t * 3.1 + n * 2) + 0.05 * sin(t * 17 + n) }
    var lamps: Float { now.lamps }
    var gust: Float { 0.6 + wind.x * 1.6 }

    func put(_ name: String, _ x: Float, _ y: Float, base: Float, depth: Float? = nil, kind: Float = 0, flip: Bool = false,
             sway: Float = 0, speed: Float = 1, phase: Float = 0, tint: F4 = [1, 1, 1, 0]) {
        guard let r = rects[name] else { NSLog("LIVING missing %@", name); return }
        let kk = k(depth ?? base)
        quads.append(Quad(rect: [x, y, r.z, r.w], uv: r, k: [kk, kk, base, speed], misc: [kind, flip ? 1 : 0, still ? 0 : sway, phase], col: tint))
    }
    func shape(_ kind: Float, _ x: Float, _ y: Float, _ w: Float, _ h: Float, base: Float, _ col: F4, at p: F3 = .zero) {
        quads.append(Quad(rect: [x, y, w, h], uv: F4(p, 0), k: [k(base), k(base), base, 0], misc: [kind, 0, 0, 0], col: col))
    }
    func shadow(_ x: Float, _ y: Float, _ rx: Float, _ ry: Float) { shape(6, x - rx, y - ry, rx * 2, ry * 2, base: y, [1, 1, 1, 1]) }
    /// A light at screen point (x, y) of something standing on `base`.
    func light(_ x: Float, _ y: Float, base: Float, r: Float, _ c: F3) { lights.append(Pair(a: [x, base - y, base - wall, r], b: F4(c, 0))) }
    func glow(_ x: Float, _ y: Float, r: Float, base: Float, _ c: F4) { shape(5, x - r, y - r, r * 2, r * 2, base: base, c) }
    /// Something that blocks the sun: a box from (x0, height 0, depth of base0) to (x1, height h, depth of base1).
    func block(_ x0: Float, _ x1: Float, h: Float, base0: Float, base1: Float) {
        boxes.append(Pair(a: [x0, 0, base0 - wall, 0], b: [x1, h, base1 - wall, 0]))
    }
    func later(_ base: Float, _ draw: @escaping () -> Void) { things.append((base, draw)) }
    func flush() { for (_, d) in things.sorted(by: { $0.0 < $1.0 }) { d() }; things = [] }

    // the backdrop
    func sky() { var q = Quad(rect: [-24, -40, 268, wall + 44]); q.k = [-0.62, -0.62, wall, 0]; q.misc = [3, 0, 0, 0]; quads.append(q) }
    func windowsOut() {
        for w in windows { var q = Quad(rect: [w.x - 2, w.y - 2, w.z + 4, w.w + 4]); q.k = [-0.62, -0.62, wall, 0]; q.misc = [3, 0, 0, 0]; quads.append(q) }
    }
    func floor() {
        guard let r = rects["floor"] else { return }
        quads.append(Quad(rect: [-24, wall, r.z, r.w], uv: r, k: [k(wall), k(wall + r.w), 0, 0], misc: [1, 0, 0, 0], col: [1, 1, 1, 0]))
    }
    func sunAir() { if now.sky.power > 0.02 { quads.append(Quad(rect: [-24, 40, 268, size.y + 40], k: [0, 0, 0, 0], misc: [4, 0, 0, 0])) } }
    func weather() { quads.append(Quad(rect: [-30, top - 20, 280, size.y + 40], k: [0, 0, 0, 0], misc: [10, 0, 0, 0])) }
    func noBeamBlock() { boxes.insert(Pair(a: [-999, 0, -999, 0], b: [-998, 0, -998, 0]), at: 0) }

    // people and Boop
    func cast(_ actors: [Actor], hero: Int?, boopAt fixed: SIMD3<Float>? = nil) {
        let poses = actors.map { $0.pose(t) }
        people = zip(actors, poses).map { a, p in (a.who, CGPoint(x: Double(p.x + cam.x * k(p.y)), y: Double(p.y - 12 + cam.y * k(p.y) - top))) }
        for p in poses { boxes.append(Pair(a: [p.x - 5, 0, p.y - wall - 3, 0], b: [p.x + 5, 22, p.y - wall, 0])); shadow(p.x.rounded(), p.y - 1, 8, 3) }
        for (a, p) in zip(actors, poses) {
            later(p.y) { [self] in
                let x = p.x.rounded(), y = p.y.rounded()
                put("\(a.key)_\(p.frame)", x - 12, y - 35, base: y, flip: p.flip)
                if p.act == .sip, !p.frame.hasPrefix("b") {
                    let up: Float = (t + a.start).truncatingRemainder(dividingBy: 5) < 1.4 ? 4 : 0
                    put("cup", x + (p.flip ? -12 : 4), y - 14 - up, base: y + 0.5, flip: !p.flip)
                }
                if p.act == .work, a.who == .beni, p.frame.hasPrefix("b") { put("ladle", x - 9 + (p.frame == "bu" ? 1 : 0), y - 30, base: y) }
            }
        }
        var boop = fixed ?? .zero
        if fixed == nil, let hero {
            let h = actors[hero].pose(max(0, t - 0.7))
            boop = SIMD3<Float>(h.x + (h.flip ? 15 : -15), h.y - 17, h.y + 1)
        }
        boop.y += still ? 0 : 2.5 * sin(t * 1.7)
        if fixed != nil || hero != nil {
            light(boop.x, boop.y, base: boop.z, r: 40, F3(1.0, 0.75, 0.4) * (0.2 + 0.5 * lamps))
            shadow(boop.x, boop.z, 5, 2)
            later(boop.z) { [self] in put("boop", boop.x - 13, boop.y - 13, base: boop.z, tint: [1, 1, 1, 1]) }
            glowLater.append((boop.x, boop.y, boop.z))
        }
    }
    private var glowLater: [(Float, Float, Float)] = []
    func boopGlow() { for b in glowLater { glow(b.0, b.1, r: 17, base: b.2, F4(1, 0.72, 0.34, 0.25 + 0.3 * lamps)) } }

    // shared bits of the outside places
    func lantern(_ x: Float, _ y: Float, _ n: Float, r: Float = 62) {
        light(x, y - 24, base: y, r: r, F3(1.0, 0.72, 0.42) * 1.25 * lamps * flicker(n))
        shadow(x, y + 1, 5, 2)
        later(y) { [self] in
            put("post", x - 1, y - 18, base: y)
            put("lantern", x - 4, y - 31, base: y, tint: [1, 1, 1, lamps])
        }
    }
    func lanternGlow(_ x: Float, _ y: Float, _ n: Float) { glow(x, y - 24, r: 22, base: y, F4(1, 0.72, 0.38, 0.4 * lamps * flicker(n))) }
    func tree(_ name: String, _ x: Float, _ y: Float, _ n: Float) {
        guard let r = rects[name] else { return }
        shadow(x, y, 9, 3)
        block(x - 8, x + 8, h: r.w - 4, base0: y - 4, base1: y)
        later(y) { [self] in put(name, x - r.z / 2, y - r.w + 2, base: y, sway: -(0.5 + wind.x * 1.5), speed: 0.9, phase: n) }
    }
    func fire(_ x: Float, _ y: Float, base: Float, w: Float, h: Float, power: Float) {
        let f = flicker(4)
        light(x, y - h * 0.4, base: base, r: 110 * power, F3(1.0, 0.55, 0.25) * 1.5 * f * power)
        later(base + 0.2) { [self] in
            shape(7, x - w / 2, y - h, w, h, base: base, [1, 1, 1, 1])
            if !still { for n in 0..<7 {                                      // sparks
                let a = (t * 0.45 + Float(n) / 7).truncatingRemainder(dividingBy: 1)
                shape(5, (x + 6 * sin(t * 1.3 + Float(n) * 2.1) * a).rounded() - 1, (y - h - a * 40).rounded() - 1, 2, 2, base: base, F4(1, 0.7, 0.3, 0.9 * (1 - a)))
            } }
        }
    }
}

// MARK: - The places

@MainActor enum Scenes {
    // The approved Kantin, unchanged apart from being one scene among many.
    static func kantin(_ p: Painter) {
        let t = p.t, wall = p.wall, wind = p.wind, now = p.now, lamps = p.lamps
        let swing = p.still ? 0 : (0.4 + wind.x * 1.8) * sin(t * 1.3)
        let bulbs: [SIMD2<Float>] = [[98, 103], [152, 103]], hang: Float = 176
        let actors = Actor.canteen
        // people first: their light and shadow must exist before anything is drawn
        let hero = actors[1].pose(max(0, t - 0.7))
        let boop = SIMD3<Float>(hero.x + (simd_smoothstep(170, 195, hero.x) * -34 + 17), hero.y - 17 + (p.still ? 0 : 2.5 * sin(t * 1.7)), hero.y + 1)
        for (n, b) in bulbs.enumerated() {
            p.lights.append(Pair(a: [b.x + swing, hang - b.y, hang - wall, 138], b: F4(F3(1.0, 0.74, 0.46) * 1.55 * lamps * (0.96 + 0.04 * p.flicker(Float(n))), 0)))
        }
        let fire = p.flicker(4) * (0.5 + 0.5 * lamps)
        p.lights.append(Pair(a: [74, 22, 16, 80], b: F4(F3(1.0, 0.50, 0.25) * 1.35 * fire, 0)))
        p.lights.append(Pair(a: [boop.x, boop.z - boop.y, boop.z - wall + 3, 40], b: F4(F3(1.0, 0.75, 0.4) * (0.2 + 0.5 * lamps), 0)))
        p.lights.append(Pair(a: [158, 30, 106, 84], b: F4(F3(1.0, 0.70, 0.45) * 1.0 * lamps * p.flicker(9), 0)))
        p.boxes = [Pair(a: [42, 0, 19, 0], b: [186, 32, 48, 0]), Pair(a: [138, 0, 104, 0], b: [176, 14, 118, 0]),
                   Pair(a: [24, 0, 82, 0], b: [62, 14, 96, 0]), Pair(a: [55, 0, 64, 0], b: [71, 12, 69, 0]), Pair(a: [159, 0, 64, 0], b: [175, 12, 69, 0])]
        p.windowsOut()
        for (n, w) in p.windows.enumerated() { p.put("mullion", w.x - 2, w.y - 2, base: wall + 2, depth: wall - 10, phase: Float(n)) }
        p.put("wall", -24, 0, base: wall, kind: 2); p.floor()
        p.put("shelf1", 102, 82, base: 149); p.put("shelf2", 102, 104, base: 149); p.put("hood", 59, 68, base: 158)
        for w in p.windows {
            p.put("frame", w.x - 9, w.y - 9, base: 147)
            p.put("curtain", w.x - 9, w.y - 7, base: 150, sway: p.gust, speed: 0.8 + wind.x, phase: w.x)
            p.put("curtain", w.x + w.z - 9, w.y - 7, base: 150, flip: true, sway: p.gust, speed: 0.8 + wind.x, phase: w.x + 2)
        }
        p.shadow(114, 190, 76, 5); p.shadow(62, 210, 9, 3); p.shadow(166, 210, 9, 3); p.shadow(156, 261, 22, 5); p.shadow(43, 239, 22, 5)
        p.shadow(13, 214, 9, 3); p.shadow(209, 238, 9, 3); p.shadow(74, 144, 18, 3); p.shadow(30, 207, 1, 1)
        p.cast(actors, hero: nil)
        p.shadow(boop.x, boop.z, 5, 2)
        p.later(144) {
            p.put("stove", 57, 93, base: 146)
            p.shape(7, 65, 121, 18, 11, base: 146, [1, 1, 1, 1])
            if !p.still { for n in 0..<6 {
                let a = (t * 0.32 + Float(n) / 6).truncatingRemainder(dividingBy: 1), r = (2 + a * 3).rounded()
                p.shape(8, (67 + 2.4 * sin(t * 1.1 + Float(n) * 2) * a - r).rounded(), (97 - a * 26 - r).rounded(), r * 2, r * 2, base: 146, [1, 1, 1, 0.42 * (1 - a)])
            } } else { p.shape(8, 64, 88, 6, 6, base: 146, [1, 1, 1, 0.4]); p.shape(8, 66, 79, 8, 8, base: 146, [1, 1, 1, 0.25]) }
        }
        p.later(190) { p.put("counter", 41, 138, base: 190, tint: [1, 1, 1, 0.4 + 0.6 * lamps]) }
        for x: Float in [62, 166] { p.later(211) { p.put("stool", x - 10, 193, base: 211) } }
        p.later(262) {
            p.put("table", 136, 234, base: 262)
            p.shape(5, 149, 223, 16, 16, base: 262, F4(1, 0.75, 0.4, 0.8 * lamps * p.flicker(9)))
            p.put("candle", 155, 229, base: 262, tint: [1, 1, 1, lamps])
        }
        p.later(239) { p.put("table", 22, 211, base: 239) }
        p.later(214) { p.put("plant", -1, 181, base: 214, sway: -(0.6 + wind.x), speed: 1.1, phase: 1) }
        p.later(238) { p.put("plant", 195, 205, base: 238, sway: -(0.6 + wind.x), speed: 1.2, phase: 3) }
        p.later(boop.z) { p.put("boop", boop.x - 13, boop.y - 13, base: boop.z, tint: [1, 1, 1, 1]) }
        p.flush()
        for (n, b) in bulbs.enumerated() {
            p.put("lamp", b.x - 9, b.y - 83, base: hang, sway: 0.5 + wind.x * 1.8, speed: 1.3, phase: Float(n), tint: [1, 1, 1, min(1, 0.35 + lamps)])
        }
        p.sunAir()
        for b in bulbs { p.shape(5, b.x + swing - 34, b.y - 34, 68, 68, base: hang, F4(1, 0.68, 0.36, 0.42 * lamps)) }
        p.shape(5, 74 - 30, 126 - 30, 60, 60, base: 150, F4(1, 0.42, 0.18, 0.36 * fire))
        p.shape(5, boop.x - 17, boop.y - 17, 34, 34, base: boop.z, F4(1, 0.72, 0.34, 0.25 + 0.3 * lamps))
        dust(p)
        p.put("leaves", 178, 236, base: 300, depth: 326, sway: -(0.8 + wind.x), speed: 0.9, phase: 2, tint: [0.75, 0.75, 0.8, 0])
        _ = now
    }

    static func dust(_ p: Painter) {
        guard !p.still, p.now.sky.power > 0.02 else { return }
        let t = p.t
        for n in 0..<70 {                                                   // dust, only visible inside the beam
            let f = Float(n), a = (f * 0.618).truncatingRemainder(dividingBy: 1), b = (f * 0.387).truncatingRemainder(dividingBy: 1)
            let d = 12 + a * 110, h = 6 + ((b * 60 - t * (0.8 + a) + 6000).truncatingRemainder(dividingBy: 60))
            let x = -10 + ((f * 37 + t * (1 + p.wind.x * 3)).truncatingRemainder(dividingBy: 240)) + 5 * sin(t * 0.4 + f)
            p.shape(9, x.rounded(), (p.wall + d - h).rounded(), 1, 1, base: p.wall + d, [1, 1, 1, 0.5 + 0.35 * sin(t * 1.3 + f * 5)], at: [x, h, d])
        }
    }

    // Vaskohó: Vilma's gym. A high window, two work lamps, the platform, the rack, the bag.
    static func vaskoho(_ p: Painter) {
        let wall = p.wall, lamps = p.lamps, t = p.t
        let hang: Float = 176, bulbs: [Float] = [72, 160]
        let swing = p.still ? 0 : (0.3 + p.wind.x) * sin(t * 1.1)
        p.noBeamBlock()
        for (n, x) in bulbs.enumerated() { p.light(x + swing, 74, base: hang, r: 150, F3(0.86, 0.93, 1.0) * 1.45 * lamps * (0.97 + 0.03 * p.flicker(Float(n)))) }
        p.block(148, 212, h: 52, base0: 150, base1: 163)         // rack
        p.block(38, 108, h: 80, base0: 222, base1: 228)          // squat rack
        p.block(152, 208, h: 22, base0: 280, base1: 292)         // bench
        p.windowsOut()
        for w in p.windows { p.put("mullion", w.x - 2, w.y - 2, base: wall + 2, depth: wall - 10) }
        p.put("wall", -24, 0, base: wall, kind: 2); p.floor()
        for w in p.windows { p.put("frame", w.x - 9, w.y - 9, base: 147) }
        p.put("sign", 84, 74, base: 147)
        p.shadow(180, 163, 36, 5); p.shadow(73, 228, 40, 5); p.shadow(180, 293, 30, 4); p.shadow(186, 250, 10, 3)
        for i in 0..<3 { p.shadow(Float(24 + i * 19), 301, 8, 3) }
        p.cast(Actor.gym, hero: 1)
        p.later(163) { p.put("rack", 148, 111, base: 163) }
        p.later(226) { p.put("uprights", 38, 146, base: 226) }
        let lift: Float = { let pose = Actor.gym[1].pose(t); return pose.frame.hasSuffix("u") && pose.x < 90 ? -5 : 0 }()
        p.later(229) { p.put("bar", 10, 172 + lift, base: 229) }
        p.later(250) { p.put("bag", 177, 184, base: 250, sway: 0.6 + p.wind.x * 0.5, speed: 1.4, phase: 1) }
        p.later(292) { p.put("bench", 152, 270, base: 292) }
        for i in 0..<3 { p.later(301) { p.put("bell\(i)", Float(16 + i * 19), 281, base: 301) } }
        p.later(240) { p.put("plant", 194, 207, base: 240, sway: -0.5, speed: 1.1, phase: 2) }
        p.flush()
        for (n, x) in bulbs.enumerated() { p.put("lamp", x - 10 + swing, 0, base: hang, sway: 0.3 + p.wind.x, speed: 1.1, phase: Float(n), tint: [1, 1, 1, min(1, 0.3 + lamps)]) }
        p.sunAir()
        for x in bulbs { p.glow(x + swing, 76, r: 40, base: hang, F4(0.8, 0.9, 1, 0.38 * lamps)) }
        p.boopGlow(); dust(p)
    }

    // Otthon: Szunya's home. The window with the moon or the morning, the bed, the desk lamp, the cat.
    static func otthon(_ p: Painter) {
        let wall = p.wall, lamps = p.lamps, t = p.t
        p.noBeamBlock()
        p.light(19, 120, base: 168, r: 95, F3(1.0, 0.68, 0.36) * 1.35 * lamps * p.flicker(2))
        p.light(20, 296, base: 308, r: 46, F3(1.0, 0.75, 0.4) * 0.9 * lamps)
        p.block(130, 204, h: 30, base0: 200, base1: 282)          // bed
        p.block(6, 56, h: 34, base0: 150, base1: 168)            // desk
        p.block(170, 214, h: 70, base0: 145, base1: 154)         // shelf
        p.windowsOut()
        for w in p.windows { p.put("mullion", w.x - 2, w.y - 2, base: wall + 2, depth: wall - 10) }
        p.put("wall", -24, 0, base: wall, kind: 2); p.floor()
        for w in p.windows {
            p.put("frame", w.x - 9, w.y - 9, base: 147)
            p.put("rail", w.x - 18, w.y - 12, base: 149)
            p.put("curtain", w.x - 12, w.y - 8, base: 150, sway: p.gust * 0.5, speed: 0.7, phase: 1)
            p.put("curtain", w.x + w.z - 6, w.y - 8, base: 150, flip: true, sway: p.gust * 0.5, speed: 0.7, phase: 3)
        }
        p.put("books", 170, 84, base: 154)
        p.shadow(32, 168, 28, 5); p.shadow(168, 283, 42, 6); p.shadow(58, 289, 12, 3); p.shadow(14, 222, 8, 3); p.shadow(20, 309, 13, 3)
        p.cast(Actor.home, hero: 1)
        p.later(168) { p.put("desk", 6, 130, base: 168); p.put("dlamp", 13, 114, base: 168.5, tint: [1, 1, 1, lamps]) }
        p.later(282) { p.put("bed", 130, 170, base: 282) }
        let breath = p.still ? 0 : (t.truncatingRemainder(dividingBy: 3) < 1.5 ? 0 : 1)
        p.later(289) { p.put("cat\(Int(breath))", 46, 274, base: 289) }
        p.later(222) { p.put("plant", 0, 189, base: 222, sway: -0.4, speed: 1, phase: 1) }
        p.later(308) { p.put("nightlight", 8, 292, base: 308, tint: [1, 1, 1, lamps]) }
        p.flush()
        p.sunAir()
        p.glow(19, 121, r: 30, base: 168, F4(1, 0.66, 0.3, 0.45 * lamps * p.flicker(2)))
        p.glow(20, 298, r: 16, base: 308, F4(1, 0.7, 0.3, 0.4 * lamps))
        p.boopGlow(); dust(p)
    }

    // Hajnaltorony: Ambrus's tower. The tall window over the valley, the map table, the candle.
    static func torony(_ p: Painter) {
        let wall = p.wall, lamps = p.lamps
        p.noBeamBlock()
        p.light(149, 214, base: 275, r: 90, F3(1.0, 0.70, 0.40) * 1.2 * (0.35 + 0.65 * lamps) * p.flicker(5))
        p.block(50, 172, h: 34, base0: 236, base1: 272)          // table
        p.block(8, 48, h: 80, base0: 140, base1: 148); p.block(172, 212, h: 80, base0: 140, base1: 148)
        p.windowsOut()
        p.put("wall", -24, 0, base: wall, kind: 2); p.floor()
        for w in p.windows { p.put("mullion", w.x, w.y, base: wall + 2, depth: wall - 10) }
        p.put("sill", 52, 142, base: 152)
        p.put("shelf", 8, 66, base: 148); p.put("shelf", 172, 66, base: 148)
        p.shadow(110, 272, 64, 9); p.shadow(190, 269, 12, 3); p.shadow(29, 271, 10, 3)
        p.cast(Actor.tower, hero: 1)
        p.later(272) { p.put("table", 48, 209, base: 272); p.put("candle", 146, 210, base: 272.5, tint: [1, 1, 1, 0.4 + 0.6 * lamps]) }
        p.later(268) { p.put("globe", 176, 227, base: 268) }
        p.later(270) { p.put("scrolls", 20, 234, base: 270) }
        p.flush()
        p.sunAir()
        p.glow(149, 211, r: 22, base: 275, F4(1, 0.7, 0.35, 0.5 * (0.4 + 0.6 * lamps) * p.flicker(5)))
        p.boopGlow(); dust(p)
    }

    // Homokpálya: Mocor's beach court. Sea on the horizon, the net in the wind, a ball that flies.
    static func palya(_ p: Painter) {
        let wall = p.wall, lamps = p.lamps, t = p.t
        p.sky()
        p.put("sea", -24, wall - 2, base: wall, kind: 2)
        p.floor()
        p.put("sea", -24, wall - 2, base: wall, kind: 2)
        for (n, x) in [Float(-4), 14, 200, 222].enumerated() { p.tree(n % 2 == 0 ? "pine" : "tree", x, wall + 3, Float(n)) }
        for (n, x) in [Float(8), 212].enumerated() {
            p.light(x, 196, base: 226, r: 80, F3(1.0, 0.62, 0.3) * 1.3 * max(0, lamps - 0.25) * p.flicker(Float(n)))
            p.later(226) { p.put("torch", x - 4, 196, base: 226, tint: [1, 1, 1, max(0, lamps - 0.25)]) }
        }
        p.block(9, 210, h: 74, base0: 174, base1: 177)
        p.shadow(180, 255, 18, 4)
        p.cast(Actor.court, hero: 1)
        p.later(176) { p.put("net", 9, 102, base: 176, sway: 0.4 + p.wind.x * 0.6, speed: 1.6) }
        p.later(254) { p.put("umbrella", 160, 200, base: 254, sway: -(0.4 + p.wind.x), speed: 1.2) }
        p.later(236) { p.put("towel", 18, 222, base: 236, kind: 0) }
        // the ball goes between Mocor and the hero
        if !p.still {
            let a = Actor.court[0].pose(t), b = Actor.court[1].pose(t)
            let k = (t * 0.55).truncatingRemainder(dividingBy: 2), u = k < 1 ? k : 2 - k
            let x = a.x + (b.x - a.x) * u, y = a.y + (b.y - a.y) * u, h = 22 + 70 * 4 * u * (1 - u)
            p.shadow(x.rounded(), y, 4, 1.5)
            p.later(y + 0.1) { p.put("ball", (x - 4).rounded(), (y - h - 4).rounded(), base: y + 0.1) }
        } else { p.later(200) { p.put("ball", 110, 90, base: 200) } }
        p.flush()
        for (n, x) in [Float(8), 212].enumerated() { p.glow(x, 199, r: 22, base: 226, F4(1, 0.6, 0.25, 0.45 * max(0, lamps - 0.25) * p.flicker(Float(n)))) }
        p.boopGlow()
        p.weather()
    }

    // Kert: Derű's garden. Pergola, beds, the pond, lanterns, fireflies at night.
    static func kert(_ p: Painter) {
        let wall = p.wall, lamps = p.lamps, t = p.t
        p.sky()
        p.put("hills", -24, wall - 42, base: wall, kind: 2)
        p.floor()
        p.put("hedge", -24, wall - 9, base: wall + 9)
        let L: [SIMD2<Float>] = [[60, 206], [164, 190], [136, 318]]
        for (n, l) in L.enumerated() { p.lantern(l.x, l.y, Float(n)) }
        p.block(60, 164, h: 90, base0: 182, base1: 196)          // pergola roof
        for (n, b) in [(145, 196, 0), (141, 262, 1), (9, 300, 2)].enumerated() {
            let x = Float(b.0), y = Float(b.1)
            p.later(y + 20) { p.put("bed\(b.2)", x - 5, y - 4, base: y + 20) }; _ = n
        }
        for (n, tr) in [(30, 172), (200, 174), (210, 250)].enumerated() { p.tree(n == 1 ? "tree2" : "tree", Float(tr.0), Float(tr.1), Float(n)) }
        p.shadow(112, 196, 50, 6); p.shadow(112, 190, 30, 4)
        p.cast(Actor.garden, hero: 1)
        p.later(196) { p.put("pergola", 60, 104, base: 196) }
        p.later(188) { p.put("bench", 82, 160, base: 188) }
        p.flush()
        for (n, l) in L.enumerated() { p.lanternGlow(l.x, l.y, Float(n)) }
        if !p.still, lamps > 0.5 {                                           // fireflies
            for n in 0..<14 {
                let f = Float(n), x = 20 + (f * 53).truncatingRemainder(dividingBy: 180) + 12 * sin(t * 0.3 + f), y = 170 + (f * 37).truncatingRemainder(dividingBy: 150) + 8 * sin(t * 0.47 + f * 2)
                let on = max(0, sin(t * 1.3 + f * 2.7))
                p.glow(x.rounded(), y.rounded(), r: 3, base: y + 20, F4(1, 0.95, 0.5, on * (lamps - 0.5) * 2))
            }
        }
        p.boopGlow()
        p.weather()
    }

    // Tábortűz: Boop's camp fire. Everything is lit by the fire; it burns brighter as it darkens.
    static func tabor(_ p: Painter) {
        let wall = p.wall, lamps = p.lamps
        p.sky()
        p.put("hills", -24, wall - 42, base: wall, kind: 2)
        p.floor()
        for (n, tr) in [(14, 150), (34, 144), (190, 146), (208, 154), (176, 141)].enumerated() { p.tree("tree\(n)", Float(tr.0), Float(tr.1), Float(n)) }
        p.fire(108, 202, base: 205, w: 22, h: 26, power: 0.55 + 0.45 * lamps)
        p.shadow(108, 207, 30, 7); p.shadow(52, 214, 26, 4); p.shadow(168, 246, 26, 4); p.shadow(190, 222, 9, 3)
        p.block(27, 77, h: 10, base0: 208, base1: 214); p.block(143, 193, h: 10, base0: 240, base1: 246)
        p.cast(Actor.camp, hero: 0, boopAt: [150, 182, 200])
        p.later(208) { p.put("ring", 83, 190, base: 208) }
        p.later(214) { p.put("log", 26, 200, base: 214) }
        p.later(246) { p.put("log2", 142, 232, base: 246, flip: true) }
        p.later(222) { p.put("pack", 182, 200, base: 222) }
        p.later(209) { p.put("kettle", 122, 196, base: 209) }
        p.flush()
        p.glow(108, 190, r: 46, base: 205, F4(1, 0.5, 0.2, (0.3 + 0.3 * lamps) * p.flicker(4)))
        p.boopGlow()
        p.weather()
    }

    // The valley from above: every place and its keeper, lanterns that come on at dusk.
    static func volgy(_ p: Painter) {
        let lamps = p.lamps
        p.sky()
        p.put("mountains", -24, 0, base: p.wall, kind: 2)
        p.put("tower", 101, 6, base: 34, tint: [1, 1, 1, lamps]); p.put("flag", 108, -7, base: 34, sway: 0.8 + p.wind.x, speed: 2)
        p.floor()
        let L: [SIMD2<Float>] = [[82, 170], [118, 170], [88, 232], [112, 272], [84, 328]]
        for (n, l) in L.enumerated() { p.lantern(l.x, l.y, Float(n), r: 30) }
        let houses: [(String, Float, Float, Float)] = [("house0", 18, 89, 142), ("gym", 126, 96, 142), ("house2", 16, 207, 260)]
        for h in houses {
            p.shadow(h.1 + 31, h.3, 28, 5)
            p.block(h.1, h.1 + 54, h: 30, base0: h.3 - 22, base1: h.3)
            p.light(h.1 + 30, h.3 - 14, base: h.3 + 4, r: 28, F3(1.0, 0.72, 0.42) * 0.9 * lamps)
            p.later(h.3) { p.put(h.0, h.1, h.2, base: h.3, tint: [1, 1, 1, lamps]) }
        }
        for (n, x) in [Float(119), 147].enumerated() { p.later(260) { p.put("stall\(n)", x, 226, base: 260) } }
        p.later(193) { p.put("well", 89, 175, base: 193) }
        p.later(316) { p.put("pergola", 12, 286, base: 316) }
        p.later(337) { p.put("flowers", 17, 309, base: 337) }
        p.later(336) { p.put("net", 130, 322, base: 336, sway: 0.3 + p.wind.x * 0.4, speed: 1.5) }
        p.fire(34, 382, base: 384, w: 10, h: 12, power: 0.25 + 0.2 * lamps)
        p.later(390) { p.put("ring", 9, 370, base: 390) }
        let trees: [(Int, Float, Float)] = [(1, 66, 92), (1, 92, 104), (1, 124, 92), (1, 150, 90), (1, 170, 94), (0, 12, 168), (0, 82, 140),
                                            (0, 12, 220), (1, 80, 224), (1, 176, 222), (1, 12, 282), (0, 84, 284), (0, 118, 292), (1, 176, 290), (0, 14, 364), (1, 110, 362)]
        for (n, tr) in trees.enumerated() { p.tree(tr.0 == 1 ? "pine\(n % 3)" : "tree\(n % 3)", tr.1, tr.2, Float(n)) }
        p.cast(Actor.valley, hero: 0)
        p.flush()
        for (n, l) in L.enumerated() { p.lanternGlow(l.x, l.y, Float(n)) }
        for h in houses { p.glow(h.1 + 30, h.3 - 14, r: 20, base: h.3 + 4, F4(1, 0.72, 0.4, 0.25 * lamps)) }
        p.boopGlow()
        p.weather()
    }
}

// MARK: - Who walks where

extension Actor {
    static let gym: [Actor] = [
        Actor(who: .vilma, key: "vilma", start: 3, stops: [
            Stop(x: 128, y: 232, face: "l", act: .rest, wait: 6), Stop(x: 128, y: 252, face: "f", act: .rest, wait: 0.3),
            Stop(x: 176, y: 272, face: "b", act: .work, wait: 4), Stop(x: 180, y: 170, face: "b", act: .work, wait: 5),
            Stop(x: 128, y: 232, face: "l", act: .rest, wait: 3)], speed: 22),
        Actor(who: nil, key: "hero", start: 1, stops: [
            Stop(x: 73, y: 222, face: "f", act: .work, wait: 8), Stop(x: 73, y: 222, face: "f", act: .rest, wait: 4),
            Stop(x: 73, y: 248, face: "r", act: .rest, wait: 0.2), Stop(x: 140, y: 296, face: "b", act: .rest, wait: 3),
            Stop(x: 73, y: 248, face: "b", act: .rest, wait: 0.2)], speed: 18)]
    static let home: [Actor] = [
        Actor(who: .szunya, key: "szunya", start: 2, stops: [
            Stop(x: 112, y: 160, face: "b", act: .rest, wait: 7), Stop(x: 112, y: 214, face: "r", act: .rest, wait: 0.4),
            Stop(x: 112, y: 246, face: "f", act: .rest, wait: 5), Stop(x: 60, y: 252, face: "l", act: .work, wait: 4)], speed: 12),
        Actor(who: nil, key: "hero", start: 5, stops: [
            Stop(x: 36, y: 186, face: "b", act: .work, wait: 9), Stop(x: 36, y: 230, face: "r", act: .rest, wait: 0.3),
            Stop(x: 92, y: 236, face: "f", act: .rest, wait: 6), Stop(x: 36, y: 230, face: "b", act: .rest, wait: 0.3)], speed: 15)]
    static let tower: [Actor] = [
        Actor(who: .ambrus, key: "ambrus", start: 0, stops: [
            Stop(x: 72, y: 206, face: "f", act: .work, wait: 6), Stop(x: 30, y: 230, face: "l", act: .rest, wait: 0.2),
            Stop(x: 30, y: 286, face: "r", act: .rest, wait: 4), Stop(x: 150, y: 290, face: "b", act: .work, wait: 5),
            Stop(x: 150, y: 206, face: "b", act: .rest, wait: 6)], speed: 11),
        Actor(who: nil, key: "hero", start: 4, stops: [
            Stop(x: 112, y: 292, face: "b", act: .rest, wait: 10), Stop(x: 112, y: 160, face: "b", act: .rest, wait: 6),
            Stop(x: 112, y: 292, face: "b", act: .rest, wait: 1)], speed: 16)]
    static let court: [Actor] = [
        Actor(who: .mocor, key: "mocor", start: 0, stops: [
            Stop(x: 96, y: 150, face: "f", act: .work, wait: 3.6), Stop(x: 130, y: 146, face: "f", act: .work, wait: 3.6),
            Stop(x: 70, y: 152, face: "f", act: .work, wait: 3.6)], speed: 30),
        Actor(who: nil, key: "hero", start: 2, stops: [
            Stop(x: 110, y: 214, face: "b", act: .work, wait: 3.6), Stop(x: 76, y: 210, face: "b", act: .work, wait: 3.6),
            Stop(x: 140, y: 216, face: "b", act: .work, wait: 3.6)], speed: 28)]
    static let garden: [Actor] = [
        Actor(who: .deru, key: "deru", start: 1, stops: [
            Stop(x: 104, y: 186, face: "f", act: .sip, wait: 9), Stop(x: 104, y: 210, face: "r", act: .rest, wait: 0.3),
            Stop(x: 150, y: 232, face: "b", act: .work, wait: 6), Stop(x: 104, y: 210, face: "l", act: .rest, wait: 0.3)], speed: 13),
        Actor(who: nil, key: "hero", start: 6, stops: [
            Stop(x: 112, y: 300, face: "b", act: .rest, wait: 4), Stop(x: 118, y: 226, face: "b", act: .rest, wait: 6),
            Stop(x: 60, y: 270, face: "l", act: .rest, wait: 5), Stop(x: 112, y: 300, face: "f", act: .rest, wait: 2)], speed: 14)]
    static let camp: [Actor] = [
        Actor(who: nil, key: "hero", start: 0, stops: [Stop(x: 52, y: 206, face: "r", act: .rest, wait: 1000)])]
    static let valley: [Actor] = [
        Actor(who: nil, key: "hero", start: 0, stops: [
            Stop(x: 100, y: 200, face: "f", act: .rest, wait: 5), Stop(x: 100, y: 254, face: "f", act: .rest, wait: 3),
            Stop(x: 100, y: 200, face: "b", act: .rest, wait: 2)], speed: 12),
        Actor(who: .beni, key: "beni", start: 2, stops: [Stop(x: 52, y: 150, face: "f", act: .rest, wait: 6), Stop(x: 74, y: 160, face: "r", act: .rest, wait: 4)], speed: 10),
        Actor(who: .vilma, key: "vilma", start: 4, stops: [Stop(x: 150, y: 150, face: "f", act: .rest, wait: 5), Stop(x: 128, y: 158, face: "l", act: .rest, wait: 5)], speed: 12),
        Actor(who: .szunya, key: "szunya", start: 1, stops: [Stop(x: 56, y: 266, face: "f", act: .rest, wait: 7), Stop(x: 74, y: 262, face: "r", act: .rest, wait: 3)], speed: 8),
        Actor(who: .deru, key: "deru", start: 3, stops: [Stop(x: 40, y: 344, face: "f", act: .work, wait: 6), Stop(x: 60, y: 336, face: "r", act: .rest, wait: 3)], speed: 9),
        Actor(who: .mocor, key: "mocor", start: 5, stops: [Stop(x: 150, y: 346, face: "f", act: .work, wait: 3), Stop(x: 166, y: 344, face: "f", act: .work, wait: 3)], speed: 20),
        Actor(who: .ambrus, key: "ambrus", start: 0, stops: [Stop(x: 108, y: 118, face: "f", act: .rest, wait: 8), Stop(x: 96, y: 124, face: "l", act: .rest, wait: 4)], speed: 7),
        Actor(who: .beni, key: "beni", start: 7, stops: [Stop(x: 136, y: 272, face: "f", act: .work, wait: 8)], speed: 8)]
}
