import Foundation
import Testing
@testable import RpgCore

/// The technique set and the challenge in the player (mezo-r36n9.84, spec 2026-11-17 §6.4/§6.6/§6.10): the main part
/// first, then the steps the server prescribed, then **one** write carrying the set and its steps.
struct WorkoutTechniqueTests {
    let pulldown = UUID(uuidString: "e1e2e3e4-0001-4a2b-9c3d-111122223333")!
    let curl = UUID(uuidString: "e1e2e3e4-0002-4a2b-9c3d-111122223333")!
    let row = UUID(uuidString: "e1e2e3e4-0003-4a2b-9c3d-111122223333")!

    func straight(_ kg: Double = 60, reps: Int = 10) -> PrescribedSet {
        PrescribedSet(kind: .working, targetKg: kg, targetReps: reps, targetRIR: 2, restSec: 120)
    }

    func exercise(_ id: UUID, _ name: String, last: PrescribedSet, technique: SetTechnique? = nil,
                  challenge: Bool = false, best: Int? = nil) -> PlannedExercise {
        PlannedExercise(id: id, name: name, muscle: "back", type: .compound, sets: [straight(), last],
                        warmupCount: 0, workingCount: 2, repMin: 8, repMax: 12, targetRIR: 2,
                        technique: technique, challenge: challenge, challengeBest: best)
    }

    var restDrop: PrescribedSet {
        PrescribedSet(kind: .working, targetKg: 60, targetReps: 10, targetRIR: 0, restSec: 120, technique: .restDrop,
                      legs: [PrescribedLeg(kind: .drop, weightKg: 42.5, reps: 10, toFailure: false,
                                           restBeforeSec: 30, dropPercent: 30)])
    }

    var myo: PrescribedSet {
        let mini = PrescribedLeg(kind: .mini, weightKg: 30, reps: 4, minReps: 3, toFailure: false, restBeforeSec: 20)
        return PrescribedSet(kind: .working, targetKg: 30, targetReps: 15, targetRIR: 1, technique: .myo,
                             legs: [mini, mini, mini, mini])
    }

    var partials: PrescribedSet {
        PrescribedSet(kind: .working, targetKg: 30, targetReps: 11, targetRIR: 1, technique: .partials,
                      legs: [PrescribedLeg(kind: .partials, toFailure: true, restBeforeSec: 0)])
    }

    @Test func topPauseIsOneNormalSetAndSurvivesReopen() throws {
        let last = PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2,
                                 restSec: 120, technique: .topPause, topHoldSec: 2)
        var s = session([exercise(pulldown, "Hip Thrust", last: last, technique: .topPause)])
        #expect(s.exercises[pulldown]?.liveTechnique == .topPause)
        #expect(!last.isTechnique, "the hold has no extra steps")
        _ = s.log(kg: 80, reps: 8, rir: 2)
        s.skipRest()
        let afterLast = s.log(kg: 80, reps: 8, rir: 2)
        #expect(afterLast == .debrief(exercise: pulldown))
        #expect(s.technique == nil)
        #expect(s.exercises[pulldown]?.logged.count == 2)
        #expect(s.exercises[pulldown]?.logged.last?.technique == .topPause)
        #expect(s.exercises[pulldown]?.logged.last?.legs == nil)

        let reopened = try JSONDecoder().decode(WorkoutSession.self, from: JSONEncoder().encode(s))
        #expect(reopened.exercises[pulldown]?.planned.last?.topHoldSec == 2)
        #expect(reopened.exercises[pulldown]?.logged.last?.technique == .topPause)
    }

    @Test func oldCachedSetWithoutHoldSecondsStillDecodes() throws {
        let data = Data(#"{"kind":"working","targetReps":8,"technique":"top_pause","legs":[]}"#.utf8)
        let old = try JSONDecoder().decode(PrescribedSet.self, from: data)
        #expect(old.technique == .topPause)
        #expect(old.topHoldSec == nil)
    }

    @Test func aSetAddedBeforeTheTopPauseSetKeepsItLast() {
        let last = PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2,
                                 technique: .topPause, topHoldSec: 2)
        var s = session([exercise(pulldown, "Hip Thrust", last: last, technique: .topPause)])
        s.addSet(to: pulldown)
        _ = s.log(kg: 80, reps: 8, rir: 2); s.skipRest()
        _ = s.log(kg: 80, reps: 8, rir: 2); s.skipRest()
        _ = s.log(kg: 80, reps: 8, rir: 2)
        #expect(s.exercises[pulldown]?.logged.map(\.technique) == [nil, nil, .topPause])
    }

    func session(_ exercises: [PlannedExercise]) -> WorkoutSession {
        WorkoutSession(TodayWorkout(title: "Hát", exercises: exercises))
    }

    // MARK: - The rest drop, the owner's own variant

    @Test func theTechniqueSetIsNotLoggedWhenItsMainPartIsDone() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop),
                         exercise(row, "Evezés", last: straight())])
        let t0 = Date()
        _ = s.log(kg: 60, reps: 10, rir: 2, now: t0)
        s.skipRest()
        let step = s.log(kg: 60, reps: 9, rir: 0, now: t0)

        guard case .techniqueRest(let seconds) = step else { Issue.record("expected the 30 s rest, got \(step)"); return }
        #expect(seconds == 30)
        #expect(s.exercises[pulldown]?.logged.count == 1)   // the technique set waits for its steps
        #expect(s.technique?.main.reps == 9)
        #expect(s.technique?.main.technique == .restDrop)
    }

    @Test func afterTheRestTheDropIsLiftedAndTheSetGoesOutWithItsLeg() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop),
                         exercise(row, "Evezés", last: straight())])
        let t0 = Date()
        _ = s.log(kg: 60, reps: 10, rir: 2, now: t0)
        s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0, now: t0)
        s.skipTechniqueRest()
        #expect(s.step == .leg(.drop))

        let step = s.logLeg(kg: 42.5, reps: 9, now: t0)

        #expect(step == .debrief(exercise: pulldown))
        #expect(s.technique == nil)
        let set = try? #require(s.exercises[pulldown]?.logged.last)
        #expect(set?.technique == .restDrop)
        #expect(set?.kg == 60)                 // the parent row is the main part, exactly as a straight set
        #expect(set?.reps == 9)
        #expect(set?.legs == [LoggedLeg(kind: .drop, weightKg: 42.5, reps: 9, restSec: 30)])
    }

    /// #196, mezo-r36n9.255: the old exercise's special set was done before the swap; the replacement still gets
    /// its own special set as its last one.
    @Test func aSwapAfterTheSpecialSetGivesTheReplacementItsOwn() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop),
                         exercise(row, "Evezés", last: straight())])
        let t0 = Date()
        _ = s.log(kg: 60, reps: 10, rir: 2, now: t0)
        s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0, now: t0)
        s.skipTechniqueRest()
        _ = s.logLeg(kg: 42.5, reps: 9, now: t0)
        #expect(s.exercises[pulldown]?.logged.count == 2)

        let b = PlannedExercise(id: curl, name: "Evező gép", muscle: "back", type: .compound,
                                sets: [straight(), straight(), straight(), restDrop],
                                warmupCount: 0, workingCount: 4, repMin: 8, repMax: 12, targetRIR: 2, technique: .restDrop)
        s.swap(pulldown, for: b)

        let swapped = try? #require(s.exercises[curl])
        #expect(swapped?.setCount == 4)
        #expect(swapped?.isDone == false)
        #expect(swapped?.plan(at: 2)?.technique == nil)
        #expect(swapped?.plan(at: 3)?.technique == .restDrop)
    }

    @Test func theDropIsPrefilledFromWhatHeReallyDid() {
        let leg = restDrop.legs[0]
        // He lifted the plan: the server's snapped weight, and „ugyanannyi" = the reps he really did.
        let asPlanned = WorkoutSession.legDefaults(leg, main: SessionSet(kg: 60, reps: 9), plannedKg: 60)
        #expect(asPlanned.kg == 42.5)
        #expect(asPlanned.reps == 9)
        // He changed the weight: 30 % off what he lifted, down to a real 2.5 kg step.
        let changed = WorkoutSession.legDefaults(leg, main: SessionSet(kg: 55, reps: 10), plannedKg: 60)
        #expect(changed.kg == 37.5)
    }

    @Test func stoppingEarlyStillLogsTheSetWithWhatWasDone() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop)])
        _ = s.log(kg: 60, reps: 10, rir: 2)
        s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0)
        _ = s.endTechnique()

        let set = s.exercises[pulldown]?.logged.last
        #expect(set?.technique == .restDrop)
        #expect(set?.legs == nil)
        #expect(s.exercises[pulldown]?.isDone == true)
    }

    // MARK: - Myo

    @Test func myoMiniSetsStopWhenOneFallsShort() {
        var s = session([exercise(curl, "Preacher Curl", last: myo, technique: .myo)])
        _ = s.log(kg: 30, reps: 12, rir: 2)
        s.skipRest()
        _ = s.log(kg: 30, reps: 15, rir: 1)
        s.skipTechniqueRest()
        #expect(s.step == .leg(.mini))
        _ = s.logLeg(kg: 30, reps: 4)
        s.skipTechniqueRest()
        let step = s.logLeg(kg: 30, reps: 2)          // below the minimum of 3: the set ends here

        #expect(step == .debrief(exercise: curl))
        #expect(s.exercises[curl]?.logged.last?.legs?.map(\.reps) == [4, 2])
    }

    // MARK: - Rest pause, the owner's fixed variant (mezo-r36n9.125)

    var restPause: PrescribedSet {
        let mini = PrescribedLeg(kind: .mini, weightKg: 30, reps: 5, toFailure: false, restBeforeSec: 10)
        return PrescribedSet(kind: .working, targetKg: 30, targetReps: 20, targetRIR: 0, technique: .restPause,
                             legs: [mini, mini, mini, mini])
    }

    @Test func restPauseDoesNotStopOnAShortMiniSet() {
        var s = session([exercise(curl, "Leg Extension", last: restPause, technique: .restPause)])
        _ = s.log(kg: 30, reps: 20, rir: 2)
        s.skipRest()
        let afterMain = s.log(kg: 30, reps: 20, rir: 0)
        guard case .techniqueRest(let seconds) = afterMain else { Issue.record("expected the 10 s rest, got \(afterMain)"); return }
        #expect(seconds == 10)
        s.skipTechniqueRest()
        _ = s.logLeg(kg: 30, reps: 5)
        s.skipTechniqueRest()
        let short = s.logLeg(kg: 30, reps: 3)          // short, but fixed: the run goes on
        #expect(short != .debrief(exercise: curl))
        s.skipTechniqueRest()
        #expect(s.step == .leg(.mini))
        _ = s.logLeg(kg: 30, reps: 5)
        s.skipTechniqueRest()
        let last = s.logLeg(kg: 30, reps: 4)

        #expect(last == .debrief(exercise: curl))
        let set = s.exercises[curl]?.logged.last
        #expect(set?.technique == .restPause)
        #expect(set?.legs?.map(\.reps) == [5, 3, 5, 4])
    }

    // MARK: - The challenge

    @Test func theChallengeIsAHalfRepCountWithNoWeight() {
        var s = session([exercise(curl, "Preacher Curl", last: partials, challenge: true, best: 7)])
        _ = s.log(kg: 30, reps: 11, rir: 2)
        s.skipRest()
        let step = s.log(kg: 30, reps: 11, rir: 1)
        #expect(step == .partials)                   // no rest: straight after the last full set

        _ = s.logLeg(kg: 30, reps: 9)
        let e = s.exercises[curl]
        #expect(e?.logged.last?.legs == [LoggedLeg(kind: .partials, weightKg: nil, reps: 9, restSec: nil)])
        #expect(e?.partialsToday == 9)
        #expect(e?.isChallenge == true)
        #expect(e?.challengeBest == 7)
    }

    // MARK: - A technique and the challenge on one set (owner 2026-11-19, mezo-r36n9.98)

    var restDropThenChallenge: PrescribedSet {
        PrescribedSet(kind: .working, targetKg: 60, targetReps: 10, targetRIR: 0, technique: .restDrop,
                      legs: restDrop.legs + [PrescribedLeg(kind: .partials, toFailure: true, restBeforeSec: 0)])
    }

    var myoThenChallenge: PrescribedSet {
        PrescribedSet(kind: .working, targetKg: 30, targetReps: 15, targetRIR: 1, technique: .myo,
                      legs: myo.legs + [PrescribedLeg(kind: .partials, toFailure: true, restBeforeSec: 0)])
    }

    @Test func theChallengeComesAfterTheTechniquesSteps() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDropThenChallenge, technique: .restDrop,
                                  challenge: true, best: 6)])
        #expect(s.exercises[pulldown]?.liveChallenge == true)
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0); s.skipTechniqueRest()
        #expect(s.step == .leg(.drop))
        let step = s.logLeg(kg: 40, reps: 9)
        #expect(step == .partials)
        _ = s.logLeg(kg: nil, reps: 8)
        let set = s.exercises[pulldown]?.logged.last
        #expect(set?.technique == .restDrop)
        #expect(set?.legs?.map(\.kind) == [.drop, .partials])
        #expect(set?.partials == 8)
    }

    @Test func stoppingTheTechniqueEarlyStillOffersTheChallenge() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDropThenChallenge, technique: .restDrop,
                                  challenge: true, best: 6)])
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0)
        #expect(s.stopTechniqueSteps() == .partials)          // the drop is skipped, the challenge is not
        #expect(s.stopTechniqueSteps() == .debrief(exercise: pulldown))
        #expect(s.exercises[pulldown]?.logged.last?.legs == nil)
    }

    @Test func aMyoMiniThatFallsShortGoesToTheChallenge() {
        var s = session([exercise(curl, "Preacher Curl", last: myoThenChallenge, technique: .myo,
                                  challenge: true, best: 7)])
        _ = s.log(kg: 30, reps: 12, rir: 2); s.skipRest()
        _ = s.log(kg: 30, reps: 15, rir: 1); s.skipTechniqueRest()
        _ = s.logLeg(kg: 30, reps: 2)                          // short: the remaining minis are skipped
        #expect(s.step == .partials)
        _ = s.logLeg(kg: nil, reps: 5)
        #expect(s.exercises[curl]?.logged.last?.legs?.map(\.kind) == [.mini, .partials])
    }

    // MARK: - What must not change

    /// „A speciális az utolsó" (owner, 2026-11-29, mezo-r36n9.232).
    @Test func aSetAddedInTheGymGoesBeforeTheTechniqueSet() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop)])
        s.addSet(to: pulldown)
        #expect((0..<3).map { s.exercises[pulldown]?.plan(at: $0)?.technique } == [nil, nil, .restDrop])
        #expect(s.exercises[pulldown]?.plan(at: 1)?.targetRIR == 2)   // the straight set's target, not the special's
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        #expect(s.technique == nil)
        _ = s.log(kg: 60, reps: 9, rir: 0)
        #expect(s.technique != nil)
        #expect(s.endTechnique() == .debrief(exercise: pulldown))
        #expect(s.exercises[pulldown]?.logged.map(\.technique) == [nil, nil, .restDrop])
    }

    @Test func aSetAddedAfterTheTechniqueSetIsDoneIsPlain() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop)])
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0); _ = s.endTechnique(); s.skipRest()
        s.addSet(to: pulldown)
        #expect(s.exercises[pulldown]?.plan(at: 1)?.technique == .restDrop)
        #expect(s.exercises[pulldown]?.plan(at: 2)?.technique == nil)
        #expect(s.exercises[pulldown]?.plan(at: 2)?.legs.isEmpty == true)
        _ = s.log(kg: 50, reps: 10, rir: 1)
        #expect(s.exercises[pulldown]?.logged.map(\.technique) == [nil, .restDrop, nil])
    }

    @Test func aSetAddedWhileTheTechniqueSetRunsDoesNotMoveIt() throws {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop)])
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0)
        s.addSet(to: pulldown)
        var back = try JSONDecoder().decode(WorkoutSession.self, from: JSONEncoder().encode(s))
        #expect(back.exercises[pulldown]?.plan(at: 1)?.technique == .restDrop)
        _ = back.endTechnique()
        #expect(back.exercises[pulldown]?.plan(at: 2)?.technique == nil)
    }

    @Test func droppingASetTakesAPlainOneNotTheTechniqueSet() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop)])
        s.dropSet(from: pulldown)
        #expect(s.exercises[pulldown]?.setCount == 1)
        #expect(s.exercises[pulldown]?.plan(at: 0)?.technique == .restDrop)
    }

    @Test func aSetAddedToALoneTechniqueSetIsPlainAndComesFirst() {
        let only = PlannedExercise(id: curl, name: "Curl", muscle: "biceps", type: .isolation, sets: [myo],
                                   warmupCount: 0, workingCount: 1, repMin: 12, repMax: 15, targetRIR: 1,
                                   technique: .myo)
        var s = session([only])
        s.addSet(to: curl)
        #expect(s.exercises[curl]?.plan(at: 0)?.isTechnique == false)
        #expect(s.exercises[curl]?.plan(at: 0)?.targetKg == 30)
        #expect(s.exercises[curl]?.plan(at: 1)?.technique == .myo)
    }

    @Test func skippingMidTechniqueOnTheLastSetFinishesTheExerciseAndAsksTheQuestions() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop),
                         exercise(row, "Evezés", last: straight())])
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0)
        let step = s.skip(pulldown)
        #expect(step == .debrief(exercise: pulldown))
        #expect(s.exercises[pulldown]?.logged.count == 2)
        #expect(s.exercises[pulldown]?.skipped == false)   // every set exists: it is done, not skipped
        #expect(s.technique == nil)
        #expect(s.currentExerciseId == pulldown)
    }

    @Test func switchingMachinesMidTechniqueAsksTheQuestionsFirst() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop),
                         exercise(row, "Evezés", last: straight())])
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0)
        let step = s.switchTo(row)
        #expect(step == .debrief(exercise: pulldown))
        #expect(s.currentExerciseId == pulldown)
        #expect(s.step == .debrief(exercise: pulldown))
    }

    @Test func postponingMidTechniqueAsksTheQuestionsFirst() {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop),
                         exercise(row, "Evezés", last: straight())])
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0)
        let step = s.postpone(pulldown)
        #expect(step == .debrief(exercise: pulldown))
        #expect(s.all.first?.id == pulldown)                 // the order did not move
    }

    @Test func aStoredPickWithoutTodaysPrescriptionIsNotLive() {
        // Techniques switched off for the block: the server still echoes the stored pick, but today's sets carry
        // no technique — nothing to show, nothing to play.
        let plain = exercise(curl, "Preacher Curl", last: straight(30, reps: 11), technique: .restDrop,
                             challenge: true, best: 7)
        let s = session([plain])
        #expect(s.exercises[curl]?.liveTechnique == nil)
        #expect(s.exercises[curl]?.liveChallenge == false)
        let live = session([exercise(curl, "Preacher Curl", last: partials, challenge: true, best: 7)])
        #expect(live.exercises[curl]?.liveChallenge == true)
    }

    @Test func theRestIsThePlansOwnOnAStyledBlock() {
        var s = session([exercise(row, "Evezés", last: straight())])
        let step = s.log(kg: 60, reps: 10, rir: 2)
        #expect(step == .rest(seconds: 120))
        #expect(s.restTotal == 120)
    }

    @Test func aSessionSavedMidTechniqueComesBack() throws {
        var s = session([exercise(pulldown, "Lat Pulldown", last: restDrop, technique: .restDrop)])
        _ = s.log(kg: 60, reps: 10, rir: 2); s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0)
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(WorkoutSession.self, from: data)
        #expect(back.technique == s.technique)
    }

    @Test func aPlanCachedBeforeTechniquesStillReads() throws {
        let old = #"{"kind":"working","targetKg":60,"targetReps":10,"targetRIR":2}"#
        let set = try JSONDecoder().decode(PrescribedSet.self, from: Data(old.utf8))
        #expect(set.legs.isEmpty)
        #expect(set.technique == nil)
    }
}
