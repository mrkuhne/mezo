import SwiftUI
import BoopCore
import BoopDesign

// The words and derived rows of the block builder's Porcelán face (rebuild row 21, mezo-r36n9.421.63). Pure: no view,
// no store. The rules themselves stay in `BlockBuilderModel`, `BlockDraft` and `EditorRules`.

/// One line of a proposal: „+1 · Fekvenyomás · kedd".
struct PBlokkChange: Identifiable, Equatable {
    let id: String
    let muscle: String
    let exercise: String
    let day: String
    let delta: Int
    var amount: String { "\(delta > 0 ? "+" : "−")\(abs(delta))" }
    /// The change said out loud: „Fekvenyomás, kedd: egy sorozattal több".
    var spoken: String { "\(exercise), \(day): \(abs(delta)) sorozattal \(delta > 0 ? "több" : "kevesebb")" }
}

enum PBlokkText {
    /// „3 hiányzik" · „2 túl sok" · „a sávban".
    static func verdict(fit: String, diff: Int) -> String {
        switch fit {
        case "below": "\(abs(diff)) hiányzik"
        case "above": "\(abs(diff)) túl sok"
        default: "a sávban"
        }
    }

    /// The page's one sentence about the week.
    static func headline(outside: Int) -> String {
        outside == 0 ? "Minden izom a sávjában" : "\(outside) izom kilóg a sávjából"
    }

    /// The exact set changes a proposal would make, each with its exercise and day; an edit whose row is gone is left out.
    @MainActor static func changes(_ model: BlockBuilderModel, muscle: String) -> [PBlokkChange] {
        guard let draft = model.draft else { return [] }
        return model.applicableEdits(muscle).compactMap { e in
            guard let day = draft.days[safe: e.dayIndex], let ex = day.exercises[safe: e.exerciseIndex] else { return nil }
            return PBlokkChange(id: "\(muscle)-\(ex.id)", muscle: muscle, exercise: ex.name, day: day.name.lowercased(), delta: e.delta)
        }
    }

    static func phase(_ phase: String) -> String {
        switch phase {
        case "MEV": "Alap"
        case "MAV": "Építés"
        case "MRV": "Csúcs"
        case "Deload": "Könnyű"
        default: phase
        }
    }

    /// Does this week carry techniques: the planner's own count when it sends one, else every loading week while on.
    static func techniqueWeek(_ w: WirePathWeek, enabled: Bool) -> Bool {
        if let n = w.techniques { return n > 0 }
        return enabled && w.phase != "Deload"
    }

    /// The day's counted sets per muscle, the most first.
    static func split(_ day: DraftDay) -> [(muscle: String, sets: Int)] {
        var counts: [String: Int] = [:]
        for e in day.exercises where e.counts { counts[e.muscle, default: 0] += e.sets }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    /// The range one step lighter (more reps) or heavier in the editor's list; nil at its ends.
    static func neighbour(min lo: Int, max hi: Int, up: Bool) -> RepRange? {
        let here = lo + hi
        return up ? RepRange.all.first { $0.min + $0.max > here } : RepRange.all.last { $0.min + $0.max < here }
    }

    /// The week the cards' sets stand for: the block's first, or the one running now (the server projects from there).
    static func baseWeek(_ path: [WirePathWeek]?, letter: BlockWeek? = nil, turn: BlockWeekTurn = .first) -> String {
        guard let letter else { return (path?.first?.week ?? 1) > 1 ? "ezen a héten" : "az első héten" }
        switch turn {
        case .first: return "az első \(letter.rawValue)\u{00A0}héten"
        case .now: return "ezen a héten"
        case .next: return "a következő \(letter.rawValue)\u{00A0}héten"
        case .over: return "\(letter.the)\u{00A0}héten"
        }
    }

    @MainActor static func baseWeek(_ model: BlockBuilderModel) -> String {
        baseWeek(model.shownPath, letter: model.shownWeek, turn: model.shownWeek.flatMap { model.draft?.turn(of: $0) } ?? .first)
    }

    /// The Monday a planned block moves to when its weeks start to alternate.
    static func movesTo(_ monday: String) -> String {
        "\((creditDay(monday) ?? monday).capitalizedFirst), hétfőn indul, mert a váltott hetek hétfőn kezdődnek."
    }

    /// „hétfő, péntek": the weekdays of some days, each once, in the week's order.
    static func weekdays(_ indices: [Int], _ days: [DraftDay]) -> String {
        indices.compactMap { days[safe: $0]?.name.lowercased() }.joined(separator: ", ")
    }

    /// „A hét: hétfő, péntek. B hét: szerda": where a workout stands.
    static func places(_ w: DraftWorkout, _ days: [DraftDay]) -> String {
        let named = BlockWeek.allCases.map { week in weekdays(w.days.filter { days[safe: $0]?.week == week }, days) }
        if named[0] == named[1], !named[0].isEmpty { return "\(named[0].capitalizedFirst) mindkét héten" }
        return BlockWeek.allCases.compactMap { week in
            let list = w.days.filter { days[safe: $0]?.week == week }
            return list.isEmpty ? nil : "\(week.title): \(weekdays(list, days))"
        }.joined(separator: ". ")
    }

    /// Where a muscle is trained: each day with its exercises for the muscle, in the week's order.
    static func trained(_ days: [DraftDay], muscle: String) -> [(day: Int, rows: [Int])] {
        days.indices.compactMap { d in
            let rows = days[d].exercises.indices.filter { days[d].exercises[$0].muscle == muscle }
            return rows.isEmpty ? nil : (d, rows)
        }
    }

    /// „bukásig" at 0, else „2 tartalék".
    static func reserve(_ rir: Int) -> (value: String, word: String) {
        rir == 0 ? ("0", "bukásig") : ("\(rir)", "tartalék")
    }

    static func technique(_ e: DraftExercise) -> String {
        if let lock = e.techniqueLockLabel { return lock }
        return switch (e.technique, e.challenge) {
        case (.none, false): "Technika vagy kihívás"
        case (.none, true): "Kihívás a végén"
        case (let t, false): t.name
        case (let t, true): "\(t.name) és kihívás"
        }
    }

    static func symbol(_ t: SetTechnique) -> String {
        switch t {
        case .none: "equal"
        case .restDrop, .topPause: "timer"
        case .drop: "drop.fill"
        case .myo: "bolt.fill"
        case .restPause: "hourglass"
        case .partials: "arrow.up.and.down"
        }
    }

    static func symbol(_ t: PlanAdvisor.Topic) -> String {
        switch t {
        case .week: "target"
        case .day: "square.stack.fill"
        case .time: "timer"
        case .effort: "flame.fill"
        case .weight: "dumbbell.fill"
        case .neighbour: "calendar"
        case .helpers: "figure.strengthtraining.traditional"
        }
    }

    static func symbol(_ s: BlockStyle) -> String {
        switch s {
        case .balanced: "target"
        case .volume: "square.stack.3d.up.fill"
        case .heavy: "dumbbell.fill"
        case .allout: "flame.fill"
        }
    }

    /// Why the muscle has this band, in his numbers (today's text, with commas for the dashes).
    static func bandReason(tier: MuscleTier, low: Int, high: Int, sport: Bool) -> String {
        let base = switch tier {
        case .maintain:
            "Tartás szinten vagy: heti \(low)–\(high) sorozat megtartja, amit eddig felépítettél, ha a súly marad. Ennél több most nem kell, kevesebbnél már veszíthetsz belőle."
        case .grow:
            "Építés szinten vagy: heti \(low) sorozattól nő az izom, \(high) fölött már inkább csak fáraszt."
        case .emphasize:
            "Hangsúly szinten vagy: heti \(low)–\(high) sorozat. Innen építjük a legtöbbet, a teteje az, amit egy héten még jól visel."
        }
        return base + (sport ? " A sport is terheli, ezért a sáv lejjebb van." : "")
    }

    static let proposalRule = "A javaslat a legkevesebb sorozatú gyakorlatot tölti fel először, és sosem tesz egy gyakorlatra ötnél, egy edzésen egy izomra nyolcnál több sorozatot."
    /// The dots, spoken: „. Te állítottad: ismétlés, tartalék".
    static func ownValues(_ overrides: Set<String>) -> String {
        let own = [("workingSets", "sorozat"), ("repRange", "ismétlés"), ("targetRir", "tartalék")].filter { overrides.contains($0.0) }.map(\.1)
        return own.isEmpty ? "" : ". Te állítottad: \(own.joined(separator: ", "))"
    }

    static let proposalLocked = "Ma ennél többet nem igazíthatok: a javaslat a most futó edzésed napját érintené. Utána újra megnézem."
    static let proposalNeedsNew = "Ehhez új gyakorlat kell: a meglévők már tele vannak."

    /// „Hétfő 7 · Csütörtök 5" as a weekday-keyed count, for the seven-day row.
    static func byWeekday(_ m: WireMuscleEvaluation, days: [DraftDay]) -> [Int: Int] {
        var out: [Int: Int] = [:]
        for s in m.spread where s.sets > 0 {
            if let w = days[safe: s.dayIndex]?.weekdayIndex { out[w, default: 0] += s.sets }
        }
        return out
    }
}
