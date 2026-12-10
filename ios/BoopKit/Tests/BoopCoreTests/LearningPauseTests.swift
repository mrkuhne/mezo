import Foundation
import Testing
@testable import BoopCore

struct LearningPauseTests {
    static var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c }
    static let now = ISO8601DateFormatter().date(from: "2026-12-10T14:00:00+01:00")!

    @Test func labelForEachDuration() {
        let midnight = ISO8601DateFormatter().date(from: "2026-12-11T00:00:00+01:00")!
        let morning = ISO8601DateFormatter().date(from: "2026-12-11T07:00:00+01:00")!
        #expect(LearningPauseState(paused: true, plannedEndAt: midnight).label(now: Self.now, calendar: Self.cal) == "eddig: ma 24:00")
        #expect(LearningPauseState(paused: true, plannedEndAt: morning).label(now: Self.now, calendar: Self.cal) == "eddig: holnap 7:00")
        #expect(LearningPauseState(paused: true).label(now: Self.now, calendar: Self.cal) == "amíg vissza nem kapcsolod")
    }

    @Test func expiredReadsAsNotPaused() {
        let past = Self.now.addingTimeInterval(-60)
        #expect(!LearningPauseState(paused: true, plannedEndAt: past).isPaused(now: Self.now))
        #expect(LearningPauseState(paused: true).isPaused(now: Self.now))
        #expect(!LearningPauseState.off.isPaused(now: Self.now))
    }

    @Test func clientStartSendsDurationAndDecodes() async throws {
        let stub = StubTransport()
        stub.on("startLearningPause", .json(200, #"{"paused":true,"plannedEndAt":"2026-12-11T06:00:00Z","startedAt":"2026-12-10T13:00:00Z"}"#))
        stub.on("endLearningPause", .status(204))
        let c = LearningPauseClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "t" }))
        let s = try await c.start(.untilMorning)
        #expect(s.paused && s.plannedEndAt != nil)
        #expect(stub.sent.first?.body == #"{"duration":"UNTIL_MORNING"}"#)
        #expect(try await c.resume() == .off)
    }

    @MainActor @Test func storeStopsReadingPausedWhenTheTimedPauseEnds() async throws {
        let stub = StubTransport()
        let end = Date().addingTimeInterval(0.3)
        let iso = ISO8601DateFormatter(); iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        stub.on("startLearningPause", .json(200, #"{"paused":true,"plannedEndAt":"\#(iso.string(from: end))"}"#))
        stub.on("getLearningPause", .json(200, #"{"paused":false}"#))
        let store = LearningPauseStore(client: LearningPauseClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "t" })))
        await store.start(.today)
        #expect(store.isPaused)
        for _ in 0..<100 where store.expiredTick == 0 { try await Task.sleep(for: .milliseconds(100)) }   // ≤ 10 s under load
        #expect(!store.isPaused)
        #expect(store.expiredTick == 1)
    }
}
