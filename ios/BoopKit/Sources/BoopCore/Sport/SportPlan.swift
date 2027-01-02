import Foundation

// One card per sport (`mezo-r36n9.640`, spec §5.3, §6): the weekly rhythm's slots grouped by their sport, edited as one
// thing and written back into the whole list with every other sport's slots untouched.

/// One day of a sport: its own start, length, kind and place. `id` and `intensity` are kept as the server has them.
public struct SportPlanDay: Equatable, Sendable, Identifiable {
    public var key: String
    public var id: String { key }
    public var slotId: String?
    public var dayOfWeek: Int
    public var time: String
    public var durationMin: Int
    public var match: Bool
    public var place: String
    public var intensityLabel: String?

    public init(key: String = UUID().uuidString, slotId: String? = nil, dayOfWeek: Int, time: String, durationMin: Int,
                match: Bool = false, place: String = "", intensityLabel: String? = nil) {
        self.key = key; self.slotId = slotId; self.dayOfWeek = dayOfWeek; self.time = time; self.durationMin = durationMin
        self.match = match; self.place = place; self.intensityLabel = intensityLabel
    }

    fileprivate func sameTerms(_ o: SportPlanDay) -> Bool {
        time == o.time && durationMin == o.durationMin && match == o.match && place == o.place
    }
}

/// A sport's whole weekly rhythm.
public struct SportPlan: Equatable, Sendable, Identifiable {
    public var sport: String
    public var days: [SportPlanDay]
    /// „Naponként más": each day has its own row. Opens by itself when the days differ.
    public var perDay: Bool
    public var id: String { sport }
    public var kind: SportKind { SportKind(wire: sport) }

    public init(sport: String, days: [SportPlanDay] = [], perDay: Bool? = nil) {
        self.sport = sport
        self.days = Self.sorted(days)
        self.perDay = perDay ?? Self.differ(days)
    }

    /// The card of every sport in the rhythm, in the order of the week they first stand in.
    public static func cards(_ slots: [SportSlot]) -> [SportPlan] {
        var order: [String] = []
        var by: [String: [SportPlanDay]] = [:]
        for s in sportScheduleSorted(slots) {
            let key = s.sport.lowercased()
            if by[key] == nil { order.append(key) }
            by[key, default: []].append(SportPlanDay(key: s.id ?? UUID().uuidString, slotId: s.id, dayOfWeek: s.dayOfWeek, time: s.time,
                                                     durationMin: s.durationMin, match: s.isMatch, place: s.location ?? "",
                                                     intensityLabel: s.intensityLabel))
        }
        return order.map { SportPlan(sport: $0, days: by[$0] ?? []) }
    }

    /// The whole list after this plan was saved: this sport's slots replaced, every other slot as it was.
    public func written(into slots: [SportSlot]) -> [SportSlot] {
        sportScheduleSorted(slots.filter { $0.sport.lowercased() != sport.lowercased() } + days.map {
            SportSlot(id: $0.slotId, dayOfWeek: $0.dayOfWeek, time: $0.time, durationMin: $0.durationMin,
                      kind: $0.match ? "match" : "training",
                      location: $0.place.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0.place,
                      intensityLabel: $0.intensityLabel, sport: sport)
        })
    }

    public var chosen: Set<Int> { Set(days.map(\.dayOfWeek)) }
    public var varies: Bool { Self.differ(days) }

    /// The values a newly chosen day takes: the most frequent of the rows, else the first evening guess.
    public var common: SportPlanDay {
        var best = days.first
        var most = 0
        for d in days {
            let n = days.filter { $0.sameTerms(d) }.count
            if n > most { most = n; best = d }
        }
        return best ?? SportPlanDay(dayOfWeek: 0, time: "18:00", durationMin: 90)
    }

    /// Adds the day with the common values, or takes all of its rows away.
    public mutating func toggle(_ day: Int, falling: SportPlanDay? = nil) {
        if chosen.contains(day) {
            days.removeAll { $0.dayOfWeek == day }
        } else {
            let c = days.isEmpty ? (falling ?? common) : common
            days = Self.sorted(days + [SportPlanDay(dayOfWeek: day, time: c.time, durationMin: c.durationMin, match: c.match,
                                                    place: c.place, intensityLabel: c.intensityLabel)])
        }
    }

    /// Every day takes the same start, length, kind and place.
    public mutating func setAll(_ change: (inout SportPlanDay) -> Void) {
        days = Self.sorted(days.map { var d = $0; change(&d); return d })
    }

    /// Turning „Naponként más" off: the common values for every day.
    public mutating func level() {
        let c = common
        setAll { $0.time = c.time; $0.durationMin = c.durationMin; $0.match = c.match; $0.place = c.place }
        perDay = false
    }

    private static func sorted(_ d: [SportPlanDay]) -> [SportPlanDay] { d.sorted { ($0.dayOfWeek, $0.time) < ($1.dayOfWeek, $1.time) } }
    private static func differ(_ d: [SportPlanDay]) -> Bool { d.first.map { f in d.contains { !$0.sameTerms(f) } } ?? false }
}

/// What a plan collides with: the same minute of another sport (a skip is stored by day and time, so it must wait), or
/// an overlap that is only said.
public enum SportPlanClash: Equatable, Sendable {
    case sameStart(day: Int, time: String, with: SportKind)
    case overlap(day: Int, with: String)
    public var blocks: Bool { if case .sameStart = self { return true }; return false }
}

/// A weekly gym session beside the sports.
public struct SportPlanGym: Equatable, Sendable {
    public var dayOfWeek: Int
    public var time: String
    public var durationMin: Int
    public init(dayOfWeek: Int, time: String, durationMin: Int) { self.dayOfWeek = dayOfWeek; self.time = time; self.durationMin = durationMin }
}

private func planMinutes(_ t: String) -> Int { sportHour(t).map { Int(($0 * 60).rounded()) } ?? 0 }

public func sportPlanClash(_ plan: SportPlan, others: [SportSlot], gym: [SportPlanGym]) -> SportPlanClash? {
    let rest = others.filter { $0.sport.lowercased() != plan.sport.lowercased() }
    for d in plan.days {
        if let o = rest.first(where: { $0.dayOfWeek == d.dayOfWeek && planMinutes($0.time) == planMinutes(d.time) }) {
            return .sameStart(day: d.dayOfWeek, time: d.time, with: o.sportKind)
        }
    }
    for d in plan.days {
        let a = planMinutes(d.time), b = a + d.durationMin
        if let o = rest.first(where: { $0.dayOfWeek == d.dayOfWeek && planMinutes($0.time) < b && planMinutes($0.time) + $0.durationMin > a }) {
            return .overlap(day: d.dayOfWeek, with: o.sportKind.inSentence)
        }
        if gym.contains(where: { $0.dayOfWeek == d.dayOfWeek && planMinutes($0.time) < b && planMinutes($0.time) + $0.durationMin > a }) {
            return .overlap(day: d.dayOfWeek, with: "kondi")
        }
    }
    return nil
}

/// The shortest rest between this sport and that day's gym, in minutes, with the day it falls on.
public func sportPlanRest(_ plan: SportPlan, gym: [SportPlanGym]) -> (day: Int, minutes: Int)? {
    var best: (day: Int, minutes: Int)?
    for d in plan.days {
        let a = planMinutes(d.time), b = a + d.durationMin
        for g in gym where g.dayOfWeek == d.dayOfWeek {
            let gs = planMinutes(g.time), ge = gs + g.durationMin
            let gap = ge <= a ? a - ge : b <= gs ? gs - b : 0
            if best == nil || gap < best!.minutes { best = (d.dayOfWeek, gap) }
        }
    }
    return best
}
