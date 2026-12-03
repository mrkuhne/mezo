// Draws a living place with Metal, only while it can be seen, and holds the test panel (mezo-r36n9.247.1, kor-4 spike).
import CoreMotion
import MetalKit
import SwiftUI
import UIKit

// MARK: - Drawing

struct Quad { var rect = F4(), uv = F4(), k = F4(), misc = F4(), col = F4(1, 1, 1, 1) }
struct Frame {
    var view = F4(), cam = F4(), sun = F4(), sunCol = F4(), amb = F4(), sky = F4(), top = F4(), mid = F4(), low = F4()
    var air = F4(), more = F4(), disc = F4(), win0 = F4(), win1 = F4(), count = F4(), scape = F4()
}
struct Pair { var a = F4(), b = F4() }

@MainActor final class LivingRenderer: NSObject, MTKViewDelegate {
    let device: MTLDevice, state: LivingState, id: LivingID
    private let queue: MTLCommandQueue, pipe: MTLRenderPipelineState, art: MTLTexture, face: MTLTexture
    private let gate = DispatchSemaphore(value: 2)
    private var rects: [String: F4] = [:], windows: [F4] = []
    private var time: Float = 20, last: CFTimeInterval = 0
    private var air: F4, wind: SIMD2<Float>
    private let motion = CMMotionManager()
    private var tilt = SIMD2<Float>(), tilt0: SIMD2<Float>?
    var running = false { didSet { if running != oldValue { last = 0; running ? startTilt() : motion.stopDeviceMotionUpdates(); NSLog("LIVING %@ running %d", id.rawValue, running ? 1 : 0) } } }
    var still = false, top: Float = 18, scroll: Float = 0
    private var frames = 0, cpu = 0.0, since = CACurrentMediaTime()
    private let gpu = GPUTime()

    init?(state: LivingState, id: LivingID) {
        let name = "living_\(id.rawValue)"
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let url = Bundle.main.url(forResource: "living", withExtension: "metallib"), let lib = try? device.makeLibrary(URL: url),
              let art = Self.texture(name, device, color: true), let face = Self.texture(name + "_n", device, color: false),
              let json = Bundle.main.url(forResource: name, withExtension: "json"), let data = try? Data(contentsOf: json),
              let map = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = lib.makeFunction(name: "living_v"); d.fragmentFunction = lib.makeFunction(name: "living_f")
        let c = d.colorAttachments[0]!
        c.pixelFormat = .bgra8Unorm; c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one
        c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let pipe = try? device.makeRenderPipelineState(descriptor: d) else { return nil }
        (self.device, self.queue, self.pipe, self.art, self.face, self.state, self.id) = (device, queue, pipe, art, face, state, id)
        air = state.weather.air; wind = state.weather.wind
        func four(_ v: [NSNumber]) -> F4 { F4(v[0].floatValue, v[1].floatValue, v[2].floatValue, v[3].floatValue) }
        super.init()
        for (n, r) in map["rects"] as? [String: [NSNumber]] ?? [:] { rects[n] = four(r) }
        windows = (map["windows"] as? [[NSNumber]] ?? []).map(four)
    }

    /// Reads the PNG's own bytes, so no colour management touches the surface map. Colour is premultiplied here.
    private static func texture(_ name: String, _ device: MTLDevice, color: Bool) -> MTLTexture? {
        guard let path = Bundle.main.path(forResource: name, ofType: "png"), let cg = UIImage(contentsOfFile: path)?.cgImage,
              cg.bitsPerPixel == 32, let data = cg.dataProvider?.data as Data? else { return nil }
        let w = cg.width, h = cg.height, row = cg.bytesPerRow
        let bgr = cg.bitmapInfo.contains(.byteOrder32Little), raw = cg.alphaInfo == .last || cg.alphaInfo == .first
        var out = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h { for x in 0..<w {
            let i = y * row + x * 4, o = (y * w + x) * 4, a = Int(data[i + 3])
            for c in 0..<3 {
                let v = Int(data[i + (bgr ? 2 - c : c)])
                out[o + c] = UInt8(color && raw ? v * a / 255 : v)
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
        if lights.isEmpty { lights.append(Pair()) }
        enc.setRenderPipelineState(pipe)
        enc.setVertexBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        enc.setFragmentBytes(&frame, length: MemoryLayout<Frame>.stride, index: 0)
        let buffer = device.makeBuffer(bytes: &quads, length: MemoryLayout<Quad>.stride * quads.count)
        enc.setVertexBuffer(buffer, offset: 0, index: 1); enc.setFragmentBuffer(buffer, offset: 0, index: 1)
        let lb = device.makeBuffer(bytes: &lights, length: MemoryLayout<Pair>.stride * lights.count)
        let bb = device.makeBuffer(bytes: &boxes, length: MemoryLayout<Pair>.stride * max(1, boxes.count))
        enc.setFragmentBuffer(lb, offset: 0, index: 2); enc.setFragmentBuffer(bb, offset: 0, index: 3)
        enc.setFragmentTexture(art, index: 0); enc.setFragmentTexture(face, index: 1)
        enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: quads.count)
        enc.endEncoding()
        cmd.addCompletedHandler { [gate, gpu] c in gpu.add(c.gpuEndTime - c.gpuStartTime); gate.signal() }
        cmd.present(drawable); cmd.commit()
        frames += 1; cpu += CACurrentMediaTime() - begun
        if begun - since >= 2 {
            let g = gpu.take()
            let text = String(format: "%.0f kép/mp · processzor %.1f ms · grafika %.1f ms", Double(frames) / (begun - since), cpu / Double(frames) * 1000, g * 1000)
            NSLog("LIVING stats %@ %@", id.rawValue, text)
            if state.panel { state.measured = text }
            frames = 0; cpu = 0; since = begun
        }
    }

    // MARK: The place

    private func build(_ size: SIMD2<Float>) -> (Frame, [Quad], [Pair], [Pair]) {
        let wall = id.wall, now = Moment(hour: state.hour, air: air, storm: wind.y)
        var s = now.sky
        var cam = SIMD2<Float>(0, 0)
        if !still {
            let reach: Float = id == .volgy ? 0.35 : 1
            cam.x = min(10, max(-10, (2.2 * sin(time * 0.21) + state.look * 9 + tilt.x) * reach))
            cam.y = min(5, max(-9, (tilt.y - scroll * 0.05) * reach))
        }
        let beat = time.truncatingRemainder(dividingBy: 9.3) - 5
        let flash: Float = still || beat < 0 ? 0 : wind.y * exp(-beat * 2.2) * min(1, beat * 9)
        let p = Painter(rects: rects, t: time, still: still, wall: wall, cam: cam, now: now, wind: wind, top: top, size: size, windows: windows)
        id.paint(p)
        state.people = p.people
        if id.open { s.amb *= 0.62; s.sky *= 0.62; s.power *= 0.85 }

        var f = Frame()
        f.view = [size.x, size.y, top, wall]; f.cam = [cam.x, cam.y, time, 0]
        f.sun = [now.dir.x, now.dir.y, s.power, now.moon ? 1 : 0]
        f.sunCol = F4(s.sun, 0); f.amb = F4(s.amb, 0); f.sky = F4(s.sky, 0); f.top = F4(s.top, 0); f.mid = F4(s.mid, 0); f.low = F4(s.low, 0)
        f.air = air; f.more = [wind.x, flash, now.night, now.lamps]; f.disc = now.disc
        if id.open { f.disc.y = 107 + (f.disc.y - 108) * 2.2; f.disc.z *= 0.85 }   // a whole sky: the sun climbs high above the horizon
        f.win0 = windows.count > 0 ? windows[0] : F4(); f.win1 = windows.count > 1 ? windows[1] : F4()
        f.count = [Float(p.lights.count), Float(p.boxes.count), 0, 0]
        f.scape = [id.open ? 1 : 0, wall, id.houses ? 1 : 0, 0]
        return (f, p.quads, p.lights, p.boxes)
    }
}

private final class GPUTime: @unchecked Sendable {
    private let lock = NSLock(); private var sum = 0.0, n = 0
    func add(_ v: Double) { lock.withLock { sum += v; n += 1 } }
    func take() -> Double { lock.withLock { defer { sum = 0; n = 0 }; return n == 0 ? 0 : sum / Double(n) } }
}

private struct LivingCanvas: UIViewRepresentable {
    let state: LivingState, id: LivingID, running: Bool, still: Bool, top: CGFloat, scroll: CGFloat
    let stamp: String                    // anything that should redraw a still picture
    func makeCoordinator() -> LivingRenderer? { LivingRenderer(state: state, id: id) }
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

/// A living place as a page head. It only runs while it can be seen.
struct LivingScene: View {
    let state: LivingState; var id: LivingID = .kantin; let top: CGFloat, scroll: CGFloat, hidden: Bool
    @Environment(Nav.self) private var nav
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var shown = false
    @State private var minute = 0
    var body: some View {
        let free = shown && phase == .active && !nav.covering && nav.cover == nil && !hidden
        LivingCanvas(state: state, id: id, running: free, still: still, top: top, scroll: scroll,
                     stamp: "\(id.rawValue) \(state.hour) \(state.weather) \(minute)")
            .overlay(LinearGradient(stops: [.init(color: C.ground.opacity(0.45), location: 0), .init(color: .clear, location: 0.16),
                                            .init(color: .clear, location: 0.6), .init(color: C.ground.opacity(0.72), location: 0.84)],
                                    startPoint: .top, endPoint: .bottom))
            .id(id)
            .onAppear { shown = true }.onDisappear { shown = false }
            .task(id: still) { while !Task.isCancelled { try? await Task.sleep(for: .seconds(30)); minute += 1 } }
    }
}

/// Tap someone to visit them, drag sideways to look around. Sits in the page's head, over the scene.
struct LivingTouch: View {
    let state: LivingState; var id: LivingID = .kantin; let scale: CGFloat, height: CGFloat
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
            .accessibilityLabel("\(id.name), \(LivingState.phase(state.hour)), \(state.weather.name.lowercased())")
            .accessibilityActions {
                ForEach(Array(Set(id.actors.compactMap(\.who))).sorted { $0.rawValue < $1.rawValue }) { w in Button("\(Who.of(w).name) lapja") { nav.go(.profile(w)) } }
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
