import Foundation
import Testing
@testable import RpgCore

/// „Mit vállalsz ma?" — the briefing's missions. The rule they exist to keep is the owner's own: **no invented
/// number ever reaches the app.** A mission is a step the engine actually took, and letting one go takes the
/// exercise back to last week's real numbers, never to a lighter weight nobody computed.
struct MissionsTests {
    let press = UUID(uuidString: "e1e2e3e4-0001-4a2b-9c3d-111122223333")!
    let row = UUID(uuidString: "e1e2e3e4-0002-4a2b-9c3d-111122223333")!

    func exercise(_ id: UUID, _ name: String, lever: ProgressionLever?, deltaKg: Double? = nil,
                  deltaReps: Int? = nil, target: Double = 80, targetReps: Int = 8,
                  last: (Double, Int)? = (77.5, 8), baseline: RecordBaseline? = nil) -> PlannedExercise {
        PlannedExercise(
            id: id, name: name, muscle: "back", type: .compound,
            sets: [PrescribedSet(kind: .working, targetKg: target, targetReps: targetReps, targetRIR: 2),
                   PrescribedSet(kind: .working, targetKg: target, targetReps: targetReps, targetRIR: 2)],
            warmupCount: 0, workingCount: 2, repMin: 6, repMax: 10, targetRIR: 2, anchorKg: target,
            progression: lever.map {
                Progression(lever: $0, deltaKg: deltaKg, deltaReps: deltaReps, targetKg: target,
                            targetReps: targetReps, rationale: "Múlt hét könnyen ment → lépünk.")
            },
            lastWeek: last.map { LastWeekSet(weightKg: $0.0, reps: $0.1, rir: 2) }, recordBaseline: baseline)
    }

    func best(_ kg: Double, _ reps: Int) -> RecordSet { RecordSet(weightKg: kg, reps: reps, date: "2026-11-10") }

    func shared(_ kg: Double, _ reps: Int) -> RecordBaseline {
        RecordBaseline(scope: .shared, source: .shared, allTimeBest: best(kg, reps))
    }

    /// Today's day plus another one of the block; the other day's record never counts here.
    func perDay(_ source: RecordSource = .day, day: RecordSet?, allTime: RecordSet?,
                otherDay: RecordSet? = nil) -> RecordBaseline {
        RecordBaseline(scope: .day, source: source, allTimeBest: allTime,
                       days: [RecordDay(templateSessionId: UUID(), dayLabel: "Csü", isCurrent: false, best: otherDay),
                              RecordDay(templateSessionId: UUID(), dayLabel: "Hét", isCurrent: true, best: day)])
    }

    /// The one mission's kind when the engine raises the weight to `target`.
    func kind(target: Double, reps: Int = 8, _ baseline: RecordBaseline?) -> TrainMissionKind? {
        trainMissions(TodayWorkout(exercises: [
            exercise(press, "Fekvenyomás", lever: .weight, deltaKg: 2.5, target: target, targetReps: reps,
                     baseline: baseline)
        ])).first?.kind
    }

    @Test func aWeightStepIsAMission() {
        let day = TodayWorkout(exercises: [exercise(press, "Fekvenyomás", lever: .weight, deltaKg: 2.5)])
        let missions = trainMissions(day)
        #expect(missions.count == 1)
        #expect(missions.first?.kind == .overload)
        #expect(missions.first?.targetKg == 80)
        #expect(missions.first?.why == "Múlt hét könnyen ment → lépünk.")
    }

    @Test func aRepStepIsAMission() {
        let day = TodayWorkout(exercises: [exercise(press, "Fekvenyomás", lever: .rep, deltaReps: 1)])
        #expect(trainMissions(day).first?.kind == .reps)
    }

    @Test func aDeloadIsNeverAMission() {
        // The engine deliberately took load off. Dressing that as a challenge is the one lie this room
        // cannot afford.
        let day = TodayWorkout(exercises: [exercise(press, "Fekvenyomás", lever: .deload, deltaKg: -5)])
        #expect(trainMissions(day).isEmpty)
    }

    @Test func aHoldIsNotAMissionAndNorIsAnExerciseWithNoProgressionAtAll() {
        let day = TodayWorkout(exercises: [exercise(press, "Fekvenyomás", lever: .hold),
                                           exercise(row, "Evezés", lever: nil)])
        #expect(trainMissions(day).isEmpty)
    }

    // MARK: - Record attempts: the day's own bar (spec 2026-11-30 §5.7)

    @Test func aTargetThatBeatsHisOwnBestIsARecordAttempt() {
        #expect(kind(target: 80, shared(77.5, 8)) == .record)
    }

    @Test func aTargetUnderHisBestStaysAPlainOverload() {
        #expect(kind(target: 80, shared(95, 8)) == .overload)
    }

    @Test func recordUsesTheDaysBar() {
        let monday = perDay(day: best(77.5, 8), allTime: best(95, 8), otherDay: best(95, 8))
        #expect(kind(target: 80, monday) == .record, "above the day's record, below the all-time best")
        #expect(kind(target: 77.5, reps: 9, monday) == .record)
        #expect(kind(target: 77.5, reps: 8, monday) == .overload, "a tie is not an attempt")
        #expect(kind(target: 75, reps: 12, monday) == .overload)

        // A shared history has no day record: its bar is the all-time best.
        #expect(kind(target: 80, shared(95, 8)) == .overload)
        #expect(kind(target: 97.5, shared(95, 8)) == .record)

        // What he has already lifted today doesn't move it.
        let lifted = LoggedSet(id: UUID(), exerciseId: press, setIndex: 0, kind: .working, weightKg: 90, reps: 8)
        let day = TodayWorkout(
            exercises: [exercise(press, "Fekvenyomás", lever: .weight, deltaKg: 2.5, target: 80, baseline: monday)],
            open: WorkoutInstance(id: UUID(), date: "2026-11-30", status: .active, sets: [lifted]))
        #expect(trainMissions(day).map(\.kind) == [.record])
    }

    @Test func noBaselineIsNeverARecordAttempt() {
        #expect(kind(target: 80, nil) == .overload)
        #expect(kind(target: 80, RecordBaseline(scope: .shared, source: .shared)) == .overload, "no best yet")
        #expect(kind(target: 80, shared(77.5, 8)) == .record, "the same step with a best is one")
    }

    @Test func firstAndStaleDaysMakeNoMission() {
        for source in [RecordSource.firstOnDay, .dayStale] {
            let held = perDay(source, day: source == .dayStale ? best(77.5, 8) : nil, allTime: best(77.5, 8))
            // An old server's weight step, above every bar, and an old server's rep step.
            #expect(kind(target: 100, held) == nil)
            let reps = exercise(press, "Fekvenyomás", lever: .rep, deltaReps: 1, baseline: held)
            let other = exercise(row, "Evezés", lever: .weight, deltaKg: 2.5)
            #expect(trainMissions(TodayWorkout(exercises: [reps, other])).map(\.exerciseId) == [row])
        }
    }

    /// The day was trained before, but never with a weight: another day's record must not stand in for its own.
    @Test func firstTimeWithoutARecordUsesNoDayBar() {
        let noDayRecord = perDay(day: nil, allTime: best(85, 8), otherDay: best(70, 8))
        #expect(kind(target: 80, noDayRecord) == .overload)
        #expect(kind(target: 87.5, noDayRecord) == .record)
    }

    // MARK: - Letting one go

    @Test func aReleasedMissionGoesBackToLastWeeksOwnNumbers() {
        let day = TodayWorkout(exercises: [exercise(press, "Fekvenyomás", lever: .weight, deltaKg: 2.5,
                                                    target: 80, targetReps: 8, last: (77.5, 9))])
        let eased = day.withReleasedMissions([press])
        let working = eased.exercises[0].sets.filter { $0.kind == .working }
        #expect(working.allSatisfy { $0.targetKg == 77.5 && $0.targetReps == 9 })
        // And it is no longer offered as a mission.
        #expect(trainMissions(eased).isEmpty)
    }

    /// mezo-r36n9.260: the fresh plan read after the start must not bring a released mission's targets back.
    @Test func aReleasedMissionStaysReleasedAfterAFreshPlan() throws {
        let day = TodayWorkout(exercises: [exercise(press, "Fekvenyomás", lever: .weight, deltaKg: 2.5,
                                                    target: 80, targetReps: 8, last: (77.5, 9))])
        var session = WorkoutSession(day, releasing: [press])
        session.apply(plan: day)
        let planned = try #require(session.exercises[press]).planned.filter { $0.kind == .working }
        #expect(planned.allSatisfy { $0.targetKg == 77.5 && $0.targetReps == 9 })
        // It survives the save to disk, and a save from an older build (no field) still opens.
        let again = try JSONDecoder().decode(WorkoutSession.self, from: JSONEncoder().encode(session))
        #expect(again.released == [press])
        var old = WorkoutSession(day)
        old.apply(plan: day)
        #expect(old.released == nil)
        #expect(old.exercises[press]?.planned.first { $0.kind == .working }?.targetKg == 80)
    }

    @Test func aReleasedMissionWithNoLastWeekKeepsThePlan() {
        // There is nothing truthful to fall back to, and inventing a lighter weight is exactly what must
        // not happen here.
        let day = TodayWorkout(exercises: [exercise(press, "Fekvenyomás", lever: .weight, deltaKg: 2.5,
                                                    target: 80, last: nil)])
        let eased = day.withReleasedMissions([press])
        #expect(eased.exercises[0].sets.first?.targetKg == 80)
    }

    @Test func releasedMissionUsesLastTime() {
        // Last time on this day was 77.5 × 9; neither its record nor the all-time best is what he goes back to.
        let step = exercise(press, "Fekvenyomás", lever: .weight, deltaKg: 2.5, target: 80, last: (77.5, 9),
                            baseline: perDay(day: best(79, 8), allTime: best(95, 8)))
        let day = TodayWorkout(exercises: [step])
        let mission = trainMissions(day).first
        #expect(mission?.kind == .record)
        #expect(mission?.fromKg == 77.5 && mission?.fromReps == 9)

        let eased = day.withReleasedMissions([press])
        #expect(eased.exercises[0].sets.map(\.targetKg) == [77.5, 77.5])
        #expect(eased.exercises[0].sets.map(\.targetReps) == [9, 9])
        #expect(eased.exercises[0].recordBaseline == step.recordBaseline, "the bar for gold stays")
        #expect(trainMissions(eased).isEmpty)
    }

    @Test func releasingOneLeavesTheOthersAlone() {
        let day = TodayWorkout(exercises: [exercise(press, "Fekvenyomás", lever: .weight, deltaKg: 2.5),
                                           exercise(row, "Evezés", lever: .weight, deltaKg: 2.5)])
        let eased = day.withReleasedMissions([press])
        #expect(trainMissions(eased).map(\.exerciseId) == [row])
    }
}
