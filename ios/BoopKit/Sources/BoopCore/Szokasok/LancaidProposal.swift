import Foundation

/// One habit in the Rutin's „Láncaid" proposal: one he already has (`isNew == false`) or a core one to add.
public struct SzProposedHabit: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String { metric + "|" + title }
    public var metric: String
    public var title: String
    public var isNew: Bool
    public init(metric: String, title: String, isNew: Bool) { self.metric = metric; self.title = title; self.isNew = isNew }
}

/// The Rutin's „Láncaid" step (spec §4.8): the two chains the goal asks for. His own habits stay, only the missing core
/// ones are added, never past five a chain. All core habits tick themselves from his data.
public enum LancaidProposal {
    /// Waking and going to bed are not chain habits (owner 2026-12-11): the Alvás room and the Rutin's sleep times own them.
    static let morningCore = ["weight_logged_today", "breakfast_protein"]
    static let eveningCore = ["no_stim_after", "last_meal_before"]

    /// `resting`: readings of habits he paused — never offered again as new.
    public static func make(goal: RutinGoal, existing: [SzChainView], resting: Set<String> = [])
        -> (morning: [SzProposedHabit], evening: [SzProposedHabit]) {
        let gaining = goal == .leanBulk || goal == .bulk          // the kitchen does not close on a surplus
        let evening = gaining ? eveningCore.filter { $0 != "last_meal_before" } : eveningCore
        return (merge(existing.first { $0.daypart == "MORNING" }, core: morningCore, resting: resting),
                merge(existing.first { $0.daypart == "EVENING" }, core: evening, resting: resting))
    }

    private static func merge(_ chain: SzChainView?, core: [String], resting: Set<String>) -> [SzProposedHabit] {
        let have = chain?.habits ?? []
        var out = have.map { SzProposedHabit(metric: $0.derived ? $0.metric : "manual", title: $0.title, isNew: false) }
        let present = Set(have.filter(\.derived).map(\.metric)).union(resting)
        for m in core where !present.contains(m) && out.count < HabitChains.cap {
            out.append(SzProposedHabit(metric: m, title: name(m), isNew: true))
        }
        return out
    }

    /// What the approve creates from his answer; nil when he skipped or nothing is new.
    public static func plan(choice: LancaidChoice?, goal: RutinGoal, existing: [SzChainView], resting: Set<String> = []) -> LancaidPlan? {
        let p: LancaidPlan
        switch choice {
        case .skip?: return nil
        case .edited(let m, let e)?: p = LancaidPlan(morning: m, evening: e)
        case .accept?, nil:
            let made = make(goal: goal, existing: existing, resting: resting)
            p = LancaidPlan(morning: made.morning, evening: made.evening)
        }
        return p.hasNew ? p : nil
    }

    static func name(_ metric: String) -> String {
        SzDraftTick.derivedNames.first { $0.metric == metric }?.name ?? metric
    }
}

/// The chains the Rutin's „Láncaid" step asks for, as they are created after the approve (and kept until done).
public struct LancaidPlan: Codable, Equatable, Sendable {
    public var morning: [SzProposedHabit]
    public var evening: [SzProposedHabit]
    public init(morning: [SzProposedHabit], evening: [SzProposedHabit]) { self.morning = morning; self.evening = evening }
    public var hasNew: Bool { (morning + evening).contains(where: \.isNew) }
}
