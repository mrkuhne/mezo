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

    static let tickJSON = """
    {"available":true,"day":"2026-12-11","cards":[{"kind":"TICK","expertKey":"szomnologus","answered":false,"experimentId":"e1",
      "title":"Képernyő nélkül 22:30 után","body":"Képernyő nélkül voltál 22:30 után tegnap?","metricLabel":"alvásminőség",
      "dayIndex":3,"totalDays":14,"days":["done","missed","pending","future","future","future","future","future","future","future","future","future","future","future"],
      "ask":{"metric":"sleep_quality","label":"Milyen volt az alvásod minősége?","input":"scale","day":"2026-12-11"}}]}
    """
    static let offerJSON = """
    {"available":true,"day":"2026-12-11","cards":[{"kind":"EXPERIMENT_OFFER","expertKey":"szomnologus","answered":false,
      "experimentId":"e2","title":"Képernyő nélkül 22:30 után","body":"Jobb lesz az alvásod.","metricLabel":"alvásminőség","totalDays":14}]}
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

    // MARK: Experiments (S2)

    @Test func testTick_fillsDotOptimistically() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.tickJSON))
        stub.on("tickSzakertokExperiment", .json(200, #"{"id":"e1"}"#))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.load()
        await store.tick(did: true)
        let card = store.today?.cards.first
        #expect(card?.answered == true)
        #expect(card?.days?[2] == .done)
        #expect(stub.sent.last?.op == "tickSzakertokExperiment")
        #expect(stub.sent.last?.path == "/api/character/szakertok/experiment/e1/day/2026-12-10")
        #expect(stub.sent.last?.body == #"{"did":true}"#)
        // a refresh that comes back un-ticked keeps the dot while the answer is known to this run
        stub.on("getSzakertokToday", .json(200, Self.tickJSON))
        await store.load(force: true)
        #expect(store.today?.cards.first?.days?[2] == .done && store.today?.cards.first?.answered == true)
    }

    @Test func testTick_queuesOutbox_whenOffline() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.tickJSON))
        stub.on("tickSzakertokExperiment", .fail(URLError(.notConnectedToInternet)))
        let outbox = Outbox(directory: Self.tempDir("outbox-tick"), sender: NoSender())
        let store = SzakertokStore(client: Self.client(stub), cache: nil, outbox: outbox, clock: { szNow })
        await store.load()
        await store.tick(did: false)
        #expect(store.today?.cards.first?.days?[2] == .missed)
        let queued = await outbox.pending
        #expect(queued.count == 1)
        let payload = RitmusPayload.decode(SzakertokAnswerPayload.self, from: queued[0].payload)
        #expect(payload == SzakertokAnswerPayload(action: "tick", ref: "e1", value: "no", day: "2026-12-10"))
    }

    @Test func testMeasure_removesTheRow_andSendsTheValue() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.tickJSON))
        stub.on("tickSzakertokExperiment", .json(200, #"{"id":"e1"}"#))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.load()
        #expect(store.today?.cards.first?.ask?.input == .scale)
        await store.measure(7)
        #expect(store.today?.cards.first?.ask == nil)
        #expect(store.today?.cards.first?.answered == false)   // the value alone is not the Igen / Nem
        #expect(stub.sent.last?.body == #"{"value":7}"#)
        // the row stays gone on a refresh while the server may not have it yet
        stub.on("getSzakertokToday", .json(200, Self.tickJSON))
        await store.load(force: true)
        #expect(store.today?.cards.first?.ask == nil)
    }

    @Test func testDecide_rollsBack_whenRefused() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.offerJSON))
        stub.on("decideSzakertokExperiment", .json(400, #"{"messages":[{"code":"VALIDATION_INVALID_VALUE"}]}"#))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.load()
        await store.decide(experimentID: "e2", .accept)
        #expect(store.today?.cards.first?.answered == false)
        #expect(store.errorLine != nil && store.decisions["e2"] == nil)
    }

    @Test func testDecide_keepsAnswer_whenServerAccepts() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.offerJSON))
        stub.on("decideSzakertokExperiment", .json(200, #"{"id":"e2"}"#))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.load()
        await store.decide(experimentID: "e2", .accept)
        #expect(store.today?.cards.first?.answered == true)
        #expect(stub.sent.last?.path == "/api/character/szakertok/experiment/e2/decision")
        #expect(stub.sent.last?.body == #"{"decision":"accept"}"#)
    }

    // MARK: „Hasznos volt?” (mezo-r36n9.457)

    static let weeklyTodayJSON = """
    {"available":true,"day":"2026-12-14","cards":[{"kind":"WEEKLY","expertKey":"boop","answered":false,
      "result":{"predictionId":"w1","sentence":"A heti alvásátlagod 7 óra fölött lesz.","value":"> 7","note":"7,1 óra lett","hit":true},
      "prediction":{"predictionId":"w2","sentence":"Legalább 4 edzés lesz.","value":"> 3","baseline":"múlt héten 3","note":"hétfő reggel kiderül"}}]}
    """
    static let weeklyPageJSON = """
    {"available":true,"experts":["edzo"],"opinionCount":0,"closed":[],"records":[],"opinions":[],
     "predictions":[{"id":"w1","expertKey":"boop","status":"hit","weekly":true,"sentence":"A heti alvásátlagod 7 óra fölött lesz.","note":"7,1 óra lett"}]}
    """

    @Test func testRate_updatesPageAndTodayAtOnce() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.weeklyTodayJSON))
        stub.on("getSzakertokPage", .json(200, Self.weeklyPageJSON))
        stub.on("putFeedback", .json(200, #"{"artifactKind":"prediction"}"#))
        let store = SzakertokStore(client: Self.client(stub), cache: nil, clock: { szNow })
        await store.load()
        await store.loadPage()
        await store.rate(predictionID: "w1", .up)
        #expect(store.today?.cards.first?.result?.feedback == .up)
        #expect(store.page?.predictions.first?.feedback == .up)
        #expect(stub.sent.contains { $0.op == "putFeedback" && ($0.body ?? "").contains(#""verdict":"up""#) })
        // a refresh whose server copy has no answer yet keeps his
        stub.on("getSzakertokToday", .json(200, Self.weeklyTodayJSON))
        await store.load(force: true)
        #expect(store.today?.cards.first?.result?.feedback == .up)
    }

    @Test func testRate_offlineThenChange_lastWins() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.weeklyTodayJSON))
        stub.on("putFeedback", .fail(URLError(.notConnectedToInternet)))
        let outbox = Outbox(directory: Self.tempDir("rate"), sender: NoSender())
        let store = SzakertokStore(client: Self.client(stub), cache: nil, outbox: outbox, clock: { szNow })
        await store.load()
        await store.rate(predictionID: "w1", .up)
        stub.on("putFeedback", .fail(URLError(.notConnectedToInternet)))
        await store.rate(predictionID: "w1", .down)
        #expect(store.today?.cards.first?.result?.feedback == .down)
        let queued = await outbox.pending
        #expect(queued.count == 1)
        #expect(queued.first.flatMap { RitmusPayload.decode(SzakertokAnswerPayload.self, from: $0.payload) }
                == SzakertokAnswerPayload(action: "feedback", ref: "w1", value: "down"))
    }

    /// Review finding (mezo-r36n9.457): an answer left in the outbox must not overwrite a newer one sent online.
    @Test func testRate_offlineThenOnlineChange_dropsQueuedAnswer() async {
        let stub = StubTransport()
        stub.on("getSzakertokToday", .json(200, Self.weeklyTodayJSON))
        stub.on("putFeedback", .fail(URLError(.notConnectedToInternet)))
        let outbox = Outbox(directory: Self.tempDir("rate-online"), sender: NoSender())
        let store = SzakertokStore(client: Self.client(stub), cache: nil, outbox: outbox, clock: { szNow })
        await store.load()
        await store.rate(predictionID: "w1", .up)
        #expect(await outbox.queue.count == 1)
        stub.on("putFeedback", .json(200, "{}"))
        await store.rate(predictionID: "w1", .down)
        #expect(await outbox.queue.isEmpty)
        #expect(store.today?.cards.first?.result?.feedback == .down)
    }
}
