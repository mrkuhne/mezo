import Foundation

// The habit engine's wire shapes (`api/feature/habit/habit.yml`), read leniently: an unknown value or a missing
// optional never fails a whole screen (mezo-r36n9.380).

private extension KeyedDecodingContainer {
    func str(_ k: Key) -> String? { (try? decodeIfPresent(String.self, forKey: k)) ?? nil }
    func int(_ k: Key) -> Int? { (try? decodeIfPresent(Int.self, forKey: k)) ?? nil }
    func dbl(_ k: Key) -> Double? { (try? decodeIfPresent(Double.self, forKey: k)) ?? nil }
    func bool(_ k: Key) -> Bool? { (try? decodeIfPresent(Bool.self, forKey: k)) ?? nil }
    func list<T: Decodable>(_ k: Key, _ t: T.Type) -> [T] {
        guard let raw = try? decodeIfPresent([Lenient<T>].self, forKey: k) else { return [] }
        return raw.compactMap(\.value)
    }
}

/// One element that may fail to decode without failing the array.
struct Lenient<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

public enum SzStatus: String, Codable, Sendable { case pending, done, missed }

/// One habit of the day (`HabitResponse`).
public struct SzHabit: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var key: String
    public var chain: String
    public var position: Int
    public var title: String
    public var anchorCopy: String?
    public var mode: String
    public var status: SzStatus
    public var strengthPct: Int?
    public var hint: String?

    public init(id: String, key: String, chain: String, position: Int, title: String, anchorCopy: String? = nil,
                mode: String, status: SzStatus, strengthPct: Int? = nil, hint: String? = nil) {
        self.id = id; self.key = key; self.chain = chain; self.position = position; self.title = title
        self.anchorCopy = anchorCopy; self.mode = mode; self.status = status; self.strengthPct = strengthPct; self.hint = hint
    }

    enum K: String, CodingKey { case id, key, chain, position, title, anchorCopy, mode, status, strengthPct, hint }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        guard let key = c.str(.key) else { throw DecodingError.dataCorruptedError(forKey: .key, in: c, debugDescription: "no key") }
        self.init(id: c.str(.id) ?? key, key: key, chain: c.str(.chain) ?? "", position: c.int(.position) ?? 0,
                  title: c.str(.title) ?? key, anchorCopy: c.str(.anchorCopy), mode: c.str(.mode) ?? "MANUAL",
                  status: c.str(.status).flatMap(SzStatus.init(rawValue:)) ?? .pending, strengthPct: c.int(.strengthPct),
                  hint: c.str(.hint))
    }
}

public struct SzDay: Codable, Equatable, Sendable {
    public var date: String
    public var habits: [SzHabit]
    public init(date: String, habits: [SzHabit]) { self.date = date; self.habits = habits }
    enum K: String, CodingKey { case date, habits }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        self.init(date: c.str(.date) ?? "", habits: c.list(.habits, SzHabit.self))
    }
}

/// A habit definition as the editor sees it (`HabitDefAdmin`).
public struct SzDef: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var habitKey: String
    public var chainKey: String
    public var position: Int
    public var title: String
    public var why: String?
    public var anchorCopy: String?
    public var mode: String
    public var metric: String
    public var xp: Int?
    public var framework: String?
    public var anchorHabitKey: String?
    public var cue: String?
    public var craving: String?
    public var reward: String?
    public var celebration: String?
    public var isActive: Bool

    public init(id: String, habitKey: String, chainKey: String, position: Int, title: String, why: String? = nil,
                anchorCopy: String? = nil, mode: String, metric: String, xp: Int? = nil, framework: String? = nil,
                anchorHabitKey: String? = nil, cue: String? = nil, craving: String? = nil, reward: String? = nil,
                celebration: String? = nil, isActive: Bool = true) {
        self.id = id; self.habitKey = habitKey; self.chainKey = chainKey; self.position = position; self.title = title
        self.why = why; self.anchorCopy = anchorCopy; self.mode = mode; self.metric = metric; self.xp = xp
        self.framework = framework; self.anchorHabitKey = anchorHabitKey; self.cue = cue; self.craving = craving
        self.reward = reward; self.celebration = celebration; self.isActive = isActive
    }

    enum K: String, CodingKey {
        case id, habitKey, chainKey, position, title, why, anchorCopy, mode, metric, xp, framework, anchorHabitKey, cue,
             craving, reward, celebration, isActive
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        guard let id = c.str(.id), let key = c.str(.habitKey) else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "no id")
        }
        self.init(id: id, habitKey: key, chainKey: c.str(.chainKey) ?? "", position: c.int(.position) ?? 0,
                  title: c.str(.title) ?? key, why: c.str(.why), anchorCopy: c.str(.anchorCopy),
                  mode: c.str(.mode) ?? "MANUAL", metric: c.str(.metric) ?? "manual", xp: c.int(.xp),
                  framework: c.str(.framework), anchorHabitKey: c.str(.anchorHabitKey), cue: c.str(.cue),
                  craving: c.str(.craving), reward: c.str(.reward), celebration: c.str(.celebration),
                  isActive: c.bool(.isActive) ?? true)
    }
}

/// A chain with its definitions (`HabitChainAdmin`).
public struct SzChainDef: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var chainKey: String
    public var title: String
    public var daypart: String
    public var position: Int
    public var isActive: Bool
    public var defs: [SzDef]

    public init(id: String, chainKey: String, title: String, daypart: String, position: Int, isActive: Bool = true,
                defs: [SzDef]) {
        self.id = id; self.chainKey = chainKey; self.title = title; self.daypart = daypart; self.position = position
        self.isActive = isActive; self.defs = defs
    }
    enum K: String, CodingKey { case id, chainKey, title, daypart, position, isActive, defs }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        guard let id = c.str(.id), let key = c.str(.chainKey) else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "no id")
        }
        self.init(id: id, chainKey: key, title: c.str(.title) ?? key, daypart: c.str(.daypart) ?? "DAY",
                  position: c.int(.position) ?? 0, isActive: c.bool(.isActive) ?? true, defs: c.list(.defs, SzDef.self))
    }
}

public struct SzCatalog: Codable, Equatable, Sendable {
    public var chains: [SzChainDef]
    public init(chains: [SzChainDef]) { self.chains = chains }
    enum K: String, CodingKey { case chains }
    public init(from decoder: Decoder) throws {
        chains = (try decoder.container(keyedBy: K.self)).list(.chains, SzChainDef.self)
    }
}

public enum SzWeekState: String, Codable, Sendable { case done, missed, forgiven, skipped, ahead }

public struct SzStreakDay: Codable, Equatable, Sendable {
    public var date: String
    public var state: SzWeekState
    public init(date: String, state: SzWeekState) { self.date = date; self.state = state }
    enum K: String, CodingKey { case date, state }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        self.init(date: c.str(.date) ?? "", state: c.str(.state).flatMap(SzWeekState.init(rawValue:)) ?? .skipped)
    }
}

/// One chain's forgiving streak (`HabitChainStreak`).
public struct SzStreak: Codable, Equatable, Sendable {
    public var chainKey: String
    public var streakDays: Int
    public var bestStreakDays: Int
    public var forgivenThisWeek: Bool
    public var week: [SzStreakDay]

    public init(chainKey: String, streakDays: Int, bestStreakDays: Int, forgivenThisWeek: Bool = false,
                week: [SzStreakDay] = []) {
        self.chainKey = chainKey; self.streakDays = streakDays; self.bestStreakDays = bestStreakDays
        self.forgivenThisWeek = forgivenThisWeek; self.week = week
    }
    enum K: String, CodingKey { case chainKey, streakDays, bestStreakDays, forgivenThisWeek, week }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        self.init(chainKey: c.str(.chainKey) ?? "", streakDays: c.int(.streakDays) ?? 0,
                  bestStreakDays: c.int(.bestStreakDays) ?? 0, forgivenThisWeek: c.bool(.forgivenThisWeek) ?? false,
                  week: c.list(.week, SzStreakDay.self))
    }
}

struct SzStreaksResponse: Decodable {
    let chains: [SzStreak]
    enum K: String, CodingKey { case chains }
    init(from decoder: Decoder) throws { chains = (try decoder.container(keyedBy: K.self)).list(.chains, SzStreak.self) }
}

/// "Mennyire megy már magától" (`HabitFormationResponse`).
public struct SzFormation: Decodable, Equatable, Sendable {
    public var reps: Int
    public var minReps: Int
    public var automaticityPct: Int?
    public var thresholdPct: Int
    public var weeksLo: Double?
    public var weeksHi: Double?
    public var consistencyPct: Int?
    public var timeConstancyPct: Int?
    public var anchorConstancyPct: Int?
    public var days: [SzStreakDay]

    enum K: String, CodingKey {
        case reps, minReps, automaticityPct, thresholdPct, weeksToThresholdLo, weeksToThresholdHi, consistencyPct,
             timeConstancyPct, anchorConstancyPct, days
    }
    struct Day: Decodable { let date: String?; let status: String? }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        reps = c.int(.reps) ?? 0; minReps = c.int(.minReps) ?? 5; automaticityPct = c.int(.automaticityPct)
        thresholdPct = c.int(.thresholdPct) ?? 80; weeksLo = c.dbl(.weeksToThresholdLo); weeksHi = c.dbl(.weeksToThresholdHi)
        consistencyPct = c.int(.consistencyPct); timeConstancyPct = c.int(.timeConstancyPct)
        anchorConstancyPct = c.int(.anchorConstancyPct)
        days = c.list(.days, Day.self).compactMap { d in
            guard let date = d.date else { return nil }
            return SzStreakDay(date: date, state: d.status == "done" ? .done : d.status == "missed" ? .missed : .ahead)
        }
    }
}

public struct SzSuggestion: Codable, Equatable, Sendable, Identifiable {
    public var id: String { title }
    public var title: String
    public var why: String?
    public var anchorCopy: String?
    public var chainKey: String?
    public var celebration: String?
    public var xp: Int?
}

struct SzSuggestResponse: Decodable {
    let suggestions: [SzSuggestion]
    enum K: String, CodingKey { case suggestions }
    init(from decoder: Decoder) throws {
        suggestions = (try decoder.container(keyedBy: K.self)).list(.suggestions, SzSuggestion.self)
    }
}

// MARK: Request bodies

public struct SzDefCreate: Codable, Equatable, Sendable {
    public var chainKey: String
    public var title: String
    public var why: String?
    public var anchorCopy: String?
    public var mode: String
    public var metric: String?
    public var skillKey: String
    public var xp: Int
    public var framework: String?
    public var anchorHabitKey: String?
    public var celebration: String?
    public var position: Int?
    public init(chainKey: String, title: String, why: String? = nil, anchorCopy: String? = nil, mode: String,
                metric: String? = nil, skillKey: String, xp: Int, framework: String? = nil, anchorHabitKey: String? = nil,
                celebration: String? = nil, position: Int? = nil) {
        self.chainKey = chainKey; self.title = title; self.why = why; self.anchorCopy = anchorCopy; self.mode = mode
        self.metric = metric; self.skillKey = skillKey; self.xp = xp; self.framework = framework
        self.anchorHabitKey = anchorHabitKey; self.celebration = celebration; self.position = position
    }
}

/// A partial update: nil fields are left out of the JSON, so the server keeps them.
public struct SzDefPatch: Codable, Equatable, Sendable {
    public var title: String?
    public var anchorCopy: String?
    public var position: Int?
    public var mode: String?
    public var metric: String?
    public var xp: Int?
    public var anchorHabitKey: String?
    public var celebration: String?
    public var isActive: Bool?
    public var framework: String?
    public init(title: String? = nil, anchorCopy: String? = nil, position: Int? = nil, mode: String? = nil,
                metric: String? = nil, xp: Int? = nil, anchorHabitKey: String? = nil, celebration: String? = nil,
                isActive: Bool? = nil, framework: String? = nil) {
        self.framework = framework
        self.title = title; self.anchorCopy = anchorCopy; self.position = position; self.mode = mode; self.metric = metric
        self.xp = xp; self.anchorHabitKey = anchorHabitKey; self.celebration = celebration; self.isActive = isActive
    }
}

public struct SzChainPatch: Codable, Equatable, Sendable {
    public var title: String?
    public var isActive: Bool?
    public init(title: String? = nil, isActive: Bool? = nil) { self.title = title; self.isActive = isActive }
}

struct SzChainCreate: Codable { let title: String; let daypart: String }
struct SzCheckBody: Codable { let date: String }
struct SzReorderBody: Codable { let defIds: [String] }
struct SzSuggestBody: Codable { let chainKey: String?; let hint: String? }
