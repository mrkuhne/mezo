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
        self.perDay = perDay ?? (Self.differ(days) || Set(days.map(\.dayOfWeek)).count < days.count)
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
    /// The same sport twice on one day: its rows always need their own start, so „Naponként más" cannot be turned off.
    public var twiceADay: Bool { chosen.count < days.count }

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

    /// Turning „Naponként más" off: the common values for every day. Two rows on one day would become one: nothing happens.
    public mutating func level() {
        guard !twiceADay else { return }
        let c = common
        setAll { $0.time = c.time; $0.durationMin = c.durationMin; $0.match = c.match; $0.place = c.place }
        perDay = false
    }

    private static func sorted(_ d: [SportPlanDay]) -> [SportPlanDay] { d.sorted { ($0.dayOfWeek, $0.time) < ($1.dayOfWeek, $1.time) } }
    private static func differ(_ d: [SportPlanDay]) -> Bool { d.first.map { f in d.contains { !$0.sameTerms(f) } } ?? false }
}

/// What a session collides with: the same minute of a sport (a skip is stored by day and time, so it must wait), or an
/// overlap that is only said.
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

/// A session as minutes of the week. The week goes round: Sunday night runs into Monday morning.
private struct WeekSpan {
    static let week = 7 * 1440
    let day: Int, time: String, start: Int, length: Int
    /// nil = gym.
    let sport: SportKind?

    init(day: Int, time: String, length: Int, sport: SportKind?) {
        self.day = min(6, max(0, day)); self.time = time; self.length = length; self.sport = sport
        start = self.day * 1440 + (sportHour(time).map { Int(($0 * 60).rounded()) } ?? 0)
    }
    /// Minutes from this one's start forward to the other's.
    private func ahead(_ o: WeekSpan) -> Int { ((o.start - start) % Self.week + Self.week) % Self.week }
    func overlaps(_ o: WeekSpan) -> Bool { ahead(o) < length || o.ahead(self) < o.length }
    /// The free time between the two, whichever comes first; 0 when they overlap.
    func gap(_ o: WeekSpan) -> Int { overlaps(o) ? 0 : min(ahead(o) - length, o.ahead(self) - o.length) }
}

private func spans(_ p: SportPlan) -> [WeekSpan] { p.days.map { WeekSpan(day: $0.dayOfWeek, time: $0.time, length: $0.durationMin, sport: p.kind) } }
private func spans(_ s: [SportSlot]) -> [WeekSpan] { s.map { WeekSpan(day: $0.dayOfWeek, time: $0.time, length: $0.durationMin, sport: $0.sportKind) } }
private func spans(_ g: [SportPlanGym]) -> [WeekSpan] { g.map { WeekSpan(day: $0.dayOfWeek, time: $0.time, length: $0.durationMin, sport: nil) } }

/// The first thing that matters: a shared start first, then an overlap, in the order of `a`.
private func clash(_ a: [WeekSpan], _ b: [WeekSpan]) -> SportPlanClash? {
    for x in a { if x.sport != nil, let o = b.first(where: { $0.sport != nil && $0.start == x.start }) { return .sameStart(day: x.day, time: x.time, with: o.sport!) } }
    for x in a { if let o = b.first(where: { x.overlaps($0) }) { return .overlap(day: x.day, with: o.sport?.inSentence ?? "kondi") } }
    return nil
}

/// A sport's week against the other sports, the gym, and its own other rows.
public func sportPlanClash(_ plan: SportPlan, others: [SportSlot], gym: [SportPlanGym]) -> SportPlanClash? {
    let own = spans(plan)
    let beside = clash(own, spans(others.filter { $0.sport.lowercased() != plan.sport.lowercased() }) + spans(gym))
    if let beside, beside.blocks { return beside }
    let twice = own.indices.lazy.compactMap { clash([own[$0]], Array(own[($0 + 1)...])) }
    return twice.first(where: \.blocks) ?? beside ?? twice.first
}

/// The gym's start times against the sports of the week: only ever a warning.
public func sportGymClash(_ gym: [SportPlanGym], slots: [SportSlot]) -> SportPlanClash? { clash(spans(gym), spans(slots)) }

/// A one-off event against what stands on that weekday.
public func sportEventClash(_ e: SportEvent, slots: [SportSlot], gym: [SportPlanGym]) -> SportPlanClash? {
    guard let day = sportLegacyWeekday(e.date) else { return nil }
    return clash([WeekSpan(day: day, time: e.time, length: e.durationMin, sport: e.sportKind)], spans(slots) + spans(gym))
}

/// The shortest rest between this sport and the gym, in minutes, with the sport's day; the next morning counts too.
/// nil when a whole day or more lies between them everywhere.
public func sportPlanRest(_ plan: SportPlan, gym: [SportPlanGym]) -> (day: Int, minutes: Int)? {
    var best: (day: Int, minutes: Int)?
    for s in spans(plan) {
        for g in spans(gym) {
            let gap = s.gap(g)
            if gap < 1440, best == nil || gap < best!.minutes { best = (s.day, gap) }
        }
    }
    return best
}

/// When a session ends, past midnight too: 21:30 and 42 minutes is 22:12.
public func sportEndTime(_ time: String, after minutes: Int) -> String {
    let t = ((sportHour(time).map { Int(($0 * 60).rounded()) } ?? 0) + minutes) % 1440
    return String(format: "%02d:%02d", t / 60, t % 60)
}
