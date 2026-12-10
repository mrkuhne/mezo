import Foundation
import Testing
@testable import BoopCore

private let szNow = ISO8601DateFormatter().date(from: "2026-12-11T10:00:00Z")!

@MainActor
struct SzakertokStoreTests {
    static let todayJSON = """
    {"available":true,"day":"2026-12-11","cards":[{"kind":"CONFIRM","expertKey":"edzo","answered":false,"claimId":"c1",
      "title":"Boop · az Edződ szerint","body":"Reggel erősebb vagy."}]}
    """
    static let pageJSON = """
    {"available":true,"experts":["edzo"],"opinionCount":2,"closed":[],"records":[],
     "opinions":[{"claimId":"c1","expertKey":"edzo","text":"Reggel erősebb vagy."},{"claimId":"c2","expertKey":"doki","text":"Jól alszol."}]}
    """

    static func client(_ stub: StubTransport) -> SzakertokClient {
        SzakertokClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }

    static func tempDir(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("szakertok-\(name)-\(UUID().uuidString)")
    }

    final class NoSender: OutboxSender { func send(_ item: OutboxItem) async -> OutboxSendResult { .offline } }

    @Test func testLoad_showsCacheFirst_thenFresh() async {
        let cache = ServerCache(directory: Self.tempDir("cache"))
        let online = StubTransport()
        online.on("getSzakertokToday", .json(200, Self.todayJSON))
        let first = SzakertokStore(client: Self.client(online), cache: cache, clock: { szNow })
        await first.load()
        #expect(first.today?.cards.count == 1 && first.loadState == .ready)

        // a second launch with no net still shows the cached card
        let offline = StubTransport()
        offline.on("getSzakertokToday", .fail(URLError(.notConnectedToInternet)))
        let second = SzakertokStore(client: Self.client(offline), cache: cache, clock: { szNow })
        await second.load()
        #expect(second.today?.cards.first?.claimId == "c1")
        #expect(second.loadState == .offline)
    }

    @Test func testAnswer_marksAnsweredOptimistically_andRollsBack_whenRefused() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.todayJSON))
        stub.on("submitCharacterClaimFeedback", .json(400, #"{"messages":[{"code":"VALIDATION_INVALID_VALUE"}]}"#))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.load()
        await store.answer(claimID: "c1", kind: .talal)
        #expect(store.today?.cards.first?.answered == false)
        #expect(store.errorLine != nil)
        #expect(store.answers["c1"] == nil)
    }

    @Test func testAnswer_keepsAnswer_whenServerAccepts() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.todayJSON))
        stub.on("submitCharacterClaimFeedback", .json(200, #"{"id":"c1"}"#))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.load()
        await store.answer(claimID: "c1", kind: .nemTudom)
        #expect(store.today?.cards.first?.answered == true && store.errorLine == nil)
        #expect(stub.sent.last?.path == "/api/character/claim/c1/feedback")
        #expect(stub.sent.last?.body == #"{"kind":"NEM_TUDOM"}"#)
    }

    @Test func testAnswer_queuesOutbox_whenOffline() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.todayJSON))
        stub.on("submitCharacterClaimFeedback", .fail(URLError(.notConnectedToInternet)))
        let outbox = Outbox(directory: Self.tempDir("outbox"), sender: NoSender())
        let store = SzakertokStore(client: Self.client(stub), cache: nil, outbox: outbox, clock: { szNow })
        await store.load()
        await store.answer(claimID: "c1", kind: .nemIgaz)
        #expect(store.today?.cards.first?.answered == true)
        let queued = await outbox.pending
        #expect(queued.count == 1 && queued[0].kind == .szakertokAnswer)
        let payload = RitmusPayload.decode(SzakertokAnswerPayload.self, from: queued[0].payload)
        #expect(payload == SzakertokAnswerPayload(action: "claim", ref: "c1", value: "NEM_IGAZ"))
        // a refresh while the answer waits keeps the card answered
        stub.on("getSzakertokToday", .json(200, Self.todayJSON))
        await store.load(force: true)
        #expect(store.today?.cards.first?.answered == true)
    }

    @Test func testAnswer_retiredOpinionLeavesThePage() async {
        let stub = StubTransport()
        stub.on("getSzakertokPage", .json(200, Self.pageJSON))
        stub.on("submitCharacterClaimFeedback", .json(200, #"{"id":"c2"}"#))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.loadPage()
        await store.answer(claimID: "c2", kind: .nemIgaz)
        #expect(store.page?.opinions.map(\.claimId) == ["c1"] && store.page?.opinionCount == 1)
    }

    @Test func testClear_dropsAccountState() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.todayJSON))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.load()
        store.clear()
        #expect(store.today == nil && store.page == nil && store.answers.isEmpty && store.loadState == .idle)
    }
}
