import Foundation
import Testing
@testable import BoopCore

struct TudasClientTests {
    static func client(_ stub: StubTransport) -> TudasClient {
        TudasClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }

    @Test func decodesFactsLeniently() async throws {
        let stub = StubTransport()
        stub.on("listFacts", .json(200, """
        [{"id":"f1","factText":"Korán kelsz.","category":"life","source":"chat","includeInPrompt":true,
          "createdAt":"2026-11-15T06:15:00.123Z","extra":1},
         {"id":"f2","factText":"Laktóz.","category":"health","source":"manual","reinforcementCount":3,
          "includeInPrompt":false,"mutedReason":"user","ownerConfirmedAt":"2026-12-01T10:00:00Z"},
         {"factText":"no id — skipped"}]
        """))
        let facts = try await Self.client(stub).facts()
        #expect(facts.map(\.id) == ["f1", "f2"])
        #expect(facts[0].text == "Korán kelsz.")
        #expect(facts[0].reinforcementCount == 0)
        #expect(facts[0].createdAt != nil)
        #expect(facts[1].includeInPrompt == false && facts[1].mutedReason == "user")
        #expect(facts[1].ownerConfirmedAt != nil)
    }

    @Test func decodesChangeHistoryWithAndWithoutIt() async throws {
        let stub = StubTransport()
        stub.on("listFacts", .json(200, """
        [{"id":"a","factText":"Hetente háromszor edzel.","category":"train","source":"chat"},
         {"id":"b","factText":"Hetente háromszor edzel.","category":"train","source":"chat",
          "validFrom":"2026-10-03","validTo":null,"ended":false,
          "history":[{"text":"Hetente kétszer edzel.","from":"2026-09-01","until":"2026-11-28","how":"replaced"},
                     {"text":"Hetente egyszer edzel.","until":"2026-09-14","how":"corrected"},
                     {"text":"Valami régi.","how":"csinaltvalamit"},
                     {"text":"","how":"edited"},
                     {"how":"edited"}]},
         {"id":"c","factText":"Lisszaboni hetek.","category":"life","source":"chat",
          "validFrom":"2026-11-01","validTo":"2026-11-28","ended":true,"endedHow":"expired","history":"nem lista"},
         {"id":"d","factText":"Úszás.","category":"train","source":"chat","ended":"igen","history":null,"validTo":7}]
        """))
        let facts = try await Self.client(stub).facts()
        #expect(facts.map(\.id) == ["a", "b", "c", "d"])
        // absent fields: exactly today's fact
        #expect(facts[0].ended == nil && facts[0].history.isEmpty && facts[0].validFrom == nil && facts[0].validTo == nil)
        #expect(facts[1].validFrom == "2026-10-03" && facts[1].validTo == nil && facts[1].ended == false)
        // entries without text are dropped, an unknown how is kept as it came
        #expect(facts[1].history.map(\.text) == ["Hetente kétszer edzel.", "Hetente egyszer edzel.", "Valami régi."])
        #expect(facts[1].history[0].from == "2026-09-01" && facts[1].history[0].until == "2026-11-28")
        #expect(facts[1].history[1].from == nil && facts[1].history[2].how == "csinaltvalamit")
        #expect(facts[2].ended == true && facts[2].endedHow == "expired" && facts[2].validTo == "2026-11-28")
        #expect(facts[2].history.isEmpty)       // a malformed list is no history, the fact still decodes
        #expect(facts[3].ended == nil && facts[3].history.isEmpty && facts[3].validTo == nil)
    }

    @Test func changeHistorySurvivesTheCacheRoundTrip() throws {
        let f = KnowledgeFact(id: "x", text: "t", category: "life", source: "chat", validFrom: "2026-10-03",
                              validTo: "2026-11-28", ended: true, endedHow: "closed",
                              history: [FactHistoryEntry(text: "r", from: "2026-09-01", until: "2026-10-03", how: "edited")])
        let back = try JSONDecoder().decode(KnowledgeFact.self, from: JSONEncoder().encode(f))
        #expect(back == f)
    }

    @Test func updateSendsOnlyGivenFields() async throws {
        let stub = StubTransport()
        stub.on("updateFact", .json(200, #"{"id":"f1","factText":"x","includeInPrompt":false}"#))
        let f = try await Self.client(stub).updateFact(id: "f1", includeInPrompt: false)
        #expect(f.includeInPrompt == false)
        #expect(stub.sent.first?.body == #"{"includeInPrompt":false}"#)
        #expect(stub.sent.first?.path == "/api/companion/fact/f1")
    }

    @Test func refineSendsDecisionAndText() async throws {
        let stub = StubTransport()
        stub.on("decideFactCandidate", .json(200, #"{"id":"c1","candidateText":"x"}"#))
        try await Self.client(stub).refineCandidate(id: "c1", text: "Új szöveg")
        #expect(stub.sent.first?.body == #"{"decision":"refine","refinedText":"Új szöveg"}"#)
    }

    /// mezo-r36n9.485.25: „Mindkettő igaz” and „Megint igaz”, and the two flags that offer them.
    @Test func keepBothAndReopen() async throws {
        let stub = StubTransport()
        stub.on("decideFactCandidate", .json(200, #"{"id":"c1","candidateText":"x","canKeepBoth":true}"#))
        let c = try await Self.client(stub).keepBothCandidate(id: "c1")
        #expect(c.canKeepBoth)
        #expect(stub.sent.first?.body == #"{"decision":"keep_both"}"#)
        stub.on("reopenFact", .json(200, #"{"id":"f1","factText":"x","ended":false}"#))
        let f = try await Self.client(stub).reopenFact(id: "f1")
        #expect(f.ended == false && f.canReopen == nil)
        #expect(stub.sent.last?.path == "/api/companion/fact/f1/reopen")
    }

    @Test func peopleReadsPersons() async throws {
        let stub = StubTransport()
        stub.on("getPeopleBootstrap", .json(200, """
        {"persons":[{"id":"p1","name":"Anna","relationshipHu":"párod",
          "facts":[{"id":"pf1","personId":"p1","factText":"Vegetáriánus.","active":true,"includeInPrompt":true}]}],
         "mentions":[]}
        """))
        let people = try await Self.client(stub).people()
        #expect(people.count == 1)
        #expect(people[0].initial == "A")
        #expect(people[0].facts.map(\.text) == ["Vegetáriánus."])
    }

    @Test func forgetMapsNotFound() async {
        let stub = StubTransport()
        stub.on("forgetFact", .status(404))
        await #expect(throws: PlanFetchError.notFound) { try await Self.client(stub).forgetFact(id: "gone") }
    }

    @Test func portraitDecodesNullTextAndGroups() async throws {
        let stub = StubTransport()
        stub.on("getKnowledgePortrait", .json(200, """
        {"text":"  ","groups":[{"topic":"health","name":"Térd","art":"ikon-hike","factIds":["f1","f2"]},{"bad":true}],
         "generatedAt":null}
        """))
        let p = try await Self.client(stub).portrait()
        #expect(p.text == nil)
        #expect(p.groups.map(\.name) == ["Térd"])
    }

    @Test func usageDecodesPlacesAndRecent() async throws {
        let stub = StubTransport()
        stub.on("getFactUsage", .json(200, """
        [{"factId":"f1","total":14,"places":{"morning":9,"chat":3,"weekly":2},"lastUsedAt":"2026-12-09T07:00:00Z",
          "recent":[{"date":"2026-12-09","place":"chat","question":"Mire figyeljek ma az edzésen?"}]}]
        """))
        let u = try await Self.client(stub).factUsage()
        #expect(u.first?.places["morning"] == 9)
        #expect(u.first?.recent.first?.question == "Mire figyeljek ma az edzésen?")
        #expect(stub.sent.first?.path == "/api/companion/fact/usage?days=30")
    }

    @Test func confirmPostsAndDecodes() async throws {
        let stub = StubTransport()
        stub.on("confirmFact", .json(200, #"{"id":"f1","factText":"x","reinforcementCount":1,"ownerConfirmedAt":"2026-12-10T10:00:00Z"}"#))
        let f = try await Self.client(stub).confirmFact(id: "f1")
        #expect(f.reinforcementCount == 1 && f.ownerConfirmedAt != nil)
    }
}
