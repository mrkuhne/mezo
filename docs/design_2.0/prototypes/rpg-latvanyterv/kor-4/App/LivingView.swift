// Draws the living room with Metal, only while it can be seen, and holds the test panel (mezo-r36n9.247.1).
import CoreMotion
import MetalKit
import SwiftUI
import UIKit

// MARK: - Drawing

private struct Quad { var rect = F4(), uv = F4(), k = F4(), misc = F4(), col = F4(1, 1, 1, 1) }
private struct Frame {
    var view = F4(), cam = F4(), sun = F4(), sunCol = F4(), amb = F4(), sky = F4(), top = F4(), mid = F4(), low = F4()
    var air = F4(), more = F4(), disc = F4(), win0 = F4(), win1 = F4(), count = F4()
}
private struct Pair { var a = F4(), b = F4() }

@MainActor final class LivingRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice, state: LivingState
    private let queue: MTLCommandQueue, pipe: MTLRenderPipelineState, art: MTLTexture, face: MTLTexture
    private let gate = DispatchSemaphore(value: 2)
    private var rects: [String: F4] = [:], windows: [F4] = []
    private var time: Float = 20, last: CFTimeInterval = 0
    private var air: F4, wind: SIMD2<Float>
    private let actors = Actor.canteen
    private let motion = CMMotionManager()
    private var tilt = SIMD2<Float>(), tilt0: SIMD2<Float>?
    var running = false { didSet { if running != oldValue { last = 0; running ? startTilt() : motion.stopDeviceMotionUpdates(); NSLog("LIVING running %d", running ? 1 : 0) } } }
    var still = false, top: Float = 18, scroll: Float = 0
    private var frames = 0, cpu = 0.0, since = CACurrentMediaTime()
    private let gpu = GPUTime()
    static let floorLine: Float = 142

    init?(state: LivingState) {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let url = Bundle.main.url(forResource: "living", withExtension: "metallib"), let lib = try? device.makeLibrary(URL: url),
              let art = Self.texture("living", device), let face = Self.texture("living_n", device),
              let json = Bundle.main.url(forResource: "living", withExtension: "json"), let data = try? Data(contentsOf: json),
              let map = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = lib.makeFunction(name: "living_v"); d.fragmentFunction = lib.makeFunction(name: "living_f")
        let c = d.colorAttachments[0]!
        c.pixelFormat = .bgra8Unorm; c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one
        c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let pipe = try? device.makeRenderPipelineState(descriptor: d) else { return nil }
        (self.device, self.queue, self.pipe, self.art, self.face, self.state) = (device, queue, pipe, art, face, state)
        air = state.weather.air; wind = state.weather.wind
        func four(_ v: [NSNumber]) -> F4 { F4(v[0].floatValue, v[1].floatValue, v[2].floatValue, v[3].floatValue) }
        super.init()
        for (n, r) in map["rects"] as? [String: [NSNumber]] ?? [:] { rects[n] = four(r) }
        windows = (map["windows"] as? [[NSNumber]] ?? []).map(four)
    }

    /// Reads the PNG's own bytes, so no colour management touches the surface map. Colour is premultiplied here.
    private static func texture(_ name: String, _ device: MTLDevice) -> MTLTexture? {
        guard let path = Bundle.main.path(forResource: name, ofType: "png"), let cg = UIImage(contentsOfFile: path)?.cgImage,
              cg.bitsPerPixel == 32, let data = cg.dataProvider?.data as Data? else { return nil }
        let w = cg.width, h = cg.height, row = cg.bytesPerRow
        let bgr = cg.bitmapInfo.contains(.byteOrder32Little), raw = cg.alphaInfo == .last || cg.alphaInfo == .first
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h { for x in 0..<w {
            let i = y * row + x * 4, o = (y * w + x) * 4, a = Int(data[i + 3])
            for c in 0..<3 {
                let v = Int(data[i + (bgr ? 2 - c : c)])
                out[o + c] = UInt8(name == "living" && raw ? v * a / 255 : v)
            }
            out[o + 3] = UInt8(a)
        } }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false)
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: out, bytesPerRow: w * 4)
        return t
    }

    /// Tilting the phone moves the layers a little. Needs no permission; there is no tilt in the simulator.
    private func startTilt() {
        guard !still, motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1 / 30
        motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
            guard let m else { return }
            let now = SIMD2(Float(m.attitude.roll), Float(m.attitude.pitch))
            MainActor.assumeIsolated {
                guard let self else { return }
                let zero = self.tilt0 ?? now
                self.tilt0 = zero + (now - zero) * 0.01
                self.tilt += (simd_clamp((now - zero) * 14, SIMD2(-7, -4), SIMD2(7, 4)) - self.tilt) * 0.15
            }
        }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { if still { view.setNeedsDisplay() } }

    func draw(in view: MTKView) {
        let begun = CACurrentMediaTime()
        guard view.drawableSize.width > 0, gate.wait(timeout: .now()) == .success else { return }
        guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
              let cmd = queue.makeCommandBuffer(), let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { gate.signal(); return }
        let dt = last == 0 ? 0 : Float(min(0.1, begun - last)); last = begun
        if still {
            time = 20; air = state.weather.air; wind = state.weather.wind
        } else {
            time += dt
            if state.lapse { state.offset += dt * 24 / 30 }
            let k = min(1, dt * 1.6)
            air += (state.weather.air - air) * k; wind += (state.weather.wind - wind) * k
        }
        let width: Float = 220, height = width * Float(view.drawableSize.height / view.drawableSize.width)
        var (frame, quads, lights, boxes) = build(SIMD2(width, height))
        enc.setRenderPipelineState(pipe)
        enc.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        enc.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        let buffer = device.makeBuffer(bytes: &quads, length: MemoryLayout<Quad>.stride * quads.count)
        enc.setVertexBuffer(buffer, offset: 0, index: 1); enc.setFragmentBuffer(buffer, offset: 0, index: 1)
        enc.setFragmentBytes(&lights, length: MemoryLayout<Pair>.stride * lights.count, index: 2)
        enc.setFragmentBytes(&boxes, length: MemoryLayout<Pair>.stride * boxes.count, index: 3)
        enc.setFragmentTexture(art, index: 0); enc.setFragmentTexture(face, index: 1)
        enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: quads.count)
        enc.endEncoding()
        cmd.addCompletedHandler { [gate, gpu] c in gpu.add(c.gpuEndTime - c.gpuStartTime); gate.signal() }
        cmd.present(drawable); cmd.commit()
        frames += 1; cpu += CACurrentMediaTime() - begun
        if begun - since >= 2 {
            let g = gpu.take()
            let text = String(format: "%.0f kép/mp · processzor %.1f ms · grafika %.1f ms", Double(frames) / (begun - since), cpu / Double(frames) * 1000, g * 1000)
            NSLog("LIVING stats %@", text)
            if state.panel { state.measured = text }
            frames = 0; cpu = 0; since = begun
        }
    }

    // MARK: The room

    private func build(_ size: SIMD2<Float>) -> (Frame, [Quad], [Pair], [Pair]) {
        let t = time, wind = wind, wall = Self.floorLine, now = Moment(hour: state.hour, air: air, storm: wind.y)
        let s = now.sky
        func k(_ base: Float) -> Float { (base - wall - 40) / 90 }          // how much a layer moves with the camera
        var cam = SIMD2<Float>(0, 0)
        if !still {
            cam.x = min(10, max(-10, 2.2 * sin(t * 0.21) + state.look * 9 + tilt.x))
            cam.y = min(5, max(-9, tilt.y - scroll * 0.05))
        }
        // one slow swell of lightning about every nine seconds, never a strobe
        let beat = t.truncatingRemainder(dividingBy: 9.3) - 5
        let flash: Float = still || beat < 0 ? 0 : wind.y * exp(-beat * 2.2) * min(1, beat * 9)
        func flicker(_ n: Float) -> Float { still ? 1 : 1 + 0.10 * sin(t * 7.3 + n) * sin(t * 3.1 + n * 2) + 0.05 * sin(t * 17 + n) }

        var quads: [Quad] = []
        func put(_ name: String, _ x: Float, _ y: Float, base: Float, depth: Float? = nil, kind: Float = 0, flip: Bool = false,
                 sway: Float = 0, speed: Float = 1, phase: Float = 0, tint: F4 = [1, 1, 1, 0]) {
            guard let r = rects[name] else { assertionFailure(name); return }
            let kk = k(depth ?? base)
            quads.append(Quad(rect: [x, y, r.z, r.w], uv: r, k: [kk, kk, base, speed], misc: [kind, flip ? 1 : 0, still ? 0 : sway, phase], col: tint))
        }
        func shape(_ kind: Float, _ x: Float, _ y: Float, _ w: Float, _ h: Float, base: Float, _ col: F4, at p: F3 = .zero) {
            quads.append(Quad(rect: [x, y, w, h], uv: F4(p, 0), k: [k(base), k(base), base, 0], misc: [kind, 0, 0, 0], col: col))
        }

        // people first: their light and shadow must exist before anything is drawn
        let poses = actors.map { $0.pose(t) }
        state.people = zip(actors, poses).map { a, p in
            (a.who, CGPoint(x: Double(p.x + cam.x * k(p.y)), y: Double(p.y - 12 + cam.y * k(p.y) - top)))
        }
        let hero = actors[1].pose(max(0, t - 0.7))
        let boop = SIMD3<Float>(hero.x + (simd_smoothstep(170, 195, hero.x) * -34 + 17), hero.y - 17 + (still ? 0 : 2.5 * sin(t * 1.7)), hero.y + 1)

        // light
        let swing = still ? 0 : (0.4 + wind.x * 1.8) * sin(t * 1.3)
        let bulbs: [SIMD2<Float>] = [[98, 103], [152, 103]], hang: Float = 176
        var lights: [Pair] = bulbs.enumerated().map { n, b in
            Pair(a: [b.x + swing, hang - b.y, hang - wall, 138], b: F4(F3(1.0, 0.74, 0.46) * 1.55 * now.lamps * (0.96 + 0.04 * flicker(Float(n))), 0))
        }
        let fire = flicker(4) * (0.5 + 0.5 * now.lamps)
        lights.append(Pair(a: [74, 22, 16, 80], b: F4(F3(1.0, 0.50, 0.25) * 1.35 * fire, 0)))
        lights.append(Pair(a: [boop.x, boop.z - boop.y, boop.z - wall + 3, 40], b: F4(F3(1.0, 0.75, 0.4) * (0.2 + 0.5 * now.lamps), 0)))
        lights.append(Pair(a: [158, 30, 106, 84], b: F4(F3(1.0, 0.70, 0.45) * 1.0 * now.lamps * flicker(9), 0)))   // candle on the table
        var boxes = [Pair(a: [42, 0, 19, 0], b: [186, 32, 48, 0]), Pair(a: [138, 0, 104, 0], b: [176, 14, 118, 0]),
                     Pair(a: [24, 0, 82, 0], b: [62, 14, 96, 0]), Pair(a: [55, 0, 64, 0], b: [71, 12, 69, 0]), Pair(a: [159, 0, 64, 0], b: [175, 12, 69, 0])]
        for p in poses { boxes.append(Pair(a: [p.x - 5, 0, p.y - wall - 3, 0], b: [p.x + 5, 22, p.y - wall, 0])) }

        // outside, wall, floor
        for (n, w) in windows.enumerated() {
            var q = Quad(rect: [w.x - 2, w.y - 2, w.z + 4, w.w + 4]); q.k = [-0.62, -0.62, wall, 0]; q.misc = [3, 0, 0, 0]; quads.append(q)
            put("mullion", w.x - 2, w.y - 2, base: wall + 2, depth: wall - 10, phase: Float(n))
        }
        put("wall", -24, 0, base: wall, kind: 2)
        if let r = rects["floor"] {
            quads.append(Quad(rect: [-24, wall, r.z, r.w], uv: r, k: [k(wall), k(wall + r.w), 0, 0], misc: [1, 0, 0, 0], col: [1, 1, 1, 0]))
        }
        put("shelf1", 102, 82, base: 149); put("shelf2", 102, 104, base: 149); put("hood", 59, 68, base: 158)
        for w in windows {
            put("frame", w.x - 9, w.y - 9, base: 147)
            let gust = 0.6 + wind.x * 1.6
            put("curtain", w.x - 9, w.y - 7, base: 150, sway: gust, speed: 0.8 + wind.x, phase: w.x)
            put("curtain", w.x + w.z - 9, w.y - 7, base: 150, flip: true, sway: gust, speed: 0.8 + wind.x, phase: w.x + 2)
        }

        // shadows on the floor
        func shadow(_ x: Float, _ y: Float, _ rx: Float, _ ry: Float) { shape(6, x - rx, y - ry, rx * 2, ry * 2, base: y, [1, 1, 1, 1]) }
        shadow(114, 190, 76, 5); shadow(62, 210, 9, 3); shadow(166, 210, 9, 3); shadow(156, 261, 22, 5); shadow(43, 239, 22, 5)
        shadow(13, 214, 9, 3); shadow(209, 238, 9, 3); shadow(74, 144, 18, 3); shadow(30, 207, 1, 1)
        for p in poses { shadow(p.x.rounded(), p.y - 1, 8, 3) }
        shadow(boop.x, boop.z, 5, 2)

        // everything that stands on the floor, back to front
        var things: [(Float, () -> Void)] = []
        things.append((144, { [self] in
            put("stove", 57, 93, base: 146)
            shape(7, 65, 121, 18, 11, base: 146, [1, 1, 1, 1])
            if !still { for n in 0..<6 {
                let a = (t * 0.32 + Float(n) / 6).truncatingRemainder(dividingBy: 1), r = (2 + a * 3).rounded()
                shape(8, (67 + 2.4 * sin(t * 1.1 + Float(n) * 2) * a - r).rounded(), (97 - a * 26 - r).rounded(), r * 2, r * 2, base: 146, [1, 1, 1, 0.42 * (1 - a)])
            } } else { shape(8, 64, 88, 6, 6, base: 146, [1, 1, 1, 0.4]); shape(8, 66, 79, 8, 8, base: 146, [1, 1, 1, 0.25]) }
        }))
        things.append((190, { put("counter", 41, 138, base: 190, tint: [1, 1, 1, 0.4 + 0.6 * now.lamps]) }))
        for x: Float in [62, 166] { things.append((211, { put("stool", x - 10, 193, base: 211) })) }
        things.append((262, { [self] in
            put("table", 136, 234, base: 262)
            shape(5, 149, 223, 16, 16, base: 262, F4(1, 0.75, 0.4, 0.8 * now.lamps * flicker(9)))
            put("candle", 155, 229, base: 262, tint: [1, 1, 1, now.lamps])
        }))
        things.append((239, { put("table", 22, 211, base: 239) }))
        things.append((214, { put("plant", -1, 181, base: 214, sway: -(0.6 + wind.x), speed: 1.1, phase: 1) }))
        things.append((238, { put("plant", 195, 205, base: 238, sway: -(0.6 + wind.x), speed: 1.2, phase: 3) }))
        for (a, p) in zip(actors, poses) {
            things.append((p.y, {
                let x = p.x.rounded(), y = p.y.rounded()
                put("\(a.key)_\(p.frame)", x - 12, y - 35, base: y, flip: p.flip)
                if p.act == .sip, !p.frame.hasPrefix("b") {
                    let up: Float = (t + a.start).truncatingRemainder(dividingBy: 5) < 1.4 ? 4 : 0
                    put("cup", x + (p.flip ? -12 : 4), y - 14 - up, base: y + 0.5, flip: !p.flip)
                }
                if p.act == .work, a.who == .beni, p.frame.hasPrefix("b") { put("ladle", x - 9 + (p.frame == "bu" ? 1 : 0), y - 30, base: y) }
            }))
        }
        things.append((boop.z, { put("boop", boop.x - 13, boop.y - 13, base: boop.z, tint: [1, 1, 1, 1]) }))
        for (_, draw) in things.sorted(by: { $0.0 < $1.0 }) { draw() }

        for (n, b) in bulbs.enumerated() {
            put("lamp", b.x - 9, b.y - 83, base: hang, sway: 0.5 + wind.x * 1.8, speed: 1.3, phase: Float(n), tint: [1, 1, 1, min(1, 0.35 + now.lamps)])
        }
        // light in the air
        if s.power > 0.02 { quads.append(Quad(rect: [-24, 60, 268, size.y], k: [0, 0, 0, 0], misc: [4, 0, 0, 0])) }
        for b in bulbs { shape(5, b.x + swing - 34, b.y - 34, 68, 68, base: hang, F4(1, 0.68, 0.36, 0.42 * now.lamps)) }
        shape(5, 74 - 30, 126 - 30, 60, 60, base: 150, F4(1, 0.42, 0.18, 0.36 * fire))
        shape(5, boop.x - 17, boop.y - 17, 34, 34, base: boop.z, F4(1, 0.72, 0.34, 0.25 + 0.3 * now.lamps))
        if !still, s.power > 0.02 {
            for n in 0..<70 {                                                   // dust, only visible inside the beam
                let f = Float(n), a = (f * 0.618).truncatingRemainder(dividingBy: 1), b = (f * 0.387).truncatingRemainder(dividingBy: 1)
                let d = 12 + a * 110, h = 6 + ((b * 60 - t * (0.8 + a) + 6000).truncatingRemainder(dividingBy: 60))
                let x = -10 + ((f * 37 + t * (1 + wind.x * 3)).truncatingRemainder(dividingBy: 240)) + 5 * sin(t * 0.4 + f)
                shape(9, x.rounded(), (wall + d - h).rounded(), 1, 1, base: wall + d, [1, 1, 1, 0.5 + 0.35 * sin(t * 1.3 + f * 5)], at: [x, h, d])
            }
        }
        put("leaves", 178, 236, base: 300, depth: 326, sway: -(0.8 + wind.x), speed: 0.9, phase: 2, tint: [0.75, 0.75, 0.8, 0])

        var f = Frame()
        f.view = [size.x, size.y, top, wall]; f.cam = [cam.x, cam.y, t, 0]
        f.sun = [now.dir.x, now.dir.y, s.power, now.moon ? 1 : 0]
        f.sunCol = F4(s.sun, 0); f.amb = F4(s.amb, 0); f.sky = F4(s.sky, 0); f.top = F4(s.top, 0); f.mid = F4(s.mid, 0); f.low = F4(s.low, 0)
        f.air = air; f.more = [wind.x, flash, now.night, now.lamps]; f.disc = now.disc
        f.win0 = windows[0]; f.win1 = windows[1]; f.count = [Float(lights.count), Float(boxes.count), 0, 0]
        return (f, quads, lights, boxes)
    }
}

private final class GPUTime: @unchecked Sendable {
    private let lock = NSLock(); private var sum = 0.0, n = 0
    func add(_ v: Double) { lock.withLock { sum += v; n += 1 } }
    func take() -> Double { lock.withLock { defer { sum = 0; n = 0 }; return n == 0 ? 0 : sum / Double(n) } }
}

private struct LivingCanvas: UIViewRepresentable {
    let state: LivingState, running: Bool, still: Bool, top: CGFloat, scroll: CGFloat
    let stamp: String                    // anything that should redraw a still picture
    func makeCoordinator() -> LivingRenderer? { LivingRenderer(state: state) }
    func makeUIView(context: Context) -> MTKView {
        let v = MTKView(frame: .zero, device: context.coordinator?.device)
        v.colorPixelFormat = .bgra8Unorm; v.clearColor = MTLClearColor(red: 0.04, green: 0.03, blue: 0.05, alpha: 1)
        v.delegate = context.coordinator; v.isUserInteractionEnabled = false; v.isPaused = true
        return v
    }
    func updateUIView(_ v: MTKView, context: Context) {
        guard let r = context.coordinator else { return }
        r.still = still; r.top = Float(top); r.scroll = still ? 0 : Float(scroll)
        let moving = running && !still
        v.preferredFramesPerSecond = ProcessInfo.processInfo.isLowPowerModeEnabled ? 15 : 30
        v.enableSetNeedsDisplay = !moving; v.isPaused = !moving; r.running = moving
        if still, running { v.setNeedsDisplay() }
    }
    static func dismantleUIView(_ v: MTKView, coordinator: LivingRenderer?) { v.isPaused = true; v.delegate = nil; coordinator?.running = false }
}

// MARK: - On the page

/// The living Kantin as a page head. It only runs while it can be seen.
struct LivingScene: View {
    let state: LivingState, top: CGFloat, scroll: CGFloat, hidden: Bool
    @Environment(Nav.self) private var nav
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var shown = false
    @State private var minute = 0
    var body: some View {
        let free = shown && phase == .active && !nav.covering && nav.cover == nil && !hidden
        LivingCanvas(state: state, running: free, still: still, top: top, scroll: scroll,
                     stamp: "\(state.hour) \(state.weather) \(minute)")
            .overlay(LinearGradient(stops: [.init(color: C.ground.opacity(0.45), location: 0), .init(color: .clear, location: 0.16),
                                            .init(color: .clear, location: 0.6), .init(color: C.ground.opacity(0.72), location: 0.84)],
                                    startPoint: .top, endPoint: .bottom))
            .onAppear { shown = true }.onDisappear { shown = false }
            .task(id: still) { while !Task.isCancelled { try? await Task.sleep(for: .seconds(30)); minute += 1 } }
    }
}

/// Tap someone to visit them, drag sideways to look around. Sits in the page's head, over the scene.
struct LivingTouch: View {
    let state: LivingState, scale: CGFloat, height: CGFloat
    @Environment(Nav.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var begun: Float?
    var body: some View {
        Color.clear.frame(height: height).contentShape(Rectangle())
            .onTapGesture { p in
                let hit = state.people.filter { $0.0 != nil }
                    .map { ($0.0!, hypot($0.1.x * scale - p.x, ($0.1.y * scale - p.y) * 0.8)) }.min { $0.1 < $1.1 }
                if let hit, hit.1 < 34 { nav.go(.profile(hit.0)) }
            }
            .simultaneousGesture(DragGesture(minimumDistance: 14).onChanged { g in
                guard !still, g.startLocation.x > 30, abs(g.translation.width) > abs(g.translation.height) else { return }
                let from = begun ?? state.look; begun = from
                state.look = min(1, max(-1, from + Float(g.translation.width / 150)))
            }.onEnded { _ in begun = nil })
            .accessibilityElement()
            .accessibilityLabel("A Kantin, \(LivingState.phase(state.hour)), \(state.weather.name.lowercased())")
            .accessibilityActions {
                ForEach([WhoID.beni, .deru, .ambrus, .vilma]) { w in Button("\(Who.of(w).name) lapja") { nav.go(.profile(w)) } }
            }
    }
}

/// Only for the trial: sets the hour and a made-up weather, so every state can be seen at once.
struct LivingPanel: View {
    @Bindable var state: LivingState
    @Environment(\.accessibilityReduceMotion) private var still
    private var label: String {
        let m = Int((state.hour * 60).rounded()) % 1440
        return String(format: "%d:%02d", m / 60, m % 60)
    }
    var body: some View {
        TimelineView(.periodic(from: .now, by: state.lapse ? 0.25 : 20)) { _ in
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Cap("Próbapanel · kitalált időjárás")
                        Text("\(label) · \(LivingState.phase(state.hour))").ty(21, .light, cap: 1.3).foregroundStyle(.white).monospacedDigit()
                    }
                    Spacer()
                    Button { state.panel = false } label: { Icon(.close, 18).frame(width: 46, height: 46) }
                        .buttonStyle(.plain).accessibilityLabel("Próbapanel bezárása")
                }
                Slider(value: Binding(get: { state.hour }, set: { state.lapse = false; state.offset = 0; state.chosen = $0 }), in: 0...23.98)
                    .accessibilityLabel("Óra").accessibilityValue(label)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        Chip(text: "Mostani idő", on: state.chosen == nil && !state.lapse) { state.lapse = false; state.offset = 0; state.chosen = nil }
                        if !still {
                            Chip(text: "Egy nap fél perc alatt", on: state.lapse) {
                                if state.lapse { state.chosen = state.hour; state.offset = 0 }
                                state.lapse.toggle()
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden).scrollClipDisabled()
                ScrollView(.horizontal) {
                    HStack(spacing: 8) { ForEach(Weather.allCases) { w in Chip(text: w.name, on: state.weather == w) { state.weather = w } } }
                }
                .scrollIndicators(.hidden).scrollClipDisabled()
                Text(still ? "Csökkentett mozgás: állókép." : state.measured.isEmpty ? "Mérés…" : state.measured + " (szimulátor)")
                    .ty(12.5, cap: 1.3).foregroundStyle(C.faint).monospacedDigit()
            }
            .padding(20).glass(32, dark: 0.6).clipShape(.rect(cornerRadius: 32, style: .continuous))
        }
        .padding(.horizontal, 12)
    }
}
