import Foundation
import Testing
@testable import BoopCore

/// The gym block the closing ceremony builds from the frozen session (`mezo-r36n9.326` S2).
struct MovementLocalBlockTests {
    let back = UUID(), arm = UUID()

    func planned(_ id: UUID, _ name: String, _ muscle: String) -> PlannedExercise {
        PlannedExercise(id: id, name: name, muscle: muscle, type: .compound,
                        sets: [PrescribedSet(kind: .working, targetKg: 60, targetReps: 10),
                               PrescribedSet(kind: .working, targetKg: 60, targetReps: 10)],
                        warmupCount: 0, workingCount: 2, repMin: 8, repMax: 12, targetRIR: 2)
    }

    func session() -> WorkoutSession {
        var s = WorkoutSession(TodayWorkout(exercises: [planned(back, "Lehúzás", "lats"), planned(arm, "Bicepsz", "biceps")]),
                               startedAt: Date(timeIntervalSince1970: 1_000))
        _ = s.switchTo(back)
        _ = s.log(kg: 60, reps: 10, rir: 2)
        _ = s.log(kg: 55, reps: 12, rir: 1)
        _ = s.switchTo(arm)
        _ = s.log(kg: 20, reps: 10, rir: 2)
        return s
    }

    @Test func localBlockCarriesStarsAndVolume() {
        let s = session()
        let b = MovementBlock.gym(session: s, energy: WorkoutEnergy(kcal: 320, source: .watch),
                                  closedAt: Date(timeIntervalSince1970: 1_000 + 3_600), title: "Hát")
        #expect(b.id == "gym:\(s.ref.uuidString)")
        #expect(b.kind == .gym && b.title == "Hát")
        #expect(b.stars == WorkoutResult(s).stars)
        #expect(b.volumeKg == 60 * 10 + 55 * 12 + 20 * 10)
        #expect(b.minutes == 60)
        #expect(b.energy == .init(kcal: 320, source: .watch) && b.device == nil)
        #expect(b.exercises.map(\.name) == ["Lehúzás", "Bicepsz"])
        #expect(b.exercises[0].sets == [.init(weightKg: 60, reps: 10), .init(weightKg: 55, reps: 12)])
        #expect(b.comparison == nil && b.effort == nil && b.avgHr == nil)
    }

    @Test func localBlockMarksRecordExercise() throws {
        var root = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(session())) as? [String: Any])
        var flat = try #require(root["exercises"] as? [Any])
        let key = try #require(flat.firstIndex { ($0 as? String) == back.uuidString })
        var exercise = try #require(flat[key + 1] as? [String: Any])
        var logged = try #require(exercise["logged"] as? [[String: Any]])
        logged[0]["verdict"] = "record"
        exercise["logged"] = logged
        flat[key + 1] = exercise
        root["exercises"] = flat
        let s = try JSONDecoder().decode(WorkoutSession.self, from: JSONSerialization.data(withJSONObject: root))
        let b = MovementBlock.gym(session: s, energy: nil, closedAt: Date())
        #expect(b.exercises.map(\.record) == [true, false])
    }

    @Test func localBlockWithoutEnergyHasNoEnergy() {
        let b = MovementBlock.gym(session: session(), energy: nil, closedAt: Date(timeIntervalSince1970: 1_000 + 600))
        #expect(b.energy == nil)
        #expect(b.minutes == 10)
    }
}
