import BoopCore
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
    var today: EdzesFulToday
    /// The running mezociklus, or nil when none runs (the „Mezociklus építése / indítása" card shows instead).
    var mezo: EdzesFulMezo?
    /// Kardió and Izom terhelés this week against the band of the past weeks (owner round 4, the Bevel-style gauges).
    var loads: [EdzesFulLoad]
    var muscles: [EdzesFulMuscle]
    /// Whether `muscles` come from the recovery answer; while it is missing they are the week's load only.
    var musclesFromRecovery = false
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

struct EdzesFulToday: Equatable {
    enum Kind: Equatable { case workout, potlas, done, rest, sport, none, loading, unreachable, past, future }
    enum Primary: Equatable { case start, resume, result, none }
    var kind: Kind
    var label: String
    var title: String
    /// One quiet sentence when there are no facts (rest day, done, no plan).
    var line: String?
    var primary: Primary
    /// 0…1 while a workout runs.
    var progress: Double?
    var canPickOtherDay: Bool
    var canTakeToday: Bool
    /// Where it sits in the mezociklus („3. hét · 2. nap"), shown at the head's right.
    var badge: String? = nil
    /// The muscles it works („Mell, hát, váll").
    var focus: String? = nil
    /// Start time, length, exercise count — each a value with its small label (owner round 5: tagolt, strukturált).
    var facts: [EdzesFulFact] = []
    /// The day had a done workout (logged or watch-only): the card offers the „Aznapi mozgás” page (mezo-r36n9.326).
    var movement: Bool = false
    /// The back link's words when they are not „Mégis a mai napot csinálom" (Boop's workout: back to the planned one).
    var takeTodayLabel: String? = nil
    /// The day's picture („mell", „lab" …, `TrainScene`); nil = the plain lift.
    var scene: String? = nil
}

struct EdzesFulFact: Equatable, Identifiable {
    var id: String { label }
    var icon: String
    var value: String
    var label: String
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
    /// „A hét" in a block with alternating weeks; nil otherwise.
    var letter: String? = nil
}

/// One training-load gauge: this week's load against the band the past four weeks set.
struct EdzesFulLoad: Equatable, Identifiable {
    enum Status: Equatable { case calibrating, low, optimal, high }
    var id: String { title }
    var title: String
    var status: Status
    var value: Int
    /// The optimal band and the scale's top.
    var low: Int
    var high: Int
    var top: Int
    var accessibility: String
    /// While `calibrating`: the earlier weeks with a load, of the `weeksNeeded` the usual band needs (mezo-r36n9.526).
    var learnedWeeks: Int? = nil
    static let weeksNeeded = 3
}

/// One muscle group's load this week, gym and sport together (the server's body read, `SportBodyWeek`).
struct EdzesFulMuscle: Equatable, Identifiable {
    var id: String { name }
    var name: String
    /// The body-map tokens of the group (drawn on the small body).
    var tokens: [String]
    /// 0…1 how used up the muscle is now (1 − rested); the rest of the bar is the rested part.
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
        /// The day (yyyy-MM-dd) and the sport's wire kind — what the Porcelán day card reads for that day's sport.
        var date: String? = nil
        var kind: String? = nil
        /// What the check logs: this day's own session.
        var planned: SportLogDay? = nil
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
    var logSport: (SportLogDay?) -> Void = { _ in }
    var customWorkout: () -> Void = {}
    var customSport: () -> Void = {}
    var calendar: () -> Void = {}
    var pickDay: (String) -> Void = { _ in }
    var openSettings: () -> Void = {}
    var openScore: () -> Void = {}
    var movement: () -> Void = {}
}
