import Foundation
import Testing
@testable import BoopCore

/// What the Rekordok sheet says (spec 2026-11-30 §5.8). Example values only.
struct RecordsSheetModelTests {
    let rowId = UUID(uuidString: "C1C2C3C4-0001-4A2B-9C3D-111122223333")!
    let otherId = UUID(uuidString: "C1C2C3C4-0002-4A2B-9C3D-111122223333")!
    let today = "2026-11-30"

    func best(_ kg: Double?, _ reps: Int, _ date: String = "2026-11-23") -> RecordSet {
        RecordSet(weightKg: kg, reps: reps, date: date)
    }

    func day(_ label: String?, _ best: RecordSet? = nil, current: Bool = false) -> RecordDay {
        RecordDay(templateSessionId: UUID(), dayLabel: label, isCurrent: current, best: best)
    }

    func perDay(_ days: [RecordDay], allTime: RecordSet?) -> RecordBaseline {
        RecordBaseline(scope: .day, source: .day, allTimeBest: allTime, days: days)
    }

    func exercise(_ baseline: RecordBaseline?, logged: [SessionSet] = [], name: String = "Evezés",
                  catalogId: UUID? = nil) -> SessionExercise {
        SessionExercise(id: UUID(), name: name, muscle: "back", planned: [], logged: logged,
                        catalogId: catalogId, recordBaseline: baseline)
    }

    func record(_ name: String, catalogId: UUID? = nil) -> ExerciseRecord {
        ExerciseRecord(catalogId: catalogId, name: name, muscle: "back", type: .compound,
                       totalVolume: 1000, totalSets: 78, totalReps: 600, sessionCount: 24)
    }

    func model(_ e: SessionExercise, _ load: RecordsLoad = .loaded([])) -> RecordsSheetModel {
        RecordsSheetModel(exercise: e, records: load, today: today)
    }

    @Test func dayWithRecord() {
        let m = model(exercise(perDay([day("Hét", best(82.5, 8), current: true), day("Csü", best(75, 9))],
                                      allTime: best(87.5, 6, "2026-09-14"))))
        #expect(m.hero == .best(title: "Hétfői rekord", set: best(82.5, 8)))
        #expect(m.allTime == best(87.5, 6, "2026-09-14"))
        #expect(m.days.map(\.name) == ["Hétfő", "Csütörtök"])
        #expect(m.days.map(\.best) == [best(82.5, 8), best(75, 9)])
        #expect(m.days.map(\.isCurrent) == [true, false])
        #expect(!m.legacy)
    }

    @Test func firstTimeHasNoNumber() {
        let m = model(exercise(perDay([day("Hét", current: true), day("Csü", best(75, 9))], allTime: best(87.5, 6))))
        #expect(m.hero == .firstTime(title: "Hétfői rekord"))
        #expect(m.allTime == best(87.5, 6))
    }

    @Test func sharedHeroIsAllTimeWithoutDays() {
        let shared = RecordBaseline(scope: .shared, source: .shared, allTimeBest: best(87.5, 6))
        let m = model(exercise(shared))
        #expect(m.hero == .best(title: "Összesített csúcs", set: best(87.5, 6)))
        #expect(m.allTime == nil)
        #expect(m.days.isEmpty)
        #expect(m.scale == nil)
    }

    @Test func todaysSetsShowAtOnce() {
        let sets = [SessionSet(kg: 85, reps: 8), SessionSet(kg: 90, reps: 5), SessionSet(kg: nil, reps: 20)]
        let m = model(exercise(perDay([day("Hét", best(82.5, 8), current: true), day("Csü", best(75, 9))],
                                      allTime: best(87.5, 6)), logged: sets))
        #expect(m.hero == .best(title: "Hétfői rekord", set: best(90, 5, today)))
        #expect(m.allTime == best(90, 5, today))
        #expect(m.days.map(\.best) == [best(90, 5, today), best(75, 9)], "only today's day moves")

        // The first set of a first-time day is its record at once, and doesn't touch the all-time best.
        let first = model(exercise(perDay([day("Hét", current: true)], allTime: best(87.5, 6)),
                                   logged: [SessionSet(kg: 60, reps: 8)]))
        #expect(first.hero == .best(title: "Hétfői rekord", set: best(60, 8, today)))
        #expect(first.allTime == best(87.5, 6))

        // Doing the same again keeps the day it was first done.
        let same = model(exercise(perDay([day("Hét", best(82.5, 8), current: true)], allTime: best(87.5, 6)),
                                  logged: [SessionSet(kg: 82.5, reps: 8)]))
        #expect(same.hero == .best(title: "Hétfői rekord", set: best(82.5, 8)))

        let shared = RecordBaseline(scope: .shared, source: .shared, allTimeBest: best(87.5, 6))
        #expect(model(exercise(shared, logged: sets)).hero == .best(title: "Összesített csúcs", set: best(90, 5, today)))
    }

    @Test func carriedSetsAreLeftOut() {
        let carried = SessionSet(kg: 200, reps: 10, carriedFrom: "Fekvenyomás")
        let m = model(exercise(perDay([day("Hét", best(82.5, 8), current: true)], allTime: best(87.5, 6)),
                               logged: [carried]))
        #expect(m.hero == .best(title: "Hétfői rekord", set: best(82.5, 8)))
        #expect(m.allTime == best(87.5, 6))
        #expect(m.days.map(\.best) == [best(82.5, 8)])
    }

    @Test func warmupsAreLeftOut() {
        let m = model(exercise(perDay([day("Hét", current: true)], allTime: best(87.5, 6)),
                               logged: [SessionSet(kind: .warmup, kg: 200, reps: 10)]))
        #expect(m.hero == .firstTime(title: "Hétfői rekord"))
        #expect(m.allTime == best(87.5, 6))
    }

    @Test func dayWithoutARecord() {
        let m = model(exercise(perDay([day("Hét", best(82.5, 8), current: true), day("Szo"), day("Láb A"), day(nil)],
                                      allTime: best(87.5, 6))))
        #expect(m.days.map(\.name) == ["Hétfő", "Szombat", "Láb A", "Edzésnap"])
        #expect(m.days.map(\.text) == ["82,5 kg × 8", "még nincs", "még nincs", "még nincs"])
        // A day whose label names no weekday has no weekday in its title either.
        let unnamed = model(exercise(perDay([day("Láb A", best(80, 8), current: true)], allTime: best(80, 8))))
        #expect(unnamed.hero == .best(title: "Napi rekord", set: best(80, 8)))
    }

    @Test func scaleIsFiveKgAround() {
        func scale(_ bests: [RecordSet?]) -> [Double]? {
            let days = bests.enumerated().map { day("Hét", $0.element, current: $0.offset == 0) }
            return model(exercise(perDay(days, allTime: best(100, 1)))).scale.map { [$0.low, $0.high] }
        }
        #expect(scale([best(82.5, 8), best(75, 9), nil]) == [70, 87.5])
        #expect(scale([best(80, 8)]) == [75, 85])
        #expect(scale([nil, nil]) == nil)
    }

    @Test func matchesByCatalogIdThenName() {
        let baseline = RecordBaseline(scope: .shared, source: .shared)
        func matched(_ catalogId: UUID?, _ records: [ExerciseRecord]) -> ExerciseRecord? {
            if case .rows(let r) = model(exercise(baseline, catalogId: catalogId), .loaded(records)).totals { r } else { nil }
        }
        let renamed = record("Barbell Row", catalogId: rowId), sameName = record("Evezés", catalogId: otherId)
        #expect(matched(rowId, [sameName, renamed]) == renamed, "ids on both sides: the id decides")
        #expect(matched(rowId, [sameName]) == nil, "the same name with another id is another exercise")
        let noId = record("evezés")
        #expect(matched(rowId, [noId]) == noId, "no id on the record: the name, ignoring case")
        #expect(matched(nil, [sameName]) == sameName, "no id on the exercise: the name")
        #expect(matched(rowId, [noId, renamed]) == renamed, "an id match comes before a name match")
    }

    @Test func legacyWithoutBaseline() {
        let old = record("Evezés")
        let m = model(exercise(nil, logged: [SessionSet(kg: 90, reps: 5)]), .loaded([old]))
        #expect(m.legacy)
        #expect(m.hero == .none)
        #expect(m.allTime == nil && m.days.isEmpty && m.scale == nil)
        #expect(m.totals == .rows(old))
    }

    @Test func noHistoryAtAll() {
        for baseline in [RecordBaseline(scope: .shared, source: .shared),
                         perDay([day("Hét", current: true), day("Csü")], allTime: nil)] {
            let m = model(exercise(baseline))
            #expect(m.hero == .none)
            #expect(m.allTime == nil && m.days.isEmpty)
            #expect(m.totals == .empty)
            #expect(m.isEmpty)
        }
        // His first set ever: there is something to show, so the empty state goes.
        let first = model(exercise(RecordBaseline(scope: .shared, source: .shared),
                                   logged: [SessionSet(kg: 60, reps: 8)]))
        #expect(!first.isEmpty)
    }

    @Test func failedIsNotEmpty() {
        let m = model(exercise(RecordBaseline(scope: .shared, source: .shared)), .failed)
        #expect(m.totals == .failed)
        #expect(!m.isEmpty)
        #expect(model(exercise(nil), .failed).totals == .failed)
    }

    @Test func loadingIsNotEmpty() {
        let m = model(exercise(RecordBaseline(scope: .shared, source: .shared)), .loading)
        #expect(m.totals == .loading)
        #expect(!m.isEmpty)
        #expect(model(exercise(nil), .loading).totals == .loading)
    }

    /// In a block with two alternating weeks a workout stands on many days, so the rows are workouts (mezo-r36n9.593).
    @Test func alternatingWeeksListTheWorkoutsNotTheWeekdays() {
        func named(_ workout: String, _ d: RecordDay) -> RecordDay { var d = d; d.workout = workout; return d }
        let m = model(exercise(perDay([named("A edzés", day("Hét", best(82.5, 8), current: true)), named("B edzés", day("Hét"))],
                                      allTime: best(87.5, 6))))
        #expect(m.hero == .best(title: "Edzésrekord", set: best(82.5, 8)))
        #expect(m.days.map(\.name) == ["A edzés", "B edzés"])
    }
}
