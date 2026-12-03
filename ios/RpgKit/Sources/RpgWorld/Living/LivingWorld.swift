// The living world (mezo-r36n9.247.1): what time it is, what the weather is like, and who walks where.
// Nothing here asks the network or the phone for a place. The weather is always the made-up one from the test panel.
import SwiftUI
import simd

typealias F3 = SIMD3<Float>
typealias F4 = SIMD4<Float>

public enum Weather: String, CaseIterable, Identifiable, Sendable {
    case clear, cloudy, fog, rain, storm, snow, wind
    public var id: String { rawValue }
    var name: String {
        switch self {
        case .clear: "Derült"; case .cloudy: "Felhős"; case .fog: "Köd"; case .rain: "Eső"
        case .storm: "Vihar"; case .snow: "Havazás"; case .wind: "Szél"
        }
    }
    /// cloud, rain, snow, fog
    var air: F4 {
        switch self {
        case .clear: [0.18, 0, 0, 0]; case .cloudy: [0.85, 0, 0, 0.08]; case .fog: [0.7, 0, 0, 0.85]; case .rain: [0.95, 0.75, 0, 0.25]
        case .storm: [1, 1, 0, 0.3]; case .snow: [0.8, 0, 1, 0.3]; case .wind: [0.5, 0, 0, 0]
        }
    }
    /// wind, storm
    var wind: SIMD2<Float> {
        switch self { case .storm: [1, 1]; case .wind: [1, 0]; case .rain: [0.4, 0]; case .snow: [0.25, 0]; case .clear, .cloudy: [0.15, 0]; case .fog: [0, 0] }
    }
}

@MainActor @Observable public final class LivingState {
    /// The scene's own sunrise and sunset: the sky keys below are drawn for these hours. Real sun times are mapped
    /// onto them (`SceneClock`), so a June evening in his city looks like the drawn golden hour.
    nonisolated static let rise: Float = 6.5, set: Float = 18.5
    /// Real sunrise and sunset today, in local hours; nil until he gives a city (then the drawn 6:30 and 18:30 hold).
    public var sun: (rise: Float, set: Float)?
    public var weather: Weather = .clear
    var chosen: Float?                                  // a fixed hour (simulator checks: `-hour 21.5`); nil = the clock
    var look: Float = 0                                 // the finger looking around, -1…1
    @ObservationIgnored var people: [(WhoID?, CGPoint)] = []

    public init() {
        #if DEBUG
        let d = UserDefaults.standard
        if let h = d.string(forKey: "hour").flatMap(Float.init) { chosen = h }
        if let w = d.string(forKey: "weather").flatMap(Weather.init) { weather = w }
        #endif
    }
    var clock: Float {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: .now)
        return Float(c.hour ?? 0) + Float(c.minute ?? 0) / 60 + Float(c.second ?? 0) / 3600
    }
    /// The scene's hour: the clock (or the fixed hour) mapped through today's real sun.
    var hour: Float {
        let real = chosen ?? clock
        guard let sun else { return real }
        return SceneClock.sceneHour(real: real, rise: sun.rise, set: sun.set)
    }
    nonisolated static func phase(_ h: Float) -> String {
        switch h {
        case 5..<7.5: "hajnal"; case 7.5..<16.5: "nappal"; case 16.5..<18.5: "aranyóra"; case 18.5..<20.5: "alkony"; default: "éjszaka"
        }
    }
}

/// Maps a real local hour onto the scene's drawn day: real sunrise → 6:30, real sunset → 18:30, the night stretched
/// or squeezed to fill the rest. Pure, so it is tested without a scene.
public enum SceneClock {
    public static func sceneHour(real: Float, rise: Float, set: Float) -> Float {
        let r0 = LivingState.rise, s0 = LivingState.set
        guard set > rise, set - rise < 24 else { return real }
        func wrap(_ h: Float) -> Float { h - 24 * floor(h / 24) }
        let h = wrap(real)
        if h >= rise && h <= set { return r0 + (h - rise) / (set - rise) * (s0 - r0) }
        let night = 24 - (set - rise), since = wrap(h - set)
        return wrap(s0 + since / night * (24 - (s0 - r0)))
    }
}

// MARK: - Light through the day

struct Sky {
    var top, mid, low, sun, amb, sky: F3, power: Float
    static func hex(_ v: UInt32) -> F3 { F3(Float((v >> 16) & 255), Float((v >> 8) & 255), Float(v & 255)) / 255 }
    static func mix(_ a: Sky, _ b: Sky, _ t: Float) -> Sky {
        func m(_ x: F3, _ y: F3) -> F3 { x + (y - x) * t }
        return Sky(top: m(a.top, b.top), mid: m(a.mid, b.mid), low: m(a.low, b.low), sun: m(a.sun, b.sun), amb: m(a.amb, b.amb),
                   sky: m(a.sky, b.sky), power: a.power + (b.power - a.power) * t)
    }
    private static func key(_ t: UInt32, _ m: UInt32, _ l: UInt32, _ s: UInt32, _ amb: F3, _ sky: F3, _ p: Float) -> Sky {
        Sky(top: hex(t), mid: hex(m), low: hex(l), sun: hex(s), amb: amb, sky: sky, power: p)
    }
    static let night = key(0x0A0E2A, 0x161C48, 0x2B2F66, 0x9DB4FF, [0.36, 0.34, 0.50], [0.08, 0.13, 0.30], 0.36)
    static let keys: [(Float, Sky)] = [
        (0, night), (4.6, night),
        (5.7, key(0x1D2258, 0x55407F, 0xB0607A, 0xFF9060, [0.38, 0.33, 0.46], [0.22, 0.18, 0.30], 0)),
        (6.7, key(0x3D5098, 0xC9809A, 0xFFB878, 0xFFA868, [0.45, 0.38, 0.45], [0.42, 0.32, 0.32], 0.95)),
        (8.5, key(0x4A90D8, 0x8FC6F0, 0xFFE6C4, 0xFFE0A8, [0.76, 0.71, 0.74], [0.50, 0.50, 0.50], 0.95)),
        (12, key(0x3F8FE0, 0x7CC0F5, 0xC8EBFF, 0xFFF2D8, [0.88, 0.85, 0.86], [0.50, 0.54, 0.58], 0.8)),
        (15.5, key(0x4A88D0, 0x9CC8E6, 0xFFE6B8, 0xFFDFA0, [0.78, 0.71, 0.72], [0.50, 0.48, 0.44], 0.95)),
        (17.6, key(0x5D5CB4, 0xE38D80, 0xFFC565, 0xFFA550, [0.49, 0.39, 0.45], [0.46, 0.30, 0.24], 1.25)),
        (18.6, key(0x3A3680, 0xB4588A, 0xFF8A60, 0xFF7A50, [0.43, 0.36, 0.48], [0.36, 0.20, 0.26], 0.3)),
        (19.6, key(0x161A50, 0x3D3074, 0x7F4A80, 0xC090D0, [0.37, 0.33, 0.48], [0.16, 0.13, 0.30], 0)),
        (20.8, night), (24, night)]
    static func at(_ h: Float) -> Sky {
        let i = max(1, keys.firstIndex { $0.0 >= h } ?? keys.count - 1)
        let (a, b) = (keys[i - 1], keys[i])
        return mix(a.1, b.1, min(1, max(0, (h - a.0) / max(0.001, b.0 - a.0))))
    }
}

/// Everything the scene needs to know about light and weather at one moment. `air` and `wind` glide between weathers.
struct Moment {
    var sky: Sky, dir: SIMD2<Float>, disc: F4, night: Float, lamps: Float, moon: Bool
    init(hour h: Float, air: F4, storm: Float) {
        var s = Sky.at(h)
        let day = (h - LivingState.rise) / (LivingState.set - LivingState.rise)
        moon = day < -0.03 || day > 1.04
        if moon {
            let n = ((h < 12 ? h + 24 : h) - 19) / 11              // the moon's way across the night
            dir = [-0.55 + 0.5 * n, 0.62]; disc = [204 - 18 * n, 84 - 10 * sin(.pi * min(1, max(0, n))), 5.5, 1]
        } else {
            let d = min(1, max(0, day))
            dir = [1.05 - 2.1 * d, 0.26 + 0.62 * sin(.pi * d)]; disc = [12 + 190 * d, 108 - 46 * sin(.pi * d), 6, 1]
        }
        night = min(1, max(0, 1.6 - 3.2 * (s.amb.x - 0.36) / 0.3))
        let c = min(1, max(0, (air.x - 0.18) / 0.8))
        s.power *= pow(1 - c, 1.6) * (1 - air.w * 0.9); disc.w *= (1 - c) * (1 - air.w)
        func grey(_ v: F3, _ k: Float, _ by: Float) -> F3 { let g = (v * F3(0.3, 0.5, 0.2)).sum(); return v + (F3(g * 0.94, g, g * 1.08) * by - v) * k }
        let k = min(1, c + air.w * 0.6)
        s.top = grey(s.top, k * 0.85, 1 - storm * 0.4); s.mid = grey(s.mid, k * 0.85, 0.95 - storm * 0.35); s.low = grey(s.low, k * 0.8, 0.95 - storm * 0.3)
        s.amb *= 1 - 0.14 * c - 0.16 * storm; s.amb = grey(s.amb, k * 0.4, 1)
        s.sky = grey(s.sky, k * 0.8, 1 - storm * 0.35); if air.z > 0 { s.sky += F3(0.06, 0.07, 0.09) * air.z * (1 - night) }
        lamps = min(1, max(0.22, 1.75 - 2.35 * (s.amb.x + s.sky.x * 0.25)))
        sky = s
    }
}

// MARK: - People

/// A place on someone's round: where, which way they look (f, b, l, r), what they do there and for how long.
struct Stop { let x: Float, y: Float, face: String, act: Act, wait: Float }
enum Act { case rest, work, sip }

struct Pose { var x: Float, y: Float, frame: String, flip: Bool, act: Act }

struct Actor {
    let who: WhoID?, key: String, start: Float, stops: [Stop]
    var speed: Float = 17
    private var legs: [Float] { stops.indices.map { i in
        let a = stops[(i + stops.count - 1) % stops.count], b = stops[i]
        return hypot(b.x - a.x, b.y - a.y) / speed
    } }
    /// Where this person is. Only depends on the time, so a still picture is always a sensible one.
    func pose(_ time: Float) -> Pose {
        let legs = legs, total = zip(legs, stops).reduce(0) { $0 + $1.0 + $1.1.wait }
        var t = (time + start).truncatingRemainder(dividingBy: total)
        for (i, s) in stops.enumerated() {
            let a = stops[(i + stops.count - 1) % stops.count]
            if t < legs[i] {
                let k = t / legs[i], dx = s.x - a.x, dy = s.y - a.y
                let side = abs(dx) >= abs(dy), p = side ? "s" : (dy > 0 ? "f" : "b")
                let step = [p + "w1", p + "0", p + "w2", p + "0"][Int(time * 6.5) % 4]
                return Pose(x: a.x + dx * k, y: a.y + dy * k, frame: step, flip: side && dx < 0, act: .rest)
            }
            t -= legs[i]
            if t < s.wait {
                let p = s.face == "f" ? "f" : s.face == "b" ? "b" : "s", own = time + start
                var f = (own * 0.55).truncatingRemainder(dividingBy: 1) > 0.55 ? "1" : "0"
                if p != "b", (own / 3.3).truncatingRemainder(dividingBy: 1) < 0.045 { f = "b" }
                if s.act == .work, p != "s", (own * 1.9).truncatingRemainder(dividingBy: 1) > 0.5 { f = "u" }
                if s.act == .sip, p != "s", own.truncatingRemainder(dividingBy: 5) < 1.4 { f = "u" }
                return Pose(x: s.x, y: s.y, frame: p + f, flip: s.face == "l", act: s.act)
            }
            t -= s.wait
        }
        return Pose(x: stops[0].x, y: stops[0].y, frame: "f0", flip: false, act: .rest)
    }

    /// The Kantin. x is the middle of the feet, y the line they stand on.
    static let canteen: [Actor] = [
        Actor(who: .beni, key: "beni", start: 2, stops: [
            Stop(x: 126, y: 155, face: "f", act: .rest, wait: 4), Stop(x: 96, y: 155, face: "f", act: .work, wait: 5),
            Stop(x: 74, y: 155, face: "b", act: .work, wait: 7), Stop(x: 74, y: 155, face: "f", act: .rest, wait: 1.2),
            Stop(x: 152, y: 155, face: "f", act: .work, wait: 4)], speed: 20),
        Actor(who: nil, key: "hero", start: 3, stops: [
            Stop(x: 126, y: 214, face: "b", act: .rest, wait: 8), Stop(x: 126, y: 221, face: "r", act: .rest, wait: 0.3),
            Stop(x: 203, y: 221, face: "b", act: .rest, wait: 0.2), Stop(x: 203, y: 166, face: "b", act: .rest, wait: 7),
            Stop(x: 203, y: 221, face: "l", act: .rest, wait: 0.2), Stop(x: 126, y: 221, face: "b", act: .rest, wait: 0.2)]),
        Actor(who: .deru, key: "deru", start: 4, stops: [
            Stop(x: 24, y: 163, face: "b", act: .rest, wait: 8), Stop(x: 24, y: 205, face: "r", act: .rest, wait: 0.3),
            Stop(x: 82, y: 205, face: "b", act: .sip, wait: 7), Stop(x: 24, y: 205, face: "b", act: .rest, wait: 2.5)], speed: 15),
        Actor(who: .ambrus, key: "ambrus", start: 1, stops: [
            Stop(x: 122, y: 257, face: "r", act: .sip, wait: 14), Stop(x: 112, y: 257, face: "b", act: .rest, wait: 0.5),
            Stop(x: 112, y: 234, face: "f", act: .rest, wait: 5), Stop(x: 112, y: 257, face: "r", act: .rest, wait: 1)], speed: 11),
        Actor(who: .vilma, key: "vilma", start: 6, stops: [
            Stop(x: 187, y: 257, face: "l", act: .sip, wait: 9), Stop(x: 187, y: 241, face: "f", act: .work, wait: 6),
            Stop(x: 158, y: 233, face: "f", act: .rest, wait: 4), Stop(x: 187, y: 241, face: "f", act: .rest, wait: 0.2)], speed: 22)]
}
