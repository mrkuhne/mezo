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

    @Test func testTick_put_isSentOn200() async {
        let stub = StubTransport(); stub.on("tickSzakertokExperiment", .json(200, #"{"id":"e1"}"#))
        let item = Self.item(SzakertokAnswerPayload(action: "tick", ref: "e1", value: "yes", day: "2026-12-10"))
        #expect(await Self.sender(stub).send(item) == .sent(nil))
        #expect(stub.sent.first?.op == "tickSzakertokExperiment")
        #expect(stub.sent.first?.path == "/api/character/szakertok/experiment/e1/day/2026-12-10")
        #expect(stub.sent.first?.body == #"{"did":true}"#)
    }

    @Test func testMeasure_sendsTheValueAlone() async {
        let stub = StubTransport(); stub.on("tickSzakertokExperiment", .json(200, #"{"id":"e1"}"#))
        let item = Self.item(SzakertokAnswerPayload(action: "measure", ref: "e1", value: "6.5", day: "2026-12-10"))
        #expect(await Self.sender(stub).send(item) == .sent(nil))
        #expect(stub.sent.first?.body == #"{"value":6.5}"#)
    }

    @Test func testDecide_409_isSent() async {
        let stub = StubTransport(); stub.on("decideSzakertokExperiment", .json(409, #"{"messages":[{"code":"SZAKERTOK_EXPERIMENT_STATE"}]}"#))
        let item = Self.item(SzakertokAnswerPayload(action: "decide", ref: "e2", value: "keep"))
        #expect(await Self.sender(stub).send(item) == .sent(nil))
        #expect(stub.sent.first?.body == #"{"decision":"keep"}"#)
    }

    @Test func testTick_withoutDay_isFailed() async {
        let item = Self.item(SzakertokAnswerPayload(action: "tick", ref: "e1", value: "yes"))
        if case .failed = await Self.sender(StubTransport()).send(item) {} else { Issue.record("expected a refusal") }
    }

    // MARK: „Hasznos volt?” (mezo-r36n9.457)

    @Test func testSend_feedback_putsCompanionFeedback() async {
        let stub = StubTransport(); stub.on("putFeedback", .json(200, #"{"artifactKind":"prediction"}"#))
        let item = Self.item(SzakertokAnswerPayload(action: "feedback", ref: "p1", value: "up"))
        #expect(await Self.sender(stub).send(item) == .sent(nil))
        #expect(stub.sent.first?.op == "putFeedback")
        #expect(stub.sent.first?.path == "/api/companion/feedback")
        let body = stub.sent.first?.body ?? ""
        #expect(body.contains(#""artifactKind":"prediction""#))
        #expect(body.contains(#""artifactId":"p1""#))
        #expect(body.contains(#""verdict":"up""#))
    }

    @Test func testSend_feedback_404_isSent() async {
        let stub = StubTransport(); stub.on("putFeedback", .status(404))
        let item = Self.item(SzakertokAnswerPayload(action: "feedback", ref: "gone", value: "down"))
        #expect(await Self.sender(stub).send(item) == .sent(nil))
    }

    @Test func testSend_feedback_unknownVerdict_isFailed() async {
        let item = Self.item(SzakertokAnswerPayload(action: "feedback", ref: "p1", value: "neutral"))
        if case .failed = await Self.sender(StubTransport()).send(item) {} else { Issue.record("expected a refusal") }
    }
}

