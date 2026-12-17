import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Zúzmara Edzés route's stations (mezo-r36n9.439): today's plan and its logged sets. Invented values only.
@Suite struct ZMEdzesStationsTests {
    private let a = UUID(), b = UUID(), c = UUID()

    private func exercise(_ id: UUID, _ name: String, sets: Int) -> PlannedExercise {
        PlannedExercise(id: id, name: name, muscle: "back-wide", type: .compound,
                        sets: Array(repeating: PrescribedSet(kind: .working, targetReps: 10), count: sets),
                        warmupCount: 1, workingCount: sets, repMin: 8, repMax: 12, targetRIR: 2)
    }

    private func set(_ id: UUID, _ i: Int, skipped: Bool = false) -> LoggedSet {
        LoggedSet(id: UUID(), exerciseId: id, setIndex: i, weightKg: 40, reps: 10, skipped: skipped)
    }

    private func workout(open: [LoggedSet] = [], completed: [LoggedSet]? = nil) -> TodayWorkout {
        TodayWorkout(title: "Vállak és hát", exercises: [exercise(a, "Lehúzás", sets: 4), exercise(b, "Evezés", sets: 3),
                                                        exercise(c, "Arnold-nyomás", sets: 3)],
                     open: WorkoutInstance(id: UUID(), date: "2026-12-17", status: .active, sets: open),
                     completed: completed.map { WorkoutInstance(id: UUID(), date: "2026-12-17", status: .completed, sets: $0) })
    }

    @Test func noPlanNoStations() {
        #expect(ZMEdzesStations.build(nil, session: nil).isEmpty)
        #expect(ZMEdzesStations.build(TodayWorkout(), session: nil).isEmpty)
    }

    @Test func numbersInPlanOrderAndCountsLoggedSets() {
        let s = ZMEdzesStations.build(workout(open: [set(a, 0), set(a, 1), set(a, 2), set(a, 3), set(b, 0)]), session: nil)
        #expect(s.map(\.number) == [1, 2, 3])
        #expect(s.map(\.sets) == [4, 3, 3])
        #expect(s.map(\.doneSets) == [4, 1, 0])
        #expect(s.map(\.done) == [true, false, false])
        #expect(ZMEdzesStations.next(s) == 1)
    }

    @Test func aSkippedExerciseIsPassed() {
        let s = ZMEdzesStations.build(workout(open: [set(a, 0, skipped: true)]), session: nil)
        #expect(s[0].done && s[0].doneSets == 0)
        #expect(ZMEdzesStations.next(s) == 1)
    }

    @Test func aFinishedWorkoutHasNoNextStation() {
        let all = [set(a, 0), set(a, 1), set(a, 2), set(a, 3), set(b, 0), set(b, 1), set(b, 2), set(c, 0), set(c, 1), set(c, 2)]
        let s = ZMEdzesStations.build(workout(completed: all), session: nil)
        #expect(s.allSatisfy { $0.done })
        #expect(ZMEdzesStations.next(s) == nil)
    }

    @Test func theRunningSessionWins() {
        var session = WorkoutSession(workout())
        #expect(ZMEdzesStations.build(workout(), session: session).map(\.doneSets) == [0, 0, 0])
        _ = session.log(kg: 40, reps: 10, rir: 2)
        let s = ZMEdzesStations.build(workout(), session: session)
        #expect(s[0].doneSets == 1)   // logged on the phone, not yet on the server
    }
}
