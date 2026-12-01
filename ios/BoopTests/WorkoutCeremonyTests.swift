import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// The first step of the workout close (mezo-r36n9.240.6): what it says, and its one pass.
@MainActor
struct WorkoutCeremonyFactsTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// One exercise and what happened to it. `best` is his earlier best, as last time and as the all-time bar (since
    /// mezo-r36n9.235 gold needs a bar): a heavier set becomes a record.
    struct Row {
        var name = "Gyakorlat", muscle = "chest"
        var plan: [(kg: Double?, reps: Int)]
        var done: [(kg: Double?, reps: Int)] = []
        var best: (kg: Double, reps: Int)?
        var skip = false
    }

    func session(_ rows: Row...) -> WorkoutSession {
        let planned = rows.map { row in
            PlannedExercise(id: UUID(), name: row.name, muscle: row.muscle, type: .compound,
                            sets: row.plan.map { PrescribedSet(kind: .working, targetKg: $0.kg, targetReps: $0.reps) },
                            warmupCount: 0, workingCount: row.plan.count, repMin: 6, repMax: 12, targetRIR: 2,
                            lastWeek: row.best.map { LastWeekSet(weightKg: $0.kg, reps: $0.reps, rir: 2) },
                            recordBaseline: row.best.map {
                                RecordBaseline(scope: .shared, source: .shared,
                                               allTimeBest: RecordSet(weightKg: $0.kg, reps: $0.reps, date: "2026-11-23"))
                            })
        }
        var s = WorkoutSession(TodayWorkout(exercises: planned), startedAt: start)
        for (row, e) in zip(rows, planned) {
            if !row.done.isEmpty { _ = s.switchTo(e.id) }
            for set in row.done { _ = s.log(kg: set.kg, reps: set.reps, rir: nil, now: start) }
            if row.skip { _ = s.skip(e.id) }
        }
        return s
    }

    func facts(_ s: WorkoutSession, minutes: Double = 65, review: Bool = false) -> WorkoutCeremonyFacts {
        WorkoutCeremonyFacts(session: s, closedAt: start.addingTimeInterval(minutes * 60), review: review)
    }

    @Test func minutesStayFixed() {
        let s = session(Row(plan: [(80, 8)], done: [(80, 8)]))
        #expect(facts(s).eyebrow == "Edzés lezárva · 65 perc")
        #expect(facts(s, review: true).eyebrow == "A mai edzésed · 65 perc")
        #expect(facts(s, minutes: 0.2).eyebrow == "Edzés lezárva · 1 perc")
    }

    @Test func skippedSetsStayInTheOtherSections() {
        let s = session(Row(plan: [(80, 8)], done: [(80, 8)]),
                        Row(name: "Evezés", muscle: "back", plan: [(60, 10), (60, 10)], done: [(62.5, 10)],
                            best: (60, 10), skip: true))
        let f = facts(s)
        #expect(f.result.stars == 5)                                  // the skipped exercise is neutral
        #expect(f.totals.map(\.value) == [2, 18, 1265])
        #expect(Set(f.heat.map(\.muscle)) == ["chest", "back"])
        #expect(Set(f.muscleRows.map(\.name)) == ["mell", "hát"])
        #expect(f.records.map(\.name) == ["Evezés"])
    }

    /// `.235` keeps this one: a record is a record even when he skipped the rest of the exercise.
    @Test func recordsOfSkippedExercisesCount() {
        let f = facts(session(Row(name: "Evezés", plan: [(60, 10), (60, 10)], done: [(62.5, 10)], best: (60, 8), skip: true)))
        #expect(f.records == [WorkoutRecord(name: "Evezés", value: "62,5 kg × 10", before: "60 kg × 8",
                                                label: "Összesített csúcs")])
    }

    @Test func subtitleWithoutCountedSets() {
        let skipped = Row(plan: [(60, 10)], skip: true)
        #expect(facts(session(skipped)).subtitle == nil)
        let record = Row(plan: [(60, 10), (60, 10)], done: [(62.5, 10)], best: (60, 10), skip: true)
        #expect(facts(session(record)).subtitle == "1 új rekord.")
    }

    @Test func subtitleIsTodaysText() {
        let plan: [(kg: Double?, reps: Int)] = [(80, 8), (80, 8)]
        #expect(facts(session(Row(plan: plan))).subtitle == "0 szett a 2-ból.")
        #expect(facts(session(Row(plan: plan, done: [(80, 8)]))).subtitle == "1 szett a 2-ból.")
        #expect(facts(session(Row(plan: plan, done: plan))).subtitle == "Mind a 2 szett megvan.")
        #expect(facts(session(Row(plan: plan, done: [(80, 8)], best: (75, 8)))).subtitle
                == "1 szett a 2-ból, és 1 új rekord.")
    }

    @Test func noWeightNoKgCell() {
        let bodyweight = session(Row(plan: [(nil, 10)], done: [(nil, 10)]))
        #expect(facts(bodyweight).totals.map(\.label) == ["szett", "ismétlés"])
        let empty = session(Row(plan: [(80, 8)]))
        #expect(facts(empty).totals.map(\.value) == [0, 0, 0])
        #expect(facts(empty).totals.map(\.label) == ["szett", "ismétlés", "kg megmozgatva"])
        let weighted = session(Row(plan: [(80, 8)], done: [(80, 8)]))
        #expect(facts(weighted).totals.map(\.value) == [1, 8, 640])
    }

    @Test func numbersAreGrouped() {
        #expect(ceremonyNumber(12_340) == "12\u{00A0}340")
        #expect(ceremonyNumber(640) == "640")
        let f = facts(session(Row(plan: [(80, 8)], done: [(82.5, 8)], best: (80, 8))))
        #expect(f.records.map(\.value) == ["82,5 kg × 8"])
        #expect(f.records.map(\.before) == ["80 kg × 8"])
    }

    /// The body keeps the plan's own keys; only the rows are merged by the name he reads.
    @Test func theBodyMapKeepsItsOwnKeys() {
        let f = facts(session(Row(muscle: "back", plan: [(60, 10), (60, 10)], done: [(60, 10), (60, 10)]),
                              Row(muscle: "traps", plan: [(20, 10)], done: [(20, 10)])))
        #expect(f.heat.sorted { $0.level > $1.level }.map(\.muscle) == ["back", "traps"])
        #expect(f.heat.map(\.level).sorted() == [0.5, 1])
        #expect(f.muscleRows == [WorkoutMuscleRow(name: "hát", sets: 3, level: 1)])
    }

    /// The haptic waits for the last star he earned; a single star lights earlier than the last of several.
    @Test func theLastEarnedStarSetsTheBeat() {
        let one = facts(session(Row(plan: Array(repeating: (100, 10), count: 30), done: [(100, 10)])))
        #expect(one.result.stars == 0.5)
        #expect(abs(one.lastStarLights - 1.3) < 0.000_001)
        #expect(abs(facts(session(Row(plan: [(80, 8)], done: [(80, 8)]))).lastStarLights - 1.7) < 0.000_001)
    }
}

@MainActor
struct CeremonyPassTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func pass(still: Bool = false, silent: Bool = false) -> CeremonyPass {
        CeremonyPass(total: 2.7, hapticAt: 1.7, still: still, silent: silent)
    }

    @Test func skipSettlesAndPlaysOnce() {
        let p = pass()
        p.begin(at: t0)
        p.skip()
        #expect(p.settled)
        #expect(p.hapticCount == 1)
        #expect(p.time(at: t0) == 2.7)
        p.skip()
        p.reached(1.7)
        #expect(p.hapticCount == 1)
    }

    @Test func hapticOnTheLastStar() {
        let p = pass()
        p.begin(at: t0)
        p.reached(1.69)
        #expect(p.hapticCount == 0)
        p.reached(1.7)
        #expect(p.hapticCount == 1)
        #expect(!p.settled)
        p.reached(2.7)
        #expect(p.hapticCount == 1)
    }

    @Test func reduceMotionStartsSettled() {
        let p = pass(still: true)
        #expect(p.settled)
        #expect(p.time(at: t0) == 2.7)
        #expect(p.hapticCount == 0)
        p.begin(at: t0)
        #expect(p.hapticCount == 1)
    }

    @Test func silentNeverPlays() {
        let review = pass(still: true, silent: true)
        review.begin(at: t0)
        #expect(review.hapticCount == 0)
        let noStars = pass(silent: true)
        noStars.begin(at: t0)
        noStars.reached(1.7)
        noStars.reached(2.7)
        #expect(noStars.settled)
        #expect(noStars.hapticCount == 0)
        let skipped = pass(silent: true)
        skipped.begin(at: t0)
        skipped.skip()
        #expect(skipped.hapticCount == 0)
    }

    @Test func settlesAndStopsAtTheEnd() {
        let p = pass()
        #expect(p.time(at: t0) == 0)                                  // nothing moves before it begins
        p.begin(at: t0)
        #expect(abs(p.time(at: t0.addingTimeInterval(1)) - 1) < 0.000_001)
        #expect(p.time(at: t0.addingTimeInterval(-1)) == 0)
        #expect(p.time(at: t0.addingTimeInterval(60)) == 2.7)
        #expect(!p.settled)
        p.reached(2.7)
        #expect(p.settled)
        #expect(p.time(at: t0) == 2.7)
    }

    /// The page's own run: the haptic once, then the frame clock rests.
    @Test func runPlaysOnceAndSettles() async {
        let p = CeremonyPass(total: 0.1, hapticAt: 0.05, still: false, silent: false)
        #expect(!p.paused)
        await p.run()
        #expect(p.hapticCount == 1)
        #expect(p.settled)
        #expect(p.paused)
        await p.run()
        #expect(p.hapticCount == 1)
    }

    @Test func aSkipDuringTheRunEndsIt() async {
        let p = CeremonyPass(total: 0.4, hapticAt: 0.2, still: false, silent: false)
        let run = Task { await p.run() }
        while p.time(at: Date()) == 0 { await Task.yield() }
        p.skip()
        #expect(p.paused)
        await run.value
        #expect(p.hapticCount == 1)
    }

    @Test func goingBackDoesNotReplay() {
        let p = pass()
        p.begin(at: t0)
        p.reached(2.7)
        p.begin(at: t0.addingTimeInterval(10))
        #expect(p.settled)
        #expect(p.hapticCount == 1)
        #expect(p.time(at: t0.addingTimeInterval(10)) == 2.7)
        let running = pass()
        running.begin(at: t0)
        running.begin(at: t0.addingTimeInterval(1))
        #expect(abs(running.time(at: t0.addingTimeInterval(2)) - 2) < 0.000_001)
    }
}
