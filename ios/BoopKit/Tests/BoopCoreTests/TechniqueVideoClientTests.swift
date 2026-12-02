import Foundation
import Testing
@testable import BoopCore

/// The technique video save over the raw caller (spec 2026-11-30 §5.8). Ids and links are invented.
struct TechniqueVideoClientTests {
    static let id = UUID(uuidString: "6F1C2B3A-1111-4A2B-9C3D-222233334444")!
    static let link = "https://www.youtube.com/watch?v=AbCdEfGhIj1"

    static func client(_ stub: StubTransport) -> TechniqueVideoClient {
        TechniqueVideoClient(raw: RawJSONClient(transport: stub, baseURL: URL(string: "https://example.test")!, token: { "tok" }))
    }
    static func rowJSON(_ url: String?, editable: Bool = true) -> String {
        let v = url.map { "\"\($0)\"" } ?? "null"
        return #"{"id":"6f1c2b3a-1111-4a2b-9c3d-222233334444","slug":"fekvenyomas","name":"Fekvenyomás","videoUrl":\#(v),"mediaEditable":\#(editable)}"#
    }

    @Test func savesALinkByCatalogId() async throws {
        let stub = StubTransport()
        stub.on("setExerciseVideo", .json(200, Self.rowJSON(Self.link)))
        let item = try await Self.client(stub).setVideo(catalogId: Self.id, url: Self.link)
        #expect(item == TechniqueVideoItem(id: Self.id, videoURL: Self.link, mediaEditable: true))
        #expect(stub.sent.first?.path == "/api/train/exercises/6f1c2b3a-1111-4a2b-9c3d-222233334444/video")
        #expect(stub.sent.first?.op == "setExerciseVideo")
        #expect(stub.sent.first?.body == #"{"videoUrl":"https://www.youtube.com/watch?v=AbCdEfGhIj1"}"#)
    }

    @Test func removalSendsExplicitNull() async throws {
        let stub = StubTransport()
        stub.on("setExerciseVideo", .json(200, Self.rowJSON(nil)))
        let item = try await Self.client(stub).setVideo(catalogId: Self.id, url: nil)
        #expect(stub.sent.first?.body == #"{"videoUrl":null}"#)
        #expect(item.videoURL == nil)
    }

    @Test(arguments: [(400, TechniqueVideoError.badLink), (401, .unauthorized), (403, .forbidden), (404, .notFound),
                      (500, .server), (409, .server)])
    func statusesMap(_ code: Int, _ expected: TechniqueVideoError) async {
        let stub = StubTransport()
        stub.on("setExerciseVideo", .status(code))
        await #expect(throws: expected) { try await Self.client(stub).setVideo(catalogId: Self.id, url: Self.link) }
    }

    @Test func networkFailureIsOffline() async {
        let stub = StubTransport()
        stub.on("setExerciseVideo", .fail(URLError(.notConnectedToInternet)))
        await #expect(throws: TechniqueVideoError.offline) { try await Self.client(stub).setVideo(catalogId: Self.id, url: Self.link) }
    }

    @Test func unreadableAnswerIsServer() async {
        let stub = StubTransport()
        stub.on("setExerciseVideo", .json(200, "{}"))
        await #expect(throws: TechniqueVideoError.server) { try await Self.client(stub).setVideo(catalogId: Self.id, url: Self.link) }
    }
}
