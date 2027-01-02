import Foundation
import Testing
@testable import BoopCore

/// Records what the chat sent to the server, in order.
actor ChatCalls {
    var log: [String] = []
    func add(_ s: String) { log.append(s) }
}

private struct OfflineSender: OutboxSender {
    func send(_ item: OutboxItem) async -> OutboxSendResult { .offline }
}

private func chunks(_ events: [(String, String)], cutAfter: Int? = nil, error: Error? = nil) -> ChatStreamClient.Source {
    { _ in
        AsyncThrowingStream { c in
            for (i, e) in events.enumerated() {
                if let cutAfter, i >= cutAfter { break }
                c.yield(Data("event: \(e.0)\ndata: \(e.1)\n\n".utf8))
            }
            c.finish(throwing: error)
        }
    }
}

private let doneJSON = #"{"id":"a1","role":"assistant","content":"Tegnap rövid volt az éjszakád.","createdAt":"2026-12-09T10:00:00Z","tools":[{"name":"get_wearable(days=7)","why":"Mennyit aludtál","outcome":"5 ó 40 p","failed":false}],"refs":[],"recalled":[{"occurredOn":"2026-12-01","kind":"daily_summary","label":"napi összefoglaló","gist":"Rövid éjszaka","similarity":0.86,"retrievalRunId":"r1","retrievalResultId":"x1"},{"kind":"knowledge_fact","label":"health","gist":"Este edz","similarity":0.5}],"followUps":["Mit egyek ma?","És holnap?"],"degraded":false,"turnUserMessageId":"u1"}"#

@MainActor
struct ChatStore2Tests {
    let today = Date(timeIntervalSince1970: 1_796_810_400)   // 2026-12-09 10:00 UTC

    func api(calls: ChatCalls, threads: [ChatThread] = [], messages: [ChatMessage] = [],
             react: @escaping @Sendable (String, ChatReaction?) async throws -> Void = { _, _ in },
             delete: @escaping @Sendable (String) async throws -> Void = { _ in }) -> ChatAPI {
        ChatAPI(threads: { threads },
                create: { title in
                    await calls.add("create:\(title ?? "daily")")
                    return ChatThread(id: "t-new", title: title ?? "2026. december 9.", daily: title == nil, web: false, lastAt: .now)
                },
                messages: { _ in messages },
                send: { _, _, _ in ChatMessage(id: "s1", mine: false, text: "sync") },
                delete: delete,
                react: react,
                turnMemory: { _, _ in TurnMemory(proposed: [.init(id: "c1", text: "Este edz")]) })
    }

    func store(_ api: ChatAPI, source: ChatStreamClient.Source?, outbox: Outbox? = nil) -> ChatStore2 {
        let t = today
        let stream = source.map { ChatStreamClient(baseURL: URL(string: "https://x.invalid")!, token: { "t" }, source: $0) }
        return ChatStore2(api: api, stream: stream, outbox: outbox, directory: nil, clock: { t }, calendar: budapest,
                          sleep: { _ in })
    }

    @Test func testAsk_streamsIntoOneMessage_andFinishesWithDisclosures() async {
        let calls = ChatCalls()
        let s = store(api(calls: calls), source: chunks([("tool", #"{"name":"get_wearable(days=7)"}"#),
                                                        ("delta", #"{"text":"Tegnap "}"#), ("delta", #"{"text":"rövid"}"#),
                                                        ("done", doneJSON)]))
        await s.openDaily()
        #expect(await s.ask("Miért voltam fáradt?", online: true))

        #expect(await calls.log == ["create:daily"])
        #expect(s.messages.count == 2)
        #expect(s.messages[0].id == "u1" && s.messages[0].mine)
        let answer = s.messages[1]
        #expect(answer.text == "Tegnap rövid volt az éjszakád.")
        #expect(answer.sources == [ChatSource(title: "Alvás és pulzus", why: "Mennyit aludtál", got: "5 ó 40 p", domain: "sleep", failed: false)])
        #expect(answer.memories.map(\.gist) == ["Rövid éjszaka"])
        #expect(answer.memories.first?.match == 86)
        #expect(answer.facts == ["Este edz"])
        #expect(answer.followUps == ["Mit egyek ma?", "És holnap?"])
        #expect(!s.answering && s.lookingUp.isEmpty)
    }

    @Test func testRefresh_duringAnswer_keepsTheConversation() async {
        let gate = AsyncStream<Void>.makeStream()
        let source: ChatStreamClient.Source = { _ in
            AsyncThrowingStream { c in
                Task {
                    c.yield(Data("event: delta\ndata: {\"text\":\"Teg\"}\n\n".utf8))
                    for await _ in gate.stream { break }
                    c.yield(Data("event: done\ndata: \(doneJSON)\n\n".utf8))
                    c.finish()
                }
            }
        }
        let s = store(api(calls: ChatCalls()), source: source)
        await s.openDaily()
        let asking = Task { await s.ask("Miért?", online: true) }
        while s.messages.count < 2 { await Task.yield() }
        await s.refresh()
        #expect(s.messages.count == 2)
        gate.continuation.yield()
        await asking.value
        #expect(s.messages.map(\.id) == ["u1", "a1"])
    }

    @Test func testAsk_marksFailedNotQueued_whenConnectionDropsAfterAFrame() async {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let outbox = Outbox(directory: dir, sender: OfflineSender(), clock: { Date() }, calendar: budapest) { _, _ in }
        let s = store(api(calls: ChatCalls()), source: chunks([("tool", #"{"name":"get_calendar"}"#)], error: ChatStreamError.offline),
                      outbox: outbox)
        await s.openDaily()
        await s.ask("Miért?", online: true)
        #expect(s.messages.first?.state == .failed)
        #expect(await outbox.pending.isEmpty)
    }

    @Test func testRetry_ofAFailedOutboxQuestion_goesThroughTheOutboxOnly() async throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let calls = ChatCalls()
        let outbox = Outbox(directory: dir, sender: OfflineSender(), clock: { Date() }, calendar: budapest) { _, _ in }
        let s = store(api(calls: calls), source: chunks([("done", doneJSON)]), outbox: outbox)
        await s.openDaily()
        await s.ask("Mennyit aludtam?", online: false)
        let id = try #require(s.messages.first?.id)
        s.markFailedForTest(id)
        await s.retry(id, online: true)
        #expect(await calls.log.isEmpty)          // no conversation created, nothing streamed
        #expect(s.messages.count == 1 && s.messages[0].state == .queued)
    }

    @Test func testNewThread_isIgnored_whileAnAnswerArrives() async {
        let gate = AsyncStream<Void>.makeStream()
        let source: ChatStreamClient.Source = { _ in
            AsyncThrowingStream { c in
                Task {
                    c.yield(Data("event: delta\ndata: {\"text\":\"Teg\"}\n\n".utf8))
                    for await _ in gate.stream { break }
                    c.yield(Data("event: done\ndata: \(doneJSON)\n\n".utf8))
                    c.finish()
                }
            }
        }
        let s = store(api(calls: ChatCalls()), source: source)
        await s.openDaily()
        let asking = Task { await s.ask("Miért?", online: true) }
        while s.messages.count < 2 { await Task.yield() }
        s.newThread()
        #expect(!s.draftingThread && s.messages.count == 2)
        gate.continuation.yield()
        await asking.value
    }

    @Test func testAsk_keepsPartialTextAndMarksFailed_whenStreamBreaks() async {
        let s = store(api(calls: ChatCalls()), source: chunks([("delta", #"{"text":"Tegnap "}"#), ("done", doneJSON)], cutAfter: 1))
        await s.openDaily()
        await s.ask("Miért?", online: true)

        #expect(s.messages.count == 2)
        #expect(s.messages[1].text == "Tegnap ")
        #expect(s.messages[1].state == .failed)
    }

    @Test func testAsk_marksQuestionFailed_whenNothingArrives() async {
        let s = store(api(calls: ChatCalls()), source: chunks([], error: ChatStreamError.http(500)))
        await s.openDaily()
        await s.ask("Miért?", online: true)

        #expect(s.messages.count == 1)
        #expect(s.messages[0].state == .failed)
    }

    @Test func testAsk_queuesOffline_andDeliversOnce() async throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let outbox = Outbox(directory: dir, sender: OfflineSender(), clock: { Date() }, calendar: budapest) { _, _ in }
        let s = store(api(calls: ChatCalls()), source: nil, outbox: outbox)
        await s.openDaily()
        s.mode = .fast
        await s.ask("Mennyit aludtam?", online: false)

        #expect(s.messages.count == 1 && s.messages[0].state == .queued)
        let pending = await outbox.pending
        #expect(pending.count == 1)
        let payload = RitmusPayload.decode(ChatQuestionPayload.self, from: pending[0].payload)
        #expect(payload?.text == "Mennyit aludtam?" && payload?.mode == "fast" && payload?.title == nil)
    }

    @Test func testOpen_mapsLegacyMessageWithNullArrays() throws {
        let json = #"{"id":"m1","role":"assistant","content":"régi","tools":null,"refs":null,"recalled":null,"degraded":false}"#
        let wire = try ChatJSON.decoder.decode(ChatWireMessage.self, from: Data(json.utf8))
        let m = ChatMapping.message(wire)
        #expect(m.text == "régi" && m.sources.isEmpty && m.memories.isEmpty && m.facts.isEmpty && m.followUps.isEmpty)
    }

    @Test func testDelete_openThread_returnsToDaily() async {
        let calls = ChatCalls()
        let thread = ChatThread(id: "t1", title: "Nyári terv", daily: false, web: false, lastAt: .now)
        var a = api(calls: calls, threads: [thread], delete: { id in await calls.add("delete:\(id)") })
        a.threads = { await calls.log.contains("delete:t1") ? [] : [thread] }
        let s = store(a, source: nil)
        await s.openDaily()
        await s.open("t1")
        #expect(s.thread?.id == "t1")

        #expect(await s.delete("t1", forgetLearned: false))
        #expect(await calls.log == ["delete:t1"])
        #expect(s.thread == nil && !s.threads.contains { $0.id == "t1" })
    }

    @Test func testDelete_daily_isRefusedAndKeepsThread() async {
        let daily = ChatThread(id: "d1", title: "2026. december 9.", daily: true, web: false, lastAt: .now)
        let s = store(api(calls: ChatCalls(), threads: [daily]), source: nil)
        await s.openDaily()

        #expect(await s.delete("d1", forgetLearned: false) == false)
        #expect(s.thread?.id == "d1" && s.threads.count == 1)
    }

    @Test func testThreads_listDailyThenFreeThenWebEra() {
        let old = Date(timeIntervalSince1970: 0), new = Date(timeIntervalSince1970: 100)
        let list = [ChatThread(id: "w", title: "web", daily: false, web: true, lastAt: new),
                    ChatThread(id: "f", title: "szál", daily: false, web: false, lastAt: new),
                    ChatThread(id: "d0", title: "tegnap", daily: true, web: false, lastAt: old),
                    ChatThread(id: "d1", title: "ma", daily: true, web: false, lastAt: new)]
        #expect(ChatStore2.ordered(list).map(\.id) == ["d1", "d0", "f", "w"])
    }

    @Test func testNewThread_createsWithFirstQuestionAsTitle() async {
        let calls = ChatCalls()
        let s = store(api(calls: calls), source: chunks([("done", doneJSON)]))
        await s.openDaily()
        s.newThread()
        await s.ask("Hogyan építsem fel a nyári edzéstervemet lépésről lépésre?", online: true)

        #expect(await calls.log == ["create:Hogyan építsem fel a nyári edzéstervemet…"])
        #expect(s.thread?.daily == false)
    }

    @Test func testReact_setsThenClearsOnSecondTap() async {
        let calls = ChatCalls()
        let answer = ChatMessage(id: "a1", mine: false, text: "x")
        let daily = ChatThread(id: "d1", title: "2026. december 9.", daily: true, web: false, lastAt: .now)
        let s = store(api(calls: calls, threads: [daily], messages: [answer],
                          react: { id, r in await calls.add("\(id):\(r?.rawValue ?? "clear")") }), source: nil)
        await s.openDaily()
        await s.react(.up, to: "a1")
        #expect(s.messages[0].reaction == .up)
        await s.react(.up, to: "a1")
        #expect(s.messages[0].reaction == nil)
        #expect(await calls.log == ["a1:up", "a1:clear"])
    }

    @Test func testReact_rollsBackOnFailure() async {
        let answer = ChatMessage(id: "a1", mine: false, text: "x")
        let daily = ChatThread(id: "d1", title: "2026. december 9.", daily: true, web: false, lastAt: .now)
        let s = store(api(calls: ChatCalls(), threads: [daily], messages: [answer],
                          react: { _, _ in throw PlanFetchError.server }), source: nil)
        await s.openDaily()
        await s.react(.down, to: "a1")
        #expect(s.messages[0].reaction == nil)
    }

    @Test func testPoll_findsWhatTheQuestionTaught_andDecideRemovesIt() async {
        let s = store(api(calls: ChatCalls()), source: nil)
        await s.pollTurnMemory(threadId: "t", userMessageId: "u", answerId: "a")
        #expect(s.turnMemory["a"]?.proposed.map(\.text) == ["Este edz"])
        await s.decide(.init(id: "c1", text: "Este edz"), .accept, answerId: "a")
        #expect(s.turnMemory["a"]?.proposed.isEmpty == true)
        #expect(s.turnMemory["a"]?.learned.map(\.text) == ["Este edz"])
    }
}

@MainActor
struct ChatTurnMemoryTests {
    @Test func testPoll_stopsAfterThreeTries() async {
        let calls = ChatCalls()
        let api = ChatAPI(threads: { [] }, create: { _ in throw PlanFetchError.server }, messages: { _ in [] },
                          send: { _, _, _ in throw PlanFetchError.server },
                          turnMemory: { _, _ in await calls.add("poll"); return TurnMemory() })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.pollTurnMemory(threadId: "t", userMessageId: "u", answerId: "a")
        #expect(await calls.log.count == 3)
        #expect(s.turnMemory["a"] == nil)
    }

    @Test func testPollFollowUps_bringsTheBackgroundSuggestionsOntoTheAnswer() async {
        let todayTitle = ChatStore2.title(of: .now, .current)  // openDaily looks for today's title
        let tries = ChatCalls()
        let api = ChatAPI(threads: { [ChatThread(id: "t1", title: todayTitle, daily: true, web: false, lastAt: .now)] },
                          create: { _ in throw PlanFetchError.server },
                          messages: { _ in
                              await tries.add("read")
                              let ready = await tries.log.count >= 2
                              return [ChatMessage(id: "a1", mine: false, text: "Válasz", followUps: ready ? ["És holnap?"] : [])]
                          },
                          send: { _, _, _ in throw PlanFetchError.server })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.openDaily()
        let before = await tries.log.count
        await s.pollFollowUps(threadId: "t1", answerId: "a1")
        #expect(s.messages.first(where: { $0.id == "a1" })?.followUps == ["És holnap?"])
        #expect(await tries.log.count - before <= 4)  // four tries since mezo-r36n9.371
    }

    @Test func testPollFollowUps_bringsTheExpertsViewsOntoTheAnswer() async {
        let todayTitle = ChatStore2.title(of: .now, .current)  // openDaily looks for today's title
        let tries = ChatCalls()
        let line = ChatCouncilLine(expert: "Edző", verdict: "Este jobban bírja.")
        let api = ChatAPI(threads: { [ChatThread(id: "t1", title: todayTitle, daily: true, web: false, lastAt: .now)] },
                          create: { _ in throw PlanFetchError.server },
                          messages: { _ in
                              await tries.add("read")
                              let ready = await tries.log.count >= 2
                              return [ChatMessage(id: "a1", mine: false, text: "Válasz", council: ready ? [line] : [])]
                          },
                          send: { _, _, _ in throw PlanFetchError.server })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.openDaily()
        #expect(s.messages.first(where: { $0.id == "a1" })?.council.isEmpty == true)
        await s.pollFollowUps(threadId: "t1", answerId: "a1")
        #expect(s.messages.first(where: { $0.id == "a1" })?.council == [line])
    }

    // mezo-r36n9.371 — what the answer built on
    @Test func testMessage_mapsUsedAndAttribution() throws {
        let json = #"{"id":"a1","role":"assistant","content":"Válasz","attribution":"done","recalled":[{"kind":"journal_entry","label":"Napló","gist":"Futás után jól aludtam.","similarity":0.8,"used":true,"retrievalResultId":"r1"},{"kind":"chat_turn","label":"Beszélgetés","gist":"Fáradt vagyok.","similarity":0.6,"used":false,"retrievalResultId":"r2"},{"kind":"knowledge_fact","label":"train","gist":"Hetente háromszor röplabdázom.","similarity":1}]}"#
        let m = ChatMapping.message(try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8)))
        #expect(m.builtOnMemories.map(\.id) == ["r1"])
        #expect(m.receivedMemories.map(\.id) == ["r2"])
        #expect(m.showsFacts)
        #expect(!m.isLegacy)
    }

    @Test func testMessage_legacyAnswerRendersAsBefore() throws {
        let json = #"{"id":"a1","role":"assistant","content":"Válasz","recalled":[{"kind":"journal_entry","label":"Napló","gist":"Fáradt voltam.","similarity":0.8},{"kind":"knowledge_fact","label":"life","gist":"Budapesten élek.","similarity":0.5}]}"#
        let m = ChatMapping.message(try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8)))
        #expect(m.isLegacy)
        #expect(m.builtOnMemories.isEmpty)
        #expect(m.receivedMemories.count == 1)
        #expect(m.showsFacts)
    }

    @Test func testMessage_failedHidesFactsKeepsReceived() throws {
        let json = #"{"id":"a1","role":"assistant","content":"Válasz","attribution":"failed","recalled":[{"kind":"journal_entry","label":"Napló","gist":"Fáradt voltam.","similarity":0.8}]}"#
        let m = ChatMapping.message(try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8)))
        #expect(!m.showsFacts)
        #expect(m.receivedMemories.count == 1)
        #expect(m.builtOnMemories.isEmpty)
    }

    // mezo-r36n9.388 — the pills come with the answer; a spinner stands for the count while the check runs
    @Test func testMessage_pendingShowsBothPillsAsCounting() throws {
        let json = #"{"id":"a1","role":"assistant","content":"Válasz","attribution":"pending","recalled":[{"kind":"journal_entry","label":"Napló","gist":"Fáradt voltam.","similarity":0.8}]}"#
        let m = ChatMapping.message(try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8)))
        #expect(m.showsMemories)
        #expect(m.showsFacts)
        #expect(m.countsPending)
    }

    @Test func testMessage_pendingWithNoMemoriesShowsOnlyTheFactsPill() throws {
        let json = #"{"id":"a1","role":"assistant","content":"Válasz","attribution":"pending","recalled":[]}"#
        let m = ChatMapping.message(try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8)))
        #expect(!m.showsMemories)
        #expect(m.showsFacts)
    }

    @Test func testMessage_doneWithNoUsedFactHidesTheFactsPill() throws {
        let json = #"{"id":"a1","role":"assistant","content":"Válasz","attribution":"done","recalled":[{"kind":"journal_entry","label":"Napló","gist":"Fáradt voltam.","similarity":0.8,"used":false,"retrievalResultId":"r1"}]}"#
        let m = ChatMapping.message(try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8)))
        #expect(!m.countsPending)
        #expect(m.showsMemories)
        #expect(m.memoryCount == 0)
        #expect(!m.showsFacts)
    }

    @Test func testPollFollowUps_bringsTheAttributionOntoTheAnswerAndStops() async {
        let todayTitle = ChatStore2.title(of: .now, .current)
        let tries = ChatCalls()
        let line = ChatCouncilLine(expert: "Edző", verdict: "Este jobban bírja.")
        let api = ChatAPI(threads: { [ChatThread(id: "t1", title: todayTitle, daily: true, web: false, lastAt: .now)] },
                          create: { _ in throw PlanFetchError.server },
                          messages: { _ in
                              await tries.add("read")
                              let ready = await tries.log.count >= 3
                              let memory = ChatMemory(id: "r1", kind: "journal_entry", label: "Napló", gist: "Futás.",
                                                      occurredOn: nil, match: 80, runId: "run", resultId: "r1",
                                                      used: ready ? true : nil)
                              return [ChatMessage(id: "a1", mine: false, text: "Válasz", memories: [memory],
                                                  facts: ready ? ["Hetente háromszor röplabdázom."] : [],
                                                  council: [line], followUps: ["És holnap?"],
                                                  attribution: ready ? "done" : "pending")]
                          },
                          send: { _, _, _ in throw PlanFetchError.server })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.openDaily()
        let before = await tries.log.count
        await s.pollFollowUps(threadId: "t1", answerId: "a1")
        let a = s.messages.first(where: { $0.id == "a1" })
        #expect(a?.attribution == "done")
        #expect(a?.builtOnMemories.map(\.id) == ["r1"])
        #expect(a?.facts == ["Hetente háromszor röplabdázom."])
        #expect(await tries.log.count - before <= 4)  // stops once settled (open may poll alongside)
    }

    @Test func testPollFollowUps_givesUpOnAForeverPendingCheck() async {
        let todayTitle = ChatStore2.title(of: .now, .current)
        let tries = ChatCalls()
        let line = ChatCouncilLine(expert: "Edző", verdict: "Este jobban bírja.")
        let api = ChatAPI(threads: { [ChatThread(id: "t1", title: todayTitle, daily: true, web: false, lastAt: .now)] },
                          create: { _ in throw PlanFetchError.server },
                          messages: { _ in
                              await tries.add("read")
                              return [ChatMessage(id: "a1", mine: false, text: "Válasz", council: [line],
                                                  followUps: ["És holnap?"], attribution: "pending")]
                          },
                          send: { _, _, _ in throw PlanFetchError.server })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.openDaily()
        let before = await tries.log.count
        await s.pollFollowUps(threadId: "t1", answerId: "a1")
        #expect(await tries.log.count - before >= 4)
        // review fix: a check that never settles reads as failed on the phone, so the offered memories show
        #expect(s.messages.first(where: { $0.id == "a1" })?.attribution == "failed")
    }

    @Test func testOpen_pollsAnAnswerWhoseCheckIsStillPending() async {
        let todayTitle = ChatStore2.title(of: .now, .current)
        let tries = ChatCalls()
        let api = ChatAPI(threads: { [ChatThread(id: "t1", title: todayTitle, daily: true, web: false, lastAt: .now)] },
                          create: { _ in throw PlanFetchError.server },
                          messages: { _ in
                              await tries.add("read")
                              let ready = await tries.log.count >= 2
                              return [ChatMessage(id: "a1", mine: false, text: "Válasz", followUps: ["És holnap?"],
                                                  attribution: ready ? "done" : "pending")]
                          },
                          send: { _, _, _ in throw PlanFetchError.server })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.openDaily()
        for _ in 0..<50 where s.messages.first?.attribution != "done" { await Task.yield() }
        #expect(s.messages.first(where: { $0.id == "a1" })?.attribution == "done")
    }

    @Test func testMessage_splitsTheExpertsViewsFromTheMemories() throws {
        let json = #"{"id":"a1","role":"assistant","content":"Válasz","recalled":[{"kind":"council_claim","label":"Edző","gist":"Este jobban bírja.","similarity":0},{"kind":"journal_entry","label":"Napló","gist":"Fáradt voltam.","similarity":0.8,"occurredOn":"2026-12-01"}]}"#
        let wire = try JSONDecoder().decode(ChatWireMessage.self, from: Data(json.utf8))
        let m = ChatMapping.message(wire)
        #expect(m.council == [ChatCouncilLine(expert: "Edző", verdict: "Este jobban bírja.")])
        #expect(m.memories.count == 1)
    }

    /// mezo-r36n9.485.25: „Mindkettő igaz” is its own answer to the server, and the sentence is learned.
    @Test func testKeepBoth_sendsItsOwnAnswerAndLearns() async {
        let calls = ChatCalls()
        let item = TurnMemory.Item(id: "c1", text: "Hetente ötször úszom", canKeepBoth: true)
        let api = ChatAPI(threads: { [] }, create: { _ in throw PlanFetchError.server }, messages: { _ in [] },
                          send: { _, _, _ in throw PlanFetchError.server },
                          turnMemory: { _, _ in TurnMemory(proposed: [item]) },
                          decideCandidate: { _, d in await calls.add(d.rawValue); return "f9" })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.pollTurnMemory(threadId: "t", userMessageId: "u", answerId: "a")
        await s.decide(item, .keepBoth, answerId: "a")
        #expect(await calls.log == ["keep_both"])
        #expect(s.turnMemory["a"]?.learned.first?.factId == "f9")
    }

    @Test func testUndo_forgetsTheAcceptedFact() async {
        let calls = ChatCalls()
        let api = ChatAPI(threads: { [] }, create: { _ in throw PlanFetchError.server }, messages: { _ in [] },
                          send: { _, _, _ in throw PlanFetchError.server },
                          turnMemory: { _, _ in TurnMemory(proposed: [.init(id: "c1", text: "Este edz")]) },
                          decideCandidate: { _, _ in "f9" },
                          undoLearned: { item in await calls.add("undo:\(item.factId ?? "-")") })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.pollTurnMemory(threadId: "t", userMessageId: "u", answerId: "a")
        await s.decide(.init(id: "c1", text: "Este edz"), .accept, answerId: "a")
        let learned = try! #require(s.turnMemory["a"]?.learned.first)
        await s.undo(learned, answerId: "a")
        #expect(await calls.log == ["undo:f9"])
        #expect(s.turnMemory["a"]?.learned.isEmpty == true)
        #expect(s.turnMemory["a"]?.forgotten.map(\.text) == ["Este edz"])
    }

    /// mezo-r36n9.485.26: a failed undo used to put the note back without a word.
    @Test func testTurnMemory_failedUndo_bringsTheNoteBackAndSaysWhy() async {
        let item = TurnMemory.Item(id: "f1", text: "Este edz", factId: "f1")
        let fails = FailSwitch()
        let api = ChatAPI(threads: { [] }, create: { _ in throw PlanFetchError.server }, messages: { _ in [] },
                          send: { _, _, _ in throw PlanFetchError.server },
                          turnMemory: { _, _ in TurnMemory(learned: [item]) },
                          undoLearned: { _ in if let e = await fails.error { throw e } })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.pollTurnMemory(threadId: "t", userMessageId: "u", answerId: "a")

        await fails.set(.offline)
        await s.undo(item, answerId: "a")
        #expect(s.turnMemory["a"]?.learned == [item])
        #expect(s.turnMemoryProblems["a"] == .offline)

        await fails.set(nil)
        await s.undo(item, answerId: "a")
        #expect(s.turnMemory["a"]?.learned.isEmpty == true)
        #expect(s.turnMemoryProblems["a"] == nil)
    }

    /// mezo-r36n9.485.52: „Megint igaz” is said at once; a refusal puts the note back with words that fit it.
    @Test func testTurnMemory_restore_movesTheNote_orBringsItBackAndSaysWhy() async {
        let item = TurnMemory.Item(id: "g1", text: "Anna: hétfőn úszik", personId: "p1")
        let fails = FailSwitch()
        var api = ChatAPI(threads: { [] }, create: { _ in throw PlanFetchError.server }, messages: { _ in [] },
                          send: { _, _, _ in throw PlanFetchError.server },
                          turnMemory: { _, _ in TurnMemory(letGo: [item]) })
        api.restoreLetGo = { _ in if let e = await fails.error { throw e } }
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.pollTurnMemory(threadId: "t", userMessageId: "u", answerId: "a")

        await fails.set(.conflict(nil))
        await s.restore(item, answerId: "a")
        #expect(s.turnMemory["a"]?.letGo == [item] && s.turnMemory["a"]?.restored.isEmpty == true)
        #expect(s.turnMemoryProblems["a"] == .settled)
        await fails.set(.notFound)
        await s.restore(item, answerId: "a")
        #expect(s.turnMemoryProblems["a"] == .settled && s.turnMemory["a"]?.letGo == [item])

        await fails.set(nil)
        await s.restore(item, answerId: "a")
        #expect(s.turnMemory["a"]?.letGo.isEmpty == true && s.turnMemory["a"]?.restored == [item])
        #expect(s.turnMemoryProblems["a"] == nil)
    }

    private actor FailSwitch {
        private(set) var error: PlanFetchError?
        func set(_ e: PlanFetchError?) { error = e }
    }

    @Test func testPreferences_rollBackOnFailure() async {
        let api = ChatAPI(threads: { [] }, create: { _ in throw PlanFetchError.server }, messages: { _ in [] },
                          send: { _, _, _ in throw PlanFetchError.server },
                          savePreferences: { _ in throw PlanFetchError.server })
        let s = ChatStore2(api: api, stream: nil, outbox: nil, directory: nil, sleep: { _ in })
        await s.save(ChatPreferences(personality: .strict, stepsOpen: true, followUps: false))
        #expect(s.preferences == ChatPreferences())
    }
}

struct SSEParserTests {
    @Test func testParser_splitsEventsAcrossChunkBoundaries() {
        var p = SSEParser()
        #expect(p.feed(Data("event: del".utf8)).isEmpty)
        #expect(p.feed(Data("ta\ndata: {\"text\":\"a\"}\n".utf8)).isEmpty)
        let out = p.feed(Data("\nevent: done\r\ndata: x\r\n\r\n".utf8))
        #expect(out.map(\.event) == ["delta", "done"])
        #expect(out.map(\.data) == [#"{"text":"a"}"#, "x"])
    }

    @Test func testParser_ignoresCommentsAndBlankKeepAlives() {
        var p = SSEParser()
        #expect(p.feed(Data(":ping\n\n\n".utf8)).isEmpty)
        #expect(p.feed(Data("data: a\ndata: b\n\n".utf8)).map(\.data) == ["a\nb"])
    }

    @Test func testStream_endsWithFailed_onErrorEvent() async throws {
        let client = ChatStreamClient(baseURL: URL(string: "https://x.invalid")!, token: { nil },
                                      source: chunks([("delta", #"{"text":"a"}"#), ("error", #"{"code":"LLM_DOWN"}"#)]))
        var seen: [ChatStreamEvent] = []
        for try await e in client.stream(conversationId: "c", text: "q", mode: .adaptive) { seen.append(e) }
        #expect(seen == [.delta("a"), .failed(code: "LLM_DOWN")])
    }

    @Test func testStream_throws_whenBytesEndWithoutDone() async {
        let client = ChatStreamClient(baseURL: URL(string: "https://x.invalid")!, token: { nil },
                                      source: chunks([("delta", #"{"text":"a"}"#)]))
        await #expect(throws: ChatStreamError.cut) {
            for try await _ in client.stream(conversationId: "c", text: "q", mode: .adaptive) {}
        }
    }
}
