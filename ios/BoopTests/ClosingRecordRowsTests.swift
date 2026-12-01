import Foundation
import Testing
import BoopCore
@testable import Boop

/// The closing page's record rows (spec 2026-11-30 §5.5, §5.9): each reads what was frozen on its gold set.
@MainActor
struct ClosingRecordRowsTests {
    let rowing = UUID(uuidString: "D1D2D3D4-0001-4A2B-9C3D-111122223333")!
    let pullUp = UUID(uuidString: "D1D2D3D4-0002-4A2B-9C3D-111122223333")!

    func best(_ kg: Double, _ reps: Int) -> RecordSet { RecordSet(weightKg: kg, reps: reps, date: "2026-11-23") }

    func exercise(_ id: UUID, _ name: String, day: RecordSet?, allTime: RecordSet,
                  last: (Double, Int) = (70, 8)) -> PlannedExercise {
        PlannedExercise(id: id, name: name, muscle: "back", type: .compound,
                        sets: (0..<4).map { _ in PrescribedSet(kind: .working, targetKg: 60, targetReps: 8) },
                        warmupCount: 0, workingCount: 4, repMin: 6, repMax: 10, targetRIR: 2,
                        lastWeek: LastWeekSet(weightKg: last.0, reps: last.1, rir: 2),
                        recordBaseline: RecordBaseline(
                            scope: .day, source: .day, allTimeBest: allTime,
                            days: [RecordDay(templateSessionId: rowing, dayLabel: "Hét", isCurrent: true, best: day)]))
    }

    func rows(_ s: WorkoutSession) -> [[String?]] {
        WorkoutCeremonyFacts(session: s, closedAt: Date(), review: false).records
            .map { [$0.name, $0.label, $0.value, $0.before] }
    }

    @Test func closingRowsUseTheFrozenMark() {
        var s = WorkoutSession(TodayWorkout(exercises: [exercise(rowing, "Evezés", day: best(80, 8), allTime: best(90, 6))]))
        _ = s.log(kg: 82.5, reps: 8, rir: 2); s.skipRest()
        let dayRow: [String?] = ["Evezés", "Hétfői rekord", "82,5 kg × 8", "80 kg × 8"]
        #expect(rows(s) == [dayRow])

        // A plan refresh moves the bar and last time, but not what that set beat.
        s.apply(plan: TodayWorkout(exercises: [exercise(rowing, "Evezés", day: best(100, 5), allTime: best(110, 5),
                                                        last: (99, 5))]))
        #expect(rows(s) == [dayRow])

        // A swap keeps the old name on the old set. The new exercise's own gold gets its own name and level.
        s.swap(rowing, for: exercise(pullUp, "Húzódzkodás", day: best(10, 8), allTime: best(10, 8)))
        _ = s.log(kg: 12.5, reps: 8, rir: 1)
        #expect(rows(s) == [dayRow, ["Húzódzkodás", "Összesített csúcs", "12,5 kg × 8", "10 kg × 8"]])
    }

    /// Gold from the app before this: nobody knows what it beat, so last time must not be shown as if it had.
    @Test func oldGoldHasNoLabelAndNoBefore() throws {
        var s = WorkoutSession(TodayWorkout(exercises: [exercise(rowing, "Evezés", day: best(80, 8), allTime: best(90, 6))]))
        _ = s.log(kg: 60, reps: 8, rir: 2)
        let json = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
            .replacingOccurrences(of: #""verdict":"onTarget""#, with: #""verdict":"record""#)
        let old = try JSONDecoder().decode(WorkoutSession.self, from: Data(json.utf8))
        #expect(rows(old) == [["Evezés", nil, "60 kg × 8", nil]])
    }
}
