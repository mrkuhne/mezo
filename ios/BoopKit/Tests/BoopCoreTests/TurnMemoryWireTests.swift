import Foundation
import Testing
@testable import BoopCore

/// Atlas 2.1 Task 1 (mezo-r36n9.485.20): a proposal under the answer carries what accepting it would replace.
struct TurnMemoryWireTests {
    @Test func testTurnMemory_decodesWhatAProposalReplaces() async throws {
        let stub = StubTransport()
        stub.on("getTurnMemory", .json(200, #"""
        {"learned":[],"forgotten":[],"proposed":[
          {"id":"c1","candidateText":"Most a kerékpárt szereted.","replacesText":"A futás a kedvenc mozgásod."},
          {"id":"c2","candidateText":"Reggel edzel.","replacesText":null},
          {"id":"c3","candidateText":"Este olvasol.","replacesText":""}
        ]}
        """#))
        let api = ChatAPI.live(RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
        let memory = try await api.turnMemory("t1", "m1")
        #expect(memory.proposed.map(\.replaces) == ["A futás a kedvenc mozgásod.", nil, nil])
        #expect(replacesLine("A futás a kedvenc mozgásod.") == "Ezt váltja: A futás a kedvenc mozgásod.")
    }

    /// Atlas 2.2 (mezo-r36n9.485.6): the server's own line wins; without it the 1.2 line is built from replacesText.
    @Test func testTurnMemory_prefersTheServersRelationLine() async throws {
        let stub = StubTransport()
        stub.on("getTurnMemory", .json(200, #"""
        {"learned":[],"forgotten":[],"proposed":[
          {"id":"c1","candidateText":"Debrecenben laksz.","replacesText":null,"relationLine":"Ezt pontosítja: Szegeden laksz."},
          {"id":"c2","candidateText":"Most a kerékpárt szereted.","replacesText":"A futás a kedvenc mozgásod."},
          {"id":"c3","candidateText":"Este olvasol.","relationLine":""}
        ]}
        """#))
        let api = ChatAPI.live(RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
        let memory = try await api.turnMemory("t1", "m1")
        #expect(memory.proposed.map(\.note) == ["Ezt pontosítja: Szegeden laksz.",
                                                "Ezt váltja: A futás a kedvenc mozgásod.", nil])
    }

    /// Atlas 2.3 (mezo-r36n9.485.7): a fact Boop learned by itself (or because he asked) is „Megjegyeztem” with
    /// *Visszavonom* — undone by forgetting its fact — never a „Megjegyezném” to say yes to again. An accepted one
    /// after a reload is the same; a decided one without a live fact shows nothing.
    @Test func testTurnMemory_showsDecidedCandidatesAsLearnedWithTheirFact() async throws {
        let stub = StubTransport()
        stub.on("getTurnMemory", .json(200, #"""
        {"learned":[{"id":"p1","personId":"x","personName":"Lili","text":"szereti a teát"}],"forgotten":[],"proposed":[
          {"id":"c1","candidateText":"Reggel futsz.","userDecision":"auto","promotedFactId":"f1"},
          {"id":"c2","candidateText":"Este olvasol.","userDecision":null},
          {"id":"c3","candidateText":"Úszol.","userDecision":"accept","promotedFactId":"f3"},
          {"id":"c4","candidateText":"Futsz.","userDecision":"refine","refinedText":"Hetente kétszer futsz.","promotedFactId":"f4"},
          {"id":"c5","candidateText":"Elfelejtett.","userDecision":"auto","promotedFactId":null}
        ]}
        """#))
        let api = ChatAPI.live(RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
        let memory = try await api.turnMemory("t1", "m1")
        #expect(memory.learned.map(\.text) == ["Lili: szereti a teát", "Reggel futsz.", "Úszol.", "Hetente kétszer futsz."])
        #expect(memory.learned.map(\.factId) == [nil, "f1", "f3", "f4"])
        #expect(memory.proposed.map(\.id) == ["c2"])
    }

    /// mezo-r36n9.485.52: what the question made Atlas let go about a person, and the call that brings it back.
    @Test func testTurnMemory_saysWhatWasLetGo_andRestoresIt() async throws {
        let stub = StubTransport()
        stub.on("getTurnMemory", .json(200, #"""
        {"learned":[],"forgotten":[],"proposed":[],"letGo":[{"id":"g1","personId":"x","personName":"Anna","text":"hétfőn úszik"}]}
        """#))
        stub.on("restorePersonFact", .json(200, "{}"))
        let api = ChatAPI.live(RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
        let memory = try await api.turnMemory("t1", "m1")
        #expect(!memory.isEmpty && memory.letGo.map(\.text) == ["Anna: hétfőn úszik"])
        try await api.restoreLetGo(memory.letGo[0])
        #expect(stub.sent.last?.path == "/api/people/x/facts/g1/restore")
    }
}
