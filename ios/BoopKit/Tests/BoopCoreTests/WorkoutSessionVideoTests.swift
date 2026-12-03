import Foundation
import Testing
@testable import BoopCore

/// The running workout remembers each exercise's technique video (mezo-r36n9.234, spec 2026-11-30 §5.5) — and a video
/// never changes the workout itself. Ids and links are invented.
struct WorkoutSessionVideoTests {
    let press = UUID(uuidString: "f1f2f3f4-0001-4a2b-9c3d-111122223333")!
    let row = UUID(uuidString: "f1f2f3f4-0002-4a2b-9c3d-111122223333")!
    let press2 = UUID(uuidString: "f1f2f3f4-0003-4a2b-9c3d-111122223333")!
    let catPress = UUID(uuidString: "c0c0c0c0-0001-4a2b-9c3d-111122223333")!
    let catRow = UUID(uuidString: "c0c0c0c0-0002-4a2b-9c3d-111122223333")!
    let catOther = UUID(uuidString: "c0c0c0c0-0003-4a2b-9c3d-111122223333")!
    let ytA = "https://www.youtube.com/watch?v=AbCdEfGhIj1"
    let ytB = "https://www.youtube.com/watch?v=ZyXwVuTsRq2"

    func exercise(_ id: UUID, _ name: String, catalogId: UUID?, video: String?, rest: Int? = 120) -> PlannedExercise {
        var e = PlannedExercise(id: id, name: name, muscle: "chest", type: .compound,
                                sets: [PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2, restSec: rest),
                                       PrescribedSet(kind: .working, targetKg: 80, targetReps: 8, targetRIR: 2, restSec: rest)],
                                warmupCount: 0, workingCount: 2, repMin: 6, repMax: 10, targetRIR: 2, catalogId: catalogId)
        e.videoURL = video
        return e
    }
    func today(_ exercises: [PlannedExercise]) -> TodayWorkout { TodayWorkout(title: "Push", exercises: exercises) }

    @Test func builtFromAPlanWithAVideo() {
        let s = WorkoutSession(today([exercise(press, "Fekvenyomás", catalogId: catPress, video: ytA),
                                      exercise(row, "Evezés", catalogId: catRow, video: nil)]))
        #expect(s.exercises[press]?.videoURL == ytA)
        #expect(s.exercises[row]?.videoURL == nil)
    }

    @Test func oldSavedWorkoutWithoutTheKeyDecodes() throws {
        let s = WorkoutSession(today([exercise(press, "Fekvenyomás", catalogId: catPress, video: ytA)]))
        func strip(_ v: Any) -> Any {
            if let d = v as? [String: Any] { return d.filter { $0.key != "videoURL" }.mapValues(strip) }
            if let a = v as? [Any] { return a.map(strip) }
            return v
        }
        let encoded = try JSONEncoder().encode(s)
        #expect(String(decoding: encoded, as: UTF8.self).contains("videoURL"))
        let json = strip(try JSONSerialization.jsonObject(with: encoded))
        let stripped = try JSONSerialization.data(withJSONObject: json)
        #expect(!String(decoding: stripped, as: UTF8.self).contains("videoURL"))
        let old = try JSONDecoder().decode(WorkoutSession.self, from: stripped)
        #expect(old.exercises[press]?.videoURL == nil)
        #expect(old.exercises[press]?.name == "Fekvenyomás")
    }

    @Test func aFreshPlanUpdatesTheVideoByRow() {
        var s = WorkoutSession(today([exercise(press, "Fekvenyomás", catalogId: catPress, video: ytA),
                                      exercise(row, "Evezés", catalogId: catRow, video: ytB)]))
        s.apply(plan: today([exercise(press, "Fekvenyomás", catalogId: catPress, video: ytB),
                             exercise(row, "Evezés", catalogId: catRow, video: nil)]))
        #expect(s.exercises[press]?.videoURL == ytB)
        #expect(s.exercises[row]?.videoURL == nil)
    }

    @Test func anOlderServerWithoutCatalogIdKeepsTheVideo() {
        var s = WorkoutSession(today([exercise(press, "Fekvenyomás", catalogId: catPress, video: ytA)]))
        s.apply(plan: today([exercise(press, "Fekvenyomás", catalogId: nil, video: nil)]))
        #expect(s.exercises[press]?.videoURL == ytA)
    }

    @Test func bothSwapsDropTheOldVideoAndThePlanSwapTakesTheNew() {
        var s = WorkoutSession(today([exercise(press, "Fekvenyomás", catalogId: catPress, video: ytA),
                                      exercise(row, "Evezés", catalogId: catRow, video: ytA)]))
        let newA = UUID(), newB = UUID()
        s.swap(press, forId: newA, name: "Tárogatás", muscle: "chest", catalogId: catOther)
        #expect(s.exercises[newA]?.videoURL == nil)
        s.swap(row, for: exercise(newB, "Húzódzkodás", catalogId: catOther, video: ytB))
        #expect(s.exercises[newB]?.videoURL == ytB)
    }

    @Test func sameNameDifferentCatalogKeepsSeparateVideos() {
        var s = WorkoutSession(today([exercise(press, "Fekvenyomás", catalogId: catPress, video: ytA),
                                      exercise(press2, "Fekvenyomás", catalogId: catOther, video: nil)]))
        s.setVideo(ytB, catalogId: catOther)
        #expect(s.exercises[press]?.videoURL == ytA)
        #expect(s.exercises[press2]?.videoURL == ytB)
    }

    @Test func setVideoChangesOnlyTheVideo() throws {
        var s = WorkoutSession(today([exercise(press, "Fekvenyomás", catalogId: catPress, video: nil),
                                      exercise(row, "Evezés", catalogId: catRow, video: nil),
                                      exercise(press2, "Fekvenyomás 2", catalogId: catPress, video: nil)]))
        let t0 = Date()
        _ = s.log(kg: 80, reps: 8, rir: 2, now: t0)
        s.addSet(to: row)
        let before = s
        s.setVideo(ytA, catalogId: catPress)
        #expect(s.exercises[press]?.videoURL == ytA)
        #expect(s.exercises[press2]?.videoURL == ytA, "every row of that catalog exercise")
        #expect(s.exercises[row]?.videoURL == nil)
        #expect(s.order == before.order)
        #expect(s.currentExerciseId == before.currentExerciseId)
        #expect(s.currentSetIndex == before.currentSetIndex)
        #expect(s.restEndsAt == before.restEndsAt)
        #expect(s.restTotal == before.restTotal)
        #expect(s.technique == before.technique)
        for id in [press, row, press2] {
            var a = try #require(s.exercises[id]); a.videoURL = nil
            var b = try #require(before.exercises[id]); b.videoURL = nil
            #expect(a == b)
        }
    }

    @Test func currentRestEndsAtFollowsTheRunningRest() {
        var s = WorkoutSession(today([exercise(press, "Fekvenyomás", catalogId: catPress, video: nil)]))
        #expect(s.currentRestEndsAt == nil)
        let t0 = Date()
        _ = s.log(kg: 80, reps: 8, rir: 2, now: t0)
        #expect(s.currentRestEndsAt == t0.addingTimeInterval(120))
        s.skipRest()
        #expect(s.currentRestEndsAt == nil)
    }

    @Test func currentRestEndsAtPrefersATechniqueStepsRest() {
        let drop = PrescribedSet(kind: .working, targetKg: 60, targetReps: 10, targetRIR: 0, restSec: 120, technique: .restDrop,
                                 legs: [PrescribedLeg(kind: .drop, weightKg: 42.5, reps: 10, toFailure: false,
                                                      restBeforeSec: 30, dropPercent: 30)])
        let e = PlannedExercise(id: press, name: "Lehúzás", muscle: "back", type: .compound,
                                sets: [PrescribedSet(kind: .working, targetKg: 60, targetReps: 10, targetRIR: 2, restSec: 120), drop],
                                warmupCount: 0, workingCount: 2, repMin: 8, repMax: 12, targetRIR: 2, technique: .restDrop)
        var s = WorkoutSession(today([e]))
        let t0 = Date()
        _ = s.log(kg: 60, reps: 10, rir: 2, now: t0)
        s.skipRest()
        _ = s.log(kg: 60, reps: 9, rir: 0, now: t0)
        #expect(s.technique?.restEndsAt != nil)
        #expect(s.currentRestEndsAt == s.technique?.restEndsAt)
    }
}
