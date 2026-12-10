import Foundation
import Testing
@testable import BoopCore

struct SzakertokSenderTests {
    static func item(_ payload: SzakertokAnswerPayload = SzakertokAnswerPayload(action: "claim", ref: "c1", value: "TALAL")) -> OutboxItem {
        OutboxItem(kind: .szakertokAnswer, date: "2026-12-11", capturedAt: Date(), payload: RitmusPayload.encode(payload))
    }

    static func sender(_ stub: StubTransport) -> SzakertokSender {
        SzakertokSender(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }

    @Test func test200_isSent() async {
        let stub = StubTransport(); stub.on("submitCharacterClaimFeedback", .json(200, #"{"id":"c1"}"#))
        #expect(await Self.sender(stub).send(Self.item()) == .sent(nil))
        #expect(stub.sent.first?.body == #"{"kind":"TALAL"}"#)
    }

    @Test func test409_isSent() async {
        let stub = StubTransport(); stub.on("submitCharacterClaimFeedback", .json(409, #"{"messages":[{"code":"CHARACTER_CLAIM_ALREADY_RETIRED"}]}"#))
        #expect(await Self.sender(stub).send(Self.item()) == .sent(nil))
    }

    @Test func test5xx_isRetryLater() async {
        let stub = StubTransport(); stub.on("submitCharacterClaimFeedback", .status(503))
        #expect(await Self.sender(stub).send(Self.item()) == .retryLater)
    }

    @Test func testNoNet_isOffline() async {
        let stub = StubTransport(); stub.on("submitCharacterClaimFeedback", .fail(URLError(.notConnectedToInternet)))
        #expect(await Self.sender(stub).send(Self.item()) == .offline)
    }

    @Test func testMalformed_isFailed() async {
        let bad = OutboxItem(kind: .szakertokAnswer, date: "2026-12-11", capturedAt: Date(), payload: Data("nope".utf8))
        if case .failed = await Self.sender(StubTransport()).send(bad) {} else { Issue.record("expected a refusal") }
    }

    @Test func testChain_isPerOpinion() {
        let a = Self.item(), b = Self.item(SzakertokAnswerPayload(action: "claim", ref: "c2", value: "TALAL"))
        #expect(Outbox.group(of: a).key == "szakertok|c1" && Outbox.group(of: a).waits)
        #expect(Outbox.group(of: b).key == "szakertok|c2")
    }
}
