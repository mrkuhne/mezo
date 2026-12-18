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
}
