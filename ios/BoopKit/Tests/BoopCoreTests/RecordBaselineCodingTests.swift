import Foundation
import Testing
@testable import BoopCore

/// A plan cached by the app version before per-day records: that build's own encoder wrote it (example values).
private let oldPlanJSON = #"""
    {"dayLabel":"Hét","exercises":[{"anchorKg":80,"challenge":false,"id":"D1D2D3D4-0001-4A2B-9C3D-111122223333",
    "lastWeek":{"reps":8,"rir":2,"weightKg":77.5},"muscle":"chest","name":"Fekvenyomás","note":"Lassan le",
    "planSlot":true,"progression":{"deltaKg":2.5,"lever":"weight","rationale":"Példa indoklás","targetKg":80,
    "targetReps":8},"rationale":"Példa indoklás","repMax":10,"repMin":6,"sets":[{"kind":"working","legs":[],
    "restSec":120,"targetKg":80,"targetRIR":2,"targetReps":8},{"kind":"working","legs":[{"dropPercent":30,
    "kind":"drop","reps":10,"restBeforeSec":30,"toFailure":false,"weightKg":42.5}],"restSec":120,"targetKg":60,
    "targetRIR":0,"targetReps":10,"technique":"rest_drop"}],"targetRIR":2,"technique":"rest_drop",
    "type":"compound","warmupCount":1,"workingCount":2},{"challenge":false,
    "id":"D1D2D3D4-0002-4A2B-9C3D-111122223333","lastWeek":{"reps":9,"rir":1,"weightKg":70},"muscle":"back",
    "name":"Evezés","planSlot":true,"repMax":10,"repMin":6,"sets":[{"kind":"working","legs":[],"restSec":120,
    "targetKg":80,"targetRIR":2,"targetReps":8}],"targetRIR":2,"type":"compound","warmupCount":0,
    "workingCount":1}],"templateSessionId":"A1B2C3D4-0001-4A2B-9C3D-111122223333","title":"Pull Day",
    "weekDoneDates":["2026-11-16"]}
    """#

/// A running workout saved by the same version: a gold set, a finished technique set and a set added after it.
private let oldWorkoutJSON = #"""
    {"currentExerciseId":"D1D2D3D4-0001-4A2B-9C3D-111122223333","currentSetIndex":2,
    "exercises":["D1D2D3D4-0002-4A2B-9C3D-111122223333",{"adjustment":0,"bestKg":70,"bestReps":9,
    "challenge":false,"id":"D1D2D3D4-0002-4A2B-9C3D-111122223333","logged":[],"muscle":"back","name":"Evezés",
    "planned":[{"kind":"working","legs":[],"restSec":120,"targetKg":80,"targetRIR":2,"targetReps":8}],
    "skipped":false},"D1D2D3D4-0001-4A2B-9C3D-111122223333",{"adjustment":1,"bestKg":77.5,"bestReps":8,
    "challenge":false,"id":"D1D2D3D4-0001-4A2B-9C3D-111122223333","logged":[{"at":800000000,
    "id":"6218A1C2-37F3-4521-9F72-48F1ABED340A","kg":80,"kind":"working","reps":8,"rir":2,"verdict":"record"},
    {"at":800000090,"id":"5230867D-4B85-4D41-8500-C788A9368329","kg":60,"kind":"working","reps":10,"rir":0,
    "technique":"rest_drop","verdict":"onTarget"}],"muscle":"chest","name":"Fekvenyomás","note":"Lassan le",
    "planned":[{"kind":"working","legs":[],"restSec":120,"targetKg":80,"targetRIR":2,"targetReps":8},
    {"kind":"working","legs":[{"dropPercent":30,"kind":"drop","reps":10,"restBeforeSec":30,"toFailure":false,
    "weightKg":42.5}],"restSec":120,"targetKg":60,"targetRIR":0,"targetReps":10,"technique":"rest_drop"}],
    "skipped":false,"specialAt":1,"technique":"rest_drop"}],"order":["D1D2D3D4-0001-4A2B-9C3D-111122223333",
    "D1D2D3D4-0002-4A2B-9C3D-111122223333"],"ref":"B1B2B3B4-0001-4A2B-9C3D-111122223333","startedAt":800000000,
    "templateSessionId":"A1B2C3D4-0001-4A2B-9C3D-111122223333"}
    """#

/// The stored baseline (spec 2026-11-30 §5.6): older data still opens, and a value this version doesn't know costs
/// that exercise its baseline and nothing else.
@MainActor
struct RecordBaselineCodingTests {
    let press = UUID(uuidString: "D1D2D3D4-0001-4A2B-9C3D-111122223333")!
    let row = UUID(uuidString: "D1D2D3D4-0002-4A2B-9C3D-111122223333")!
    let monday = UUID(uuidString: "A1B2C3D4-0001-4A2B-9C3D-111122223333")!
    let catalog = UUID(uuidString: "C1C2C3C4-0001-4A2B-9C3D-111122223333")!

    var perDay: RecordBaseline {
        RecordBaseline(scope: .day, source: .firstOnDay,
                       allTimeBest: RecordSet(weightKg: 85, reps: 8, date: "2026-11-12"),
                       days: [RecordDay(templateSessionId: monday, dayLabel: "Hét", isCurrent: true),
                              RecordDay(templateSessionId: UUID(uuidString: "A1B2C3D4-0002-4A2B-9C3D-111122223333")!,
                                        isCurrent: false, best: RecordSet(reps: 12, date: "2026-11-12"))])
    }

    let shared = RecordBaseline(scope: .shared, source: .shared,
                                allTimeBest: RecordSet(weightKg: 70, reps: 9, date: "2026-11-10"))

    var plan: TodayWorkout {
        func exercise(_ id: UUID, _ name: String, _ baseline: RecordBaseline) -> PlannedExercise {
            PlannedExercise(id: id, name: name, muscle: "chest", type: .compound,
                            sets: (0..<3).map { _ in PrescribedSet(kind: .working, targetKg: 80, targetReps: 8) },
                            warmupCount: 0, workingCount: 3, repMin: 6, repMax: 10, targetRIR: 2,
                            lastWeek: LastWeekSet(weightKg: 77.5, reps: 8, rir: 2, date: "2026-11-09"),
                            note: "Lassan le", catalogId: catalog, recordBaseline: baseline)
        }
        return TodayWorkout(templateSessionId: monday, dayLabel: "Hét", title: "Pull Day",
                            exercises: [exercise(press, "Fekvenyomás", perDay), exercise(row, "Evezés", shared)])
    }

    /// A gold set, then a swap that carries it, then one set of the new exercise.
    var workout: WorkoutSession {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var s = WorkoutSession(plan, startedAt: start)
        _ = s.log(kg: 90, reps: 8, rir: 2, now: start); s.skipRest()
        var other = plan.exercises[0]
        other.name = "Ferde nyomás"
        s.swap(press, for: other)
        _ = s.log(kg: 80, reps: 8, rir: 2, now: start.addingTimeInterval(200)); s.skipRest()
        return s
    }

    func reread<T: Codable>(_ value: T, _ change: (String) -> String = { $0 }) throws -> T {
        let json = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
        return try JSONDecoder().decode(T.self, from: Data(change(json).utf8))
    }

    @Test func oldPlanStillOpens() throws {
        let old = try JSONDecoder().decode(TodayWorkout.self, from: Data(oldPlanJSON.utf8))
        #expect(old.exercises.map(\.name) == ["Fekvenyomás", "Evezés"])
        #expect(old.exercises[0].sets.map(\.technique) == [nil, .restDrop])
        #expect(old.exercises[0].note == "Lassan le")
        #expect(old.exercises.map(\.lastWeek) == [LastWeekSet(weightKg: 77.5, reps: 8, rir: 2),
                                                  LastWeekSet(weightKg: 70, reps: 9, rir: 1)])
        #expect(old.exercises.allSatisfy { $0.catalogId == nil && $0.recordBaseline == nil })

        // A baseline added to that JSON is read, so the nils above are real and not just keys nobody looks at.
        let withBaseline = oldPlanJSON.replacingOccurrences(
            of: #""name":"Evezés""#,
            with: #""name":"Evezés","catalogId":"\#(catalog)","recordBaseline":{"scope":"SHARED","source":"SHARED","days":[]}"#)
        let read = try JSONDecoder().decode(TodayWorkout.self, from: Data(withBaseline.utf8))
        #expect(read.exercises[1].catalogId == catalog)
        #expect(read.exercises[1].recordBaseline == RecordBaseline(scope: .shared, source: .shared))
    }

    @Test func oldWorkoutStillOpensWithoutNewGold() throws {
        var old = try JSONDecoder().decode(WorkoutSession.self, from: Data(oldWorkoutJSON.utf8))
        let before = try #require(old.exercises[press])
        #expect(before.logged.map(\.verdict) == [.record, .onTarget])
        #expect(before.logged.map(\.technique) == [nil, .restDrop])
        #expect(before.logged.allSatisfy { $0.recordMark == nil && $0.carriedFrom == nil })
        #expect(before.specialAt == 1)
        #expect(before.plan(at: 1)?.technique == .restDrop)
        #expect(before.catalogId == nil && before.recordBaseline == nil)

        // Far above last time's 77.5 × 8: the old rule would call this gold.
        _ = old.log(kg: 100, reps: 12, rir: 1)
        #expect(old.exercises[press]?.logged.map(\.verdict) == [.record, .onTarget, .above])
        #expect(old.exercises[press]?.logged.last?.recordMark == nil)
        #expect(old.exercises[press]?.specialAt == 1)
    }

    @Test(arguments: [("\"scope\":\"DAY\"", "\"scope\":\"WEEK\""),
                      ("\"source\":\"FIRST_ON_DAY\"", "\"source\":\"BLOCK\"")])
    func unknownScopeDropsOnlyTheBaseline(known: String, unknown: String) async throws {
        func swapIn(_ json: String) -> String { json.replacingOccurrences(of: known, with: unknown) }

        // The plan cache: the other exercise and every other field stay.
        #expect(String(decoding: try JSONEncoder().encode(plan), as: UTF8.self).contains(known))
        var expectedPlan = plan
        expectedPlan.exercises[0].recordBaseline = nil
        #expect(try reread(plan, swapIn) == expectedPlan)

        // A saved workout.
        let saved = workout
        #expect(String(decoding: try JSONEncoder().encode(saved), as: UTF8.self).contains(known))
        let opened = try reread(saved, swapIn)
        #expect(opened.exercises[press]?.recordBaseline == nil)
        var expected = saved.exercises
        expected[press]?.recordBaseline = nil
        #expect(opened.exercises == expected)
        #expect(opened.order == saved.order && opened.ref == saved.ref && opened.startedAt == saved.startedAt)
        #expect(opened.currentExerciseId == saved.currentExerciseId && opened.currentSetIndex == saved.currentSetIndex)

        // The wire.
        let wire = #"""
        {"templateSessionId":"\#(monday)","dayLabel":"Hét","title":"Pull Day","weekDoneDates":[],"exercises":[
          {"id":"\#(press)","name":"Fekvenyomás","muscle":"chest","warmupSets":0,"workingSets":2,"repMin":6,
           "repMax":10,"targetRIR":2,"type":"compound","note":"Lassan le","catalogId":"\#(catalog)",
           "lastWeek":{"weightKg":77.5,"reps":8,"rir":2,"date":"2026-11-09"},
           "recordBaseline":{"scope":"DAY","source":"FIRST_ON_DAY","days":[]}},
          {"id":"\#(row)","name":"Evezés","muscle":"back","warmupSets":0,"workingSets":2,"repMin":6,
           "repMax":10,"targetRIR":2,"type":"compound",
           "recordBaseline":{"scope":"SHARED","source":"SHARED","days":[]}}]}
        """#
        let stub = StubTransport(), tokens = MemoryTokenStore()
        try tokens.write("t0")
        stub.on("getTodayWorkout", .json(200, swapIn(wire)))
        let today = try await TrainClient(client: makeClient(tokens: tokens, transport: stub)).todayWorkout()
        try #require(today.exercises.count == 2)
        #expect(today.exercises.map(\.recordBaseline) == [nil, RecordBaseline(scope: .shared, source: .shared)])
        #expect(today.exercises[0].catalogId == catalog)
        #expect(today.exercises[0].lastWeek?.date == "2026-11-09")
        #expect(today.exercises[0].note == "Lassan le")
    }

    @Test func roundTrip() throws {
        let back = try reread(plan)
        #expect(back == plan)
        #expect(back.exercises.map(\.recordBaseline) == [perDay, shared])
        #expect(back.exercises.map(\.catalogId) == [catalog, catalog])
        #expect(back.exercises[0].lastWeek?.date == "2026-11-09")

        let saved = workout
        let opened = try reread(saved)
        #expect(opened == saved)
        let logged = try #require(opened.exercises[press]?.logged)
        #expect(logged.map(\.carriedFrom) == ["Fekvenyomás", nil])
        #expect(logged.map(\.recordMark)
                == [RecordMark(level: .allTime, previousKg: 85, previousReps: 8), nil])
        #expect(opened.exercises[press]?.recordBaseline == perDay)
        #expect(opened.exercises[press]?.catalogId == catalog)
    }
}
