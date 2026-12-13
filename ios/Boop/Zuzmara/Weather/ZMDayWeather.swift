import Foundation
import BoopCore
import BoopDesign

/// The composite weather of a day, as one word (round 2 §1).
enum ZMSky: String, CaseIterable, Sendable {
    case derult, naposSzeles, szeles, kodos, borult, szurkulet, valtozekony

    var word: String {
        switch self {
        case .derult: "Derült"
        case .naposSzeles: "Napos, szeles"
        case .szeles: "Szeles"
        case .kodos: "Ködös"
        case .borult: "Borult, havazik"
        case .szurkulet: "Szürkület"
        case .valtozekony: "Változékony"
        }
    }
}

/// **Inner weather** (Atlas · Zúzmara round 2 §1, mezo-r36n9.439): the user's own check-in answers as the weather of
/// the winter windows. Pure functions; the shell feeds them the selected day's check-ins.
///
/// The binding item → weather table (design record §1), every scale answer 1–10 mapped linearly onto 0…1:
///
/// | item (id)                         | weather field | direction                                   |
/// |-----------------------------------|---------------|---------------------------------------------|
/// | Energia (`energy`)                | `sun`         | 1 = behind the ridge, dim · 10 = high, bright |
/// | Hangulat (`mood`)                 | `clouds`      | 1 = overcast + snow · 10 = clear (inverted)  |
/// | Feszültség (`stress`)             | `wind`        | 1 = still · 10 = blowing snow                |
/// | Fejtisztaság (`mental`)           | `fog`         | 1 = thick fog · 10 = sharp (inverted)        |
/// | Fizikai fáradtság (`body`)        | `sparkle`     | 1 = very tired, heavy flakes · 10 = fresh, frost sparkle |
/// | Kipihentség (`rested`)            | `dawn`        | 1 = night, moon and stars · 10 = day         |
/// | Motiváció (`motivation`)          | `trail`       | how far the lit trail climbs                 |
/// | Kapcsolódás (`connection`)        | `lights`      | the cabin's windows                          |
/// | A nap mérlege (`day`)             | `glow`        | alpenglow on the peaks                       |
///
/// Éhség, sóvárgás, izomláz, fájdalom, emésztés (`hunger`, `craving`, `soreness`, `pain`, `digestion`) leave the scene
/// as it is. An unanswered item keeps the base value (`ZMWeather.calm` unless given).
enum ZMDayWeather {
    /// The check-in item ids that move the scene.
    static let weatherItems = ["energy", "mood", "stress", "mental", "body", "rested", "motivation", "connection", "day"]

    /// A 1–10 answer as 0…1 (clamped).
    static func unit(_ answer: Int) -> Double { min(1, max(0, Double(answer - 1) / 9)) }

    /// Answers by item id → the weather, on top of `base`.
    static func weather(from answers: [String: Int], base: ZMWeather = .calm) -> ZMWeather {
        var w = base
        if let v = answers["energy"] { w.sun = unit(v) }
        if let v = answers["mood"] { w.clouds = 1 - unit(v) }
        if let v = answers["stress"] { w.wind = unit(v) }
        if let v = answers["mental"] { w.fog = 1 - unit(v) }
        if let v = answers["body"] { w.sparkle = unit(v) }
        if let v = answers["rested"] { w.dawn = unit(v) }
        if let v = answers["motivation"] { w.trail = unit(v) }
        if let v = answers["connection"] { w.lights = unit(v) }
        if let v = answers["day"] { w.glow = unit(v) }
        return w
    }

    /// The day's answers merged in capture order: a later answer to the same item replaces the earlier one. nil when
    /// the day has no check-in.
    static func answers(of checkIns: [LedgerCheckIn]) -> [String: Int]? {
        guard !checkIns.isEmpty else { return nil }
        return checkIns.sorted { $0.capturedAt < $1.capturedAt }
            .reduce(into: [String: Int]()) { acc, c in acc.merge(c.values) { _, later in later } }
    }

    /// The day's weather: its check-ins merged (later answers override earlier ones); nil = no check-in (calm sky).
    static func weather(of checkIns: [LedgerCheckIn]) -> ZMWeather? {
        answers(of: checkIns).map { weather(from: $0) }
    }

    /// How far a field must stray from the middle to name the day (a 1–10 answer of 4 or 7, i.e. 0.65 on the scale).
    static let strong = 0.15

    /// The composite weather word. Rule: each “rough” field scores its distance past the middle — clouds (mood),
    /// wind (stress), fog (clarity) above 0.5, dawn (rest) below 0.5. The strongest score of at least `strong` names
    /// the day (ties: clouds, wind, fog, dawn); wind under a high bright sun and clear sky (sun ≥ 0.6, clouds ≤ 0.4)
    /// is „Napos, szeles”. Nothing rough: „Derült” when clear and sunny (clouds ≤ 0.35, sun ≥ 0.5), else
    /// „Változékony”.
    static func sky(_ w: ZMWeather) -> ZMSky {
        let rough: [(ZMSky, Double)] = [
            (.borult, w.clouds - 0.5),
            (.szeles, w.wind - 0.5),
            (.kodos, w.fog - 0.5),
            (.szurkulet, w.dawn.map { 0.5 - $0 } ?? -1),
        ]
        var best: (ZMSky, Double)?
        // equal scores (within rounding: 1 − 1/9 and 8/9 differ in the last bit) keep the earlier field
        for r in rough where r.1 >= strong - 1e-9 && r.1 > (best?.1 ?? -.infinity) + 1e-9 { best = r }
        if let (sky, _) = best {
            if sky == .szeles, w.sun >= 0.6, w.clouds <= 0.4 { return .naposSzeles }
            return sky
        }
        return (w.clouds <= 0.35 && w.sun >= 0.5) ? .derult : .valtozekony
    }

    static func word(_ w: ZMWeather) -> String { sky(w).word }

    /// The composite as a glyph. Wind with snow falling (clouds ≥ 0.6) is drift.
    static func kind(_ w: ZMWeather) -> ZMWeatherKind {
        switch sky(w) {
        case .derult: .clear
        case .naposSzeles: .wind
        case .szeles: w.clouds >= 0.6 ? .drift : .wind
        case .kodos: .fog
        case .borult: .snow
        case .szurkulet: .night
        case .valtozekony: .haze
        }
    }

    /// The week forecast's load verdict (`KapacitasWeekDay.verdict`: laza | rendben | szoros | tulSok) as weather.
    /// The shown word („túl sok”) is accepted too; anything else is haze.
    static func kind(verdict: String) -> ZMWeatherKind {
        switch verdict.lowercased().replacingOccurrences(of: " ", with: "") {
        case "laza": .clear
        case "rendben": .haze
        case "szoros": .wind
        case "tulsok", "túlsok": .drift
        default: .haze
        }
    }
}
