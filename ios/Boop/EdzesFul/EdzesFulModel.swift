import Foundation

/// What the new Edzés tab shows (spec 2026-12-07 §5.6, owner round 2 of the spike, `mezo-r36n9.288.6`) — plain values,
/// built from the Edzés room's stores (today's workout, the block, the week's done days, the mezociklus list), the
/// brief (the Terhelés score and its target band) and the sport stores (the week of both layers, the body's muscles).
/// The view draws only this; it never fetches.
struct EdzesFulModel: Equatable {
    /// „Ma" / „Tegnap" / „Kedd" and the full date under it.
    var dayTitle: String
    var dateLine: String
    var week: [EdzesFulDay]
    var load: EdzesFulLoadRing
    var today: EdzesFulToday
    /// The running mezociklus, or nil when none runs (the „Mezociklus építése / indítása" card shows instead).
    var mezo: EdzesFulMezo?
    var muscles: [EdzesFulMuscle]
    var sport: EdzesFulSport
    /// The age of a cached answer („2 órája"), nil when fresh.
    var ageText: String?
}

/// One day of the week strip.
struct EdzesFulDay: Equatable, Identifiable {
    enum Mark: Equatable { case done, planned, missed, rest }
    var id: String { date }
    var date: String
    /// „H", „K", „Sze" …
    var letter: String
    /// The day of the month.
    var number: String
    var gym: Mark
    var sport: Mark
    var isToday: Bool
    var isSelected: Bool
    var accessibility: String
}

/// The day's Terhelés against its target band (the S2 score, spec §10); nil percent = no data, never 0.
struct EdzesFulLoadRing: Equatable {
    var percent: Int?
    /// The band in percent, nil while learning / unknown.
    var band: ClosedRange<Int>?
    /// „Mai cél: 45–75 %" / „Tanulom a célodat".
    var target: String
    /// One line on what it means today („Regeneráció 78 % — jó nap egy kemény edzésre").
    var line: String
}

struct EdzesFulToday: Equatable {
    enum Kind: Equatable { case workout, potlas, done, rest, sport, none, loading, unreachable, past, future }
    enum Primary: Equatable { case start, resume, result, none }
    var kind: Kind
    var label: String
    var title: String
    /// „kb. 62 perc · 17:30".
    var line: String?
    var primary: Primary
    /// 0…1 while a workout runs.
    var progress: Double?
    var canPickOtherDay: Bool
    var canTakeToday: Bool
}

struct EdzesFulMezo: Equatable {
    var title: String
    var split: String?
    var week: Int
    var weeks: Int
    /// Bar height per week, 0…1, and its phase name; the current one lit.
    var loads: [Double]
    var phases: [String]
    var dateText: String
}

/// One muscle group's load this week, gym and sport together (the server's body read, `SportBodyWeek`).
struct EdzesFulMuscle: Equatable, Identifiable {
    var id: String { name }
    var name: String
    /// 0…1+ of a full week for that muscle; over 1 = more than the usual top.
    var level: Double
    var gymShare: Int
    var sportShare: Int
    var accessibility: String
}

struct EdzesFulSport: Equatable {
    struct Row: Equatable, Identifiable {
        var id: String
        var name: String
        var when: String
        var done: Bool
        var detail: String?
    }
    var rows: [Row]
    var done: Int
    var planned: Int
}

/// What the tab can do — each one an existing flow of the Edzés room, or one of the two new pages.
struct EdzesFulActions {
    var start: () -> Void = {}
    var result: () -> Void = {}
    var otherDay: () -> Void = {}
    var takeToday: () -> Void = {}
    var openMezo: () -> Void = {}
    var buildOrStart: () -> Void = {}
    var openSport: () -> Void = {}
    var logSport: () -> Void = {}
    var customWorkout: () -> Void = {}
    var customSport: () -> Void = {}
    var weekPlan: () -> Void = {}
    var calendar: () -> Void = {}
    var pickDay: (String) -> Void = { _ in }
    var openSettings: () -> Void = {}
    var openScore: () -> Void = {}
}
