import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import BoopCore

/// mezo-r36n9.313 — photos with a chat question: prepared on the phone, uploaded first, their ids ride the question.
@MainActor
struct ChatPhotosTests {
    let today = Date(timeIntervalSince1970: 1_796_810_400)

    /// A real PNG of `w`×`h` pixels.
    static func png(_ w: Int, _ h: Int) -> Data {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(red: 1, green: 0.5, blue: 0, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(dest)
        return out as Data
    }

    /// Records the stream request bodies, then answers.
    final class Bodies: @unchecked Sendable { var list: [Data] = [] }

    func store(calls: ChatCalls, bodies: Bodies, upload: @escaping @Sendable (String, Data) async throws -> String) -> ChatStore2 {
        var api = ChatAPI(threads: { [] },
                          create: { _ in ChatThread(id: "t1", title: "2026. december 9.", daily: true, web: false, lastAt: .now) },
                          messages: { _ in [] },
                          send: { _, _, _ in ChatMessage(id: "s1", mine: false, text: "sync") })
        api.uploadPhoto = { thread, data in
            await calls.add("upload:\(thread)")
            return try await upload(thread, data)
        }
        let done = #"{"id":"a1","role":"assistant","content":"Zabkása, jó választás.","createdAt":"2026-12-09T10:00:00Z","tools":[],"refs":[],"recalled":[],"degraded":false,"turnUserMessageId":"u1"}"#
        let source: ChatStreamClient.Source = { request in
            bodies.list.append(request.httpBody ?? Data())
            return AsyncThrowingStream { c in
                c.yield(Data("event: done\ndata: \(done)\n\n".utf8))
                c.finish()
            }
        }
        let t = today
        return ChatStore2(api: api, stream: ChatStreamClient(baseURL: URL(string: "https://x.invalid")!, token: { nil }, source: source),
                          outbox: nil, directory: nil, clock: { t }, sleep: { _ in })
    }

    @Test func testPrep_downscalesToTheLongEdge_andWritesAJpeg() throws {
        let jpeg = try #require(ChatPhotoPrep.jpeg(Self.png(3000, 1500)))
        #expect(jpeg.starts(with: [0xFF, 0xD8, 0xFF]))
        let source = try #require(CGImageSourceCreateWithData(jpeg as CFData, nil))
        let props = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(props[kCGImagePropertyPixelWidth] as? Int == 2048)
        #expect(props[kCGImagePropertyPixelHeight] as? Int == 1024)
        #expect(props[kCGImagePropertyGPSDictionary] == nil)
        #expect(ChatPhotoPrep.jpeg(Data("nem kép".utf8)) == nil)
    }

    @Test func testAsk_withPhotos_uploadsFirst_sendsTheirIds_andKeepsThemOnTheQuestion() async throws {
        let calls = ChatCalls()
        let bodies = Bodies()
        let counter = ChatCalls()
        let s = store(calls: calls, bodies: bodies, upload: { _, _ in
            await counter.add("x")
            return "p\(await counter.log.count)"
        })
        let photo = try #require(ChatPhotoPrep.jpeg(Self.png(40, 30)))

        #expect(await s.ask("", photos: [photo, photo], online: true))

        #expect(await calls.log == ["upload:t1", "upload:t1"])
        let body = try #require(bodies.list.first)
        let sent = try JSONSerialization.jsonObject(with: body) as? [String: Any]
        #expect(sent?["photoIds"] as? [String] == ["p1", "p2"])
        #expect(sent?["content"] as? String == ChatStore2.photoOnlyQuestion)
        #expect(s.messages.first?.id == "u1")
        #expect(s.messages.first?.photos == ["p1", "p2"])
        // the bubble never downloads what it sent
        #expect(s.photos.cached("p1") == photo)
    }

    @Test func testAsk_withPhotosOffline_isNotTaken() async throws {
        let calls = ChatCalls()
        let s = store(calls: calls, bodies: Bodies(), upload: { _, _ in "p" })
        let photo = try #require(ChatPhotoPrep.jpeg(Self.png(40, 30)))
        #expect(await s.ask("Ez mi?", photos: [photo], online: false) == false)
        #expect(s.messages.isEmpty)
        #expect(await calls.log.isEmpty)
    }

    @Test func testAsk_whenUploadFails_marksFailed_andRetryUploadsAgain() async throws {
        let calls = ChatCalls()
        let bodies = Bodies()
        final class Flag: @unchecked Sendable { var fail = true }
        let flag = Flag()
        let s = store(calls: calls, bodies: bodies, upload: { _, _ in
            if flag.fail { throw PlanFetchError.server }
            return "p9"
        })
        let photo = try #require(ChatPhotoPrep.jpeg(Self.png(40, 30)))

        #expect(await s.ask("Milyen ez a kaja?", photos: [photo], online: true))
        let q = try #require(s.messages.first)
        #expect(q.state == .failed)
        #expect(bodies.list.isEmpty)

        flag.fail = false
        await s.retry(q.id, online: true)
        let sent = try JSONSerialization.jsonObject(with: try #require(bodies.list.first)) as? [String: Any]
        #expect(sent?["photoIds"] as? [String] == ["p9"])
        #expect(s.messages.first?.photos == ["p9"])
    }
}

extension ChatPhotosTests {
    /// After a relaunch the prepared bytes are gone from memory: *Újra* reads them back from the photo cache.
    @Test func testRetry_afterRelaunch_restoresPhotosFromTheCache_orStaysFailed() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("chat-photos-\(UUID().uuidString)")
        let photo = try #require(ChatPhotoPrep.jpeg(Self.png(40, 30)))
        let bodies = Bodies()
        let done = #"{"id":"a1","role":"assistant","content":"Ok","createdAt":"2026-12-09T10:00:00Z","tools":[],"refs":[],"recalled":[],"degraded":false,"turnUserMessageId":"u1"}"#
        func make(upload: @escaping @Sendable (String, Data) async throws -> String) -> ChatStore2 {
            var api = ChatAPI(threads: { [] },
                              create: { _ in ChatThread(id: "t1", title: "x", daily: true, web: false, lastAt: .now) },
                              messages: { _ in [] }, send: { _, _, _ in ChatMessage(id: "s", mine: false, text: "") })
            api.uploadPhoto = upload
            let source: ChatStreamClient.Source = { r in
                bodies.list.append(r.httpBody ?? Data())
                return AsyncThrowingStream { c in c.yield(Data("event: done\ndata: \(done)\n\n".utf8)); c.finish() }
            }
            let t = today
            return ChatStore2(api: api, stream: ChatStreamClient(baseURL: URL(string: "https://x.invalid")!, token: { nil }, source: source),
                              outbox: nil, directory: dir, clock: { t }, sleep: { _ in })
        }
        let first = make(upload: { _, _ in throw PlanFetchError.server })
        #expect(await first.ask("Ez mi?", photos: [photo], online: true))
        let failed = try #require(first.messages.first)
        #expect(failed.state == .failed)

        let relaunched = make(upload: { _, _ in "p5" })
        await relaunched.retry(failed.id, online: true)
        let sent = try JSONSerialization.jsonObject(with: try #require(bodies.list.first)) as? [String: Any]
        #expect(sent?["photoIds"] as? [String] == ["p5"])
        try? FileManager.default.removeItem(at: dir)
    }
}
