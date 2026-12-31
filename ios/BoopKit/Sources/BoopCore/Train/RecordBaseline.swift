import Foundation

// What a new set has to beat, as the server computed it when the day's plan was read (spec 2026-11-30 §5.6). It is
// stored with the plan and with the running workout, so gold works offline too.

/// Whether the exercise has one history or one per day of the block. Unknown values never break a plan.
public enum RecordScope: String, Codable, Equatable, Sendable {
    case day = "DAY", shared = "SHARED", unknown = "UNKNOWN"
    public init(wire: String?) { self = RecordScope(rawValue: wire ?? "") ?? .unknown }
    public init(from decoder: Decoder) throws {
        self.init(wire: try decoder.singleValueContainer().decode(String.self))
    }
}

/// Where last time and the recommended weight come from.
public enum RecordSource: String, Codable, Equatable, Sendable {
    case shared = "SHARED", day = "DAY", firstOnDay = "FIRST_ON_DAY", dayStale = "DAY_STALE", unknown = "UNKNOWN"
    public init(wire: String?) { self = RecordSource(rawValue: wire ?? "") ?? .unknown }
    public init(from decoder: Decoder) throws {
        self.init(wire: try decoder.singleValueContainer().decode(String.self))
    }
}

/// One block day's record of the exercise; `best` is nil before its first set with a weight.
public struct RecordDay: Codable, Equatable, Sendable {
    public var templateSessionId: UUID
    /// The template day's own short label („Hét"), not the weekday the workout was done on.
    public var dayLabel: String?
    public var isCurrent: Bool
    public var best: RecordSet?
    /// The workout's name in a block with two alternating weeks, where one workout stands on many days
    /// (mezo-r36n9.593); nil when the record is a weekday's.
    public var workout: String?
    public init(templateSessionId: UUID, dayLabel: String? = nil, isCurrent: Bool, best: RecordSet? = nil,
                workout: String? = nil) {
        self.templateSessionId = templateSessionId; self.dayLabel = dayLabel
        self.isCurrent = isCurrent; self.best = best; self.workout = workout
    }
}

public struct RecordBaseline: Codable, Equatable, Sendable {
    public var scope: RecordScope
    public var source: RecordSource
    /// The best set over every day, block and custom workout.
    public var allTimeBest: RecordSet?
    /// The block's days with this exercise, in block order; empty when the history is shared.
    public var days: [RecordDay]

    public init(scope: RecordScope, source: RecordSource, allTimeBest: RecordSet? = nil, days: [RecordDay] = []) {
        self.scope = scope; self.source = source; self.allTimeBest = allTimeBest; self.days = days
    }

    /// Nil when this app version doesn't know the scope or the source: the exercise then has no baseline.
    public var usable: RecordBaseline? { scope == .unknown || source == .unknown ? nil : self }

    /// The day being trained; its `best` is the day record.
    public var currentDay: RecordDay? { days.first(where: \.isCurrent) }
}

extension KeyedDecodingContainer {
    /// A stored baseline this version doesn't know reads as none. The decoders Swift writes itself use this overload
    /// too, so it also covers the running workout (`SessionExercise`).
    func decodeIfPresent(_ type: RecordBaseline.Type, forKey key: Key) throws -> RecordBaseline? {
        guard contains(key), try !decodeNil(forKey: key) else { return nil }
        return try decode(type, forKey: key).usable
    }
}
