import Foundation
import Testing
@testable import BoopCore

private let exercise = UUID(uuidString: "b1b2c3d4-0021-4a2b-9c3d-111122223333")!
private let workout = "b1b2c3d4-0022-4a2b-9c3d-111122223333"
private let template = UUID(uuidString: "b1b2c3d4-0023-4a2b-9c3d-111122223333")!

/// A save whose answer was lost is sent again by the outbox. The server recognises it by `clientRef`, so every try of
/// one queued item must carry the same one, the item's own id (`mezo-r36n9.248` sets, `mezo-r36n9.216` sport).
struct TrainClientRefTests {
    let dir = temporaryDirectory()
    let time = TestClock(budapest.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 18))!)

    private func outbox(_ stub: StubTransport) -> Outbox {
        let c = time
        let train = TrainClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub), calendar: budapest)
        return Outbox(directory: dir, sender: train, clock: { c.now }, calendar: budapest)
    }

    private func start() -> OutboxItem {
        .workoutStart(WorkoutStartPayload(templateSessionId: template), date: "2026-11-16", capturedAt: time.now)
    }

    private func set(_ ref: UUID, technique: String? = nil, legs: [WorkoutLegPayload]? = nil) -> OutboxItem {
        .workoutWrite(.workoutSet, payload: TrainPayloadCodec.encode(WorkoutSetPayload(
            workoutRef: ref, exerciseId: exercise, setIndex: 0, weightKg: 80, reps: 8, rir: 2,
            technique: technique, legs: legs)), workoutRef: ref, date: "2026-11-16", capturedAt: time.now)
    }

    private func sport() -> OutboxItem {
        OutboxItem(kind: .sportSession, date: "2026-11-16", capturedAt: time.now,
                   payload: TrainPayloadCodec.encode(SportSessionPayload(
                    sport: "bike", date: "2026-11-16", time: "10:00", durationMinutes: 45, rpe: 6)))
    }

    private func scriptStart(_ stub: StubTransport) {
        stub.on("startWorkout", .json(201, #"""
        {"id":"\#(workout)","templateSessionId":"\#(template.uuidString.lowercased())","date":"2026-11-16","status":"active","sets":[]}
        """#))
    }

    private func refs(_ stub: StubTransport, _ op: String) throws -> [String?] {
        try stub.sent.filter { $0.op == op }.map { sent in
            let json = try JSONSerialization.jsonObject(with: Data(try #require(sent.body).utf8))
            return (json as? [String: Any])?["clientRef"] as? String
        }
    }

    /// A timeout counts as a try, a dropped connection does not: both are sent again.
    @Test(arguments: [URLError.Code.timedOut, .networkConnectionLost])
    func aSetSentAgainAfterALostAnswerKeepsItsRef(lost: URLError.Code) async throws {
        let stub = StubTransport()
        scriptStart(stub)
        stub.on("logWorkoutSet", .fail(URLError(lost)))
        stub.on("logWorkoutSet", .json(201, "{}"))
        let box = outbox(stub)
        let first = start(), item = set(first.id)
        try await box.enqueue(first)
        try await box.enqueue(item)

        await box.flush()
        #expect(await box.pending.map(\.id) == [item.id])
        await box.flush(ignoringBackoff: true)

        let id = item.id.uuidString.lowercased()
        #expect(try refs(stub, "logWorkoutSet") == [id, id])
        #expect(await box.queue.isEmpty)
    }

    @Test(arguments: [URLError.Code.timedOut, .networkConnectionLost])
    func aSportSessionSentAgainAfterALostAnswerKeepsItsRefAcrossARelaunch(lost: URLError.Code) async throws {
        let before = StubTransport()
        before.on("logSportSession", .fail(URLError(lost)))
        let item = sport()
        let box = outbox(before)
        try await box.enqueue(item)
        await box.flush()

        let after = StubTransport()
        after.on("logSportSession", .json(201, "{}"))
        let relaunched = outbox(after)
        await relaunched.flush(ignoringBackoff: true)

        let id = item.id.uuidString.lowercased()
        #expect(try refs(before, "logSportSession") == [id])
        #expect(try refs(after, "logSportSession") == [id])
        #expect(await relaunched.queue.isEmpty)
    }

    @Test func aSetKeepsItsRefAcrossARelaunch() async throws {
        let before = StubTransport()
        scriptStart(before)
        before.on("logWorkoutSet", .fail(URLError(.timedOut)))
        let first = start(), item = set(first.id)
        let box = outbox(before)
        try await box.enqueue(first)
        try await box.enqueue(item)
        await box.flush()

        // The relaunched app knows no workout id: it reads today's open workout back.
        let after = StubTransport()
        after.on("getTodayWorkout", .json(200, #"""
        {"weekDoneDates":[],"openWorkout":{"id":"\#(workout)","templateSessionId":"\#(template.uuidString.lowercased())","date":"2026-11-16","status":"active","sets":[]}}
        """#))
        after.on("logWorkoutSet", .json(201, "{}"))
        let relaunched = outbox(after)
        await relaunched.flush(ignoringBackoff: true)

        let id = item.id.uuidString.lowercased()
        #expect(try refs(before, "logWorkoutSet") == [id])
        #expect(try refs(after, "logWorkoutSet") == [id])
        #expect(await relaunched.queue.isEmpty)
    }

    /// Two equal sets he really did are two items, so they carry two refs — a technique set too.
    @Test func equalSetsCarryTheirOwnRefs() async throws {
        let stub = StubTransport()
        scriptStart(stub)
        let first = start()
        let legs = [WorkoutLegPayload(kind: "drop", weightKg: 60, reps: 8, restSec: 15)]
        let items = [set(first.id), set(first.id), set(first.id, technique: "drop", legs: legs)]
        let box = outbox(stub)
        try await box.enqueue(first)
        for item in items {
            stub.on("logWorkoutSet", .json(201, "{}"))
            try await box.enqueue(item)
        }
        await box.flush()

        #expect(try refs(stub, "logWorkoutSet") == items.map { $0.id.uuidString.lowercased() })
    }

    /// A queue written by an older app: nothing new is stored in an item, so it opens and goes out with its own id.
    @Test func aQueueWrittenByAnOlderAppStillOpensAndSends() async throws {
        let id = "5E0B1B52-7A0E-4C53-9B8E-6C1F8F0A2D11"
        let payload = Data(#"{"sport":"bike","date":"2026-11-16","time":"10:00","durationMinutes":45,"rpe":6}"#.utf8)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(#"""
        [{"id":"\#(id)","kind":"sportSession","date":"2026-11-16","capturedAt":\#(time.now.timeIntervalSinceReferenceDate),
          "payload":"\#(payload.base64EncodedString())","attempts":1}]
        """#.utf8).write(to: dir.appendingPathComponent("queue.json"))
        let stub = StubTransport()
        stub.on("logSportSession", .json(201, "{}"))

        let box = outbox(stub)
        await box.flush(ignoringBackoff: true)

        #expect(try refs(stub, "logSportSession") == [id.lowercased()])
        #expect(await box.queue.isEmpty)
    }
}
