import Foundation
import Testing
@testable import BoopCore

private func movementJSON() -> String {
    #"""
    {"date":"2026-11-10","workoutCount":2,"movementMinutes":105,
     "burned":{"kcal":1010,"source":"day"},
     "muscular":{"volumeKg":2400,"loadKg":2400,"ratio":1.1,"level":0.55,"basisDays":6,"bodyweightKnown":true},
     "cardio":{"trimp":150,"level":0.6,"fromSamples":false},
     "muscles":[{"muscle":"chest","sets":3,"level":0.4,"sportOnly":false}],
     "crossEffects":[{"kind":"eaten_burned","eatenKcal":2600,"burnedKcal":1010}],
     "blocks":[
       {"id":"health:a1b2c3d4-0009-4a2b-9c3d-111122223333","kind":"health","activity":"running",
        "startAt":"2026-11-10T06:00:00Z","endAt":"2026-11-10T06:50:00Z","minutes":50,
        "energy":{"kcal":640,"source":"watch"},"device":"apple_watch","records":[],"exercises":[],
        "distanceM":8200,"avgHr":150,"maxHr":176,
        "heart":{"maxHr":196,"points":[{"at":"2026-11-10T06:00:00Z","bpm":120},{"at":"2026-11-10T06:05:00Z","bpm":160}],
                 "zones":[{"zone":1,"seconds":0},{"zone":2,"seconds":300},{"zone":3,"seconds":0},{"zone":4,"seconds":300},{"zone":5,"seconds":0}],
                 "recovery1min":31}},
       {"id":"gym:a1b2c3d4-0008-4a2b-9c3d-111122223333","kind":"gym","title":"Felsőtest",
        "startAt":"2026-11-10T17:00:00Z","endAt":"2026-11-10T18:00:00Z","activeSeconds":3300,"minutes":55,
        "energy":{"kcal":360,"source":"watch"},"device":"huawei","stars":4.0,"verdict":"Erős nap.","volumeKg":2400,
        "records":[{"type":"WEIGHT","tier":"RECORD","exerciseName":"Fekvenyomás","date":"2026-11-10","value":100,"unit":"KG"}],
        "comparison":{"date":"2026-11-03","volumePct":12,"repsDelta":2,"minutesDelta":-3},
        "effort":{"score":8,"meanRir":2.0,"nudge":0},
        "exercises":[{"name":"Fekvenyomás","muscle":"chest","record":true,"sets":[{"weightKg":100,"reps":10}]}]}]}
    """#
}

@MainActor
struct DayMovementClientTests {
    let stub = StubTransport()
    let tokens = MemoryTokenStore()

    func train() throws -> TrainClient {
        try tokens.write("t0")
        let tz = TimeZone(identifier: "Europe/Budapest")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        return TrainClient(client: makeClient(tokens: tokens, transport: stub, timeZone: tz), calendar: cal)
    }

    @Test func dayMovementMapsGymAndHealthBlocks() async throws {
        stub.on("getDayMovement", .json(200, movementJSON()))
        let day = try await train().dayMovement(date: "2026-11-10")
        #expect(day.workoutCount == 2)
        #expect(day.burned == DayMovement.Burned(kcal: 1010, source: .day))
        #expect(day.cardio?.trimp == 150)
        #expect(day.crossEffects.first?.kind == .eatenBurned)
        let run = try #require(day.blocks.first)
        #expect(run.kind == .health)
        #expect(run.device == .appleWatch)
        #expect(run.distanceM == 8200)
        let heart = try #require(run.heart)
        #expect(heart.maxHr == 196)
        #expect(heart.points.map(\.bpm) == [120, 160])
        #expect(heart.zones.map(\.seconds) == [0, 300, 0, 300, 0])
        #expect(heart.recovery1min == 31)
        #expect(run.startAt == ISO8601DateFormatter().date(from: "2026-11-10T06:00:00Z"))
        let gym = try #require(day.blocks.last)
        #expect(gym.energy == MovementBlock.Energy(kcal: 360, source: .watch))
        #expect(gym.device == .huawei)
        #expect(gym.stars == 4.0)
        #expect(gym.records.first?.exerciseName == "Fekvenyomás")
        #expect(gym.comparison?.volumePct == 12)
        #expect(gym.effort?.score == 8)
        #expect(gym.exercises.first?.sets.first?.reps == 10)
        #expect(gym.heart == nil)
    }

    @Test func movementDaysReturnsSet() async throws {
        stub.on("listMovementDays", .json(200, #"{"dates":["2026-11-08","2026-11-10"]}"#))
        let days = try await train().movementDays(from: Date(), to: Date())
        #expect(days == ["2026-11-08", "2026-11-10"])
    }

    @Test func dayMovementThrowsUnauthorized() async throws {
        stub.on("getDayMovement", .status(401))
        await #expect(throws: TrainFetchError.unauthorized) { try await train().dayMovement(date: "2026-11-10") }
    }
}
