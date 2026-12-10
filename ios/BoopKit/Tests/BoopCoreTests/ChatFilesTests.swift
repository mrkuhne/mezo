import Foundation
import Testing
@testable import BoopCore

/// mezo-r36n9.314 — a file with a chat question: picked on the phone, uploaded first, its id rides the question.
@MainActor
struct ChatFilesTests {
    let today = Date(timeIntervalSince1970: 1_796_810_400)
    final class Bodies: @unchecked Sendable { var list: [Data] = [] }

    func store(calls: ChatCalls, bodies: Bodies, stream useStream: Bool = true,
               upload: @escaping @Sendable (String, ChatPickedFile) async throws -> ChatFileRef) -> ChatStore2 {
        var api = ChatAPI(threads: { [] },
                          create: { _ in ChatThread(id: "t1", title: "2026. december 10.", daily: true, web: false, lastAt: .now) },
                          messages: { _ in [] },
                          send: { _, _, _ in await calls.add("plain-send"); return ChatMessage(id: "s1", mine: false, text: "sync") })
        api.uploadFile = { thread, file in
            await calls.add("upload:\(thread):\(file.name)")
            return try await upload(thread, file)
        }
        api.sendWith = { _, _, _, photoIds, fileId in
            await calls.add("send-with:\(photoIds.count):\(fileId ?? "-")")
            return ChatMessage(id: "s2", mine: false, text: "ok", turnUserMessageId: "u1")
        }
        let done = #"{"id":"a1","role":"assistant","content":"Átnéztem.","createdAt":"2026-12-10T10:00:00Z","tools":[],"refs":[],"recalled":[],"degraded":false,"turnUserMessageId":"u1"}"#
        let source: ChatStreamClient.Source = { request in
            bodies.list.append(request.httpBody ?? Data())
            return AsyncThrowingStream { c in
                c.yield(Data("event: done\ndata: \(done)\n\n".utf8))
                c.finish()
            }
        }
        let t = today
        return ChatStore2(api: api,
                          stream: useStream ? ChatStreamClient(baseURL: URL(string: "https://x.invalid")!, token: { nil }, source: source) : nil,
                          outbox: nil, directory: nil, clock: { t }, sleep: { _ in })
    }

    @Test func testPicked_checksKindAndSize_andWritesTheLine() throws {
        let f = try ChatPickedFile(name: "lelet.pdf", data: Data(repeating: 1, count: 1_300_000))
        #expect(f.kind == .pdf)
        #expect(f.line == "PDF · 1,2 MB")
        #expect(throws: ChatFileError.unsupported) { try ChatPickedFile(name: "kep.heic", data: Data([1])) }
        #expect(throws: ChatFileError.tooLarge) {
            try ChatPickedFile(name: "nagy.pdf", data: Data(count: ChatPickedFile.maxBytes + 1))
        }
        #expect(throws: ChatFileError.unreadable) { try ChatPickedFile(name: "ures.txt", data: Data()) }
        #expect(throws: ChatFileError.officeTooLarge) {
            try ChatPickedFile(name: "tabla.xlsx", data: Data(count: ChatPickedFile.maxOfficeBytes + 1))
        }
        #expect(ChatFileRef(id: "f", name: "terv.xlsx", pages: nil).line == "Excel")
        #expect(ChatFileRef(id: "f", name: "lelet.pdf", pages: 4).line == "PDF · 4 oldal")
    }

    @Test func testAsk_withFile_uploadsFirst_sendsItsId_andKeepsItOnTheQuestion() async throws {
        let calls = ChatCalls()
        let bodies = Bodies()
        let s = store(calls: calls, bodies: bodies, upload: { _, f in ChatFileRef(id: "f1", name: f.name, pages: 3) })
        let file = try ChatPickedFile(name: "lelet.pdf", data: Data("%PDF-1.4".utf8))

        #expect(await s.ask("", file: file, online: true))

        #expect(await calls.log == ["upload:t1:lelet.pdf"])
        let sent = try JSONSerialization.jsonObject(with: try #require(bodies.list.first)) as? [String: Any]
        #expect(sent?["fileId"] as? String == "f1")
        #expect(sent?["content"] as? String == ChatStore2.fileOnlyQuestion)
        #expect(s.messages.first?.id == "u1")
        #expect(s.messages.first?.file == ChatFileRef(id: "f1", name: "lelet.pdf", pages: 3))
        #expect(s.files.cached("f1") == file.data)
    }

    @Test func testAsk_withFileOffline_isNotTaken() async throws {
        let calls = ChatCalls()
        let s = store(calls: calls, bodies: Bodies(), upload: { _, f in ChatFileRef(id: "f", name: f.name, pages: nil) })
        let file = try ChatPickedFile(name: "terv.docx", data: Data([1, 2]))
        #expect(await s.ask("Nézd meg", file: file, online: false) == false)
        #expect(s.messages.isEmpty)
        #expect(await calls.log.isEmpty)
    }

    @Test func testAsk_whenUploadFails_marksFailed_andRetryUploadsOnce() async throws {
        let calls = ChatCalls()
        let bodies = Bodies()
        final class Flag: @unchecked Sendable { var fail = true }
        let flag = Flag()
        let s = store(calls: calls, bodies: bodies, upload: { _, f in
            if flag.fail { throw PlanFetchError.server }
            return ChatFileRef(id: "f9", name: f.name, pages: nil)
        })
        let file = try ChatPickedFile(name: "etrend.txt", data: Data("reggeli".utf8))
        #expect(await s.ask("Jó ez?", file: file, online: true))
        let q = try #require(s.messages.first)
        #expect(q.state == .failed)
        #expect(bodies.list.isEmpty)

        flag.fail = false
        await s.retry(q.id, online: true)
        let sent = try JSONSerialization.jsonObject(with: try #require(bodies.list.first)) as? [String: Any]
        #expect(sent?["fileId"] as? String == "f9")
        #expect(s.messages.first?.file?.id == "f9")
    }

    /// mezo-r36n9.329: without the stream the photos and the file still ride the question.
    @Test func testAsk_withoutStream_sendsTheFileIdToo() async throws {
        let calls = ChatCalls()
        let s = store(calls: calls, bodies: Bodies(), stream: false, upload: { _, f in ChatFileRef(id: "f2", name: f.name, pages: nil) })
        let file = try ChatPickedFile(name: "jegyzet.md", data: Data("# Jegyzet".utf8))
        #expect(await s.ask("Mi ez?", file: file, online: true))
        #expect(await calls.log == ["upload:t1:jegyzet.md", "send-with:0:f2"])
    }

    @Test func testWire_readsTheFileOfAQuestion() throws {
        let json = #"[{"id":"u1","role":"user","content":"Nézd","createdAt":"2026-12-10T10:00:00Z","file":{"id":"f1","name":"lelet.pdf","pages":2}}]"#
        let wire = try ChatJSON.decoder.decode([ChatWireMessage].self, from: Data(json.utf8))
        #expect(ChatMapping.message(wire[0]).file == ChatFileRef(id: "f1", name: "lelet.pdf", pages: 2))
    }
}
