import SwiftUI
import CoreMotion
import Observation

/// The orb shader needs exactly four colours (three crash it): pad with the last colour (white when empty), drop extras.
public func orbPalette(_ c: [Color]) -> [Color] {
    let base = c.isEmpty ? [Color.white] : c
    return Array((base + Array(repeating: base.last!, count: 4)).prefix(4))
}

/// Physics and sensors behind a living orb: tilt spring (device gravity or drag), speech surge, tap ripple.
@MainActor @Observable public final class OrbMotion {
    public var tilt: Double = 0
    public var speak: Double = 0
    public var talking = false
    public var rippleX: Double = 0
    public var rippleDate = Date.distantPast
    public var dragTarget: Double?

    @ObservationIgnored private var vel: Double = 0
    @ObservationIgnored private var gravityTarget: Double = 0
    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var timer: Timer?

    public init() {}

    public func start() {
        guard timer == nil else { return }
        if manager.isDeviceMotionAvailable {
            manager.deviceMotionUpdateInterval = 1.0 / 60
            manager.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
                guard let g = m?.gravity else { return }
                MainActor.assumeIsolated { self?.gravityTarget = max(-0.55, min(0.55, g.x * 0.8)) }
            }
        }
        let t = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.step() } }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    public func stop() { timer?.invalidate(); timer = nil; manager.stopDeviceMotionUpdates() }
    public func tap(atX x: Double) { rippleX = x; rippleDate = Date() }

    private func step() {
        let target = dragTarget ?? gravityTarget
        let acc = 34 * (target - tilt) - 2.6 * vel
        vel += acc / 60
        tilt += vel / 60
        speak += ((talking ? 0.7 : 0) - speak) * 0.07
    }
}

extension View {
    /// The shared call into `Orb.metal`.
    func orbEffect(size: CGFloat, time: Double, palette: [Color], fill: Double, tilt: Double, rippleX: Double, rippleAge: Double, speak: Double) -> some View {
        let c = orbPalette(palette)
        return colorEffect(ShaderLibrary.bundle(.module).orb(
            .float2(size, size), .float(Float(time)),
            .color(c[0]), .color(c[1]), .color(c[2]), .color(c[3]),
            .float(Float(fill)), .float(Float(tilt)), .float(Float(rippleX)), .float(Float(rippleAge)), .float(Float(speak))))
    }
}

/// The living glass orb: marbled liquid filled to `level`, idle waves, slosh on tilt, ripple on tap, surge on speech.
/// `animated == false` (or reduced motion) renders the end state, still.
///
/// A new `level` fills in from empty again (a metric switch); `refills: false` keeps the liquid where it is and lets it
/// follow the new level smoothly (the check-in orb answering a swipe step by step).
public struct LivingOrb: View {
    let palette: [Color], size: CGFloat, level: Double, glow: Bool, motion: OrbMotion, animated: Bool, refills: Bool
    @State private var start = Date()
    @State private var taps = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(palette: [Color], size: CGFloat, level: Double, glow: Bool, motion: OrbMotion, animated: Bool = true, refills: Bool = true) {
        self.palette = palette; self.size = size; self.level = level; self.glow = glow; self.motion = motion; self.animated = animated
        self.refills = refills
    }

    public var body: some View {
        let live = animated && !reduceMotion
        TimelineView(.animation(paused: !live)) { tl in
            let e = live ? tl.date.timeIntervalSince(start) : 7.3
            let p = live ? min(1.0, e / 1.8) : 1
            let c = orbPalette(palette)
            Rectangle()
                .frame(width: size, height: size)
                .orbEffect(size: size, time: e, palette: c, fill: level * (1 - pow(1 - p, 3)),
                           tilt: live ? motion.tilt : 0, rippleX: motion.rippleX,
                           rippleAge: live ? tl.date.timeIntervalSince(motion.rippleDate) : 9, speak: live ? motion.speak : 0)
                .scaleEffect(live ? 1 + 0.012 * sin(e * 1.9) + 0.02 * motion.speak : 1)
                .background {
                    if glow {
                        Circle()
                            .fill(RadialGradient(colors: [c[2].opacity(0.55), c[0].opacity(0.25), .clear], center: .center,
                                                 startRadius: size * 0.2, endRadius: size * 0.75))
                            .frame(width: size * 1.5, height: size * 1.5)
                            .blur(radius: size * 0.12)
                            .opacity(0.7 + (live ? 0.2 * sin(e * 1.1) + 0.25 * motion.speak : 0))
                    }
                }
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 6)
            .onChanged { v in motion.dragTarget = max(-0.55, min(0.55, v.translation.width / size * 1.1)) }
            .onEnded { _ in motion.dragTarget = nil })
        .simultaneousGesture(SpatialTapGesture().onEnded { v in
            motion.tap(atX: Double(v.location.x / size) * 2 - 1)
            taps += 1
        })
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: taps)
        .onChange(of: level) { if refills { start = Date() } }
        .onAppear { if live { motion.start() } }
        .accessibilityHidden(true)
    }
}

/// The same orb frozen in one frame: inactive metrics, summaries, tiles.
public struct StillOrb: View {
    let palette: [Color], size: CGFloat, level: Double
    public init(palette: [Color], size: CGFloat, level: Double) { self.palette = palette; self.size = size; self.level = level }
    public var body: some View {
        Rectangle()
            .frame(width: size, height: size)
            .orbEffect(size: size, time: 7.3, palette: palette, fill: level, tilt: 0, rippleX: 0, rippleAge: 9, speak: 0)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

