import Foundation
import Testing
@testable import BoopCore

struct AHetedClientTests {
    static func client(_ stub: StubTransport) -> AHetedClient {
        AHetedClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }

    @Test func memoirsSplitParagraphsAndSkipBrokenRows() async throws {
        let stub = StubTransport()
        stub.on("getMemoirArchive", .json(200, """
        {"entries":[{"id":"m1","weekStart":"2026-11-30","title":"A hét, ami szerdán fordult","body":"Első bekezdés.\\n\\nMásodik.\\n\\n","x":1},
                    {"title":"no week — skipped"}]}
        """))
        let m = try await Self.client(stub).memoirs()
        #expect(m.count == 1)
        #expect(m[0].paragraphs == ["Első bekezdés.", "Második."])
        #expect(stub.sent.first?.path == "/api/proactive/memoir/archive")
    }

    @Test func reviewMaps404ToNil() async throws {
        let stub = StubTransport()
        stub.on("getWeeklyReview", .status(404))
        #expect(try await Self.client(stub).review(monday: "2026-11-30") == nil)
        #expect(stub.sent.first?.path == "/api/proactive/weekly-review/2026-11-30")
    }

    @Test func reviewReadsLessons() async throws {
        let stub = StubTransport()
        stub.on("getWeeklyReview", .json(200, #"{"weekStart":"2026-11-30","summary":"s","wentWell":"Jó volt.","watchOut":""}"#))
        let r = try await Self.client(stub).review(monday: "2026-11-30")
        #expect(r?.wentWell == "Jó volt.")
        #expect(r?.watchOut == nil)
    }

    @Test func patternsDecodeAndDecisionSendsVerb() async throws {
        let stub = StubTransport()
        stub.on("listPatterns", .json(200, """
        [{"id":"p1","title":"Rövid éjszaka után nehezebb az edzés","status":"proposed","belief":0.7,"evidenceHits":5,
          "evidenceMisses":1,"evidence":["n=21 nap"],"lastDetectedAt":"2026-12-07T03:00:00Z","kind":"statistical"}]
        """))
        stub.on("decidePattern", .json(200, #"{"id":"p1","status":"confirmed"}"#))
        let c = Self.client(stub)
        let p = try await c.patterns()
        #expect(p.first?.hits == 5 && p.first?.misses == 1 && p.first?.lastDetectedAt != nil)
        try await c.decide(pattern: "p1", .monitor)
        #expect(stub.sent.last?.path == "/api/companion/pattern/p1/decision")
        #expect(stub.sent.last?.body == #"{"decision":"monitor"}"#)
    }

    @Test func monthSummaryReadsTextAnd404IsNil() async throws {
        let stub = StubTransport()
        stub.on("getPeriodSummary", .json(200, #"{"granularity":"month","periodStart":"2026-11-01","text":"Egy hónap."}"#))
        #expect(try await Self.client(stub).monthSummary(start: "2026-11-01") == "Egy hónap.")
        #expect(stub.sent.first?.path == "/api/companion/memory/period-summary?granularity=month&start=2026-11-01")
        let gone = StubTransport(); gone.on("getPeriodSummary", .status(404))
        #expect(try await Self.client(gone).monthSummary(start: "2026-11-01") == nil)
    }

    @Test func lifeEventsKeepOnlyLifeEventsAndRefineSendsTitle() async throws {
        let stub = StubTransport()
        stub.on("listGraphCandidates", .json(200, """
        [{"id":"g1","kind":"LIFE_EVENT","title":"Új munkahely","occurredOn":"2026-11-03","createdAt":"2026-12-02T01:00:00Z"},
         {"id":"g2","kind":"SEASON","title":"Ősz"}]
        """))
        stub.on("decideGraphCandidate", .json(200, #"{"id":"g1","status":"active"}"#))
        let c = Self.client(stub)
        #expect(try await c.lifeEvents().map(\.id) == ["g1"])
        try await c.decide(lifeEvent: "g1", accept: true, refinedTitle: "Novemberben új munkahelyen kezdtem")
        #expect(stub.sent.last?.path == "/api/companion/graph/node/g1/decision")
        #expect(stub.sent.last?.body == #"{"decision":"accept","refinedTitle":"Novemberben új munkahelyen kezdtem"}"#)
        stub.on("decideGraphCandidate", .json(200, #"{"id":"g1","status":"archived"}"#))
        try await c.decide(lifeEvent: "g1", accept: false, refinedTitle: nil)
        #expect(stub.sent.last?.body == #"{"decision":"reject"}"#)
    }

    @Test func meWeekCountsWorkoutsFromTheTrainingFact() async throws {
        let stub = StubTransport()
        stub.on("getMeWeek", .json(200, """
        {"start":"2026-11-30","days":[
          {"date":"2026-11-30","state":"scored","score":71,"dimensions":[{"id":"training","label":"Edzés","weight":0.2,"status":"DONE","facts":[{"label":"edzés","value":"1 / 1"}]}]},
          {"date":"2026-12-01","state":"scored","score":null,"dimensions":[{"id":"training","label":"Edzés","weight":0,"status":"NO_DATA","facts":[{"label":"terv","value":"Pihenőnap · nem számít"}]}]}],
         "weekly":{"avgSleepMin":402.5,"checkinRatio":0.6}}
        """))
        let w = try await Self.client(stub).meWeek(monday: "2026-11-30")
        #expect(w.days.map(\.workouts) == [1, 0])
        #expect(w.days[0].score == 71)
        #expect(w.avgSleepMin == 402.5 && w.checkinRatio == 0.6)
        #expect(stub.sent.first?.path == "/api/me/week/2026-11-30")
    }
}
