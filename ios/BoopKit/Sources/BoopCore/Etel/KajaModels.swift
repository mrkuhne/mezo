import Foundation

// The Kaja page's day (mezo-r36n9.288.8) — the server's `KajaDay` in app terms. Optionals stay optional: a missing value
// is „nincs adat” on screen, never 0.

public struct KajaDay: Codable, Equatable, Sendable {
    public var date: String
    public var locked: Bool
    public var kcalToUnlock: Int
    public var score: Int?
    public var quality: Quality?
    public var glucose: Glucose?
    public var energy: Energy
    public var macros: Macros
    public var goals: [KajaGoal]
    public var contributors: [KajaContributor]
    public var meals: [KajaMeal]
    public var week: [WeekDay]

    public struct Quality: Codable, Equatable, Sendable { public var word: String; public var fraction: Double }
    public struct Glucose: Codable, Equatable, Sendable { public var word: String; public var spikes: Int }
    public struct Energy: Codable, Equatable, Sendable {
        public var eatenKcal: Int
        public var activeKcal: Int?
        public var netKcal: Int?
    }
    public struct Macros: Codable, Equatable, Sendable {
        public var p, c, f, targetP, targetC, targetF: Int
    }
    public struct WeekDay: Codable, Equatable, Sendable {
        public var date: String
        public var score: Int?
        public var locked: Bool
    }

    public func goal(_ key: String) -> KajaGoal? { goals.first { $0.key == key } }
    public func meal(_ id: UUID) -> KajaMeal? { meals.first { $0.id == id } }
}

public struct KajaGoal: Codable, Equatable, Sendable, Identifiable {
    public enum Group: String, Codable, Sendable { case energy = "ENERGY", target = "TARGET", limit = "LIMIT" }
    public var key: String
    public var group: Group
    public var unit: String
    public var value: Double?
    public var target: Double
    public var autoTarget: Double
    public var own: Bool
    public var weekAvg: Double?
    public var id: String { key }
}

public struct KajaContributor: Codable, Equatable, Sendable, Identifiable {
    public var key: String
    public var sign: Int
    public var points: Double
    public var max: Double
    public var valueText: String
    public var mealIds: [UUID]
    public var id: String { key }
    public var isPositive: Bool { sign > 0 }
}

public struct KajaMeal: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var at: Date?
    public var name: String
    public var slot: String
    public var kcal, p, c, f: Int
    public var score: Int?
    public var glucoseBand: GlucoseLevel?
    public var hasPhoto: Bool
}

extension GlucoseLevel: Codable {
    public init(from decoder: Decoder) throws {
        switch try decoder.singleValueContainer().decode(String.self) {
        case "low": self = .low
        case "high": self = .high
        default: self = .mid
        }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(self == .low ? "low" : self == .high ? "high" : "mid")
    }
}
