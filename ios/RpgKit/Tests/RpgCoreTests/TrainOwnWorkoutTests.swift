import Foundation
import Testing
@testable import RpgCore

private let exercise = UUID(uuidString: "b1b2c3d4-0031-4a2b-9c3d-111122223333")!
private let mine = UUID(uuidString: "b1b2c3d4-0033-4a2b-9c3d-111122223333")!
private let other = UUID(uuidString: "b1b2c3d4-0034-4a2b-9c3d-111122223333")!
private let myWorkout = "b1b2c3d4-0035-4a2b-9c3d-111122223333"
private let otherWorkout = "b1b2c3d4-0036-4a2b-9c3d-111122223333"

/// A queued write reaches only its own workout (mezo-r36n9.251, RPG spec §7): a refused start holds what came after
/// it, and after a relaunch a write never lands on another template day's open workout.
struct TrainOwnWorkoutTests {
    let dir = temporaryDirectory()
    let time = TestClock(budapest.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 18))!)

    private func outbox(_ stub: StubTransport) -> Outbox {
        let c = time
        let train = TrainClient(client: makeClient(tokens: MemoryTokenStore("t"), transport: stub), calendar: budapest)
        return Outbox(directory: dir, sender: train, clock: { c.now }, calendar: budapest)
    }

    private func start() -> OutboxItem {
        .workoutStart(WorkoutStartPayload(templateSessionId: mine), date: "2026-11-16", capturedAt: time.now)
    }

    private func set(_ ref: UUID) -> OutboxItem {
        .workoutWrite(.workoutSet, payload: TrainPayloadCodec.encode(WorkoutSetPayload(
            workoutRef: ref, exerciseId: exercise, setIndex: 0, weightKg: 80, reps: 8, rir: 2)),
                      workoutRef: ref, date: "2026-11-16", capturedAt: time.now)
    }

    private func instance(_ id: String, _ template: UUID, status: String = "active", date: String = "2026-11-16") -> String {
        #"{"id":"\#(id)","templateSessionId":"\#(template.uuidString.lowercased())","date":"\#(date)","status":"\#(status)","sets":[]}"#
    }

    @Test func aRefusedStartHoldsItsWorkoutsWrites() async throws {
        let stub = StubTransport()
        stub.on("startWorkout", .json(409, #"[{"code":"TRAIN_WORKOUT_OPEN_ELSEWHERE","type":"REQUEST","level":"ERROR"}]"#))
        stub.on("getTodayWorkout", .json(200, #"{"weekDoneDates":[],"openWorkout":\#(instance(otherWorkout, other))}"#))
        stub.on("logWorkoutSet", .json(201, "{}"))
        let first = start(), item = set(first.id)
        let box = outbox(stub)
        try await box.enqueue(first)
        try await box.enqueue(item)
        await box.flush(ignoringBackoff: true)

        #expect(!stub.ops.contains("logWorkoutSet"))
        let queue = await box.queue
        #expect(queue.first { $0.id == first.id }?.failure != nil)
        #expect(queue.first { $0.id == item.id }?.failure == nil, "the set waits; it is not lost")
    }

    @Test func afterARelaunchAWriteSkipsAnotherDaysOpenWorkout() async throws {
        let before = StubTransport()
        before.on("startWorkout", .json(201, instance(myWorkout, mine)))
        before.on("logWorkoutSet", .fail(URLError(.timedOut)))
        let first = start(), item = set(first.id)
        let box = outbox(before)
        try await box.enqueue(first)
        try await box.enqueue(item)
        await box.flush()

        // The relaunched app knows no workout id, and the server's open workout is another template day's.
        let after = StubTransport()
        after.on("getTodayWorkout", .json(200, #"{"weekDoneDates":[],"openWorkout":\#(instance(otherWorkout, other))}"#))
        after.on("logWorkoutSet", .json(201, "{}"))
        await outbox(after).flush(ignoringBackoff: true)
        #expect(!after.ops.contains("logWorkoutSet"))

        // Its own day's open workout is the one it reaches.
        let own = StubTransport()
        own.on("getTodayWorkout", .json(200, #"{"weekDoneDates":[],"openWorkout":\#(instance(myWorkout, mine))}"#))
        own.on("logWorkoutSet", .json(201, "{}"))
        await outbox(own).flush(ignoringBackoff: true)
        let sent = try #require(own.sent.first { $0.op == "logWorkoutSet" })
        #expect(sent.path.contains(myWorkout))
    }

    @Test func aFinishedWorkoutOfAnotherDayIsNotItsOwn() async throws {
        let before = StubTransport()
        before.on("startWorkout", .json(201, instance(myWorkout, mine)))
        before.on("logWorkoutSet", .fail(URLError(.timedOut)))
        let first = start(), item = set(first.id)
        let box = outbox(before)
        try await box.enqueue(first)
        try await box.enqueue(item)
        await box.flush()

        let after = StubTransport()
        after.on("getTodayWorkout", .json(200, #"{"weekDoneDates":[],"completedWorkout":\#(instance(myWorkout, mine, status: "completed", date: "2026-11-13"))}"#))
        after.on("logWorkoutSet", .json(201, "{}"))
        await outbox(after).flush(ignoringBackoff: true)
        #expect(!after.ops.contains("logWorkoutSet"))
    }
}
