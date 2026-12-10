import Foundation

/// What only the Rutin wizard sets on a season draft (`SeasonRutin`, `mezo-r36n9.317`).
public struct EvadRutin: Codable, Equatable, Hashable, Sendable {
    /// `cut` · `maintain` · `lean_bulk` · `bulk`.
    public var goalKind: String?
    /// `even` · `by_day` · `strong_cycle`.
    public var nutritionMode: String?
    /// His own sleep length; nil = the need derived from the training load.
    public var sleepMinutes: Int?
    public var sessionMinutes: Int?
    public var gymTimes: [EvadRutinGymTime]
    public var sportDetails: [EvadRutinSportDetail]
    /// The diet style (mezo-r36n9.339); nil = not touched — approve leaves his diet settings as they are.
    public var macroStyle: String?
    public var proteinGkgX10: Int?
    public var fatPctX10: Int?

    public init(goalKind: String? = nil, nutritionMode: String? = nil, sleepMinutes: Int? = nil, sessionMinutes: Int? = nil,
                gymTimes: [EvadRutinGymTime] = [], sportDetails: [EvadRutinSportDetail] = [],
                macroStyle: String? = nil, proteinGkgX10: Int? = nil, fatPctX10: Int? = nil) {
        self.goalKind = goalKind; self.nutritionMode = nutritionMode; self.sleepMinutes = sleepMinutes
        self.sessionMinutes = sessionMinutes; self.gymTimes = gymTimes; self.sportDetails = sportDetails
        self.macroStyle = macroStyle; self.proteinGkgX10 = proteinGkgX10; self.fatPctX10 = fatPctX10
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        goalKind = try c.decodeIfPresent(String.self, forKey: .goalKind)
        nutritionMode = try c.decodeIfPresent(String.self, forKey: .nutritionMode)
        sleepMinutes = try c.decodeIfPresent(Int.self, forKey: .sleepMinutes)
        sessionMinutes = try c.decodeIfPresent(Int.self, forKey: .sessionMinutes)
        gymTimes = try c.decodeIfPresent([EvadRutinGymTime].self, forKey: .gymTimes) ?? []
        sportDetails = try c.decodeIfPresent([EvadRutinSportDetail].self, forKey: .sportDetails) ?? []
        macroStyle = try c.decodeIfPresent(String.self, forKey: .macroStyle)
        proteinGkgX10 = try c.decodeIfPresent(Int.self, forKey: .proteinGkgX10)
        fatPctX10 = try c.decodeIfPresent(Int.self, forKey: .fatPctX10)
    }
}

public struct EvadRutinGymTime: Codable, Equatable, Hashable, Sendable {
    public var dayOfWeek: Int
    public var time: String
    public init(dayOfWeek: Int, time: String) { self.dayOfWeek = dayOfWeek; self.time = time }
}

public struct EvadRutinSportDetail: Codable, Equatable, Hashable, Sendable {
    public var dayOfWeek: Int
    /// `easy` · `moderate` · `hard` · `unknown`.
    public var intensity: String?
    /// `training` · `match`.
    public var kind: String?
    public init(dayOfWeek: Int, intensity: String? = nil, kind: String? = nil) {
        self.dayOfWeek = dayOfWeek; self.intensity = intensity; self.kind = kind
    }
}

/// The body of `approveRutin` — everything the approve writes in one server transaction.
public struct RutinApproveBody: Encodable, Equatable, Sendable {
    public var seasonId: String?
    public var fingerprint: String?
    public var draft: EvadDraft
    public var mealsPerDay: Int?
    public var sensitivity: RutinSensitivity?
    public var goalOverrides: [RutinGoalOverride]

    public init(seasonId: String? = nil, fingerprint: String? = nil, draft: EvadDraft, mealsPerDay: Int? = nil,
                sensitivity: RutinSensitivity? = nil, goalOverrides: [RutinGoalOverride] = []) {
        self.seasonId = seasonId; self.fingerprint = fingerprint; self.draft = draft; self.mealsPerDay = mealsPerDay
        self.sensitivity = sensitivity; self.goalOverrides = goalOverrides
    }
}

/// The sensitivity profile as the server takes it (`SensitivityProfileRequest`).
public struct RutinSensitivity: Codable, Equatable, Hashable, Sendable {
    public struct Item: Codable, Equatable, Hashable, Sendable {
        public var key: String
        /// `allergy` · `intolerance` · `avoid`.
        public var level: String
        public var note: String?
        public init(key: String, level: String, note: String? = nil) { self.key = key; self.level = level; self.note = note }
    }
    public struct Nova: Codable, Equatable, Hashable, Sendable {
        public var enabled: Bool
        public var maxLevel: Int
        public init(enabled: Bool, maxLevel: Int) { self.enabled = enabled; self.maxLevel = maxLevel }
    }
    public var items: [Item]
    public var novaRule: Nova
    public init(items: [Item], novaRule: Nova) { self.items = items; self.novaRule = novaRule }
}

/// His own value of one Kaja goal; a nil `value` (written as null) puts the reference value back.
public struct RutinGoalOverride: Codable, Equatable, Hashable, Sendable {
    public var key: String
    public var value: Double?
    public init(key: String, value: Double?) { self.key = key; self.value = value }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(key, forKey: .key)
        try c.encode(value, forKey: .value)
    }
}
