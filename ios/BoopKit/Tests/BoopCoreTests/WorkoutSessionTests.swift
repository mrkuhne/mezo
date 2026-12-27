import Foundation
import Testing
@testable import BoopCore

/// The in-workout model. Its one shape rule comes from the owner's own player design
/// (`IRANY.md` §11b): **the three questions are asked once per exercise, after its last set —
/// never between sets.** Between sets there is only the rest, and the rest shows the verdict
/// of the set just done. Most of what follows is that sentence, made checkable.
struct WorkoutSessionTests {
    let press = UUID(uuidString: "d1d2d3d4-0001-4a2b-9c3d-111122223333")!
    let row = UUID(uuidString: "d1d2d3d4-0002-4a2b-9c3d-111122223333")!

    func exercise(_ id: UUID, _ name: String, muscle: String = "chest", warmups: Int = 1, working: Int = 2,
                  kg: Double? = 80, reps: Int = 8, best: (Double, Int)? = nil,
                  baseline: RecordBaseline? = nil, catalogId: UUID? = nil) -> PlannedExercise {
        let sets = (0..<warmups).map { _ in PrescribedSet(kind: .warmup, targetKg: kg.map { $0 * 0.6 }, targetReps: 8) }
            + (0..<working).map { _ in PrescribedSet(kind: .working, targetKg: kg, targetReps: reps, targetRIR: 2) }
        return PlannedExercise(id: id, name: name, muscle: muscle, type: .compound, sets: sets,
                               warmupCount: warmups, workingCount: working, repMin: 6, repMax: 10,
                               targetRIR: 2, anchorKg: kg,
                               lastWeek: best.map { LastWeekSet(weightKg: $0.0, reps: $0.1, rir: 2) },
                               catalogId: catalogId, recordBaseline: baseline)
    }

    func session(_ exercises: [PlannedExercise], open: WorkoutInstance? = nil) -> WorkoutSession {
        WorkoutSession(TodayWorkout(title: "Pull Day", exercises: exercises, open: open))
    }

    // MARK: - No warm-ups (owner, 2026-11-25: „az nem számít és csak összezavar")

    @Test func warmUpsNeverEnterTheSession() {
        let s = session([exercise(press, "Fekvenyomás", warmups: 2, working: 3)])
        #expect(s.progress == (done: 0, total: 3))
        #expect(s.exercises[press]?.planned.allSatisfy { $0.kind == .working } == true)
        #expect(s.exercises[press]?.plan(at: 0)?.targetKg == 80)
    }

    @Test func aWarmUpLoggedByAnOlderBuildIsNotBroughtBack() {
        let open = WorkoutInstance(id: UUID(), date: "2026-11-25", status: .active, sets: [
            LoggedSet(id: UUID(), exerciseId: press, setIndex: 0, kind: .warmup, weightKg: 40, reps: 8),
            LoggedSet(id: UUID(), exerciseId: press, setIndex: 1, kind: .working, weightKg: 80, reps: 8),
        ])
        let s = session([exercise(press, "Fekvenyomás", warmups: 1, working: 3)], open: open)
        #expect(s.exercises[press]?.logged.count == 1)
        #expect(s.progress == (done: 1, total: 3))
    }

    @Test func anExerciseSkippedBeforeTheRestoreComesBackSkippedNotAsAnEmptySet() {
        // The server keeps a skip as a marker row with no weight and no reps.
        let open = WorkoutInstance(id: UUID(), date: "2026-11-25", status: .active, sets: [
            LoggedSet(id: UUID(), exerciseId: press, setIndex: 0, kind: .working, weightKg: nil, reps: nil, skipped: true),
        ])
        let s = session([exercise(press, "Fekvenyomás", working: 3), exercise(row, "Evezés", working: 2)], open: open)
        #expect(s.exercises[press]?.skipped == true)
        #expect(s.exercises[press]?.logged.isEmpty == true)
        #expect(s.currentExerciseId == row)
        #expect(s.progress == (done: 0, total: 2))
    }

    // MARK: - The shape of a set

    @Test func itStartsOnTheFirstSetOfTheFirstExercise() {
        let s = session([exercise(press, "Fekvenyomás"), exercise(row, "Evezés")])
        #expect(s.currentExerciseId == press)
        #expect(s.currentSetIndex == 0)
        #expect(s.step == .set)
        #expect(s.progress == (done: 0, total: 4))   // two working sets each — the warm-ups never count
    }

    @Test func aSetThatIsNotTheLastGoesToRest() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 1, working: 2)])
        let step = s.log(kg: 50, reps: 8, rir: 3)
        guard case .rest(let seconds) = step else { Issue.record("expected a rest, got \(step)"); return }
        #expect(seconds == WorkoutSession.restSeconds)
        #expect(s.currentSetIndex == 1)
        #expect(s.progress.done == 1)
    }

    @Test func theLastSetOfAnExerciseGoesToTheDebriefNotToARest() {
        // The rule the owner asked for by name: the questions come once, after the last set,
        // and a rest never stands between the set and them.
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 2), exercise(row, "Evezés")])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        let step = s.log(kg: 80, reps: 8, rir: 1)
        #expect(step == .debrief(exercise: press))
        #expect(s.step == .debrief(exercise: press))
    }

    @Test func theDebriefIsAskedOncePerExercise() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 1), exercise(row, "Evezés")])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        _ = s.finishExercise(ExerciseFeedback(pump: 3, jointPain: 0, workload: 1))
        #expect(s.exercises[press]?.feedback?.pump == 3)
        #expect(s.currentExerciseId == row)
        // And it is not asked again for the same exercise.
        #expect(s.step != .debrief(exercise: press))
    }

    @Test func theRestRunsBehindTheDebriefUntilTheLastExercise() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 1), exercise(row, "Evezés")])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        // There is a next exercise, so the clock is already running while he answers.
        let next = s.finishExercise(ExerciseFeedback())
        guard case .rest = next else { Issue.record("expected the rest to be running, got \(next)"); return }
    }

    @Test func theLastExercisesDebriefFinishesTheWorkout() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 1)])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        #expect(s.finishExercise(ExerciseFeedback()) == .finish)
        #expect(s.isComplete)
        #expect(s.step == .finish)
    }

    // MARK: - The verdict on the rest screen

    @Test func beatingHisOwnBestIsARecord() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 2, kg: 80, reps: 8, best: (77.5, 8),
                                  baseline: shared(77.5, 8))])
        _ = s.log(kg: 80, reps: 8, rir: 1)
        #expect(s.exercises[press]?.logged.first?.verdict == .record)
    }

    @Test func theOtherThreeVerdictsReadAgainstTodaysTarget() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 3, kg: 80, reps: 8, best: (200, 20))])
        _ = s.log(kg: 80, reps: 9, rir: 0)
        _ = s.log(kg: 80, reps: 8, rir: 2)
        _ = s.log(kg: 80, reps: 6, rir: 3)
        let verdicts = s.exercises[press]?.logged.map(\.verdict)
        #expect(verdicts == [.above, .onTarget, .below])
    }

    @Test func withNoTargetNothingIsJudged() {
        // The engine prescribed no reps: the app does not invent a target to measure him by.
        let bare = PlannedExercise(id: press, name: "Fekvenyomás", muscle: "chest", type: .compound,
                                   sets: [PrescribedSet(kind: .working)], warmupCount: 0, workingCount: 1,
                                   repMin: 6, repMax: 10, targetRIR: 2)
        var s = session([bare])
        _ = s.log(kg: nil, reps: 5, rir: nil)
        #expect(s.exercises[press]?.logged.first?.verdict == .onTarget)
    }

    // MARK: - What he can do in the gym

    @Test func addingAndDroppingSetsNeverGoesBelowWhatHeHasDone() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 2)])
        s.addSet(to: press)
        #expect(s.exercises[press]?.setCount == 3)
        s.dropSet(from: press)
        s.dropSet(from: press)
        #expect(s.exercises[press]?.setCount == 1)
        _ = s.log(kg: 80, reps: 8, rir: 2)
        // One set logged and one set planned: dropping again would erase a set he did.
        s.dropSet(from: press)
        #expect(s.exercises[press]?.setCount == 1)
    }

    @Test func aMistypedSetCanBeCorrected() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 2, kg: 80, reps: 8)])
        _ = s.log(kg: 8, reps: 8, rir: 2)         // 8 kg instead of 80
        let setId = try! #require(s.exercises[press]?.logged.first?.id)
        s.edit(setId: setId, kg: 80, reps: 8, rir: 2)
        #expect(s.exercises[press]?.logged.first?.kg == 80)
        #expect(s.exercises[press]?.logged.first?.verdict == .onTarget)
    }

    @Test func skippingTheCurrentExerciseMovesOnAndKeepsItInTheList() {
        var s = session([exercise(press, "Fekvenyomás"), exercise(row, "Evezés")])
        let step = s.skip(press)
        #expect(s.currentExerciseId == row)
        #expect(s.exercises[press]?.skipped == true)   // greyed, not deleted
        #expect(s.all.count == 2)
        #expect(step == .set)
        // And a skipped exercise is out of the count: 14 / 16 must not include what he dropped.
        #expect(s.progress.total == 2)
    }

    @Test func skippingTheLastRemainingExerciseFinishes() {
        var s = session([exercise(press, "Fekvenyomás")])
        #expect(s.skip(press) == .finish)
        #expect(s.isComplete)
    }

    @Test func doingItLaterMovesItToTheEnd() {
        let third = UUID()
        var s = session([exercise(press, "Fekvenyomás"), exercise(row, "Evezés"), exercise(third, "Fejemelés")])
        s.postpone(press)
        #expect(s.all.map(\.id) == [row, third, press])
        #expect(s.currentExerciseId == row)
    }

    @Test func swappingKeepsThePlaceThePlanAndWhatWasLogged() {
        let replacement = UUID()
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 3), exercise(row, "Evezés")])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        s.swap(press, forId: replacement, name: "Tolódzkodás", muscle: "chest")

        #expect(s.all.map(\.id) == [replacement, row])      // same place in the order
        #expect(s.exercises[replacement]?.setCount == 3)    // same set plan
        #expect(s.exercises[replacement]?.logged.count == 1) // he did that set, whatever it is called now
        #expect(s.currentExerciseId == replacement)
    }

    // MARK: - Surviving the phone

    @Test func itRestoresMidSession() {
        // The player must come back after a lock, a crash or a relaunch: a session he cannot
        // get back is worse than one he never started.
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 3), exercise(row, "Evezés")])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        _ = s.log(kg: 80, reps: 7, rir: 1)

        let data = try! JSONEncoder().encode(s)
        let back = try! JSONDecoder().decode(WorkoutSession.self, from: data)

        #expect(back == s)
        #expect(back.currentExerciseId == press)
        #expect(back.currentSetIndex == 2)
        #expect(back.progress == s.progress)
    }

    @Test func aWorkoutAlreadyOpenOnTheServerContinues() {
        // He started on the phone, the app was killed, the server has two sets: reopening the
        // player continues from there rather than starting the day again.
        let logged = [
            LoggedSet(id: UUID(), exerciseId: press, setIndex: 0, kind: .working, weightKg: 80, reps: 8, rir: 2),
            LoggedSet(id: UUID(), exerciseId: press, setIndex: 1, kind: .working, weightKg: 80, reps: 7, rir: 1),
        ]
        let open = WorkoutInstance(id: UUID(), date: "2026-11-17", status: .active, sets: logged)
        let s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 3), exercise(row, "Evezés")], open: open)

        #expect(s.currentExerciseId == press)
        #expect(s.currentSetIndex == 2)
        #expect(s.progress.done == 2)
    }

    @Test func theRestSurvivesARelaunchAsAnInstant() {
        // Stored as the moment it ends, not as "60 seconds left" — otherwise the timer would
        // restart at full every time the player comes back.
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 2)])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        let data = try! JSONEncoder().encode(s)
        let back = try! JSONDecoder().decode(WorkoutSession.self, from: data)
        guard case .rest(let seconds) = back.step else { Issue.record("expected a rest"); return }
        #expect(seconds <= WorkoutSession.restSeconds && seconds > WorkoutSession.restSeconds - 5)
    }

    @Test func plusThirtySecondsAndSkippingTheRest() {
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 2)])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        s.addRest(30)
        guard case .rest(let longer) = s.step else { Issue.record("expected a rest"); return }
        #expect(longer > WorkoutSession.restSeconds)
        s.skipRest()
        #expect(s.step == .set)
    }
}

/// Round 4's two additions to the session: doing another exercise now, and the swap the **server** performs.
struct WorkoutSessionOrderTests {
    let a = UUID(uuidString: "f1f2f3f4-0001-4a2b-9c3d-111122223333")!
    let b = UUID(uuidString: "f1f2f3f4-0002-4a2b-9c3d-111122223333")!
    let c = UUID(uuidString: "f1f2f3f4-0003-4a2b-9c3d-111122223333")!

    func exercise(_ id: UUID, _ name: String) -> PlannedExercise {
        PlannedExercise(id: id, name: name, muscle: "back", type: .compound,
                        sets: [PrescribedSet(kind: .working, targetKg: 80, targetReps: 8),
                               PrescribedSet(kind: .working, targetKg: 80, targetReps: 8)],
                        warmupCount: 0, workingCount: 2, repMin: 6, repMax: 10, targetRIR: 2)
    }

    func session() -> WorkoutSession {
        WorkoutSession(TodayWorkout(title: "Pull", exercises: [exercise(a, "A"), exercise(b, "B"), exercise(c, "C")]))
    }

    @Test func switchingToAnotherExerciseLeavesThePlansOrderAlone() {
        // The machine is taken: he does C now. The list does not get rearranged — when C is done the session
        // goes back to the first unfinished one after it, as it always would.
        var s = session()
        _ = s.log(kg: 80, reps: 8, rir: 2)        // one set on A
        #expect(s.switchTo(c) == .set)
        #expect(s.currentExerciseId == c)
        #expect(s.all.map(\.id) == [a, b, c])
        #expect(s.exercises[a]?.logged.count == 1)   // what he did on A stays on A
        #expect(s.currentSetIndex == 0)
    }

    @Test func switchingClearsTheRestBecauseWalkingToAnotherMachineIsTheRest() {
        var s = session()
        _ = s.log(kg: 80, reps: 8, rir: 2)
        guard case .rest = s.step else { Issue.record("expected a rest"); return }
        _ = s.switchTo(c)
        #expect(s.step == .set)
    }

    @Test func aFinishedOrSkippedExerciseCannotBeJumpedTo() {
        var s = session()
        s.skip(b)
        _ = s.switchTo(b)
        #expect(s.currentExerciseId == a)
    }

    @Test func theServersSwapKeepsThePlaceAndTheSetsButTakesTheNewPlan() {
        let replacement = UUID()
        var s = session()
        _ = s.log(kg: 80, reps: 8, rir: 2)
        let fresh = PlannedExercise(id: replacement, name: "Lat Pulldown", muscle: "back-wide", type: .compound,
                                    sets: [PrescribedSet(kind: .working, targetKg: 60, targetReps: 12),
                                           PrescribedSet(kind: .working, targetKg: 60, targetReps: 12),
                                           PrescribedSet(kind: .working, targetKg: 60, targetReps: 12)],
                                    warmupCount: 0, workingCount: 3, repMin: 10, repMax: 14, targetRIR: 2,
                                    lastWeek: LastWeekSet(weightKg: 57.5, reps: 12, rir: 2))
        s.swap(a, for: fresh)

        #expect(s.all.map(\.id) == [replacement, b, c])
        #expect(s.currentExerciseId == replacement)
        #expect(s.exercises[replacement]?.logged.count == 1)       // he did that set, whatever it is called now
        #expect(s.exercises[replacement]?.setCount == 3)           // the replacement's own set plan
        #expect(s.exercises[replacement]?.plan(at: 0)?.targetKg == 60)
        #expect(s.exercises[replacement]?.bestKg == 57.5)
        #expect(s.exercises[a] == nil)
    }
}

/// The rest screen's own question: **which set was just done?** Getting this wrong left the player with
/// nothing on screen after the three questions — a black screen he could not get out of.
struct WorkoutSessionLastLoggedTests {
    let a = UUID(uuidString: "a9a9a9a9-0001-4a2b-9c3d-111122223333")!
    let b = UUID(uuidString: "a9a9a9a9-0002-4a2b-9c3d-111122223333")!

    func exercise(_ id: UUID, _ name: String, sets: Int) -> PlannedExercise {
        PlannedExercise(id: id, name: name, muscle: "back", type: .compound,
                        sets: (0..<sets).map { _ in PrescribedSet(kind: .working, targetKg: 80, targetReps: 8) },
                        warmupCount: 0, workingCount: sets, repMin: 6, repMax: 10, targetRIR: 2)
    }

    @Test func nothingLoggedYetMeansNoLastSet() {
        let s = WorkoutSession(TodayWorkout(exercises: [exercise(a, "A", sets: 2)]))
        #expect(s.lastLogged == nil)
    }

    @Test func afterTheQuestionsTheRestStillKnowsTheSetItIsAbout() {
        // A has one set; logging it goes to the debrief, and answering moves to B — while the rest runs on.
        // At that moment the CURRENT exercise has no logged set, so the rest screen must read the session's
        // last set, not the current exercise's.
        var s = WorkoutSession(TodayWorkout(exercises: [exercise(a, "A", sets: 1), exercise(b, "B", sets: 2)]))
        _ = s.log(kg: 80, reps: 9, rir: 1)
        #expect(s.step == .debrief(exercise: a))
        let next = s.finishExercise(ExerciseFeedback())
        guard case .rest = next else { Issue.record("expected the rest to be running, got \(next)"); return }

        #expect(s.currentExerciseId == b)
        #expect(s.exercises[b]?.logged.isEmpty == true)     // the current exercise has nothing yet
        let done = try! #require(s.lastLogged)
        #expect(done.exercise.id == a)
        #expect(done.set.reps == 9)
    }

    @Test func theLastSetIsTheLatestOneAnywhereNotTheLastInTheOrder() {
        var s = WorkoutSession(TodayWorkout(exercises: [exercise(a, "A", sets: 2), exercise(b, "B", sets: 2)]))
        _ = s.log(kg: 80, reps: 8, rir: 2)          // A, set 1
        s.skipRest()
        _ = s.switchTo(b)
        _ = s.log(kg: 60, reps: 12, rir: 1)         // B, set 1 — later in time, earlier in nothing
        #expect(s.lastLogged?.exercise.id == b)
        #expect(s.lastLogged?.set.reps == 12)
    }
}

// MARK: - What the next set is prefilled with (mezo-r36n9.147, owner 2026-11-23)

/// „Edzés közben nem viszi át a következő szettre az előző szett logolt súlyát." The rule: the first working set
/// comes from the plan (warm-ups are no longer in the session at all, owner 2026-11-25); every later working set starts from the weight he actually lifted on
/// the previous working set. Reps and the reserve stay the plan's.
struct WorkoutPrefillTests {
    let press = UUID(uuidString: "d1d2d3d4-0003-4a2b-9c3d-111122223333")!
    let base = WorkoutSessionTests()

    @Test func theFirstWorkingSetComesFromThePlan() {
        let s = base.session([base.exercise(press, "Fekvenyomás", warmups: 1, working: 3, kg: 80, reps: 8)])
        let p = WorkoutSession.prefill(for: s.current!)
        #expect(p.kg == 80)
        #expect(p.reps == 8)
        #expect(p.rir == 2)
        #expect(p.source == .plan)
    }

    @Test func aLaterWorkingSetCarriesThePreviousWorkingSetsWeight() {
        var s = base.session([base.exercise(press, "Fekvenyomás", warmups: 1, working: 3, kg: 80, reps: 8)])
        _ = s.log(kg: 82.5, reps: 8, rir: 2)                      // he went heavier than the plan
        let p = WorkoutSession.prefill(for: s.current!)
        #expect(p.kg == 82.5)
        #expect(p.reps == 8)                                       // the plan's reps, not his
        #expect(p.source == .previous)
    }

    @Test func theFirstSetInFrontOfHimIsAWorkingSetEvenWhenThePlanHadWarmUps() {
        // Two warm-ups in the server's plan: the player still opens on the first working set at the plan's weight.
        let s = base.session([base.exercise(press, "Fekvenyomás", warmups: 2, working: 2, kg: 80, reps: 8)])
        let p = WorkoutSession.prefill(for: s.current!)
        #expect(p.kg == 80)
        #expect(p.source == .plan)
        #expect(s.current?.plan(at: 0)?.kind == .working)
    }

    @Test func withNoPlanWeightTheFirstWorkingSetIsEmptyAndTheNextOneCarries() {
        // His case: a brand-new exercise, no history, no anchor — the server gives no weight at all.
        let bare = PlannedExercise(id: press, name: "Fekvenyomás", muscle: "chest", type: .compound,
                                   sets: [PrescribedSet(kind: .working, targetReps: 8, targetRIR: 2),
                                          PrescribedSet(kind: .working, targetReps: 8, targetRIR: 2)],
                                   warmupCount: 0, workingCount: 2, repMin: 6, repMax: 10, targetRIR: 2)
        var s = base.session([bare])
        let first = WorkoutSession.prefill(for: s.current!)
        #expect(first.kg == nil)
        #expect(first.source == .none)
        _ = s.log(kg: 60, reps: 8, rir: 2)
        let second = WorkoutSession.prefill(for: s.current!)
        #expect(second.kg == 60)
        #expect(second.source == .previous)
    }

    @Test func aPreviousSetWithoutWeightFallsBackToThePlan() {
        var s = base.session([base.exercise(press, "Fekvenyomás", warmups: 0, working: 2, kg: 80, reps: 8)])
        _ = s.log(kg: nil, reps: 8, rir: 2)
        let p = WorkoutSession.prefill(for: s.current!)
        #expect(p.kg == 80)
        #expect(p.source == .plan)
    }
}

// MARK: - A fresh plan lands while the workout runs (mezo-r36n9.147)

/// He edits the block mid-workout (or just before starting): the order, the set counts and the technique come
/// from the fresh plan, and nothing he has logged is lost.
struct WorkoutApplyPlanTests {
    let press = UUID(uuidString: "d1d2d3d4-0011-4a2b-9c3d-111122223333")!
    let row = UUID(uuidString: "d1d2d3d4-0012-4a2b-9c3d-111122223333")!
    let curl = UUID(uuidString: "d1d2d3d4-0013-4a2b-9c3d-111122223333")!
    let base = WorkoutSessionTests()

    @Test func theOrderFollowsTheFreshPlan() {
        var s = base.session([base.exercise(press, "Fekvenyomás"), base.exercise(row, "Evezés")])
        let fresh = TodayWorkout(exercises: [base.exercise(row, "Evezés"), base.exercise(press, "Fekvenyomás")])
        s.apply(plan: fresh)
        #expect(s.all.map(\.id) == [row, press])
        // He had not started anything: the first in the new order is the one in front of him.
        #expect(s.currentExerciseId == row)
    }

    @Test func loggedSetsStayAndTheCurrentExerciseIsKept() {
        var s = base.session([base.exercise(press, "Fekvenyomás", warmups: 0, working: 3), base.exercise(row, "Evezés")])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        let fresh = TodayWorkout(exercises: [base.exercise(row, "Evezés"), base.exercise(press, "Fekvenyomás", warmups: 0, working: 4)])
        s.apply(plan: fresh)
        #expect(s.currentExerciseId == press)
        #expect(s.exercises[press]?.logged.count == 1)
        #expect(s.exercises[press]?.setCount == 4)                  // the set count moved with the plan
        #expect(s.all.map(\.id) == [row, press])
    }

    @Test func theTechniqueAndTheNoteComeFromTheFreshPlan() {
        var s = base.session([base.exercise(press, "Fekvenyomás", warmups: 0, working: 2)])
        var e = base.exercise(press, "Fekvenyomás", warmups: 0, working: 2)
        e.sets[1] = PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2, technique: .drop,
                                  legs: [PrescribedLeg(kind: .drop, weightKg: 56, reps: nil, minReps: nil,
                                                       toFailure: true, restBeforeSec: 0, dropPercent: 30)])
        e.technique = .drop
        e.note = "könyök befelé"
        s.apply(plan: TodayWorkout(exercises: [e]))
        #expect(s.exercises[press]?.liveTechnique == .drop)
        #expect(s.exercises[press]?.note == "könyök befelé")
    }

    @Test func aNoteTypedOnThePhoneOutlivesAStaleServerNote() {
        var s = base.session([base.exercise(press, "Fekvenyomás")])
        s.setNote("váll nyugton", for: press)
        s.apply(plan: TodayWorkout(exercises: [base.exercise(press, "Fekvenyomás")]))   // the server has none yet
        #expect(s.exercises[press]?.note == "váll nyugton")
    }

    @Test func anExerciseAddedOnTheServerJoinsAndAnUntouchedRemovedOneLeaves() {
        var s = base.session([base.exercise(press, "Fekvenyomás"), base.exercise(row, "Evezés")])
        let fresh = TodayWorkout(exercises: [base.exercise(press, "Fekvenyomás"), base.exercise(curl, "Bicepsz")])
        s.apply(plan: fresh)
        #expect(s.all.map(\.id) == [press, curl])
    }

    @Test func aRemovedExerciseWithLoggedSetsStaysWhereItWas() {
        var s = base.session([base.exercise(press, "Fekvenyomás", warmups: 0, working: 2), base.exercise(row, "Evezés")])
        _ = s.log(kg: 80, reps: 8, rir: 2)
        s.apply(plan: TodayWorkout(exercises: [base.exercise(row, "Evezés")]))
        #expect(s.all.map(\.id) == [press, row])                    // he did a set of it: it is a fact
        #expect(s.exercises[press]?.logged.count == 1)
    }

    @Test func aPlanOfAnotherDayIsIgnored() {
        let dayA = UUID(uuidString: "d1d2d3d4-00a0-4a2b-9c3d-111122223333")!
        let dayB = UUID(uuidString: "d1d2d3d4-00b0-4a2b-9c3d-111122223333")!
        var s = WorkoutSession(TodayWorkout(templateSessionId: dayA, exercises: [base.exercise(press, "Fekvenyomás")]))
        s.apply(plan: TodayWorkout(templateSessionId: dayB, exercises: [base.exercise(row, "Evezés")]))
        #expect(s.all.map(\.id) == [press])
    }

    @Test func aTechniqueSetInProgressIsLeftAlone() {
        var e = base.exercise(press, "Fekvenyomás", warmups: 0, working: 1)
        e.sets[0] = PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2, technique: .drop,
                                  legs: [PrescribedLeg(kind: .drop, weightKg: 56, reps: nil, minReps: nil,
                                                       toFailure: true, restBeforeSec: 0, dropPercent: 30)])
        var s = base.session([e])
        _ = s.log(kg: 80, reps: 8, rir: 2)                         // the main part: the drop is next
        #expect(s.technique != nil)
        s.apply(plan: TodayWorkout(exercises: [base.exercise(press, "Fekvenyomás", warmups: 0, working: 2)]))
        #expect(s.technique != nil)                                  // still inside the set he is doing
    }
}

/// Every way out of the player ends on `.finish`, and „Később csinálom meg" never strands him there (mezo-r36n9.240.3).
struct WorkoutFinishRouteTests {
    let press = UUID(uuidString: "d1d2d3d4-0001-4a2b-9c3d-111122223333")!
    let row = UUID(uuidString: "d1d2d3d4-0002-4a2b-9c3d-111122223333")!
    let base = WorkoutSessionTests()

    var drop: PrescribedSet {
        PrescribedSet(kind: .working, targetKg: 60, targetReps: 10, technique: .drop,
                      legs: [PrescribedLeg(kind: .drop, weightKg: 42.5, reps: 10, toFailure: true, restBeforeSec: 0)])
    }
    var myo: PrescribedSet {
        let mini = PrescribedLeg(kind: .mini, weightKg: 30, reps: 4, minReps: 3, toFailure: false, restBeforeSec: 20)
        return PrescribedSet(kind: .working, targetKg: 30, targetReps: 15, technique: .myo, legs: [mini, mini])
    }
    var partials: PrescribedSet {
        PrescribedSet(kind: .working, targetKg: 30, targetReps: 11, technique: .partials,
                      legs: [PrescribedLeg(kind: .partials, toFailure: true, restBeforeSec: 0)])
    }

    func exercise(_ id: UUID, last: PrescribedSet? = nil) -> PlannedExercise {
        var e = base.exercise(id, id == press ? "Fekvenyomás" : "Evezés", warmups: 0, working: 1)
        if let last { e.sets = [last] }
        return e
    }

    /// The first exercise finished, the second one in front of him.
    func lastOpen(_ last: PrescribedSet? = nil) -> WorkoutSession {
        var s = base.session([exercise(press), exercise(row, last: last)])
        s.log(kg: 80, reps: 8, rir: 2)
        s.finishExercise(ExerciseFeedback())
        s.skipRest()
        return s
    }

    @Test func postponingTheLastOpenExerciseStaysOnIt() {
        var s = lastOpen()
        #expect(!s.canPostpone(row))
        let before = s
        #expect(s.postpone(row) == .set)
        #expect(s == before)
        #expect(s.currentExerciseId == row && s.step == .set && s.order == [press, row])
    }

    @Test func postponingTheLastOpenExerciseLeavesItsTechniqueSetRunning() {
        // The special set is the last one: closing it would log it and go to the questions.
        var s = lastOpen(drop)
        s.addSet(to: row)
        s.log(kg: 80, reps: 8, rir: 2)      // the plain set (the special one stays last)
        s.skipRest()
        s.log(kg: 60, reps: 10, rir: 0)
        #expect(s.technique != nil)
        let before = s
        #expect(s.postpone(row) == .leg(.drop))
        #expect(s == before)
    }

    @Test func theOnlyExerciseCannotBePostponed() {
        var s = base.session([exercise(press)])
        #expect(!s.canPostpone(press))
        let before = s
        s.postpone(press)
        #expect(s == before)
    }

    @Test func aSkippedExerciseIsNotSomewhereToGo() {
        var s = base.session([exercise(press), exercise(row)])
        s.skip(press)
        #expect(!s.canPostpone(row))
        s.postpone(row)
        #expect(s.currentExerciseId == row && s.step == .set)
    }

    @Test func postponeStillWorksWithAnotherOpen() {
        var s = base.session([exercise(press, last: drop), exercise(row)])
        #expect(s.canPostpone(press))
        s.addSet(to: press)
        s.log(kg: 80, reps: 8, rir: 2)
        s.skipRest()
        s.postpone(press)
        #expect(s.order == [row, press])
        #expect(s.currentExerciseId == row)
        #expect(s.exercises[press]?.logged.count == 1)
    }

    enum Ending: CaseIterable { case normal, drop, dropEnough, mini, miniShort, miniEnough, partials, partialsNone, skip, skipHalfDone }

    @Test(arguments: Ending.allCases) func everyRouteEndsInFinish(_ ending: Ending) {
        var s: WorkoutSession
        switch ending {
        case .normal:                       // R1
            s = lastOpen()
            s.log(kg: 80, reps: 8, rir: 2)
        case .drop:                         // R2
            s = lastOpen(drop)
            s.log(kg: 60, reps: 10, rir: 0)
            s.logLeg(kg: 42.5, reps: 8)
        case .dropEnough:
            s = lastOpen(drop)
            s.log(kg: 60, reps: 10, rir: 0)
            s.stopTechniqueSteps()
        case .mini:
            s = lastOpen(myo)
            s.log(kg: 30, reps: 15, rir: 1)
            for _ in 0..<2 { s.skipTechniqueRest(); s.logLeg(kg: 30, reps: 4) }
        case .miniShort:
            s = lastOpen(myo)
            s.log(kg: 30, reps: 15, rir: 1)
            s.skipTechniqueRest()
            s.logLeg(kg: 30, reps: 2)
        case .miniEnough:
            s = lastOpen(myo)
            s.log(kg: 30, reps: 15, rir: 1)
            s.stopTechniqueSteps()
        case .partials:
            s = lastOpen(partials)
            s.log(kg: 30, reps: 11, rir: 1)
            s.logLeg(kg: nil, reps: 5)
        case .partialsNone:
            s = lastOpen(partials)
            s.log(kg: 30, reps: 11, rir: 1)
            s.endTechnique()
        case .skip:                         // R3
            s = lastOpen()
            #expect(s.skip(row) == .finish)
            #expect(s.step == .finish && s.isComplete)
            return
        case .skipHalfDone:                 // R3: the half-done technique set counts, so the questions come first
            s = lastOpen(drop)
            s.log(kg: 60, reps: 10, rir: 0)
            s.skip(row)
            #expect(s.exercises[row]?.skipped == false)
        }
        #expect(s.step == .debrief(exercise: row))
        #expect(s.exercises[row]?.logged.count == 1)
        #expect(s.finishExercise(ExerciseFeedback()) == .finish)
        #expect(s.step == .finish && s.isComplete)
    }
}

// MARK: - Gold, last time, swaps and a fresh plan (mezo-r36n9.235, spec 2026-11-30 §5.5–5.6)

/// All numbers are made up.
extension WorkoutSessionTests {
    func shared(_ kg: Double, _ reps: Int) -> RecordBaseline {
        RecordBaseline(scope: .shared, source: .shared, allTimeBest: RecordSet(weightKg: kg, reps: reps, date: "2026-11-16"))
    }

    /// Monday's record is 80 × 8, the all-time best 85 × 8.
    func monday(day: Double = 80, allTime: Double = 85) -> RecordBaseline {
        RecordBaseline(scope: .day, source: .day, allTimeBest: RecordSet(weightKg: allTime, reps: 8, date: "2026-11-19"),
                       days: [RecordDay(templateSessionId: press, dayLabel: "Hét", isCurrent: true,
                                        best: RecordSet(weightKg: day, reps: 8, date: "2026-11-16"))])
    }

    var dropSet: PrescribedSet {
        PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2, technique: .drop,
                      legs: [PrescribedLeg(kind: .drop, weightKg: 56, reps: nil, minReps: nil, toFailure: true,
                                           restBeforeSec: 0, dropPercent: 30)])
    }

    func pressSession(working: Int = 4, _ baseline: RecordBaseline?, best: (Double, Int)? = nil,
                      technique: Bool = false) -> WorkoutSession {
        var e = exercise(press, "Fekvenyomás", warmups: 0, working: working, best: best, baseline: baseline,
                         catalogId: UUID())
        if technique { e.sets[working - 1] = dropSet }
        return session([e, exercise(row, "Evezés", warmups: 0)])
    }

    @Test func goldFreezesItsBar() throws {
        var s = pressSession(monday())
        _ = s.log(kg: 82, reps: 8, rir: 1)
        _ = s.log(kg: 86, reps: 8, rir: 1)
        _ = s.log(kg: 86, reps: 8, rir: 1)
        let sets = try #require(s.exercises[press]?.logged)
        let first = RecordMark(level: .day, previousKg: 80, previousReps: 8, dayLabel: "Hét")
        #expect(sets.map(\.recordMark) == [first, RecordMark(level: .allTime, previousKg: 85, previousReps: 8), nil])
        #expect(sets.map(\.verdict) == [.record, .record, .above])
        // A fresh plan on another day's numbers doesn't rewrite what it beat.
        s.apply(plan: TodayWorkout(exercises: [exercise(press, "Fekvenyomás", warmups: 0, working: 4,
                                                        baseline: shared(60, 5))]))
        #expect(s.exercises[press]?.logged.first?.recordMark == first)
    }

    @Test func lastTimeIsOnlyThePrefill() throws {
        // The plan has no weight, so the pad starts from last time.
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 2, kg: nil, best: (70, 8),
                                  baseline: shared(85, 8))])
        #expect(WorkoutSession.prefill(for: try #require(s.current)).kg == 70)
        _ = s.log(kg: 75, reps: 8, rir: 1)                              // above last time, below the bar
        #expect(s.exercises[press]?.logged.first?.verdict == .onTarget)
        #expect(s.exercises[press]?.logged.first?.recordMark == nil)
    }

    @Test func ordinaryVerdictsAreUnchanged() {
        var s = pressSession(shared(200, 20))
        _ = s.log(kg: 82, reps: 8, rir: 1)
        _ = s.log(kg: 80, reps: 8, rir: 2)
        _ = s.log(kg: 80, reps: 6, rir: 3)
        #expect(s.exercises[press]?.logged.map(\.verdict) == [.above, .onTarget, .below])
        #expect(s.exercises[press]?.logged.allSatisfy { $0.recordMark == nil } == true)
    }

    // MARK: Edit

    @Test func editRejudgesLaterSets() throws {
        var s = pressSession(working: 5, monday())
        for kg in [81, 82, 83.0] { _ = s.log(kg: kg, reps: 8, rir: 1) }
        let ids = try #require(s.exercises[press]?.logged.map(\.id))
        func bars() -> [Double?] { s.exercises[press]?.logged.map { $0.recordMark?.previousKg } ?? [] }
        #expect(bars() == [80, 81, 82])

        // Up: the second set now beats the third. The first is untouched.
        s.edit(setId: ids[1], kg: 84, reps: 8, rir: 1)
        #expect(bars() == [80, 81, nil])
        #expect(s.exercises[press]?.logged.map(\.verdict) == [.record, .record, .above])
        // Down: the third is gold again, with the bar that is now in front of it.
        s.edit(setId: ids[1], kg: 70, reps: 8, rir: 1)
        #expect(bars() == [80, nil, 81])
        #expect(s.exercises[press]?.logged.map(\.verdict) == [.record, .onTarget, .record])
        // Only from the corrected set on: a fresh plan's bar doesn't reach the sets before it.
        s.apply(plan: TodayWorkout(exercises: [exercise(press, "Fekvenyomás", warmups: 0, working: 5,
                                                        baseline: shared(200, 8))]))
        s.edit(setId: ids[2], kg: 83, reps: 8, rir: 1)
        #expect(bars() == [80, nil, nil])
    }

    /// The set's main part is judged before its steps are done, so an earlier set corrected meanwhile moves its bar.
    @Test func editRejudgesATechniqueSetInProgress() throws {
        var s = pressSession(working: 2, monday(), technique: true)
        _ = s.log(kg: 81, reps: 8, rir: 1)
        _ = s.log(kg: 82, reps: 8, rir: 1)
        #expect(s.technique?.main.recordMark?.previousKg == 81)
        s.edit(setId: try #require(s.exercises[press]?.logged.first?.id), kg: 84, reps: 8, rir: 1)
        _ = s.endTechnique()
        #expect(s.exercises[press]?.logged.map(\.verdict) == [.record, .above])
        #expect(s.exercises[press]?.logged.last?.recordMark == nil)
    }

    @Test func editLeavesCarriedSetsAlone() throws {
        var s = pressSession(monday())
        _ = s.log(kg: 82, reps: 8, rir: 1)
        _ = s.log(kg: 80, reps: 6, rir: 1)
        let carried = try #require(s.exercises[press]?.logged)
        let new = UUID()
        s.swap(press, for: exercise(new, "Tolódzkodás", warmups: 0, working: 4, baseline: shared(20, 8)))
        _ = s.log(kg: 21, reps: 8, rir: 1)
        let own = try #require(s.exercises[new]?.logged.last)
        #expect(own.recordMark?.previousKg == 20)

        // Corrected: its numbers change, what it was doesn't, and neither does the new exercise's set.
        s.edit(setId: carried[0].id, kg: 10, reps: 3, rir: 2)
        let after = try #require(s.exercises[new]?.logged)
        #expect(after[0].kg == 10 && after[0].reps == 3 && after[0].rir == 2)
        #expect(after[0].verdict == .record && after[0].recordMark == carried[0].recordMark)
        #expect(after[1].verdict == .below && after[2] == own)
        // Nor does correcting the new exercise's set touch the carried ones.
        s.edit(setId: own.id, kg: 19, reps: 8, rir: 1)
        #expect(s.exercises[new]?.logged[2].recordMark == nil)
        #expect(s.exercises[new]?.logged.prefix(2).map(\.verdict) == [.record, .below])
    }

    // MARK: Swap

    @Test(arguments: [true, false]) func swapKeepsVerdictsAndNames(fromServer: Bool) throws {
        func swap(_ s: inout WorkoutSession, to new: UUID) {
            if fromServer {
                s.swap(press, for: exercise(new, "Tolódzkodás", warmups: 0, working: 4, baseline: shared(20, 8)))
            } else {
                s.swap(press, forId: new, name: "Tolódzkodás", muscle: "chest")
            }
        }
        var s = pressSession(monday())
        _ = s.log(kg: 82, reps: 8, rir: 1)
        _ = s.log(kg: 80, reps: 6, rir: 1)
        let before = try #require(s.exercises[press]?.logged)
        let new = UUID()
        swap(&s, to: new)
        let after = try #require(s.exercises[new]?.logged)
        #expect(after.map(\.verdict) == [.record, .below])
        #expect(after.map(\.recordMark) == before.map(\.recordMark))
        #expect(after.map(\.carriedFrom) == ["Fekvenyomás", "Fekvenyomás"])

        // A technique set still running is the old exercise's: it keeps the judgement it got there.
        var t = pressSession(working: 1, monday(), technique: true)
        _ = t.log(kg: 82, reps: 8, rir: 1)
        _ = t.logLeg(kg: 56, reps: 7)
        var running = pressSession(working: 1, monday(), technique: true)
        _ = running.log(kg: 82, reps: 8, rir: 1)
        #expect(running.technique != nil)
        for var one in [t, running] {
            let id = UUID()
            swap(&one, to: id)
            let set = try #require(one.exercises[id]?.logged.first)
            #expect(one.technique == nil)
            #expect(one.exercises[id]?.logged.count == 1)
            #expect(set.recordMark == RecordMark(level: .day, previousKg: 80, previousReps: 8, dayLabel: "Hét"))
            #expect(set.verdict == .record && set.carriedFrom == "Fekvenyomás" && set.technique == .drop)
        }
    }

    @Test func twoSwapsKeepEachSetsOwnName() throws {
        let b = UUID(), c = UUID()
        for fromServer in [true, false] {
            var s = pressSession(monday())
            func swap(_ from: UUID, to new: UUID, _ name: String) {
                if fromServer {
                    s.swap(from, for: exercise(new, name, warmups: 0, working: 4, baseline: shared(50, 8)))
                } else {
                    s.swap(from, forId: new, name: name, muscle: "chest")
                }
            }
            _ = s.log(kg: 90, reps: 8, rir: 1)
            swap(press, to: b, "Tolódzkodás")
            _ = s.log(kg: 60, reps: 8, rir: 1)
            swap(b, to: c, "Tárogatás")
            _ = s.log(kg: 51, reps: 8, rir: 1)
            let sets = try #require(s.exercises[c]?.logged)
            #expect(sets.map(\.carriedFrom) == ["Fekvenyomás", "Tolódzkodás", nil])
            // Neither the 90 nor the 60 is the third exercise's bar.
            if fromServer { #expect(sets[2].recordMark?.previousKg == 50) } else { #expect(sets[2].recordMark == nil) }
        }
    }

    @Test func swapTakesItsOwnBaselineAndCatalogId() {
        let linked = UUID(), new = UUID()
        var s = pressSession(monday())
        #expect(s.exercises[press]?.catalogId != nil)
        #expect(s.exercises[press]?.recordBaseline == monday())
        s.swap(press, for: exercise(new, "Tolódzkodás", warmups: 0, baseline: shared(20, 8), catalogId: linked))
        #expect(s.exercises[new]?.recordBaseline == shared(20, 8))
        #expect(s.exercises[new]?.catalogId == linked)

        // Without one of its own, it never keeps the old exercise's.
        var bare = pressSession(monday())
        bare.swap(press, for: exercise(new, "Tolódzkodás", warmups: 0))
        #expect(bare.exercises[new]?.recordBaseline == nil)
        #expect(bare.exercises[new]?.catalogId == nil)

        for id in [linked, nil] {
            var phone = pressSession(monday())
            phone.swap(press, forId: new, name: "Tolódzkodás", muscle: "chest", catalogId: id)
            #expect(phone.exercises[new]?.recordBaseline == nil)
            #expect(phone.exercises[new]?.catalogId == id)
        }
    }

    // MARK: A fresh plan

    @Test func freshPlanReplacesEmptyValues() {
        var s = pressSession(monday(), best: (77.5, 8))
        let empty = RecordBaseline(scope: .day, source: .firstOnDay)
        s.apply(plan: TodayWorkout(exercises: [exercise(press, "Fekvenyomás", warmups: 0, working: 4, baseline: empty)]))
        #expect(s.exercises[press]?.recordBaseline == empty)
        #expect(s.exercises[press]?.recordBaseline?.allTimeBest == nil)
        #expect(s.exercises[press]?.bestKg == nil && s.exercises[press]?.bestReps == nil)
        #expect(s.exercises[press]?.catalogId == nil)
    }

    @Test func missingBaselineKeepsTheStoredValues() {
        let linked = UUID(), bars = monday()
        var s = session([exercise(press, "Fekvenyomás", best: (77.5, 8), baseline: bars, catalogId: linked)])
        s.apply(plan: TodayWorkout(exercises: [exercise(press, "Fekvenyomás"), exercise(row, "Evezés", catalogId: linked)]))
        #expect(s.exercises[press]?.recordBaseline == bars)
        #expect(s.exercises[press]?.bestKg == 77.5 && s.exercises[press]?.bestReps == 8)
        #expect(s.exercises[press]?.catalogId == linked)
        // An exercise the fresh plan adds comes with its own values.
        #expect(s.exercises[row]?.catalogId == linked)
    }

    @Test func freshPlanKeepsShownVerdicts() {
        var s = pressSession(monday())
        _ = s.log(kg: 82, reps: 8, rir: 1)
        _ = s.log(kg: 81, reps: 8, rir: 1)
        let before = s.exercises[press]?.logged
        #expect(before?.map(\.verdict) == [.record, .above])
        for bars in [shared(200, 8), shared(10, 8)] {
            s.apply(plan: TodayWorkout(exercises: [exercise(press, "Fekvenyomás", warmups: 0, working: 4, baseline: bars)]))
            #expect(s.exercises[press]?.recordBaseline == bars)
            #expect(s.exercises[press]?.logged == before)
        }
    }

    @Test func freshPlanAppliesToLaterSets() {
        var s = pressSession(monday())
        _ = s.log(kg: 82, reps: 8, rir: 1)
        s.apply(plan: TodayWorkout(exercises: [exercise(press, "Fekvenyomás", warmups: 0, working: 4, baseline: shared(90, 8)),
                                               exercise(row, "Evezés", warmups: 0, baseline: shared(50, 8))]))
        _ = s.log(kg: 86, reps: 8, rir: 1)                              // gold under the old bars
        _ = s.log(kg: 91, reps: 8, rir: 1)
        #expect(s.exercises[press]?.logged.map { $0.recordMark?.previousKg } == [80, nil, 90])
        #expect(s.exercises[row]?.recordBaseline == shared(50, 8))
    }

    @Test func serverRestoredSetsMoveTheBarOnly() {
        let open = WorkoutInstance(id: UUID(), date: "2026-11-30", status: .active, sets: [
            LoggedSet(id: UUID(), exerciseId: press, setIndex: 0, weightKg: 90, reps: 8),
        ])
        var s = session([exercise(press, "Fekvenyomás", warmups: 0, working: 4, baseline: shared(85, 8))], open: open)
        #expect(s.exercises[press]?.logged.first?.verdict == .onTarget)
        #expect(s.exercises[press]?.logged.first?.recordMark == nil)
        _ = s.log(kg: 88, reps: 8, rir: 1)
        _ = s.log(kg: 91, reps: 8, rir: 1)
        #expect(s.exercises[press]?.logged.map { $0.recordMark?.previousKg } == [nil, nil, 90])
    }

    /// The exercise's own records: a gold set a swap carried over belongs to the exercise it was done with.
    @Test func carriedGoldIsNotTheNewExercisesRecord() {
        let bar = RecordBaseline(scope: .shared, source: .shared,
                                 allTimeBest: RecordSet(weightKg: 80, reps: 8, date: "2026-11-23"))
        var s = session([exercise(press, "Fekvenyomás", working: 3, baseline: bar)])
        _ = s.log(kg: 85, reps: 8, rir: 2); s.skipRest()
        #expect(s.exercises[press]?.recordCount == 1)
        s.swap(press, for: exercise(row, "Evezés", working: 3, baseline: bar))
        #expect(s.exercises[row]?.logged.map(\.verdict) == [.record])
        #expect(s.exercises[row]?.recordCount == 0)
        _ = s.log(kg: 90, reps: 8, rir: 2)
        #expect(s.exercises[row]?.recordCount == 1)
    }
}
