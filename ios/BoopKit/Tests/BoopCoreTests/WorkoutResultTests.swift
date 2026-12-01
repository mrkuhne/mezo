import Foundation
import Testing
@testable import BoopCore

/// The stars, verdict and muscle rows of a closed workout (`mezo-r36n9.240`, spec 2026-11-30 §4.3).
struct WorkoutResultTests {
    typealias Plan = (kg: Double?, reps: Int?)
    typealias Done = (kg: Double?, reps: Int)

    /// One exercise as a test describes it: its plan, what was done, and what happened to it in the gym.
    struct Row {
        var sets: [PrescribedSet]
        var done: [Done]
        var muscle: String
        var skip: Bool
        /// Sets added (+) or dropped (−) before the first one is done.
        var adjust: Int
        let id = UUID()

        var planned: PlannedExercise {
            PlannedExercise(id: id, name: "Gyakorlat", muscle: muscle, type: .compound, sets: sets,
                            warmupCount: 0, workingCount: sets.count, repMin: 8, repMax: 12, targetRIR: 2)
        }
    }

    func set(_ kg: Double?, _ reps: Int?, technique: SetTechnique? = nil, legs: [PrescribedLeg] = []) -> PrescribedSet {
        PrescribedSet(kind: .working, targetKg: kg, targetReps: reps, technique: technique, legs: legs)
    }

    func e(_ plan: [Plan], done: [Done] = [], muscle: String = "back", skip: Bool = false, adjust: Int = 0) -> Row {
        Row(sets: plan.map { set($0.kg, $0.reps) }, done: done, muscle: muscle, skip: skip, adjust: adjust)
    }

    func same<T>(_ count: Int, _ value: T) -> [T] { Array(repeating: value, count: count) }

    func session(_ rows: Row...) -> WorkoutSession { session(rows) }

    func session(_ rows: [Row]) -> WorkoutSession {
        var s = WorkoutSession(TodayWorkout(exercises: rows.map(\.planned)))
        for row in rows {
            for _ in 0..<max(0, row.adjust) { s.addSet(to: row.id) }
            for _ in 0..<max(0, -row.adjust) { s.dropSet(from: row.id) }
            if !row.done.isEmpty { _ = s.switchTo(row.id) }
            for d in row.done { _ = s.log(kg: d.kg, reps: d.reps, rir: nil) }
            if row.skip { _ = s.skip(row.id) }
        }
        return s
    }

    /// Rewrites one saved exercise, to reach states only an older build could leave behind.
    func rewriting(_ s: WorkoutSession, _ id: UUID,
                   _ change: (inout [String: Any]) throws -> Void) throws -> WorkoutSession {
        var root = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String: Any])
        // A dictionary keyed by UUID is saved as a flat list: key, value, key, value…
        var flat = try #require(root["exercises"] as? [Any])
        let key = try #require(flat.firstIndex { ($0 as? String) == id.uuidString })
        var exercise = try #require(flat[key + 1] as? [String: Any])
        try change(&exercise)
        flat[key + 1] = exercise
        root["exercises"] = flat
        return try JSONDecoder().decode(WorkoutSession.self, from: JSONSerialization.data(withJSONObject: root))
    }

    func json(_ value: some Encodable) throws -> Any {
        try JSONSerialization.jsonObject(with: JSONEncoder().encode(value))
    }

    func addWarmup(to exercise: inout [String: Any]) throws {
        let logged = try #require(exercise["logged"] as? [Any])
        exercise["logged"] = [try json(SessionSet(kind: .warmup, kg: 20, reps: 15))] + logged
    }

    func close(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 0.000_001 } ?? false }

    // MARK: - Stars

    @Test func perfect() {
        let r = WorkoutResult(session(e(same(3, (80, 8)), done: same(3, (80, 8)))))
        #expect(r.ratio == 1)
        #expect(r.stars == 5)
        #expect(r.verdict == "Hibátlan nap.")
    }

    @Test func halfDone() {
        let r = WorkoutResult(session(e(same(4, (100, 10)), done: same(2, (100, 10)))))
        #expect(close(r.ratio, 0.5))
        #expect(r.stars == 2.5)
        #expect(r.verdict == "Elindult.")
    }

    @Test func sharesAreAveraged() {
        let r = WorkoutResult(session(e(same(4, (100, 10)), done: [(100, 10), (100, 10), (100, 5)])))
        #expect(close(r.ratio, (0.75 + 0.625 + 0.625) / 3))
        #expect(r.stars == 3.5)
    }

    @Test func bodyweightCanReachFive() {
        let r = WorkoutResult(session(e(same(3, (nil, 10)), done: same(3, (nil, 10)))))
        #expect(r.ratio == 1)
        #expect(r.stars == 5)
    }

    @Test func mixedPlanWeighsOnlyTheWeightedSlots() {
        let r = WorkoutResult(session(e([(100, 10)], done: [(100, 10)]), e([(nil, 10)], done: [(40, 5)])))
        #expect(close(r.ratio, 2.75 / 3))
        #expect(r.stars == 4.5)
        // With room left in the weight share, B's 40 kg would show if it counted.
        let light = WorkoutResult(session(e([(100, 10)], done: [(50, 10)]), e([(nil, 10)], done: [(40, 5)])))
        #expect(close(light.ratio, 2.25 / 3))
    }

    @Test func missingKgCountsZeroOnlyWithATarget() {
        let r = WorkoutResult(session(e([(80, 8)], done: [(nil, 8)])))
        #expect(close(r.ratio, 2.0 / 3))
        #expect(r.stars == 3.5)
    }

    @Test func aSlotWithoutTargetRepsCountsOnlyAsASet() {
        let r = WorkoutResult(session(e([(80, nil)], done: [(80, 12)])))
        #expect(r.ratio == 1)
        #expect(r.stars == 5)
        // Its reps and weight cannot make up for another exercise that fell short.
        let mixed = WorkoutResult(session(e([(100, 10)], done: [(100, 5)]), e([(80, nil)], done: [(80, 12)])))
        #expect(close(mixed.ratio, 2.0 / 3))
    }

    @Test func zeroKgTargetIsNotAWeightSlot() {
        let r = WorkoutResult(session(e([(0, 10)], done: [(0, 10)])))
        #expect(r.ratio == 1)
        #expect(r.stars == 5)
        let mixed = WorkoutResult(session(e([(100, 10)], done: [(50, 10)]), e([(0, 10)], done: [(50, 10)])))
        #expect(close(mixed.ratio, 2.5 / 3))
    }

    @Test func eachShareIsCapped() {
        #expect(WorkoutResult(session(e([(80, 8)], done: [(120, 12)]))).ratio == 1)
        // One huge set cannot make up for the three that were left out.
        let r = WorkoutResult(session(e(same(4, (100, 10)), done: [(100, 60)])))
        #expect(close(r.ratio, (0.25 + 1 + 1) / 3))
    }

    // MARK: - Skipped and empty

    @Test func skippedIsNeutralWithoutSets() {
        let r = WorkoutResult(session(e(same(3, (80, 8)), done: same(3, (80, 8))), e(same(3, (50, 10)), skip: true)))
        #expect(r.stars == 5)
    }

    @Test func skippedIsNeutralWithSets() {
        let r = WorkoutResult(session(e(same(3, (80, 8)), done: same(3, (80, 8))),
                                      e(same(3, (50, 10)), done: [(50, 10)], skip: true)))
        #expect(r.stars == 5)
    }

    @Test func onlySkippedSetsMeansNoStars() {
        let s = session(e(same(3, (50, 10)), done: [(50, 10)], skip: true), e(same(2, (80, 8))))
        #expect(s.loggedSets.count == 1)
        let r = WorkoutResult(s)
        #expect(r.ratio == nil)
        #expect(r.stars == nil)
        #expect(r.verdict == "Rögzítve.")
    }

    @Test func nothingLogged() {
        let r = WorkoutResult(session(e(same(3, (80, 8)))))
        #expect(r.ratio == nil)
        #expect(r.stars == nil)
        #expect(r.verdict == "Rögzítve.")
    }

    // MARK: - Sets changed in the gym

    @Test func addedSetRaisesTheTarget() {
        let r = WorkoutResult(session(e(same(2, (100, 10)), done: same(2, (100, 10)), adjust: 1)))
        #expect(close(r.ratio, 2.0 / 3))
        #expect(r.stars == 3.5)
    }

    @Test func droppedSetLowersIt() {
        let r = WorkoutResult(session(e(same(3, (100, 10)), done: same(2, (100, 10)), adjust: -1)))
        #expect(r.ratio == 1)
        #expect(r.stars == 5)
    }

    @Test func techniqueLegsDoNotCount() {
        let drop = PrescribedLeg(kind: .drop, weightKg: 70, reps: 6)
        let full = Row(sets: [set(100, 8, technique: .restDrop, legs: [drop])], done: [(100, 8)],
                       muscle: "back", skip: false, adjust: 0)
        var s = session(full)
        _ = s.logLeg(kg: 70, reps: 6)
        #expect(s.loggedSets.first?.legs?.count == 1)
        #expect(WorkoutResult(s).ratio == 1)

        // The leg's reps and weight must not fill up a main part that fell short.
        let short = Row(sets: [set(100, 8, technique: .restDrop, legs: [drop])], done: [(100, 4)],
                        muscle: "back", skip: false, adjust: 0)
        var t = session(short)
        _ = t.logLeg(kg: 70, reps: 6)
        #expect(close(WorkoutResult(t).ratio, (1 + 0.5 + 0.5) / 3))
    }

    @Test func unstartedTechniqueSlotCounts() {
        let last = set(100, 10, technique: .restDrop, legs: [PrescribedLeg(kind: .drop, weightKg: 70, reps: 6)])
        let row = Row(sets: [set(100, 10), last], done: [(100, 10)], muscle: "back", skip: false, adjust: 0)
        let r = WorkoutResult(session(row))
        #expect(close(r.ratio, 0.5))
        #expect(r.stars == 2.5)
    }

    @Test func movedSpecialSetUsesItsOwnPlan() {
        let row = Row(sets: [set(100, 10), set(80, 8, technique: .topPause)], done: [(100, 10), (80, 8)],
                      muscle: "back", skip: false, adjust: 0)
        var s = session(row)
        s.addSet(to: row.id)
        _ = s.log(kg: 100, reps: 5, rir: nil)
        // The added set repeats the plain set (100 × 10), although the special one is last in the plan.
        let reps = 23.0 / 28, weight = 2140.0 / 2640
        #expect(close(WorkoutResult(s).ratio, (1 + reps + weight) / 3))
    }

    @Test func aSwapUsesTheCurrentPlan() {
        let old = e(same(3, (100, 10))), new = e(same(2, (50, 5)))
        var s = session(old)
        s.swap(old.id, for: new.planned)
        for _ in 0..<2 { _ = s.log(kg: 50, reps: 5, rir: nil) }
        #expect(WorkoutResult(s).ratio == 1)
    }

    // MARK: - Warm-ups from older builds

    @Test func oldWarmupIsIgnored() throws {
        let row = e(same(2, (80, 8)), done: same(2, (80, 8)))
        let s = try rewriting(session(row), row.id, addWarmup)
        #expect(s.exercises[row.id]?.logged.map(\.kind) == [.warmup, .working, .working])
        #expect(WorkoutResult(s).ratio == 1)
    }

    @Test func oldWarmupMovesTheSpecialSetBack() throws {
        let row = Row(sets: [set(100, 10), set(nil, 8, technique: .topPause)], done: [(100, 10), (40, 8)],
                      muscle: "back", skip: false, adjust: 1)
        // Saved with the warm-up counted: the special set was the third one logged, so `specialAt` says 2.
        let s = try rewriting(session(row), row.id) { exercise in
            try addWarmup(to: &exercise)
            exercise["specialAt"] = 2
        }
        // Slots: 100 × 10, the special set without a target weight, then the added 100 × 10, which was not done. In
        // the wrong slot, the special set's 40 kg would count as weight.
        let sets = 2.0 / 3, reps = 18.0 / 28, weight = 0.5
        #expect(close(WorkoutResult(s).ratio, (sets + reps + weight) / 3))
    }

    @Test func oldPlannedWarmupIsIgnoredToo() throws {
        let row = e(same(2, (80, 8)), done: same(2, (80, 8)))
        let s = try rewriting(session(row), row.id) { exercise in
            try addWarmup(to: &exercise)
            let planned = try #require(exercise["planned"] as? [Any])
            exercise["planned"] = [try json(PrescribedSet(kind: .warmup, targetKg: 20, targetReps: 15))] + planned
        }
        #expect(s.exercises[row.id]?.planned.count == 3)
        #expect(WorkoutResult(s).ratio == 1)
    }

    @Test func onlyAWarmupMeansNoStars() throws {
        let row = e(same(2, (80, 8)))
        let s = try rewriting(session(row), row.id, addWarmup)
        #expect(WorkoutResult(s).stars == nil)
        #expect(WorkoutResult.muscleRows(s, name: { $0 }).isEmpty)
    }

    // MARK: - Limits and the review

    @Test func halfStarIsTheFloor() {
        let r = WorkoutResult(session(e(same(30, (100, 10)), done: [(100, 10)])))
        #expect(r.stars == 0.5)
        #expect(r.verdict == "Ez is számít.")
    }

    @Test(arguments: [(10, 5.0, "Hibátlan nap."), (9, 4.5, "Erős nap."), (8, 4, "Erős nap."),
                      (7, 3.5, "Rendben volt."), (6, 3, "Rendben volt."), (5, 2.5, "Elindult."),
                      (3, 1.5, "Elindult."), (2, 1, "Ez is számít."), (1, 0.5, "Ez is számít.")])
    func verdictLimits(done: Int, stars: Double, verdict: String) {
        let r = WorkoutResult(session(e(same(10, (100, 10)), done: same(done, (100, 10)))))
        #expect(r.stars == stars)
        #expect(r.verdict == verdict)
    }

    /// On a rounding limit, the mean of three equal shares can come out a hair low (19 of 20: 0.9499…98). That must
    /// not cost half a star.
    @Test(arguments: [(20, 19, 5.0, "Hibátlan nap."), (40, 14, 2.0, "Elindult.")])
    func roundingErrorCostsNoHalfStar(planned: Int, done: Int, stars: Double, verdict: String) {
        let r = WorkoutResult(session(e(same(planned, (100, 10)), done: same(done, (100, 10)))))
        #expect(r.stars == stars)
        #expect(r.verdict == verdict)
    }

    @Test func roundingErrorCostsNoHalfStarWithUnequalShares() {
        // Sets 5/8, reps and weight 41/80: exactly 0.55.
        let done: [Done] = same(4, (100, 8)) + [(100, 9)]
        let r = WorkoutResult(session(e(same(8, (100, 10)), done: done)))
        #expect(r.stars == 3)
        #expect(r.verdict == "Rendben volt.")
    }

    @Test func aReopenedResultIsTheSame() throws {
        let s = session(e(same(4, (100, 10)), done: [(100, 10), (90, 9)], adjust: 1),
                        e(same(3, (50, 10)), done: [(50, 10)], skip: true))
        let reopened = try JSONDecoder().decode(WorkoutSession.self, from: JSONEncoder().encode(s))
        #expect(WorkoutResult(s).stars != nil)
        #expect(WorkoutResult(reopened) == WorkoutResult(s))
    }

    // MARK: - Muscle rows

    @Test func sameNamedMusclesAreOneRow() {
        let names = ["back": "hát", "traps": "hát", "chest": "mell"]
        let s = session(e(same(3, (80, 8)), done: same(3, (80, 8)), muscle: "back"),
                        e(same(2, (80, 8)), done: same(2, (80, 8)), muscle: "traps"),
                        e(same(5, (80, 8)), done: same(5, (80, 8)), muscle: "chest"))
        #expect(WorkoutResult.muscleRows(s) { names[$0] ?? $0 } == [
            WorkoutMuscleRow(name: "hát", sets: 5, level: 1),
            WorkoutMuscleRow(name: "mell", sets: 5, level: 1),
        ])
    }

    @Test func muscleRowsKeepTheTopFive() {
        // „m3" is only there through a skipped exercise: the sets he did still show.
        let rows = (1...6).map { i in
            e(same(7, (80, 8)), done: same(7 - i, (80, 8)), muscle: "m\(i)", skip: i == 3)
        }
        let top = WorkoutResult.muscleRows(session(rows)) { $0 }
        #expect(top.map(\.name) == ["m1", "m2", "m3", "m4", "m5"])
        #expect(top.map(\.sets) == [6, 5, 4, 3, 2])
        let levels: [Double] = [6, 5, 4, 3, 2].map { $0 / 6 }
        #expect(top.map(\.level) == levels)
    }
}
