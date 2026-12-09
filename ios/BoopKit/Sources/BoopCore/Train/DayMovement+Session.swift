import Foundation

extension MovementBlock {

    /// The gym block the closing ceremony shows at once, from the frozen session (`mezo-r36n9.326` S2). The
    /// comparison, effort and heart rate come only with the server's block; a watch energy says „az órád mérte”
    /// (no device) until then. The session carries no name, so the caller passes the day's title.
    public static func gym(session: WorkoutSession, energy: WorkoutEnergy?, closedAt: Date,
                           title: String? = nil) -> MovementBlock {
        let result = WorkoutResult(session)
        let volume = Int(session.loggedSets.reduce(0.0) { $0 + ($1.kg ?? 0) * Double($1.reps) }.rounded())
        let exercises: [Exercise] = session.all.compactMap { e in
            let working = e.logged.filter { $0.kind != .warmup }
            guard !working.isEmpty else { return nil }
            return Exercise(name: e.name, muscle: e.muscle, record: working.contains { $0.verdict == .record },
                            sets: working.map { .init(weightKg: $0.kg, reps: $0.reps) })
        }
        let seconds = max(0, closedAt.timeIntervalSince(session.startedAt))
        return MovementBlock(
            id: "gym:\(session.ref.uuidString)", kind: .gym, title: title, startAt: session.startedAt, endAt: closedAt,
            minutes: Int((seconds / 60).rounded()),
            energy: energy.map { Energy(kcal: $0.kcal, source: $0.source == .watch ? .watch : .estimate) },
            stars: result.stars, verdict: result.stars == nil ? nil : result.verdict,
            volumeKg: volume > 0 ? volume : nil, exercises: exercises)
    }
}
