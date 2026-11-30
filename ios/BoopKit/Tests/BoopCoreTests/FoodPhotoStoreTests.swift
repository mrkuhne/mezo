import BoopAPI
import CoreGraphics
import Foundation
import HTTPTypes
import ImageIO
import OpenAPIRuntime
import Testing
import UniformTypeIdentifiers
@testable import BoopCore

/// Answers each request in order with real bytes and an ETag, keeps what was asked, and can do something (a sign-out, an
/// upload) while the request is under way.
private actor PhotoTransport: ClientTransport {
    struct Answer: Sendable {
        var status = 200
        var data: Data?
        var etag: String?
        var offline = false
        var during: (@Sendable () async -> Void)?
    }
    private var answers: [Answer]
    private(set) var requests: [HTTPRequest] = []
    init(_ answers: [Answer]) { self.answers = answers }
    func send(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String) async throws -> (HTTPResponse, HTTPBody?) {
        requests.append(request)
        let answer = answers.removeFirst()
        if let during = answer.during { await during() }
        if answer.offline { throw URLError(.notConnectedToInternet) }
        var response = HTTPResponse(status: .init(code: answer.status))
        if let etag = answer.etag { response.headerFields[.eTag] = etag }
        if answer.data != nil { response.headerFields[.contentType] = "image/jpeg" }
        return (response, answer.data.map { HTTPBody($0) })
    }
}

/// A real picture: the left half red, the right half blue, with an EXIF orientation.
private func picture(_ width: Int, _ height: Int, orientation: Int = 1, type: UTType = .jpeg) -> Data {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(red: 1, green: 0, blue: 0, alpha: 1); ctx.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
    ctx.setFillColor(red: 0, green: 0, blue: 1, alpha: 1); ctx.fill(CGRect(x: width / 2, y: 0, width: width - width / 2, height: height))
    let out = NSMutableData()
    let dest = CGImageDestinationCreateWithData(out, type.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, [kCGImagePropertyOrientation: orientation] as CFDictionary)
    CGImageDestinationFinalize(dest)
    return out as Data
}

struct FoodPhotoStoreTests {
    private let id = UUID(uuidString: "00000000-0000-4000-8000-0000000000a1")!
    private let old = picture(40, 20), new = picture(60, 30)

    private func folder() -> URL { .temporaryDirectory.appendingPathComponent("photos-\(UUID().uuidString)", isDirectory: true) }

    private func setUp(_ answers: [PhotoTransport.Answer], store: FoodPhotoStore = FoodPhotoStore(),
                       directory: URL? = nil) async -> (food: FoodClient, transport: PhotoTransport, store: FoodPhotoStore, directory: URL) {
        let directory = directory ?? folder()
        await store.use(directory: directory)
        let transport = PhotoTransport(answers)
        let client = makeClient(baseURL: URL(string: "https://pelda.hu")!, tokens: MemoryTokenStore("t"), transport: transport, photos: store)
        return (FoodClient(client: client, photos: store), transport, store, directory)
    }

    // MARK: - Reading

    @Test func secondReadSendsTheEtagAnd304ServesTheStoredBytes() async throws {
        let s = await setUp([.init(data: old, etag: "\"a\""), .init(status: 304)])
        #expect(try await s.food.photo(mealId: id) == old)
        #expect(await s.food.storedPhoto(.meal(id)) == old)
        #expect(try await s.food.photo(mealId: id) == old)
        let sent = await s.transport.requests.map { $0.headerFields[.ifNoneMatch] }
        #expect(sent == [String?.none, "\"a\""])
        #expect(await s.transport.requests.allSatisfy { $0.headerFields[.authorization] == "Bearer t" })
    }

    @Test func aStoredPngIsServedAsAPng() async throws {
        let png = picture(8, 8, type: .png)
        let s = await setUp([.init(status: 304)])
        await s.store.save(.init(data: png, etag: "\"p\""), for: .recipe(id), in: s.directory)
        #expect(try await s.food.recipeImage(id) == png)
    }

    @Test func theStoredBytesOfA304SurviveTheirFileGoingAway() async throws {
        let directory = folder(), store = FoodPhotoStore()
        let s = await setUp([.init(status: 304, during: { try? FileManager.default.removeItem(at: directory) })], store: store, directory: directory)
        await store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: directory)
        #expect(try await s.food.photo(mealId: id) == old)
    }

    @Test func aPhotoWithoutAnEtagIsAskedForInFull() async throws {
        let s = await setUp([.init(data: new, etag: nil)])
        await s.store.save(.init(data: old, etag: nil), for: .meal(id), in: s.directory)
        #expect(try await s.food.photo(mealId: id) == new)
        let sent = await s.transport.requests.map { $0.headerFields[.ifNoneMatch] }
        #expect(sent == [String?.none])
    }

    @Test func aReplacedPhotoServesTheNewBytes() async throws {
        let s = await setUp([.init(data: old, etag: "\"a\""), .init(data: new, etag: "\"b\""), .init(status: 304)])
        #expect(try await s.food.recipeImage(id) == old)
        #expect(try await s.food.recipeImage(id) == new)
        #expect(await s.store.photo(.recipe(id), in: s.directory) == StoredFoodPhoto(data: new, etag: "\"b\""))
        #expect(try await s.food.recipeImage(id) == new)
        let sent = await s.transport.requests.map { $0.headerFields[.ifNoneMatch] }
        #expect(sent == [nil, "\"a\"", "\"b\""])
    }

    @Test func a404RemovesTheStoredPhoto() async throws {
        let s = await setUp([.init(status: 404)])
        await s.store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: s.directory)
        #expect(try await s.food.photo(mealId: id) == nil)
        #expect(await s.food.storedPhoto(.meal(id)) == nil)
    }

    @Test func offlineKeepsTheStoredPhoto() async throws {
        let s = await setUp([.init(offline: true), .init(status: 500), .init(status: 401)])
        await s.store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: s.directory)
        for expected in [FoodFetchError.offline, .server, .unauthorized] {
            await #expect(throws: expected) { try await s.food.photo(mealId: id) }
        }
        #expect(await s.food.storedPhoto(.meal(id)) == old)
    }

    // MARK: - Writing

    @Test func aSuccessfulUploadOrDeleteRemovesTheKey() async throws {
        let s = await setUp([.init(status: 200), .init(status: 204), .init(status: 204), .init(status: 404)])
        func fill() async {
            await s.store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: s.directory)
            await s.store.save(.init(data: old, etag: "\"a\""), for: .recipe(id), in: s.directory)
        }
        await fill()
        try? await s.food.attachPhoto(new, mealId: id)
        #expect(await s.food.storedPhoto(.meal(id)) == nil)
        #expect(await s.food.storedPhoto(.recipe(id)) == old)
        await fill()
        try await s.food.deletePhoto(mealId: id)
        #expect(await s.food.storedPhoto(.meal(id)) == nil)
        try await s.food.deleteRecipeImage(id)
        #expect(await s.food.storedPhoto(.recipe(id)) == nil)
        // Already gone on the server counts as deleted on the phone too.
        await fill()
        try await s.food.deleteRecipeImage(id)
        #expect(await s.food.storedPhoto(.recipe(id)) == nil)
    }

    @Test func aFailedUploadOrDeleteKeepsTheStoredPhoto() async {
        let s = await setUp([.init(status: 500), .init(offline: true)])
        await s.store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: s.directory)
        try? await s.food.attachPhoto(new, mealId: id)
        try? await s.food.deletePhoto(mealId: id)
        #expect(await s.food.storedPhoto(.meal(id)) == old)
    }

    @Test func anAnswerUnderWayDoesNotBringBackAReplacedPhoto() async throws {
        let store = FoodPhotoStore(), directory = folder(), id = id
        let s = await setUp([.init(data: old, etag: "\"a\"", during: { await store.remove(.meal(id), in: directory) })],
                            store: store, directory: directory)
        _ = try await s.food.photo(mealId: id)
        #expect(await store.photo(.meal(id), in: directory) == nil)
    }

    @Test func aLate404DoesNotRemoveANewerPhoto() async throws {
        let store = FoodPhotoStore(), directory = folder(), id = id, new = new
        let s = await setUp([.init(status: 404, during: {
            await store.remove(.meal(id), in: directory)
            await store.save(.init(data: new, etag: "\"b\""), for: .meal(id), in: directory)
        })], store: store, directory: directory)
        _ = try await s.food.photo(mealId: id)
        #expect(await store.photo(.meal(id), in: directory)?.data == new)
    }

    @Test func deletingEveryMealPhotoKeepsTheRecipePhotos() async throws {
        let store = FoodPhotoStore(), directory = folder(), other = UUID()
        let s = await setUp([.init(status: 500), .init(status: 204)], store: store, directory: directory)
        for key in [FoodPhotoKey.meal(id), .meal(other), .recipe(id)] { await store.save(.init(data: old, etag: "\"a\""), for: key, in: directory) }
        try? await s.food.deleteAllPhotos()
        #expect(await store.photo(.meal(id), in: directory) != nil)   // refused: nothing goes
        try await s.food.deleteAllPhotos()
        #expect(await store.photo(.meal(id), in: directory) == nil)
        #expect(await store.photo(.meal(other), in: directory) == nil)
        #expect(await store.photo(.recipe(id), in: directory)?.data == old)
    }

    @Test func anAnswerUnderWayDoesNotBringBackAPhotoAfterDeletingAll() async throws {
        let store = FoodPhotoStore(), directory = folder()
        let wiper = await setUp([.init(status: 204)], store: store, directory: directory).food
        let s = await setUp([.init(data: old, etag: "\"a\"", during: { try? await wiper.deleteAllPhotos() })], store: store, directory: directory)
        _ = try await s.food.photo(mealId: id)
        #expect(await store.photo(.meal(id), in: directory) == nil)
    }

    // MARK: - Accounts

    @Test func aLateAnswerIsNotSavedAfterTheAccountChanges() async throws {
        for next in [folder(), nil] {
            let store = FoodPhotoStore(), first = folder()
            let s = await setUp([.init(data: old, etag: "\"a\"", during: { await store.use(directory: next) })], store: store, directory: first)
            _ = try await s.food.photo(mealId: id)
            if let next { #expect(await store.photo(.meal(id), in: next) == nil) }
            #expect(await store.photo(.meal(id), in: first) == nil)
            #expect(await s.food.storedPhoto(.meal(id)) == nil)
        }
    }

    @Test func anotherAccountNeverSeesThePhotoAndItsOwnerFindsItAgain() async {
        let s = await setUp([])
        await s.store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: s.directory)
        await s.store.use(directory: folder())
        #expect(await s.food.storedPhoto(.meal(id)) == nil)
        await s.store.use(directory: nil)
        #expect(await s.food.storedPhoto(.meal(id)) == nil)
        await s.store.use(directory: s.directory)
        #expect(await s.food.storedPhoto(.meal(id)) == old)
    }

    /// A delete that began before the account changed still clears the file of the account it was for.
    @Test func aLateDeleteClearsTheFolderItBeganWith() async throws {
        let store = FoodPhotoStore(), first = folder()
        let s = await setUp([.init(status: 204, during: { await store.use(directory: nil) })], store: store, directory: first)
        await store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: first)
        try await s.food.deletePhoto(mealId: id)
        #expect(await store.photo(.meal(id), in: first) == nil)
    }

    @Test func theLastAccountAskedForWins() async {
        let session = await Session(tokens: MemoryTokenStore(nil), transport: PhotoTransport([]))
        let folders = (0..<20).map { _ in folder() }
        for f in folders { await session.storePhotos(in: f) }
        let last = await session.storePhotos(in: nil)
        await last.value
        #expect(await session.photos.current == nil)
        await session.storePhotos(in: folders[0])
        await session.storePhotos(in: folders[1]).value
        #expect(await session.photos.current == folders[1])
    }

    /// The sign-out itself closes the folder; it does not wait for a screen to notice.
    @Test func signingOutClosesTheFolder() async {
        let session = await Session(tokens: MemoryTokenStore("t"), transport: PhotoTransport([]))
        await session.storePhotos(in: folder()).value
        #expect(await session.photos.current != nil)
        await session.signOut()
        for _ in 0..<200 where await session.photos.current != nil { try? await Task.sleep(for: .milliseconds(10)) }
        #expect(await session.photos.current == nil)
    }

    // MARK: - Other requests

    @Test func otherRequestsAreUntouched() async throws {
        let store = FoodPhotoStore(), directory = folder()
        await store.use(directory: directory)
        await store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: directory)
        let middleware = FoodPhotoMiddleware(store: store)
        let wire = id.wire
        let paths = ["/api/meal/\(wire)", "/api/meal/photos", "/api/meal/\(wire)/photo/extra", "/api/meal/nem-azonosito/photo",
                     "/api/recipe/\(wire)", "/api/recipe/\(wire)/photo", "/api/meal/\(wire)/image", "/api/fuel/day/2026-11-30"]
        for path in paths {
            for method in [HTTPRequest.Method.get, .delete] {
                let request = HTTPRequest(method: method, scheme: nil, authority: nil, path: path)
                let (response, _) = try await middleware.intercept(request, body: nil, baseURL: URL(string: "https://pelda.hu")!, operationID: "x") { sent, _, _ in
                    #expect(sent == request)
                    return (HTTPResponse(status: .init(code: method == .get ? 304 : 204)), nil)
                }
                #expect(response.status.code == (method == .get ? 304 : 204))
            }
        }
        #expect(await store.photo(.meal(id), in: directory)?.data == old)
    }

    @Test func signedOutNothingIsAddedOrStored() async throws {
        let s = await setUp([.init(data: old, etag: "\"a\"")])
        await s.store.use(directory: nil)
        #expect(try await s.food.photo(mealId: id) == old)
        #expect(await s.store.photo(.meal(id), in: s.directory) == nil)
    }

    // MARK: - Files

    @Test func theOldestFilesGoFirstOverTheLimit() async throws {
        let directory = folder(), keys = (0..<3).map { _ in FoodPhotoKey.recipe(UUID()) }
        let big = old + Data(count: 10_000)                           // trailing bytes are allowed in a JPEG
        let store = FoodPhotoStore(limitBytes: 25_000)
        await store.use(directory: directory)
        for (n, key) in keys.prefix(2).enumerated() {
            await store.save(.init(data: big, etag: nil), for: key, in: directory)
            // The second one saved is the older file.
            for url in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            where try url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate! > Date(timeIntervalSinceNow: -60) {
                try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: n == 0 ? -100 : -200)], ofItemAtPath: url.path)
            }
        }
        await store.save(.init(data: big, etag: nil), for: keys[2], in: directory)
        #expect(await store.photo(keys[0], in: directory) != nil)
        #expect(await store.photo(keys[1], in: directory) == nil)
        #expect(await store.photo(keys[2], in: directory) != nil)
    }

    @Test func aBrokenFileCountsAsMissing() async throws {
        let directory = folder(), store = FoodPhotoStore()
        await store.use(directory: directory)
        await store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: directory)
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        #expect(files.count == 1)
        for url in files { try Data(contentsOf: url).prefix(30).write(to: url) }
        #expect(await store.photo(.meal(id), in: directory) == nil)
        // Something that is not a picture is never stored, and does not leave the older picture behind.
        await store.save(.init(data: old, etag: "\"a\""), for: .meal(id), in: directory)
        await store.save(.init(data: Data("{}".utf8), etag: "\"b\""), for: .meal(id), in: directory)
        #expect(await store.photo(.meal(id), in: directory) == nil)
    }

    @Test func aThumbnailKeepsItsOrientationAndIsNeverEnlarged() throws {
        let turned = try #require(foodThumbnail(picture(400, 200, orientation: 6), maxPixel: 100))
        #expect(turned.width == 50 && turned.height == 100)
        // Orientation 6 turns the picture right: the red left half is on top.
        let top = try #require(turned.cropping(to: CGRect(x: 20, y: 10, width: 1, height: 1)))
        var pixel = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        ctx?.draw(top, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        #expect(pixel[0] > 200 && pixel[2] < 60)
        let small = try #require(foodThumbnail(picture(40, 20), maxPixel: 420))
        #expect(small.width == 40 && small.height == 20)
        #expect(foodThumbnail(Data("{}".utf8), maxPixel: 420) == nil)
    }
}
