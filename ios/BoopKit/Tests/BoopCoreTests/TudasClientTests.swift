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
