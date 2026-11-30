import Foundation

// The result of a closed workout: stars, verdict and muscle rows (mezo-r36n9.240, spec 2026-11-30 §4.3).
//
// Pure and computed on the phone, so it works offline. Nothing is stored: the review builds it again from the same
// saved session, which is why the stars match.

/// One row of the worked muscles, under the name he reads.
public struct WorkoutMuscleRow: Equatable, Sendable {
    public let name: String
    public let sets: Int
    /// Against the top row, 0…1.
    public let level: Double
    public init(name: String, sets: Int, level: Double) { self.name = name; self.sets = sets; self.level = level }
}

public struct WorkoutResult: Equatable, Sendable {
    /// How much of the plan was done, 0…1; `nil` when no set counts.
    public let ratio: Double?
    /// 0.5…5 in halves; `nil` when no set counts.
    public let stars: Double?
    public let verdict: String

    public init(_ session: WorkoutSession) {
        ratio = Self.ratio(of: session)
        // The tiny nudge absorbs floating-point error, so a ratio exactly on a limit (0.95) still rounds up.
        stars = ratio.map { max(0.5, ($0 * 10 + 1e-9).rounded() / 2) }
        verdict = Self.verdict(for: stars)
    }

    /// Logged sets by displayed name, skipped exercises included, so two keys with the same name make one row.
    public static func muscleRows(_ session: WorkoutSession, name: (String) -> String) -> [WorkoutMuscleRow] {
        var sets: [String: Int] = [:]
        for exercise in session.all {
            sets[name(exercise.muscle), default: 0] += exercise.logged.count { $0.kind != .warmup }
        }
        guard let top = sets.values.max(), top > 0 else { return [] }
        let hungarian = Locale(identifier: "hu_HU")
        return sets.filter { $0.value > 0 }
            .sorted { a, b in
                a.value == b.value ? a.key.compare(b.key, locale: hungarian) == .orderedAscending : a.value > b.value
            }
            .prefix(5)
            .map { WorkoutMuscleRow(name: $0.key, sets: $0.value, level: Double($0.value) / Double(top)) }
    }

    /// The mean of the set, reps and weight shares. Each is capped at 1; one with nothing to aim for is left out.
    /// Skipped exercises are neutral, and only the main part of a set counts (a technique's steps are in `legs`).
    private static func ratio(of session: WorkoutSession) -> Double? {
        var sets = Share(), reps = Share(), weight = Share()
        for exercise in session.all where !exercise.skipped {
            let e = withoutWarmups(exercise)
            for i in 0..<e.setCount {
                let done = e.logged.indices.contains(i) ? e.logged[i] : nil
                sets.add(done: done == nil ? 0 : 1, target: 1)
                guard let plan = e.plan(at: i), let targetReps = plan.targetReps, targetReps > 0 else { continue }
                let doneReps = Double(done?.reps ?? 0)
                reps.add(done: doneReps, target: Double(targetReps))
                guard let targetKg = plan.targetKg, targetKg > 0 else { continue }
                weight.add(done: (done?.kg ?? 0) * doneReps, target: targetKg * Double(targetReps))
            }
        }
        guard sets.done > 0 else { return nil }
        let shares = [sets, reps, weight].compactMap(\.value)
        return shares.reduce(0, +) / Double(shares.count)
    }

    /// A session saved by an older build may still hold warm-ups. They go before any slot is read, and the special
    /// set's saved place moves back by the ones logged before it.
    private static func withoutWarmups(_ exercise: SessionExercise) -> SessionExercise {
        var e = exercise
        if let at = e.specialAt { e.specialAt = at - e.logged.prefix(at).count { $0.kind == .warmup } }
        e.logged.removeAll { $0.kind == .warmup }
        e.planned.removeAll { $0.kind == .warmup }
        return e
    }

    private static func verdict(for stars: Double?) -> String {
        guard let stars else { return "Rögzítve." }
        switch stars {
        case 5...: return "Hibátlan nap."
        case 4...: return "Erős nap."
        case 3...: return "Rendben volt."
        case 1.5...: return "Elindult."
        default: return "Ez is számít."
        }
    }

    private struct Share {
        var done = 0.0, target = 0.0
        mutating func add(done: Double, target: Double) { self.done += done; self.target += target }
        var value: Double? { target > 0 ? min(1, done / target) : nil }
    }
}
