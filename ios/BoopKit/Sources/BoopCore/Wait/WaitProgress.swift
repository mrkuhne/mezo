import Foundation
import BoopAPI

/// What a result still waits for (mezo-r36n9.526): the server sends it only while the result is not ready, and a
/// place that waits shows it as „have / need unit” on the shared waiting tile. `collecting` = not enough data yet;
/// `noFinding` = enough was looked at and nothing was found (no counts).
public struct WaitProgress: Equatable, Sendable, Codable {
    public enum State: String, Sendable { case collecting, noFinding }

    /// `unknown` = a unit from a newer server: the tile shows the bare `have / need`.
    public enum Unit: String, Sendable, CaseIterable {
        case night, day, closedDay, trainingDay, weighIn, measurement, repetition, prediction, week, shortNight, otherNight
        case unknown
    }

    public struct Count: Equatable, Sendable, Codable {
        public let have: Int
        public let need: Int
        public let unit: Unit

        /// `need` is at least 1 and `have` stays inside `0...need`, whatever arrived.
        public init(have: Int, need: Int, unit: Unit) {
            let n = max(1, need)
            self.need = n
            self.have = min(max(0, have), n)
            self.unit = unit
        }

        private enum Keys: String, CodingKey { case have, need, unit }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Keys.self)
            self.init(have: try c.decode(Int.self, forKey: .have), need: try c.decode(Int.self, forKey: .need),
                      unit: Unit(rawValue: (try? c.decode(String.self, forKey: .unit)) ?? "") ?? .unknown)
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: Keys.self)
            try c.encode(have, forKey: .have); try c.encode(need, forKey: .need); try c.encode(unit.rawValue, forKey: .unit)
        }
    }

    public let state: State
    public let counts: [Count]

    public init(state: State, counts: [Count]) {
        self.state = state
        self.counts = state == .noFinding ? [] : counts
    }

    /// A row the phone counts itself (nights on the sleep pages, measurements on the health pages).
    public static func collecting(have: Int, need: Int, _ unit: Unit) -> WaitProgress {
        WaitProgress(state: .collecting, counts: [Count(have: have, need: need, unit: unit)])
    }

    /// Nil for a state this app does not know (a newer server): the place then shows what it showed before.
    public init?(state: String, counts: [Count]) {
        guard let known = State(rawValue: state) else { return nil }
        self.init(state: known, counts: counts)
    }

    private enum Keys: String, CodingKey { case state, counts }

    /// Throws on an unknown state, so a hand-written reader takes the field with `try?` and gets nil.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        let raw = try c.decode(String.self, forKey: .state)
        guard let known = State(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(forKey: .state, in: c, debugDescription: "unknown wait state \(raw)")
        }
        self.init(state: known, counts: (try? c.decode([Count].self, forKey: .counts)) ?? [])
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(state.rawValue, forKey: .state); try c.encode(counts, forKey: .counts)
    }

    /// From the generated client's type (the brief, read through the generated client).
    public init?(_ wire: Components.Schemas.WaitProgress?) {
        guard let wire else { return nil }
        self.init(state: wire.state, counts: wire.counts.map {
            Count(have: $0.have, need: $0.need, unit: Unit(rawValue: $0.unit) ?? .unknown)
        })
    }

    /// A field of a hand-written reader: nil when absent, and nil (never a failed page) when it cannot be read.
    public static func read<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> WaitProgress? {
        (try? c.decodeIfPresent(WaitProgress.self, forKey: key)) ?? nil
    }

    /// True while a count is still short; a met `collecting` (every count full) should not be drawn as waiting.
    public var isShort: Bool { state == .noFinding || counts.contains { $0.have < $0.need } }
}

/// The count a sentence names, as a sentence-opening word („Hat edzésnap után…”): always the rule's own number, so
/// the sentence can never promise a result at a number the count line does not show.
public func waitNumberWord(_ n: Int) -> String {
    let words = ["Egy", "Két", "Három", "Négy", "Öt", "Hat", "Hét", "Nyolc", "Kilenc", "Tíz",
                 "Tizenegy", "Tizenkét", "Tizenhárom", "Tizennégy"]
    return (1...words.count).contains(n) ? words[n - 1] : "\(n)"
}

/// The Hungarian word after „have / need”; empty for a unit this app does not know.
public func waitUnitWord(_ unit: WaitProgress.Unit) -> String {
    switch unit {
    case .night: "éjszaka"
    case .day: "nap"
    case .closedDay: "lezárt nap"
    case .trainingDay: "edzésnap"
    case .weighIn, .measurement: "mérés"
    case .repetition: "ismétlés"
    case .prediction: "jóslat"
    case .week: "hét"
    case .shortNight: "rövid éjszaka"
    case .otherNight: "többi éjszaka"
    case .unknown: ""
    }
}

extension Components.Schemas.BoopCapacity {
    /// What the day capacity's own base still waits for (full days, closed days); nil once it is learned.
    public var learningProgress: WaitProgress? { WaitProgress(learningWait?.value1) }
}
