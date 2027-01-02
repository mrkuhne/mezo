import SwiftUI
import BoopCore
import BoopDesign

// „Heti keret" (mezo-r36n9.113, spike screens 2 and 4b): a week's sets against what fits in the training days × the
// session minutes, split by tier colour, with the Hangsúly counter. Every number is the server's budget: the builder
// shows the heaviest week (its tier split read off the evaluation's peak week), the new-block intake the first week
// (the week the candidate filter judges, its tier split from the lead candidate's weekly sets).

struct PlanBudget: Equatable {
    let capacity: Int
    let used: Int
    /// The week the muscle cards show; the bar and the limit speak for `used`.
    let base: Int
    let emphasizeMax: Int
    /// Sets of the week the keret speaks for, by tier (Hangsúly · Építés · Tartás).
    let emphasize: Int, grow: Int, maintain: Int
    let minutes: Int
    let days: Int
    /// Hangsúly muscles as the screen shows them (the budget may lag an edit by one refresh).
    let emphasizeCount: Int
    /// No one-tier raise fits any more.
    let full: Bool
    /// Which week the numbers are: the builder's heaviest week, the intake's first.
    let week: String

    /// The builder's keret: the peak loading week. nil without a capacity (no minutes target): the keret is not shown.
    init?(_ budget: WireBudget?, evaluation: WireEvaluation?, tier: (String) -> MuscleTier, minutes: Int?, days: Int, emphasized: Int? = nil,
          path: [WirePathWeek]? = nil, letter: BlockWeek? = nil, turn: BlockWeekTurn = .first) {
        guard let budget, let capacity = budget.capacitySets, let minutes else { return nil }
        let weeks = path ?? evaluation?.path ?? []
        let peak = weeks.filter { $0.phase.lowercased() != "deload" }.max { $0.total < $1.total }
        // No more of this letter comes (the light last week, mezo-r36n9.623): the server's path still holds the weeks that
        // are over, so the keret counts the days on screen and names no heavier week.
        let over = letter != nil && turn == .over
        let now = Dictionary((evaluation?.muscles ?? []).map { ($0.muscle, $0.weeklySets) }, uniquingKeysWith: +)
        var by: [MuscleTier: Int] = [:]
        for (muscle, sets) in over ? now : peak?.muscles ?? [:] { by[tier(muscle), default: 0] += sets }
        let used = over ? now.values.reduce(0, +) : letter == nil ? budget.usedSets : (peak?.total ?? budget.usedSets)
        self.init(capacity: capacity, used: used, base: over ? used : weeks.first?.total ?? used, emphasizeMax: budget.emphasizeMax, by: by, minutes: minutes,
                  days: days, emphasizeCount: emphasized ?? budget.emphasizeCount,
                  full: !over && (budget.raiseCost.values.filter { $0 > 0 }.min() ?? .max) > capacity - used,
                  week: "a legnehezebb \(letter.map { "\($0.rawValue)\u{00A0}" } ?? "")héten")
    }

    /// The new-block intake's keret (mezo-r36n9.113): week 1 of the lead candidate, consistent with the candidate
    /// filter. Full when the server found no muscle whose one-tier raise still offers a candidate.
    init?(intake: WireIntakeBudget?, evaluation: WireEvaluation?, tier: (String) -> MuscleTier, minutes: Int, days: Int, emphasized: Int) {
        guard let intake, let capacity = intake.capacitySets else { return nil }
        var by: [MuscleTier: Int] = [:]
        for m in evaluation?.muscles ?? [] { by[tier(m.muscle), default: 0] += m.weeklySets }
        self.init(capacity: capacity, used: intake.usedSets, base: intake.usedSets, emphasizeMax: intake.emphasizeMax, by: by, minutes: minutes,
                  days: days, emphasizeCount: emphasized,
                  full: !intake.raiseAllowed.isEmpty && !intake.raiseAllowed.values.contains(true), week: "az első héten")
    }

    private init(capacity: Int, used: Int, base: Int, emphasizeMax: Int, by: [MuscleTier: Int], minutes: Int, days: Int,
                 emphasizeCount: Int, full: Bool, week: String) {
        self.capacity = capacity
        self.used = used
        self.base = base
        self.emphasizeMax = emphasizeMax
        emphasize = by[.emphasize] ?? 0
        grow = by[.grow] ?? 0
        maintain = by[.maintain] ?? 0
        self.minutes = minutes
        self.days = days
        self.emphasizeCount = emphasizeCount
        self.full = full
        self.week = week
    }

    var over: Bool { used > capacity }
}

