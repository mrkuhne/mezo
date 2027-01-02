import Foundation
import Testing
@testable import BoopCore

private let sessionId = "a1b2c3d4-0001-4a2b-9c3d-111122223333"
private let pressId = "a1b2c3d4-0002-4a2b-9c3d-111122223333"

/// Today's day with the hypertrophy engine on: the first exercise carries two warmups, three working sets and the
/// engine's own HU rationale.
private func todayJSON() -> String {
    #"""
    {"templateSessionId":"\#(sessionId)","dayLabel":"Hét","title":"Pull Day","durationEst":62,
     "exercises":[
       {"id":"\#(pressId)","name":"Fekvenyomás","muscle":"chest","warmupSets":2,"workingSets":3,
        "repMin":6,"repMax":10,"targetRIR":2,"type":"compound","anchorWeightKg":77.5,"planSlot":true,
        "prescribedSets":[
          {"kind":"warmup","targetWeightKg":40,"targetReps":8},
          {"kind":"warmup","targetWeightKg":60,"targetReps":5},
          {"kind":"working","targetWeightKg":80,"targetReps":8,"targetRIR":2},
          {"kind":"working","targetWeightKg":80,"targetReps":8,"targetRIR":2},
          {"kind":"working","targetWeightKg":80,"targetReps":7,"targetRIR":1}],
        "lastWeek":{"weightKg":77.5,"reps":8,"rir":3},
        "progression":{"lever":"weight","deltaKg":2.5,"targetWeightKg":80,"targetReps":8,
                       "rationale":"Múlt hét 8 × 77.5 kg (RIR 3) → +2.5 kg"},
        "rationale":"Múlt hét 8 × 77.5 kg (RIR 3) → +2.5 kg"}],
     "weekDoneDates":["2026-11-16"]}
    """#
}

/// The same day on a first session: no anchor weight and no per-set targets at all. Nothing may invent a 0 kg here.
private func todayWithoutWeightsJSON() -> String {
    #"""
    {"templateSessionId":"\#(sessionId)","dayLabel":"Hét","title":"Pull Day",
     "exercises":[
       {"id":"\#(pressId)","name":"Fekvenyomás","muscle":"chest","warmupSets":1,"workingSets":3,
        "repMin":6,"repMax":10,"targetRIR":2,"type":"compound","planSlot":true}],
     "weekDoneDates":[]}
    """#
}

@MainActor
struct TrainClientReadTests {
    let stub = StubTransport()
    let tokens = MemoryTokenStore()

    func train() throws -> TrainClient {
        try tokens.write("t0")
        let tz = TimeZone(identifier: "Europe/Budapest")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        return TrainClient(client: makeClient(tokens: tokens, transport: stub, timeZone: tz), calendar: cal)
    }

    func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Budapest")!
        return cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    @Test func todayWorkoutMapsPrescribedSetsAndRationale() async throws {
        stub.on("getTodayWorkout", .json(200, todayJSON()))
        let today = try await train().todayWorkout()

        let first = try #require(today.exercises.first)
        // The warm-ups never reach the app (owner, 2026-11-25) — but their count is kept for a write to hand back.
        #expect(first.sets.filter { $0.kind == .warmup }.isEmpty)
        #expect(first.warmupCount == 2)
        #expect(first.sets.filter { $0.kind == .working }.count == 3)
        #expect(first.rationale == "Múlt hét 8 × 77.5 kg (RIR 3) → +2.5 kg")
        #expect(first.sets.first?.targetKg == 80)
        #expect(today.title == "Pull Day")
        #expect(today.weekDoneDates == ["2026-11-16"])
    }

    @Test func todayWorkoutKeepsNilApartFromZero() async throws {
        stub.on("getTodayWorkout", .json(200, todayWithoutWeightsJSON()))
        let today = try await train().todayWorkout()

        let first = try #require(today.exercises.first)
        // The counts are still known, so the player can show the three working rows — but not one claims a weight.
        #expect(first.sets.count == 3)
        #expect(first.sets[0].targetKg == nil)
        #expect(first.sets.allSatisfy { $0.targetKg == nil })
        #expect(first.anchorKg == nil)
        #expect(first.rationale == nil)
    }

    @Test func mapsBaselineDateAndCatalogId() async throws {
        let catalogId = "a1b2c3d4-0003-4a2b-9c3d-111122223333", otherDay = "a1b2c3d4-0004-4a2b-9c3d-111122223333"
        let json = todayJSON()
            .replacingOccurrences(of: #""reps":8,"rir":3}"#, with: #""reps":8,"rir":3,"date":"2026-11-09"}"#)
            .replacingOccurrences(of: #""planSlot":true,"#, with: #"""
            "planSlot":true,"catalogId":"\#(catalogId)",
            "recordBaseline":{"scope":"DAY","source":"DAY_STALE",
              "allTimeBest":{"weightKg":85,"reps":8,"date":"2026-11-12"},
              "days":[
                {"templateSessionId":"\#(sessionId)","dayLabel":"Hét","isCurrent":true,
                 "best":{"weightKg":80,"reps":8,"date":"2026-10-05"}},
                {"templateSessionId":"\#(otherDay)","isCurrent":false,"workout":"Kar 1"}]},
            """#)
        stub.on("getTodayWorkout", .json(200, json))
        let first = try #require(try await train().todayWorkout().exercises.first)

        #expect(first.catalogId == UUID(uuidString: catalogId))
        #expect(first.lastWeek == LastWeekSet(weightKg: 77.5, reps: 8, rir: 3, date: "2026-11-09"))
        #expect(first.recordBaseline == RecordBaseline(
            scope: .day, source: .dayStale, allTimeBest: RecordSet(weightKg: 85, reps: 8, date: "2026-11-12"),
            days: [RecordDay(templateSessionId: UUID(uuidString: sessionId)!, dayLabel: "Hét", isCurrent: true,
                             best: RecordSet(weightKg: 80, reps: 8, date: "2026-10-05")),
                   RecordDay(templateSessionId: UUID(uuidString: otherDay)!, isCurrent: false, workout: "Kar 1")]))
    }

    /// An older server sends none of them; nothing is made up in their place.
    @Test func missingFieldsAreNil() async throws {
        stub.on("getTodayWorkout", .json(200, todayJSON()))
        let first = try #require(try await train().todayWorkout().exercises.first)
        #expect(first.catalogId == nil)
        #expect(first.recordBaseline == nil)
        #expect(first.lastWeek == LastWeekSet(weightKg: 77.5, reps: 8, rir: 3))
    }

    @Test func completedWorkoutCarriesItsEnergy() async throws {
        stub.on("getTodayWorkout", .json(200, #"""
        {"templateSessionId":"\#(sessionId)","exercises":[],"weekDoneDates":[],
         "completedWorkout":{"id":"\#(pressId)","templateSessionId":"\#(sessionId)","date":"2026-11-25",
                             "status":"completed","sets":[],"energy":{"kcal":412,"source":"watch"}}}
        """#))
        let today = try await train().todayWorkout()

        #expect(today.completed?.energy == WorkoutEnergy(kcal: 412, source: .watch))
    }

    @Test func completedWorkoutWithoutEnergyReadsNil() async throws {
        stub.on("getTodayWorkout", .json(200, #"""
        {"templateSessionId":"\#(sessionId)","exercises":[],"weekDoneDates":[],
         "completedWorkout":{"id":"\#(pressId)","templateSessionId":"\#(sessionId)","date":"2026-11-25",
                             "status":"completed","sets":[]}}
        """#))
        let today = try await train().todayWorkout()

        #expect(today.completed != nil)
        #expect(today.completed?.energy == nil)
    }

    @Test func historyRangeIsPassedThrough() async throws {
        stub.on("listWorkouts", .json(200, "[]"))
        _ = try await train().history(from: day(2026, 10, 19), to: day(2026, 11, 16))

        let sent = try #require(stub.sent.first)
        #expect(sent.path.contains("from=2026-10-19"))
        #expect(sent.path.contains("to=2026-11-16"))
    }
}
