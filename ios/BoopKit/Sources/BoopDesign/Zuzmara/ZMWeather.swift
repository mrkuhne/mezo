import SwiftUI

// Atlas · Zúzmara, round 2 §1 (mezo-r36n9.439): the inner weather. The winter windows get a weather layer driven by
// the user's own check-in answers — energy is the sun, mood the clouds and snow, stress the wind, clarity the fog,
// the body frost or heavy flakes, rest the night → sunrise, motivation the lit trail, connection the cabin's
// windows, the day's balance the alpenglow. Restraint over spectacle: the scenes stay the same calm scenes.

// MARK: - the value

/// What the weather of a window is. Every field runs 0…1. The four core fields always apply; the five optional ones
/// only when the day has that answer (nil = the scene's own state). `calm` is a day without a check-in.
public struct ZMWeather: Equatable, Sendable {
    /// Energy: the sun's height and light (0 = behind the ridge, dim · 1 = high and bright, with a halo).
    public var sun: Double
    /// Mood, inverted: cloud cover and snowfall (0 = clear blue · 1 = overcast and snowing).
    public var clouds: Double
    /// Stress: wind (0 = still air, the chimney smoke straight up · 1 = blowing snow, the pines leaning).
    public var wind: Double
    /// Mental clarity, inverted: fog (0 = sharp · 1 = thick fog).
    public var fog: Double
    /// Rested: night with moon and stars (0) → sunrise → the scene's own hour (1).
    public var dawn: Double?
    /// Motivation: how far up toward the summit the lit trail climbs.
    public var trail: Double?
    /// Connection: the cabin's windows light up.
    public var lights: Double?
    /// The day's balance: alpenglow on the peaks.
    public var glow: Double?
    /// The body: heavy, slow flakes (0, tired) … frost sparkle in crisp air (1, fresh).
    public var sparkle: Double?

    public init(sun: Double = 0.6, clouds: Double = 0.2, wind: Double = 0.08, fog: Double = 0.1, dawn: Double? = nil,
                trail: Double? = nil, lights: Double? = nil, glow: Double? = nil, sparkle: Double? = nil) {
        self.sun = sun; self.clouds = clouds; self.wind = wind; self.fog = fog
        self.dawn = dawn; self.trail = trail; self.lights = lights; self.glow = glow; self.sparkle = sparkle
    }

    /// Whether the upper sky reads dark (white words) or light (slate words) under this weather.
    public func skyIsDark(night: Bool) -> Bool { night || zmRamp(dawn ?? 1, 0.45, 0.1) > 0.35 }

    /// No check-in that day: a mild sun, a wisp or two, still air, a breath of haze.
    public static let calm = ZMWeather()

    /// Reads `"sun=0.2,clouds=0.9,wind=0.8,fog=0.3,dawn=0.5,trail=1,lights=1,glow=0.8,sparkle=0"` on top of `calm`
    /// (the `-zmWeather` review override). Values are clamped to 0…1; unknown keys are skipped; nil when nothing parsed.
    public init?(parsing spec: String) {
        var w = ZMWeather.calm
        var any = false
        for pair in spec.split(whereSeparator: { $0 == "," || $0 == ";" || $0 == " " }) {
            let kv = pair.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard kv.count == 2, let raw = Double(kv[1]) else { continue }
            let x = min(1, max(0, raw))
            switch kv[0].lowercased() {
            case "sun": w.sun = x
            case "clouds": w.clouds = x
            case "wind": w.wind = x
            case "fog": w.fog = x
            case "dawn": w.dawn = x
            case "trail": w.trail = x
            case "lights": w.lights = x
            case "glow": w.glow = x
            case "sparkle": w.sparkle = x
            default: continue
            }
            any = true
        }
        guard any else { return nil }
        self = w
    }
}

// MARK: - environment

private struct ZMWeatherKey: EnvironmentKey { static let defaultValue: ZMWeather? = nil }
private struct ZMWeatherLiveKey: EnvironmentKey { static let defaultValue = true }

public extension EnvironmentValues {
    /// The weather every `ZMWindow` below shows (nil = calm). The Zúzmara shell sets it from the selected day.
    var zmWeather: ZMWeather? {
        get { self[ZMWeatherKey.self] }
        set { self[ZMWeatherKey.self] = newValue }
    }
    /// False where the windows are not seen (a hidden tab): their weather holds still instead of animating.
    var zmWeatherLive: Bool {
        get { self[ZMWeatherLiveKey.self] }
        set { self[ZMWeatherLiveKey.self] = newValue }
    }
}

public extension ZMMotion {
    /// A weather change (another day, a dial turned): a soft ≈0.6 s spring.
    static let weather = Animation.spring(response: 0.6, dampingFraction: 0.92)
}

// MARK: - the animatable vector

/// The weather as one animatable vector: optional fields resolved to their neutral values (dawn → 1, trail/lights/glow
/// → 0, sparkle → 0.5) so a value fading in or out springs like every other.
struct ZMWeatherVector: VectorArithmetic, Sendable {
    var sun = 0.0, clouds = 0.0, wind = 0.0, fog = 0.0
    var dawn = 0.0, trail = 0.0, trailShown = 0.0, lights = 0.0, glow = 0.0, sparkle = 0.0
    /// How much of the land is drawn (onboarding, `ZMDrawnScene(stage:)`): 1 far ridge only · 2 + near ridge, pines, cabin · 9 all.
    var reveal = 9.0

    init() {}

    init(_ w: ZMWeather, reveal: Double = 9) {
        self.reveal = reveal
        func c(_ x: Double) -> Double { min(1, max(0, x)) }
        sun = c(w.sun); clouds = c(w.clouds); wind = c(w.wind); fog = c(w.fog)
        dawn = c(w.dawn ?? 1); trail = c(w.trail ?? 0); trailShown = w.trail == nil ? 0 : 1
        lights = c(w.lights ?? 0); glow = c(w.glow ?? 0); sparkle = c(w.sparkle ?? 0.5)
    }

    private var all: [Double] { [sun, clouds, wind, fog, dawn, trail, trailShown, lights, glow, sparkle, reveal] }
    private init(_ a: [Double]) {
        sun = a[0]; clouds = a[1]; wind = a[2]; fog = a[3]; dawn = a[4]
        trail = a[5]; trailShown = a[6]; lights = a[7]; glow = a[8]; sparkle = a[9]; reveal = a[10]
    }

    static var zero: ZMWeatherVector { ZMWeatherVector() }
    static func + (l: ZMWeatherVector, r: ZMWeatherVector) -> ZMWeatherVector {
        ZMWeatherVector(zip(l.all, r.all).map { $0 + $1 })
    }
    static func - (l: ZMWeatherVector, r: ZMWeatherVector) -> ZMWeatherVector {
        ZMWeatherVector(zip(l.all, r.all).map { $0 - $1 })
    }
    mutating func scale(by rhs: Double) { self = ZMWeatherVector(all.map { $0 * rhs }) }
    var magnitudeSquared: Double { all.reduce(0) { $0 + $1 * $1 } }
}

// MARK: - helpers

/// A smooth 0…1 ramp of `x` between `a` and `b` (either order).
func zmRamp(_ x: Double, _ a: Double, _ b: Double) -> Double {
    let t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
}

/// A stable pseudo-random 0…1 per (index, seed): the scenes are drawn, never random between frames.
func zmNoise(_ i: Int, _ seed: Int) -> CGFloat {
    let v = sin(Double(i) * 12.9898 + Double(seed) * 78.233) * 43_758.5453
    return CGFloat(v - v.rounded(.down))
}

private func frac(_ x: Double) -> Double { x - x.rounded(.down) }

private func soft(_ ctx: inout GraphicsContext, _ c: CGPoint, rx: CGFloat, ry: CGFloat, _ color: Color, _ alpha: Double) {
    guard alpha > 0.004, rx > 0.5, ry > 0.5 else { return }
    var e = ctx
    e.translateBy(x: c.x, y: c.y)
    e.scaleBy(x: rx / ry, y: 1)
    e.fill(Path(ellipseIn: CGRect(x: -ry, y: -ry, width: ry * 2, height: ry * 2)),
           with: .radialGradient(Gradient(colors: [color.opacity(alpha), color.opacity(alpha * 0.45), color.opacity(0)]),
                                 center: .zero, startRadius: 0, endRadius: ry))
}

// MARK: - the motion clock

/// The running phases of the moving layers. Speeds follow the weather, so the phases are integrated frame by frame
/// (a wind change speeds the snow up smoothly instead of teleporting it). Plain storage, never observed.
final class ZMWeatherClock: @unchecked Sendable {
    /// The frame drawn under Reduce Motion (and before the first tick): a fixed, readable moment.
    static let stillTime = 41.0
    private var last: Date?
    private(set) var time = stillTime
    private(set) var cloud = 0.0, fall = 0.0, drift = 0.0, streak = 0.0

    /// Advances to `date` (each frame; idempotent for the same date) and returns the running time in seconds.
    func advance(to date: Date, _ look: ZMSceneLook) -> Double {
        defer { last = date }
        guard let last else { return time }
        let dt = min(1.0 / 15, max(0, date.timeIntervalSince(last)))
        guard dt > 0 else { return time }
        let v = look.v
        time += dt
        cloud += dt * (0.005 + 0.055 * v.wind)
        fall += dt * 0.22 * (1 - 0.5 * look.heavy) * (1 + 0.9 * look.gust)
        drift += dt * (0.015 + 0.42 * v.wind)
        streak += dt * (0.55 + 1.1 * look.gust)
        return time
    }
}

// MARK: - what a window derives from the weather

/// Everything one frame of a window derives from the weather and the colour scheme. `scene == nil` is a bundled
/// photo: only the atmosphere is laid over it.
struct ZMSceneLook {
    let scene: ZMScene?
    let night: Bool
    let v: ZMWeatherVector

    /// Light mode only: how far a poorly rested morning is still night (rested 1–2 full night, gone by 5).
    var nightAmt: Double { night ? 0 : zmRamp(v.dawn, 0.45, 0.1) }
    /// The warm band at the horizon between night and day (strongest at rested 4–6, gone by 8).
    var sunrise: Double { zmRamp(v.dawn, 0.15, 0.4) * (1 - zmRamp(v.dawn, 0.5, 0.75)) }
    var overcast: Double { zmRamp(v.clouds, 0.35, 1.0) }
    /// Tired: heavy, slow flakes.
    var heavy: Double { zmRamp(v.sparkle, 0.5, 0.05) }
    /// Fresh: frost glints in crisp air (cloud dulls them).
    var crisp: Double { zmRamp(v.sparkle, 0.5, 0.95) * (1 - 0.7 * overcast) }
    var snowfall: Double { max(zmRamp(v.clouds, 0.55, 1.0), heavy * 0.6) }
    var gust: Double { zmRamp(v.wind, 0.45, 1.0) }
    /// Moon instead of sun: dark mode, Napló's dusk, or a night not yet over.
    var moonAmt: Double { (night || scene == .naplo) ? 1 : nightAmt }
    var starAmt: Double {
        max(night ? 0.8 : 0, scene == .naplo ? 0.5 : 0, zmRamp(v.dawn, 0.5, 0.1)) * (1 - 0.9 * overcast) * (1 - 0.6 * v.fog)
    }

    // MARK: colours (white and deep slate; colour only in the sky)

    static func baseSky(_ scene: ZMScene, night: Bool) -> [Color] {
        switch (scene, night) {
        case (.ma, false): [ZM.hex(0x9DBED9), ZM.hex(0xF6D8B9), ZM.hex(0xFFE7CD)]
        case (.ma, true): [ZM.hex(0x0B1728), ZM.hex(0x1F3856), ZM.hex(0x627E9D)]
        case (.etel, false): [ZM.hex(0xA8C4CF), ZM.hex(0xEDE8D2), ZM.hex(0xFCE6C2)]   // warm: a sunny winter noon
        case (.etel, true): [ZM.hex(0x13232C), ZM.hex(0x2A3B42), ZM.hex(0x5B5A52)]
        case (.naplo, false): [ZM.hex(0x415C83), ZM.hex(0xA5B7D1), ZM.hex(0xF5CAB3)]
        case (.naplo, true): [ZM.hex(0x0B1222), ZM.hex(0x1D2843), ZM.hex(0x3A3F5E)]
        case (.edzes, false): [ZM.hex(0x8FB4D4), ZM.hex(0xD5E4F0), ZM.hex(0xFFF1E0)]
        case (.edzes, true): [ZM.hex(0x0F1C2E), ZM.hex(0x233A57), ZM.hex(0x41566F)]
        case (.test, false): [ZM.hex(0x9CBBD2), ZM.hex(0xD6E6F0), ZM.hex(0xFDF0E4)]
        case (.test, true): [ZM.hex(0x0E1B26), ZM.hex(0x203645), ZM.hex(0x3D5361)]
        }
    }

    private static let greySky = [ZM.hex(0xA9B5C0), ZM.hex(0xC6CFD7), ZM.hex(0xDCE1E5)]
    private static let greyNight = [ZM.hex(0x19222C), ZM.hex(0x28323D), ZM.hex(0x39434E)]

    var sky: [Color] {
        guard let scene else { return [] }
        let day = Self.baseSky(scene, night: night)
        let dark = Self.baseSky(scene, night: true)
        let grey = night ? Self.greyNight : Self.greySky
        return (0..<3).map { i in
            day[i].mix(with: dark[i], by: nightAmt * 0.94).mix(with: grey[i], by: overcast * 0.82)
        }
    }

    private func land(_ day: Color, _ dark: Color, grey: Double) -> Color {
        let c = night ? dark : day.mix(with: dark, by: nightAmt * 0.9)
        return c.mix(with: night ? ZM.hex(0x2A3440) : ZM.hex(0x95A3B0), by: overcast * grey)
    }
    var far: Color { land(ZM.hex(0xC9D7E3), ZM.hex(0x56708A), grey: 0.22) }
    var mid: Color { land(ZM.hex(0x93AAC0), ZM.hex(0x2F4760), grey: 0.14) }
    var near: Color { land(ZM.hex(0x3A5368), ZM.hex(0x182A3B), grey: 0.06) }
    var rockLight: Color { land(ZM.hex(0xB0C9DF), ZM.hex(0x5F7D9E), grey: 0.30) }
    var rockMid: Color { land(ZM.hex(0x557996), ZM.hex(0x264460), grey: 0.22) }
    var pineFar: Color { land(ZM.hex(0x395C78), ZM.hex(0x162C40), grey: 0.14) }
    var pineNear: Color { land(ZM.hex(0x193A54), ZM.hex(0x0C2032), grey: 0.06) }
    /// Snow on the peaks: warmed by Ma's dawn and Napló's dusk.
    var peakSnow: Color {
        if night { return ZM.hex(0x9CB6CF) }
        let warm = scene == .ma || scene == .naplo ? ZM.hex(0xFFEDE0) : ZM.hex(0xF9FCFF)
        return warm.mix(with: ZM.hex(0xE6ECF1), by: overcast).mix(with: ZM.hex(0x9CB6CF), by: nightAmt * 0.8)
    }
    var snow: Color { night ? ZM.hex(0xB9C9D8) : Color.white.mix(with: ZM.hex(0xB9C9D8), by: nightAmt * 0.6) }
    var ground: Color { land(ZM.hex(0xD6E3EE), ZM.hex(0x22364A), grey: 0.10) }
    var fogTone: Color { night ? ZM.hex(0x8397AA) : ZM.hex(0xEFF3F6) }
    /// Alpenglow: a muted rose-gold, only ever at low opacity.
    var rose: Color { night ? ZM.hex(0xC79A8F) : ZM.hex(0xE6B49E) }
    var lamp: Color { ZM.hex(0xF3D49C) }
    var lampCore: Color { ZM.hex(0xFFF5E2) }

    /// A size-aware scale so the thumbnails and the big windows read alike.
    func unit(_ size: CGSize) -> CGFloat { min(1.3, max(0.6, size.height / 220)) }

    // MARK: - sky (static)

    func drawSky(_ ctx: inout GraphicsContext, _ size: CGSize, withLight: Bool = true) {
        guard let scene else { return }
        let w = size.width, h = size.height
        let rect = Path(CGRect(origin: .zero, size: size))
        let s = sky   // the land covers the lower half: the sky's warm end has to stand above the ridges
        ctx.fill(rect, with: .linearGradient(Gradient(stops: [.init(color: s[0], location: 0), .init(color: s[1], location: 0.36),
                                                              .init(color: s[2], location: 0.68)]),
                                             startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        if !night {   // low energy: a duller, flatter day
            ctx.fill(rect, with: .color(ZM.hex(0x5E7286).opacity(0.16 * (1 - v.sun) * (1 - nightAmt))))
        }
        if sunrise > 0.01 {   // the sunrise: a rose-gold light rising behind the ridges
            var glow = ctx
            glow.blendMode = .screen
            let warm = night ? ZM.hex(0x9A7484) : ZM.hex(0xF4C9AE)
            glow.fill(rect, with: .linearGradient(
                Gradient(stops: [.init(color: warm.opacity(0), location: 0.15),
                                 .init(color: warm.opacity((night ? 0.4 : 0.75) * sunrise), location: 0.58),
                                 .init(color: warm.opacity((night ? 0.25 : 0.5) * sunrise), location: 1)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        }
        let deck = zmRamp(v.clouds, 0.65, 1.0)
        if deck > 0.01 {   // a heavy snow-cloud deck pressing down from the top
            let grey = night ? ZM.hex(0x0E151D) : ZM.hex(0x8995A1)
            ctx.fill(rect, with: .linearGradient(
                Gradient(stops: [.init(color: grey.opacity(0.55 * deck), location: 0),
                                 .init(color: grey.opacity(0), location: 0.5)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        }
        if v.fog > 0.02 {   // a foggy day: the sky itself goes milky toward the horizon
            ctx.fill(rect, with: .linearGradient(
                Gradient(stops: [.init(color: fogTone.opacity(0.12 * v.fog), location: 0),
                                 .init(color: fogTone.opacity((night ? 0.3 : 0.5) * v.fog), location: 0.65)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        }
        if starAmt > 0.02 {
            for i in 0..<40 {
                let x = w * zmNoise(i, 41), y = h * 0.52 * zmNoise(i, 42)
                let r: CGFloat = 0.5 + 1.0 * zmNoise(i, 43)
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                         with: .color(.white.opacity((0.4 + 0.5 * zmNoise(i, 44)) * starAmt)))
            }
        }
        if withLight { light(&ctx, scene, w, h) }
    }

    /// The sun (or the moon): its height and light follow energy; cloud veils it.
    private func light(_ ctx: inout GraphicsContext, _ scene: ZMScene, _ w: CGFloat, _ h: CGFloat) {
        // Napló: the moon keeps to the upper right, clear of the hero's arc of check-ins
        let c = scene == .naplo ? CGPoint(x: w * 0.88, y: h * min(0.40, 0.62 - 0.40 * v.sun))
            : CGPoint(x: w * (scene == .edzes ? 0.24 : scene == .test ? 0.88 : 0.72), y: h * (0.66 - 0.48 * v.sun))
        let base = min(h, w * 0.62)
        let seen = (1 - 0.82 * overcast) * (1 - 0.5 * v.fog)
        let sunW = max(0, 1 - 2 * moonAmt) * seen   // one sets before the other rises: never both
        if sunW > 0.01 {
            let r = base * 0.095
            let halo = r * (3.0 + 2.8 * v.sun)
            let warm = ZM.hex(0xFFFAE8)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - halo, y: c.y - halo, width: halo * 2, height: halo * 2)),
                     with: .radialGradient(Gradient(colors: [warm.opacity((0.25 + 0.45 * v.sun) * sunW), warm.opacity(0)]),
                                           center: c, startRadius: r * 0.5, endRadius: halo))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                     with: .color(warm.opacity((0.55 + 0.45 * v.sun) * sunW)))
        }
        let moonW = max(0, 2 * moonAmt - 1) * seen
        if moonW > 0.01 {
            let r = base * 0.062
            let halo = r * (2.6 + 1.6 * v.sun)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - halo, y: c.y - halo, width: halo * 2, height: halo * 2)),
                     with: .radialGradient(Gradient(colors: [Color.white.opacity((0.12 + 0.2 * v.sun) * moonW), .white.opacity(0)]),
                                           center: c, startRadius: r * 0.6, endRadius: halo))
            let disc = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            let bite = Path(ellipseIn: CGRect(x: c.x - r * 0.45, y: c.y - r * 1.12, width: r * 2, height: r * 2))
            ctx.fill(disc.subtracting(bite), with: .color(.white.opacity(0.92 * moonW)))
        }
    }

    // MARK: - clouds (moving, behind the land)

    func drawClouds(_ ctx: inout GraphicsContext, _ size: CGSize, clock: ZMWeatherClock) {
        let w = size.width, h = size.height
        // white wisps on a fair day; under an overcast sky the clouds turn to low grey scud
        let tone = night ? ZM.hex(0x9DB0C2).mix(with: ZM.hex(0x5E6E7E), by: overcast * 0.5)
            : Color.white.mix(with: ZM.hex(0x9AA7B4), by: overcast * 0.75).mix(with: ZM.hex(0x6F8093), by: nightAmt * 0.6)
        let strength = (night ? 0.20 + 0.26 * v.clouds : 0.32 + 0.30 * v.clouds) * (1 - 0.25 * overcast) * (1 - 0.4 * nightAmt)
        for k in 0..<7 {
            let p = min(1, max(0, v.clouds * 7.5 - Double(k)))
            guard p > 0.01 else { continue }
            let cw = w * (0.24 + 0.2 * zmNoise(k, 52)) * (1 + 0.45 * v.clouds)
            let ch = h * (0.09 + 0.05 * zmNoise(k, 55)) * (1 + 0.35 * v.clouds)
            let span = w + cw * 2
            let x = CGFloat(frac(Double(zmNoise(k, 54)) + clock.cloud * Double(0.7 + 0.6 * zmNoise(k, 53)))) * span - cw
            let y = h * (0.04 + 0.34 * zmNoise(k, 51))
            let a = strength * p
            soft(&ctx, CGPoint(x: x, y: y), rx: cw * 0.42, ry: ch * 0.62, tone, a)
            soft(&ctx, CGPoint(x: x - cw * 0.26, y: y + ch * 0.14), rx: cw * 0.28, ry: ch * 0.48, tone, a * 0.9)
            soft(&ctx, CGPoint(x: x + cw * 0.24, y: y + ch * 0.10), rx: cw * 0.30, ry: ch * 0.50, tone, a * 0.9)
            soft(&ctx, CGPoint(x: x + cw * 0.02, y: y - ch * 0.22), rx: cw * 0.20, ry: ch * 0.46, tone, a * 0.8)
        }
    }

    // MARK: - atmosphere (moving, over the land)

    func drawAtmosphere(_ ctx: inout GraphicsContext, _ size: CGSize, t: Double, clock: ZMWeatherClock) {
        let w = size.width, h = size.height
        let u = unit(size)
        fogBands(&ctx, w, h, t: t)
        if let scene {
            let geo = ZMSceneGeometry(scene: scene, size: size)
            if v.reveal > 1.5 { smoke(&ctx, from: geo.chimneyTop, scale: geo.cabinScale, h: h, t: t) }   // no cabin yet, no smoke
            if gust > 0.02 {   // spindrift: snow torn off the summit
                let s = geo.summit
                let len = w * 0.2 * gust
                let flick = 0.85 + 0.15 * sin(t * 2.3)
                soft(&ctx, CGPoint(x: s.x + len * 0.45, y: s.y + h * 0.012), rx: len * 0.62, ry: h * 0.04,
                     .white, (night ? 0.32 : 0.55) * gust * flick)
            }
        }
        snow(&ctx, w, h, u: u, t: t, clock: clock)
        streaks(&ctx, w, h, clock: clock)
        glints(&ctx, w, h, u: u, t: t)
    }

    private func fogBands(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, t: Double) {
        let a = v.fog * (night ? 0.36 : 0.72)
        guard a > 0.01 else { return }
        for b in 0..<4 {
            let y = h * (0.40 + 0.14 * CGFloat(b))
            let rx = w * (0.55 + 0.15 * zmNoise(b, 91))
            let ry = h * (0.07 + 0.03 * CGFloat(b)) * (0.6 + 0.8 * v.fog)
            let x = w * (0.5 + 0.2 * sin(t * 0.045 * Double(1 + zmNoise(b, 92)) + Double(b) * 1.7))
            soft(&ctx, CGPoint(x: x, y: y), rx: rx, ry: ry, fogTone, a * (0.8 + 0.2 * Double(zmNoise(b, 93))))
        }
    }

    /// Chimney smoke: straight up in still air, bent flat and torn short in a gale.
    private func smoke(_ ctx: inout GraphicsContext, from c: CGPoint, scale s: CGFloat, h: CGFloat, t: Double) {
        let tone = night ? ZM.hex(0xA3B3C2) : ZM.hex(0xEEF2F5)
        let rise = h * 0.27
        let bend = pow(v.wind, 1.1)
        let n = 9
        for i in 0..<n {
            let p = frac(t * 0.075 + Double(i) / Double(n))
            let cp = CGFloat(p)
            let dx = CGFloat(bend) * pow(cp, 0.75) * rise * 1.9
                + CGFloat(1 - v.wind) * CGFloat(sin(t * 0.5 + p * 7)) * s * 0.14 * cp
            let dy = -cp * rise * CGFloat(1 - 0.62 * bend)
            let r = s * (0.10 + 0.42 * cp) * CGFloat(1 + 0.3 * bend)
            let a = 0.42 * pow(1 - p, 1.4) * min(1, p / 0.08) * (1 - 0.35 * bend) * (night ? 0.7 : 1)
            soft(&ctx, CGPoint(x: c.x + dx, y: c.y + dy), rx: r, ry: r, tone, a)
        }
    }

    /// Snowfall: amount from the clouds (and a tired body), size and pace from the body, slant from the wind.
    private func snow(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, u: CGFloat, t: Double, clock: ZMWeatherClock) {
        let amount = snowfall
        guard amount > 0.01 else { return }
        let count = 48
        let tone = night ? ZM.hex(0xE3ECF4) : Color.white
        let edge = ZM.hex(0x2B4760)
        let slant = 0.25 + 1.9 * v.wind   // horizontal per vertical travel
        for i in 0..<count {
            let p = min(1, max(0, amount * Double(count) - Double(i)))
            guard p > 0.01 else { continue }
            let y = CGFloat(frac(Double(zmNoise(i, 63)) + clock.fall * Double(0.7 + 0.6 * zmNoise(i, 62)))) * h * 1.1 - h * 0.05
            let x = CGFloat(frac(Double(zmNoise(i, 64)) + clock.drift * Double(0.7 + 0.6 * zmNoise(i, 66)))) * w * 1.2 - w * 0.1
                + CGFloat(sin(t * Double(0.7 + 0.6 * zmNoise(i, 67)) + Double(i))) * 2.5 * CGFloat(1 - v.wind)
            let r = (0.8 + 1.1 * zmNoise(i, 61)) * CGFloat(1 + 1.3 * heavy) * u
            let a = p * Double(0.7 + 0.3 * zmNoise(i, 65)) * (night ? 0.85 : 1)
            if gust > 0.3, i % 3 != 0 {   // in a gale most flakes blur into fine streaks along their path
                let len = r * 1.6 + CGFloat(gust) * 5 * u
                let dir = CGPoint(x: CGFloat(slant), y: 1)
                let norm = sqrt(dir.x * dir.x + dir.y * dir.y)
                var l = Path()
                l.move(to: CGPoint(x: x, y: y))
                l.addLine(to: CGPoint(x: x - dir.x / norm * len, y: y - dir.y / norm * len))
                ctx.stroke(l, with: .linearGradient(Gradient(colors: [tone.opacity(0), tone.opacity(a)]),
                                                    startPoint: l.currentPoint ?? CGPoint(x: x, y: y), endPoint: CGPoint(x: x, y: y)),
                           style: StrokeStyle(lineWidth: max(1, r * 0.95), lineCap: .round))
            } else {
                if !night {   // a breath of slate around each flake, so white snow shows on a pale sky
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r * 1.5, y: y - r * 1.5, width: r * 3, height: r * 3)),
                             with: .color(edge.opacity(0.10 * a)))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(tone.opacity(a)))
            }
        }
    }

    /// Blowing snow: thin streaks racing low over the land.
    private func streaks(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, clock: ZMWeatherClock) {
        guard gust > 0.01 else { return }
        for i in 0..<12 {
            let p = min(1, max(0, gust * 12 - Double(i)))
            guard p > 0.01 else { continue }
            let y = h * (0.40 + 0.42 * zmNoise(i, 82))
            let x = CGFloat(frac(Double(zmNoise(i, 81)) + clock.streak * Double(0.7 + 0.6 * zmNoise(i, 83)))) * w * 1.4 - w * 0.2
            let len = w * (0.06 + 0.08 * zmNoise(i, 84))
            let a = (night ? 0.26 : 0.36) * p
            var l = Path()
            l.move(to: CGPoint(x: x - len, y: y + len * 0.05))
            l.addLine(to: CGPoint(x: x, y: y))
            ctx.stroke(l, with: .linearGradient(Gradient(colors: [Color.white.opacity(0), .white.opacity(a)]),
                                                startPoint: CGPoint(x: x - len, y: y), endPoint: CGPoint(x: x, y: y)),
                       style: StrokeStyle(lineWidth: 1, lineCap: .round))
        }
    }

    /// Frost sparkle in crisp air: a few four-pointed glints that wink in and out.
    private func glints(_ ctx: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, u: CGFloat, t: Double) {
        guard crisp > 0.01 else { return }
        for i in 0..<10 {
            let p = min(1, max(0, crisp * 10 - Double(i)))
            guard p > 0.01 else { continue }
            let tw = pow(max(0, sin(t * Double(1.1 + 0.9 * zmNoise(i, 74)) + 6.283 * Double(zmNoise(i, 73)))), 6)
            let a = p * tw
            guard a > 0.02 else { continue }
            let c = CGPoint(x: w * (0.04 + 0.92 * zmNoise(i, 71)), y: h * (0.52 + 0.45 * zmNoise(i, 72)))
            let l = (2.2 + 2.6 * zmNoise(i, 75)) * u
            var cross = Path()
            cross.move(to: CGPoint(x: c.x - l, y: c.y)); cross.addLine(to: CGPoint(x: c.x + l, y: c.y))
            cross.move(to: CGPoint(x: c.x, y: c.y - l)); cross.addLine(to: CGPoint(x: c.x, y: c.y + l))
            ctx.stroke(cross, with: .color(.white.opacity(0.9 * a)), lineWidth: 0.7)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 1, y: c.y - 1, width: 2, height: 2)), with: .color(.white.opacity(a)))
        }
    }

    // MARK: - over a photo

    /// A bundled photo has no drawn sky: the weather tints it (night, overcast, alpenglow) under the moving layers.
    func drawPhotoTint(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let rect = Path(CGRect(origin: .zero, size: size))
        if nightAmt > 0.01 { ctx.fill(rect, with: .color(ZM.hex(0x0E1A2B).opacity(0.55 * nightAmt))) }
        if overcast > 0.01 { ctx.fill(rect, with: .color(ZM.hex(0x9AA6B1).opacity(0.3 * overcast))) }
        if v.glow > 0.01 {
            ctx.fill(rect, with: .linearGradient(Gradient(colors: [rose.opacity(0.3 * v.glow), rose.opacity(0)]),
                                                 startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.6)))
        }
    }
}

// MARK: - the layered, animatable window picture

/// The weather picture of one window: sky, drifting clouds, land, moving atmosphere — four canvases, so the still
/// layers redraw only when the weather changes and the moving ones at most 30 times a second, paused when not seen.
/// Animatable: a new weather springs over (≈0.6 s), and a value driven live (a dial) follows smoothly.
struct ZMWeatherCanvas: View, @preconcurrency Animatable {
    let scene: ZMScene?
    var v: ZMWeatherVector
    var animatableData: ZMWeatherVector {
        get { v }
        set { v = newValue }
    }

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.zmWeatherLive) private var live
    @Environment(\.scenePhase) private var phase
    @State private var visible = true
    @State private var clock = ZMWeatherClock()

    var body: some View {
        let look = ZMSceneLook(scene: scene, night: scheme == .dark, v: v)
        let still = reduce || !live || !visible || phase == .background
        let clock = clock
        ZStack {
            if scene != nil {
                Canvas { ctx, size in look.drawSky(&ctx, size) }
            } else {
                Canvas { ctx, size in look.drawPhotoTint(&ctx, size) }
            }
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { tl in
                Canvas { ctx, size in
                    if !reduce { _ = clock.advance(to: tl.date, look) }
                    look.drawClouds(&ctx, size, clock: clock)
                }
            }
            if scene != nil {
                Canvas { ctx, size in look.drawLand(&ctx, size) }
            }
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { tl in
                Canvas { ctx, size in
                    let t = reduce ? ZMWeatherClock.stillTime : clock.advance(to: tl.date, look)
                    look.drawAtmosphere(&ctx, size, t: t, clock: clock)
                }
            }
        }
        .onScrollVisibilityChange(threshold: 0.01) { visible = $0 }
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .accessibilityHidden(true)
    }
}

/// The weather alone, to lay over a bundled photo (no drawn sky or land).
public struct ZMWeatherOverlay: View {
    let weather: ZMWeather?
    @Environment(\.accessibilityReduceMotion) private var reduce
    public init(weather: ZMWeather?) { self.weather = weather }
    public var body: some View {
        ZMWeatherCanvas(scene: nil, v: ZMWeatherVector(weather ?? .calm))
            .animation(ZMMotion.resolve(ZMMotion.weather, reduce: reduce), value: weather)
            .allowsHitTesting(false)
    }
}
