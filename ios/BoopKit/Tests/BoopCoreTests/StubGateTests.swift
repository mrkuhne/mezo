import Foundation
import HTTPTypes
import Testing

/// The gate is the tool the timing-sensitive tests wait on instead of a sleep, so it gets its own proof.
@Suite struct StubGateTests {
    private func call(_ stub: StubTransport) async throws -> Int {
        try await stub.send(HTTPRequest(method: .get, scheme: nil, authority: nil, path: "/x"), body: nil,
                            baseURL: URL(string: "https://example.test")!, operationID: "op").0.status.code
    }

    @Test func aGatedReplyIsParkedUntilTheGateOpens() async throws {
        let stub = StubTransport(), gate = StubGate()
        stub.on("op", .gatedJson(200, "{}", gate: gate))
        let inFlight = Task { try await call(stub) }
        await gate.reached()
        #expect(stub.ops == ["op"])          // the request arrived, the reply is still held
        gate.open()
        #expect(try await inFlight.value == 200)
    }

    @Test func anAlreadyOpenGateLetsTheReplyThrough() async throws {
        let stub = StubTransport(), gate = StubGate()
        stub.on("op", .gatedJson(200, "{}", gate: gate))
        gate.open()
        #expect(try await call(stub) == 200)
        await gate.reached()                 // returns at once after the fact
    }
}
