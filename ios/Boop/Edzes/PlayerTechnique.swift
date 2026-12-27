import SwiftUI
import BoopCore
import BoopDesign

// MARK: - The technique and the challenge in the player (mezo-r36n9.84)

// The pieces the active workout adds for an intensity technique (spec 2026-11-17 §6.10, the round-7 simulator spike
// on `spike/boop-blokk-epito`, dressed in the player's dark look):
//
//   • the exercise head says up front what is special about it today — a technique pill, a „KIHÍVÁS" pill;
//   • when the technique set is current, a **step card** says what to do, one line per step („1 · bukásig",
//     „2 · 30 mp pihenő", „3 · 42,5 kg, ugyanannyi"), the current one lit, the short rest counting down in it;
//   • the half reps are **their own moment** after the last full set: a counter, the number to beat, done.
//
// The marks and the challenge's yellow are the block builder's own (`PlanMark`, `planWarn`), so a technique looks the
// same where it is set and where it is lifted. Gold stays the record's: a beaten half-rep best is a record.

/// The mark of a technique, the same as in the builder.
func techniqueMark(_ t: SetTechnique) -> PlanMark.Kind {
    switch t {
    case .none: .keep
    case .restDrop: .timer
    case .drop: .drop
    case .myo, .restPause: .myo
    case .partials: .partials
    case .topPause: .timer
    }
}

/// What the step card says, line by line, for one technique set. Built from the server's own prescription, so a
/// different drop percent or rest in the config reads right without a client change.
enum TechniqueLines {
    /// The lines, and which one is current. `run` is nil before the main part is done.
    static func lines(plan: PrescribedSet, run: TechniqueRun?) -> (lines: [String], current: Int) {
        guard let technique = plan.technique else { return ([], 0) }
        var lines = [mainLine(plan)]
        var current = 0
        switch technique {
        case .myo, .restPause:
            // Four identical mini-sets would be eight lines; they read as one rest and one repeating step.
            let minis = plan.legs.filter { $0.kind == .mini }
            guard let mini = minis.first else { break }
            if mini.restBeforeSec > 0 { lines.append("\(mini.restBeforeSec) mp pihenő") }
            let range = mini.minReps.map { "\($0)–\(mini.reps ?? $0)" } ?? "\(mini.reps ?? 4)"
            let done = run.map { $0.legs.filter { $0.kind == .mini }.count } ?? 0
            lines.append("\(range) ismétlés · \(min(done + 1, minis.count)). / \(minis.count) mini szett")
            // The challenge after the myo set (owner 2026-11-19: a technique and the challenge on one exercise).
            if plan.legs.last?.kind == .partials { lines.append(legLine(plan.legs.last!, main: nil)) }
            if let run {
                let resting = run.restEndsAt.map { $0 > Date() } ?? false
                if run.next?.kind == .partials { current = lines.count - 1 }
                else { current = mini.restBeforeSec > 0 ? (resting ? 1 : 2) : 1 }
            }
        default:
            var stepIndex: [Int] = []          // the line each leg's own step sits on
            var restIndex: [Int] = []
            for leg in plan.legs {
                if leg.restBeforeSec > 0 { restIndex.append(lines.count); lines.append("\(leg.restBeforeSec) mp pihenő") }
                else { restIndex.append(-1) }
                stepIndex.append(lines.count)
                lines.append(legLine(leg, main: run?.main))
            }
            if let run, plan.legs.indices.contains(run.at) {
                let i = run.at
                let resting = run.restEndsAt.map { $0 > Date() } ?? false
                current = resting && restIndex[i] >= 0 ? restIndex[i] : stepIndex[i]
            }
        }
        return (lines, current)
    }

    static func mainLine(_ plan: PrescribedSet) -> String {
        if plan.technique == .partials { return "Az utolsó teljes sorozat" }
        switch plan.targetRIR {
        case 0?: return "Bukásig"
        case let r?: return "Majdnem bukásig · \(r) tartalék"
        case nil: return "Bukásig"
        }
    }

    static func legLine(_ leg: PrescribedLeg, main: SessionSet?) -> String {
        switch leg.kind {
        case .drop:
            let kg = main.map { WorkoutSession.legDefaults(leg, main: $0, plannedKg: nil).kg } ?? leg.weightKg
            let weight = kg.map { nkKg($0) } ?? "\(leg.dropPercent ?? 30)%-kal kevesebb súly"
            return leg.toFailure ? "\(weight), újra bukásig" : "\(weight), ugyanannyi"
        case .mini:
            return "\(leg.reps ?? 4) ismétlés"
        case .partials:
            return "Kihívás: félismétlések, amennyi megy"
        }
    }

    /// The one line under a set row that says what the technique adds — planned or done.
    static func rowNote(plan: PrescribedSet?, logged: SessionSet?) -> String? {
        if let logged, let t = logged.technique {
            if t == .topPause { return t.name }
            let legs = logged.legs ?? []
            if t == .partials { return "+ \(logged.partials ?? 0) félismétlés" }
            let steps = legs.filter { $0.kind != .partials }
            let half = logged.partials.map { " · + \($0) félismétlés" } ?? ""
            if steps.isEmpty { return "\(t.name.lowercased()) · megállt a főrész után\(half)" }
            let parts = steps.map { leg in
                [leg.weightKg.map { WorkoutPlayer.plain($0) }, leg.reps.map { "\($0)" }]
                    .compactMap { $0 }.joined(separator: " × ")
            }
            return "\(t.name.lowercased()) · \(parts.joined(separator: " · "))\(half)"
        }
        guard let plan, (plan.isTechnique || plan.technique == .topPause), let t = plan.technique else { return nil }
        if t == .topPause { return t.name }
        if t == .partials { return "utána félismétlések, amennyi megy" }
        let then = plan.legs.last?.kind == .partials ? ", utána a kihívás" : ""
        return "\(t.name.lowercased()) az utolsó sorozaton\(then)"
    }
}

/// A vertical wheel for the half reps (owner 2026-12-08) — the count big in the middle, two faint steps above (fewer) and below
/// (more); dragging up brings the higher numbers in, a tap on a faint one takes it.
enum PartialsWheel {

    /// Drag up (negative height) for more, one step per row, never below 0.
    nonisolated static func count(start: Int, dragHeight: CGFloat, rowHeight: CGFloat) -> Int {
        max(0, start - Int((dragHeight / rowHeight).rounded()))
    }

}
