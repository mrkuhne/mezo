import Foundation
import Testing
@testable import BoopCore

private struct HoldSender: OutboxSender {
    func send(_ item: OutboxItem) async -> OutboxSendResult { .offline }
}

private actor Deleted {
    var list: [String] = []
    func add(_ s: String) { list.append(s) }
}

private actor UploadCounter {
    var n = 0
    func next() -> Int { n += 1; return n }
}

/// mezo-r36n9.347 (drop, re-upload, cache cap) and mezo-r36n9.316 a (offline questions of one new thread).
@MainActor
struct ChatUploadsAndDraftTests {
    let today = Date(timeIntervalSince1970: 1_796_810_400)

    func makeStore(api: ChatAPI, stream: ChatStreamClient? = nil, outbox: Outbox? = nil) -> ChatStore2 {
        let t = today
        return ChatStore2(api: api, stream: stream, outbox: outbox, directory: nil, clock: { t }, calendar: budapest, sleep: { _ in })
    }

    func baseAPI() -> ChatAPI {
        ChatAPI(threads: { [] },
                create: { title in ChatThread(id: "t1", title: title ?? "2026. december 9.", daily: title == nil, web: false, lastAt: .now) },
                messages: { _ in [] },
                send: { _, _, _ in ChatMessage(id: "s1", mine: false, text: "sync") })
    }

    @Test func testDrop_failedFileQuestion_removesItAndDeletesTheServerUpload() async throws {
        let deleted = Deleted()
        var api = baseAPI()
        api.uploadFile = { _, f in ChatFileRef(id: "f1", name: f.name, pages: 1) }
        api.sendWith = { _, _, _, _, _ in throw PlanFetchError.server }
        api.deleteUpload = { id, isFile in await deleted.add("\(isFile ? "file" : "photo"):\(id)") }
        let s = makeStore(api: api)
        await s.openDaily()
        let file = try ChatPickedFile(name: "lelet.pdf", data: Data([1, 2, 3]))
        await s.ask("Nézd meg", file: file, online: true)
        #expect(s.messages.count == 1 && s.messages[0].state == .failed)
        #expect(s.messages[0].file?.id == "f1")
        let id = s.messages[0].id

        await s.drop(id)

        #expect(s.messages.isEmpty)
        #expect(await deleted.list == ["file:f1"])
        #expect(s.files.cached("f1") == nil)
    }

    @Test func testDrop_failedPhotoQuestion_deletesUploadedPhotos_ignoringErrors() async {
        let deleted = Deleted()
        var api = baseAPI()
        api.uploadPhoto = { _, _ in "p1" }
        api.sendWith = { _, _, _, _, _ in throw PlanFetchError.server }
        api.deleteUpload = { id, _ in await deleted.add(id); throw PlanFetchError.server }
        let s = makeStore(api: api)
        await s.openDaily()
        await s.ask("Mit látsz?", photos: [Data([9])], online: true)
        let id = s.messages[0].id
        #expect(s.messages[0].state == .failed)

        await s.drop(id)

        #expect(s.messages.isEmpty)
        #expect(await deleted.list == ["p1"])
    }

    @Test func testDrop_ignoresAQuestionThatDidNotFail() async {
        let s = makeStore(api: baseAPI())
        await s.openDaily()
        await s.ask("Szia", online: true)   // no stream: the sync answer
        let before = s.messages
        await s.drop(before[0].id)
        #expect(s.messages == before)
    }

    @Test func testDrop_removesAFailedOutboxQuestion() async throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let outbox = Outbox(directory: dir, sender: HoldSender(), clock: { Date() }, calendar: budapest) { _, _ in }
        let s = makeStore(api: baseAPI(), outbox: outbox)
        await s.openDaily()
        await s.ask("Mennyit aludtam?", online: false)
        let id = s.messages[0].id
        s.markFailedForTest(id)

        await s.drop(id)

        #expect(s.messages.isEmpty)
        #expect(await outbox.queue.isEmpty)
    }

    @Test func testRetry_after400_uploadsTheFileAgainIntoTheCurrentThread_once() async throws {
        let uploads = UploadCounter()
        let sent = Deleted()
        var api = baseAPI()
        api.uploadFile = { _, f in ChatFileRef(id: "f\(await uploads.next())", name: f.name, pages: nil) }
        api.sendWith = { _, _, _, _, fileId in
            await sent.add(fileId ?? "-")
            if fileId == "f1" { throw PlanFetchError.rejected(nil) }   // the first upload belongs to another conversation
            return ChatMessage(id: "s2", mine: false, text: "ok", turnUserMessageId: "u1")
        }
        let s = makeStore(api: api)
        await s.openDaily()
        let file = try ChatPickedFile(name: "lelet.pdf", data: Data([1, 2, 3]))
        await s.ask("Nézd meg", file: file, online: true)

        #expect(await uploads.n == 2)
        #expect(await sent.list == ["f1", "f2"])
        #expect(s.messages.last?.state == .shown)
        #expect(s.messages.first?.file?.id == "f2")
    }

    @Test func testRetry_after400_givesUpAfterOneReupload() async throws {
        let uploads = UploadCounter()
        var api = baseAPI()
        api.uploadFile = { _, f in ChatFileRef(id: "f\(await uploads.next())", name: f.name, pages: nil) }
        api.sendWith = { _, _, _, _, _ in throw PlanFetchError.rejected(nil) }
        let s = makeStore(api: api)
        await s.openDaily()
        await s.ask("Nézd meg", file: try ChatPickedFile(name: "a.pdf", data: Data([1])), online: true)
        #expect(await uploads.n == 2)
        #expect(s.messages[0].state == .failed)
    }

    @Test func testFilesCache_trimmedToTheCap_oldestFirst() throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let folder = dir.appendingPathComponent("chat-files", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (i, name) in ["old", "mid", "new"].enumerated() {
            let url = folder.appendingPathComponent(name)
            try Data(count: 100).write(to: url)
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: Double(1000 + i))], ofItemAtPath: url.path)
        }
        let cache = ChatPhotoCache(directory: dir, folder: "chat-files", maxBytes: 250, fetch: { _ in Data() })
        #expect(cache.cached("old") == nil)
        #expect(cache.cached("mid") != nil && cache.cached("new") != nil)
    }

    @Test func testPickedFile_coordinatedRead_readsTheBytes() throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("jegyzet.txt")
        try Data("szia".utf8).write(to: url)
        let file = try ChatPickedFile.make(url: url)
        #expect(file.data == Data("szia".utf8) && file.name == "jegyzet.txt")
    }

    @Test func testDelivered_firstDraftQuestion_pullsTheOthersIntoTheSameThread() async throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let outbox = Outbox(directory: dir, sender: HoldSender(), clock: { Date() }, calendar: budapest) { _, _ in }
        let s = makeStore(api: baseAPI(), outbox: outbox)
        await s.openDaily()
        s.newThread()
        await s.ask("Első kérdés", online: false)
        await s.ask("Második kérdés", online: false)
        let items = await outbox.pending
        #expect(items.count == 2)
        #expect(items.allSatisfy { RitmusPayload.decode(ChatQuestionPayload.self, from: $0.payload)?.title != nil })

        let conv = UUID()
        let body = RitmusPayload.encode(ChatReply(conversationId: conv, content: "ok"))
        await s.delivered(items[0], body: body)

        let second = try #require(await outbox.queued(items[1].id))
        let p = try #require(RitmusPayload.decode(ChatQuestionPayload.self, from: second.payload))
        #expect(p.conversationId == conv && p.title == nil && p.text == "Második kérdés")
        #expect(s.thread?.id.lowercased() == conv.uuidString.lowercased())
    }

    @Test func testDelivered_dailyQuestions_areLeftAlone() async throws {
        let dir = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let outbox = Outbox(directory: dir, sender: HoldSender(), clock: { Date() }, calendar: budapest) { _, _ in }
        let s = makeStore(api: baseAPI(), outbox: outbox)
        await s.openDaily()
        await s.ask("Egy", online: false)
        await s.ask("Kettő", online: false)
        let items = await outbox.pending
        let before = items[1].payload
        await s.delivered(items[0], body: RitmusPayload.encode(ChatReply(conversationId: UUID(), content: "ok")))
        #expect(await outbox.queued(items[1].id)?.payload == before)
    }
}
