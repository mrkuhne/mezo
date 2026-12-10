import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.315 — the drawer's search: words + meaning from the server, newest query wins, offline falls back.
@MainActor
struct ChatSearchTests {
    nonisolated static let sample = #"""
    {"hits":[
      {"conversationId":"c1","conversationTitle":"Lábnap előtt","messageId":"m1","role":"user",
       "at":"2026-11-28T09:12:00.123Z","snippet":"…a jobb térdem fáj","highlights":[[8,14]],"kind":"word"},
      {"conversationId":"c2","conversationTitle":null,"messageId":"m2","role":"user",
       "at":"2026-10-14T18:00:00Z","snippet":"Mit csináljak, ha szúr a lábam?","highlights":[],"kind":"meaning"}
    ],"meaningSkipped":false}
    """#

    @Test func testLiveSearch_decodesAndEncodesQuery() async throws {
        let stub = StubTransport()
        stub.on("searchConversations", .json(200, Self.sample))
        let api = ChatAPI.live(RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
        let result = try await api.search("térd & 100%")
        #expect(result.hits.count == 2)
        #expect(result.hits[0].kind == .word && result.hits[1].kind == .meaning)
        #expect(result.hits[0].highlightRanges.map { String(result.hits[0].snippet[$0]) } == ["térdem"])
        let path = stub.sent.first { $0.op == "searchConversations" }?.path ?? ""
        #expect(path.hasPrefix("/api/companion/search?q="))
        #expect(path.contains("%26") && path.contains("%25") && !path.contains("&"))
    }

    @Test func testHighlightRanges_countUTF16_andDropBadOffsets() {
        let hit = ChatSearchHit(conversationId: "c", conversationTitle: nil, messageId: "m", at: .now,
                                snippet: "ő ű térdem", highlights: [[4, 10], [8, 99], [3, 2]], kind: .word)
        #expect(hit.highlightRanges.map { String(hit.snippet[$0]) } == ["térdem"])
    }

    final class Gate: @unchecked Sendable {
        var calls: [String] = []
        var slow: Set<String> = []
    }

    @Test func testModel_newestQueryWins_whenOlderAnswerArrivesLate() async {
        let gate = Gate()
        gate.slow = ["térd"]
        let model = ChatSearchModel(search: { q in
            gate.calls.append(q)
            if gate.slow.contains(q) { try await Task.sleep(for: .milliseconds(150)) }
            return ChatSearchResult(hits: [ChatSearchHit(conversationId: "c", conversationTitle: q, messageId: q,
                                                         at: .now, snippet: q, kind: .word)])
        }, debounce: .zero)
        model.update("térd")
        try? await Task.sleep(for: .milliseconds(20))
        model.update("térdem")
        await model.settle()
        try? await Task.sleep(for: .milliseconds(200))
        #expect(model.phase == .done)
        #expect(model.shownQuery == "térdem")
        #expect(model.words.map(\.messageId) == ["térdem"])
    }

    @Test func testModel_underTwoCharacters_isIdle_andSplitsKinds() async {
        let model = ChatSearchModel(search: { _ in try ChatJSON.decoder.decode(ChatSearchResult.self, from: Data(Self.sample.utf8)) },
                                    debounce: .zero)
        model.update(" t ")
        #expect(model.phase == .idle)
        #expect(!ChatSearchModel.isActive(" t "))
        model.update("térdem")
        await model.settle()
        #expect(model.words.map(\.messageId) == ["m1"])
        #expect(model.similar.map(\.messageId) == ["m2"])
    }

    @Test func testModel_goesOffline_whenServerFails() async {
        let model = ChatSearchModel(search: { _ in throw PlanFetchError.offline }, debounce: .zero)
        model.update("térdem")
        await model.settle()
        #expect(model.phase == .offline)
        #expect(model.words.isEmpty)
    }

    @Test func testStore_openWithFocus_keepsOnlyAKnownMessage() async {
        let api = ChatAPI(threads: { [] }, create: { _ in ChatThread(id: "t", title: "", daily: false, web: false, lastAt: .now) },
                          messages: { _ in [ChatMessage(id: "m1", mine: true, text: "térdem"), ChatMessage(id: "m2", mine: false, text: "ok")] },
                          send: { _, _, _ in ChatMessage(id: "x", mine: false, text: "") })
        let store = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, clock: { .now }, sleep: { _ in })
        await store.open("t", focus: "m1")
        #expect(store.focusMessageId == "m1")
        await store.open("t", focus: "missing")
        #expect(store.focusMessageId == nil)
    }

    @Test func testModel_capsQueryAt200UTF16() async {
        final class Seen: @unchecked Sendable { var q = "" }
        let seen = Seen()
        let model = ChatSearchModel(search: { q in seen.q = q; return ChatSearchResult(hits: []) }, debounce: .zero)
        model.update(String(repeating: "\u{1F600}", count: 150))
        await model.settle()
        #expect(seen.q.utf16.count == 200)
        #expect(model.phase == .done)
    }
}
