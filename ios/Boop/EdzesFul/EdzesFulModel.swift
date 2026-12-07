import Foundation

/// What the new Edzés tab shows (spec 2026-12-07 §5.6, `mezo-r36n9.288.6`) — plain values, built by `EdzesRoom` from
/// its own stores (today's workout, the block, the week's done days, the mezociklus list) and the sport stores
/// (the week of both layers, the six-week load). The view draws only this; it never fetches.
struct EdzesFulModel: Equatable {
    var week: [EdzesFulDay]
    var today: EdzesFulToday
    /// The running mezociklus, or nil when none runs (the „Mezociklus építése / indítása" card shows instead).
    var mezo: EdzesFulMezo?
    var sport: EdzesFulSport
    var load: EdzesFulLoad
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
    var accessibility: String
}

struct EdzesFulToday: Equatable {
    enum Kind: Equatable { case workout, potlas, done, rest, sport, none, loading, unreachable }
    enum Primary: Equatable { case start, resume, result, none }
    var kind: Kind
    var label: String
    var title: String
    var line: String?
    var minutes: Int?
    var exercises: Int?
    var workingSets: Int?
    var primary: Primary
    /// 0…1 while a workout runs.
    var progress: Double?
    var preview: [EdzesFulExercise]
    var canPickOtherDay: Bool
    var canTakeToday: Bool
}

struct EdzesFulExercise: Equatable, Identifiable {
    var id: String
    var name: String
    var detail: String
    var done: Bool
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

struct EdzesFulLoad: Equatable {
    struct Week: Equatable, Identifiable {
        var id: String { weekStart }
        var weekStart: String
        var label: String
        var gym: Int
        var sport: Int
        var isCurrent: Bool
        var total: Int { gym + sport }
    }
    var weeks: [Week]
    /// „Ezen a héten eddig 1 640 · az előző négy hét átlaga 2 100".
    var note: String?
}

/// What the tab can do — each one an existing flow of the Edzés room.
struct EdzesFulActions {
    var start: () -> Void = {}
    var result: () -> Void = {}
    var otherDay: () -> Void = {}
    var takeToday: () -> Void = {}
    var openMezo: () -> Void = {}
    var buildOrStart: () -> Void = {}
    var openSport: () -> Void = {}
    var logSport: () -> Void = {}
    var openExercises: () -> Void = {}
    var openHistory: () -> Void = {}
    var openYear: () -> Void = {}
    var openSettings: () -> Void = {}
    var openRecords: () -> Void = {}
}
