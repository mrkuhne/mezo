import Foundation
import Testing
@testable import BoopCore

@MainActor
struct AHetedStoreTests {
    nonisolated static let now = AHetedLogicTests.at("2026-12-07 09:00")   // Monday: reviews the week of 2026-11-30
    static let week = "2026-11-30"

    static func raw(_ stub: StubTransport) -> RawJSONClient {
        RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" })
    }

    static func tempFlags() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("aheted-\(UUID().uuidString)/flags.json")
    }

    static func store(_ stub: StubTransport, flags: URL? = nil, clock: @escaping @Sendable () -> Date = { now },
                      hold: Duration = .milliseconds(30)) -> AHetedStore {
        AHetedStore(client: AHetedClient(raw: raw(stub)), tudas: TudasClient(raw: raw(stub)), cache: nil,
                    flagsURL: flags, clock: clock, calendar: AHetedLogicTests.cal, hold: hold)
    }

    /// Scripts one full read of the week; `review` false = the review is not written yet (404).
    static func script(_ stub: StubTransport, review: Bool = true) {
        stub.on("getMemoirArchive", .json(200, #"{"entries":[{"weekStart":"2026-11-30","title":"A hét","body":"Egy.\n\nKettő."}]}"#))
        stub.on("getWeeklyReview", review ? .json(200, #"{"weekStart":"2026-11-30","wentWell":"Jó.","watchOut":"Figyelj."}"#) : .status(404))
        stub.on("getMeWeek", .json(200, #"{"days":[],"weekly":{"avgSleepMin":420}}"#))
        stub.on("getPeriodSummary", .json(200, #"{"text":"Egy hónap."}"#))
        stub.on("listPatterns", .json(200, #"[{"id":"p1","title":"Minta","status":"proposed","belief":0.8,"lastDetectedAt":"2026-12-06T03:00:00Z"}]"#))
        stub.on("listFactCandidates", .json(200, #"[{"id":"f1","candidateText":"Tény","source":"chat","createdAt":"2026-12-05T10:00:00Z"}]"#))
        stub.on("listGraphCandidates", .json(200, "[]"))
    }

    @Test func loadBuildsTheReviewedWeekAndOpensTheCard() async {
        let stub = StubTransport(); Self.script(stub)
        let s = Self.store(stub)
        await s.load()
        #expect(s.reviewed == Self.week)
        #expect(s.current?.memoir?.paragraphs == ["Egy.", "Kettő."])
        #expect(s.current?.month == "Egy hónap.")
        #expect(s.current?.asks.map(\.id) == ["p1", "f1"])
        #expect(s.cardOpen)
        #expect(s.steps(hasHeti: true) == 3)
    }

    @Test func holdThenSendAndUndoInsideTheHoldSendsNothing() async throws {
        let stub = StubTransport(); Self.script(stub)
        stub.on("decidePattern", .json(200, #"{"id":"p1"}"#))
        let s = Self.store(stub)
        await s.load()
        let p1 = try #require(s.current?.patterns.first), f1 = try #require(s.current?.candidates.first)
        s.answer(f1, .yes); s.undo("f1")
        s.answer(p1, .watch)
        #expect(s.pending.contains("p1"))
        try await Task.sleep(for: .milliseconds(250))
        #expect(stub.sent.filter { $0.path.hasSuffix("/decision") }.map(\.path) == ["/api/companion/pattern/p1/decision"])
        #expect(s.verdicts == ["p1": .watch])
        #expect(s.answered == 1)
    }

    /// mezo-r36n9.485.25: „Mindkettő igaz” goes out as its own answer, and counts as kept in the reward.
    @Test func keepBothIsSentAndCountsAsKept() async throws {
        let stub = StubTransport(); Self.script(stub)
        stub.on("decideFactCandidate", .json(200, #"{"id":"f1","candidateText":"x"}"#))
        let s = Self.store(stub)
        await s.load()
        let ask = try #require(s.current?.candidates.first)
        s.answer(ask, .both)
        try await Task.sleep(for: .milliseconds(250))
        #expect(stub.sent.last { $0.path.hasSuffix("/decision") }?.body == #"{"decision":"keep_both"}"#)
        let reward = aHetedReward(asks: [ask], verdicts: [ask.id: .both])
        #expect(reward.aboutKept == 1 && reward.builtOn == [ask.title])
    }

    @Test func alreadyDecidedLeavesTheDeckNotStamped() async throws {
        let stub = StubTransport(); Self.script(stub)
        stub.on("decideFactCandidate", .status(400))
        let s = Self.store(stub)
        await s.load()
        s.answer(try #require(s.current?.candidates.first), .yes)
        try await Task.sleep(for: .milliseconds(250))
        #expect(s.verdicts["f1"] == nil)
        #expect(s.current?.candidates.isEmpty == true)
    }

    @Test func networkFailureClearsTheStampAndGoesOffline() async throws {
        let stub = StubTransport(); Self.script(stub)
        stub.on("decidePattern", .fail(URLError(.notConnectedToInternet)))
        let s = Self.store(stub)
        await s.load()
        s.answer(try #require(s.current?.patterns.first), .yes)
        try await Task.sleep(for: .milliseconds(250))
        #expect(s.verdicts["p1"] == nil)
        #expect(s.offline)
    }

    /// A decision that found no net must not keep the decks switched off: opening the page again reads again.
    @Test func reopeningAfterAFailedDecisionGoesBackOnline() async throws {
        let stub = StubTransport(); Self.script(stub)
        stub.on("decidePattern", .fail(URLError(.notConnectedToInternet)))
        let s = Self.store(stub)
        await s.load()
        s.answer(try #require(s.current?.patterns.first), .yes)
        await s.flush()                                 // the held answer goes out now and finds no net
        #expect(s.offline)
        let reads = stub.ops.filter { $0 == "listPatterns" }.count
        Self.script(stub)
        await s.load()                                  // the net is back; he leaves the page and opens it again
        #expect(stub.ops.filter { $0 == "listPatterns" }.count == reads + 1)
        #expect(!s.offline)
    }

    @Test func reloadAfterPauseFillsLateSections() async {
        let stub = StubTransport(); Self.script(stub, review: false)
        nonisolated(unsafe) var t = Self.now
        let s = Self.store(stub, clock: { t })
        await s.load()
        #expect(s.current?.hasLessons == false)
        Self.script(stub, review: true)
        await s.load()                                  // inside the pause: not asked again
        #expect(s.current?.hasLessons == false)
        t = t.addingTimeInterval(AHetedStore.reaskAfter + 1)
        await s.load()
        #expect(s.current?.review?.wentWell == "Jó.")
    }

    @Test func doneHetiAndStreakPersistPerAccountFolder() async {
        let flags = Self.tempFlags()
        let stub = StubTransport(); Self.script(stub)
        let s = Self.store(stub, flags: flags)
        await s.load()
        s.markHetiReviewed()
        s.closeWeek()
        #expect(!s.cardOpen)
        #expect(s.streak == 1)
        let again = Self.store(StubTransport(), flags: flags)
        #expect(again.isDone && again.hetiReviewed)
        let otherAccount = Self.store(StubTransport(), flags: Self.tempFlags())
        #expect(!otherAccount.isDone && otherAccount.streak == 0)
    }

    final class Clock: @unchecked Sendable { var date: Date; init(_ d: Date) { date = d } }

    @Test func offlineIsDetectedOnAWeekWithoutTheMonth() async {
        let stub = StubTransport()
        for op in ["getMemoirArchive", "getWeeklyReview", "getMeWeek", "listPatterns", "listFactCandidates", "listGraphCandidates"] {
            stub.on(op, .fail(URLError(.notConnectedToInternet)))
        }
        let s = Self.store(stub, clock: { AHetedLogicTests.at("2026-12-14 09:00") })   // reviews 12-07: no month this week
        await s.load()
        #expect(s.offline)
    }

    @Test func aNewWeekStartsFromItsOwnAnswers() async throws {
        let stub = StubTransport(); Self.script(stub)
        stub.on("decidePattern", .json(200, #"{"id":"p1"}"#))
        let clock = Clock(Self.now)
        let s = Self.store(stub, clock: { clock.date })
        await s.load()
        s.answer(try #require(s.current?.patterns.first), .watch)
        try await Task.sleep(for: .milliseconds(250))
        #expect(s.verdicts["p1"] == .watch)
        clock.date = AHetedLogicTests.at("2026-12-14 09:00")
        Self.script(stub)
        stub.on("listPatterns", .json(200, #"[{"id":"p1","title":"Minta","status":"monitoring","belief":0.8,"lastDetectedAt":"2026-12-13T03:00:00Z"}]"#))
        await s.load()
        #expect(s.verdicts["p1"] == nil)
        #expect(s.answered == 0)
    }

    @Test func flushSendsHeldAnswersAndEndsTheirUndo() async throws {
        let stub = StubTransport(); Self.script(stub)
        stub.on("decidePattern", .json(200, #"{"id":"p1"}"#))
        let s = Self.store(stub, hold: .seconds(30))
        await s.load()
        s.answer(try #require(s.current?.patterns.first), .yes)
        await s.flush()
        #expect(s.pending.isEmpty)
        #expect(stub.sent.contains { $0.path == "/api/companion/pattern/p1/decision" })
        s.undo("p1")
        #expect(s.verdicts["p1"] == .yes)
    }

    /// mezo-r36n9.401: three by default, the next three only on request, answered cards never dropped.
    @Test func morePatternsBringsTheNextThreeOnRequest() async throws {
        let stub = StubTransport()   // the first scripted answer wins: the patterns go before `script`
        let rows = (1...5).map { #"{"id":"m\#($0)","title":"Minta \#($0)","status":"proposed","belief":0.\#($0),"lastDetectedAt":"2026-12-09T03:00:00Z"}"# }
        stub.on("listPatterns", .json(200, "[" + rows.joined(separator: ",") + "]"))
        stub.on("decidePattern", .json(200, #"{"id":"m5"}"#))
        Self.script(stub)
        let s = Self.store(stub, hold: .seconds(30))
        await s.load()
        #expect(s.current?.patterns.map(\.id) == ["m5", "m4", "m3"])
        #expect(s.morePatternsWaiting == 2)
        s.answer(try #require(s.current?.patterns.first), .yes)
        s.morePatterns()
        #expect(s.current?.patterns.map(\.id) == ["m5", "m4", "m3", "m2", "m1"])
        #expect(s.morePatternsWaiting == 0)
    }
}
