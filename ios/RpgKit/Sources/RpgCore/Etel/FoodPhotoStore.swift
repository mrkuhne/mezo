import CoreGraphics
import Foundation
import HTTPTypes
import ImageIO
import OpenAPIRuntime

/// Whose picture it is: a logged meal's or a recipe's.
public enum FoodPhotoKey: Hashable, Sendable { case meal(UUID), recipe(UUID) }

public struct StoredFoodPhoto: Equatable, Sendable {
    public let data: Data
    /// The server's fingerprint of the bytes; without one the picture cannot be revalidated and is asked for in full.
    public let etag: String?
    public init(data: Data, etag: String?) { self.data = data; self.etag = etag }
}

/// The food pictures kept on the phone (`mezo-r36n9.229`): one folder per account, one file per picture holding its bytes
/// and its ETag. Everything here is a copy of something the server has, so any file may go at any time. Like
/// `ServerCache`, a signed-out account's folder stays on disk for that account only, and is not read by another.
public actor FoodPhotoStore {
    private struct File: Codable { let data: Data; let etag: String? }

    private let limitBytes: Int
    public private(set) var current: URL?
    /// How often a key (and every meal key at once) was removed since launch. An answer that was already under way when
    /// its picture was replaced or deleted is from before the removal, so it must not be stored.
    private var removals: [URL: Int] = [:]
    private var mealSweeps: [URL: Int] = [:]

    public init(limitBytes: Int = 60 * 1024 * 1024) { self.limitBytes = limitBytes }

    /// The signed-in account's folder; nil = signed out, nothing is stored.
    public func use(directory: URL?) { current = directory }

    public func photo(_ key: FoodPhotoKey, in directory: URL) -> StoredFoodPhoto? {
        guard let bytes = try? Data(contentsOf: url(key, directory)),
              let file = try? PropertyListDecoder().decode(File.self, from: bytes),
              foodPhotoContentType(file.data) != nil else { return nil }
        return StoredFoodPhoto(data: file.data, etag: file.etag)
    }

    /// Ignored unless `directory` is still the signed-in account's: a late answer never lands after a sign-out. Bytes
    /// that are not a picture are not stored, and the older picture they replace goes.
    public func save(_ photo: StoredFoodPhoto, for key: FoodPhotoKey, in directory: URL) {
        guard directory == current else { return }
        guard foodPhotoContentType(photo.data) != nil else { return delete(key, directory) }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let bytes = try? encoder.encode(File(data: photo.data, etag: photo.etag)) else { return }
        prepare(directory)
        do { try RitmusFiles.write(bytes, to: url(key, directory)) } catch { return delete(key, directory) }
        trim(directory)
    }

    public func remove(_ key: FoodPhotoKey, in directory: URL) {
        removals[url(key, directory), default: 0] += 1
        delete(key, directory)
    }

    /// Every meal's picture at once ("delete all my meal photos"); the recipes' pictures stay.
    func removeMealPhotos(in directory: URL) {
        mealSweeps[directory, default: 0] += 1
        for file in files(in: directory) where file.lastPathComponent.hasPrefix("meal-") { try? FileManager.default.removeItem(at: file) }
    }

    /// Changes when `key` is removed. Read before a request, compared before its answer is stored.
    func revision(_ key: FoodPhotoKey, in directory: URL) -> Int {
        var sweeps = 0
        if case .meal = key { sweeps = mealSweeps[directory, default: 0] }
        return removals[url(key, directory), default: 0] + sweeps
    }

    func save(_ photo: StoredFoodPhoto, for key: FoodPhotoKey, in directory: URL, ifStillAt revision: Int) {
        guard self.revision(key, in: directory) == revision else { return }
        save(photo, for: key, in: directory)
    }

    func remove(_ key: FoodPhotoKey, in directory: URL, ifStillAt revision: Int) {
        guard self.revision(key, in: directory) == revision else { return }
        remove(key, in: directory)
    }

    // MARK: - Files

    private func url(_ key: FoodPhotoKey, _ directory: URL) -> URL {
        switch key {
        case .meal(let id): directory.appendingPathComponent("meal-\(id.wire)", isDirectory: false)
        case .recipe(let id): directory.appendingPathComponent("recipe-\(id.wire)", isDirectory: false)
        }
    }

    private func delete(_ key: FoodPhotoKey, _ directory: URL) { try? FileManager.default.removeItem(at: url(key, directory)) }

    /// The folder is a copy of the server's pictures, so it stays out of the phone's backup.
    private func prepare(_ directory: URL) {
        guard !FileManager.default.fileExists(atPath: directory.path) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var folder = directory, values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
    }

    private func files(in directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey])) ?? []
    }

    /// Over the limit, the files saved longest ago go first.
    private func trim(_ directory: URL) {
        let all = files(in: directory).map { file -> (url: URL, size: Int, saved: Date) in
            let v = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            return (file, v?.fileSize ?? 0, v?.contentModificationDate ?? .distantPast)
        }.sorted { $0.saved < $1.saved }
        var total = all.reduce(0) { $0 + $1.size }
        for file in all where total > limitBytes {
            try? FileManager.default.removeItem(at: file.url)
            total -= file.size
        }
    }
}

/// Serves a meal's or a recipe's picture from the phone when the server says it has not changed. The generated client
/// cannot express a 304, so the answer becomes the 200 it stands for. Only the two picture paths are touched; a 401, a
/// server error and an offline error pass through as they are.
struct FoodPhotoMiddleware: ClientMiddleware {
    let store: FoodPhotoStore

    func intercept(_ request: HTTPRequest, body: HTTPBody?, baseURL: URL, operationID: String,
                   next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)) async throws -> (HTTPResponse, HTTPBody?) {
        // The account's folder is read once, before the request (and so before its token): whatever comes back belongs to it.
        guard let key = Self.key(request.path), let directory = await store.current else { return try await next(request, body, baseURL) }
        switch request.method {
        case .get: return try await read(key, directory, request, body, baseURL, next)
        case .put, .post, .delete:
            let (response, answer) = try await next(request, body, baseURL)
            // A picture that is already gone on the server is deleted on the phone too.
            if response.status.kind == .successful || (request.method == .delete && response.status.code == 404) {
                await store.remove(key, in: directory)
            }
            return (response, answer)
        default: return try await next(request, body, baseURL)
        }
    }

    private func read(_ key: FoodPhotoKey, _ directory: URL, _ request: HTTPRequest, _ body: HTTPBody?, _ baseURL: URL,
                      _ next: @Sendable (HTTPRequest, HTTPBody?, URL) async throws -> (HTTPResponse, HTTPBody?)) async throws -> (HTTPResponse, HTTPBody?) {
        let revision = await store.revision(key, in: directory)
        // The bytes stay in memory until the answer: the file may be trimmed meanwhile.
        let stored = await store.photo(key, in: directory)
        var conditional = request
        if let etag = stored?.etag { conditional.headerFields[.ifNoneMatch] = etag }
        let (response, answer) = try await next(conditional, body, baseURL)
        switch response.status.code {
        case 304:
            guard let stored, stored.etag != nil, let type = foodPhotoContentType(stored.data) else { return (response, answer) }
            var full = HTTPResponse(status: .ok)
            full.headerFields[.contentType] = type
            full.headerFields[.eTag] = stored.etag
            return (full, HTTPBody(stored.data))
        case 200:
            guard let answer else { return (response, nil) }
            let data = try await Data(collecting: answer, upTo: 8 << 20)
            await store.save(StoredFoodPhoto(data: data, etag: response.headerFields[.eTag]), for: key, in: directory, ifStillAt: revision)
            return (response, HTTPBody(data))
        case 404:
            await store.remove(key, in: directory, ifStillAt: revision)
            return (response, answer)
        default: return (response, answer)
        }
    }

    /// `/api/meal/{id}/photo` or `/api/recipe/{id}/image`, nothing else.
    static func key(_ path: String?) -> FoodPhotoKey? {
        guard let path = path?.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first else { return nil }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 5, parts[0].isEmpty, parts[1] == "api", let id = UUID(uuidString: String(parts[3])) else { return nil }
        switch (parts[2], parts[4]) {
        case ("meal", "photo"): return .meal(id)
        case ("recipe", "image"): return .recipe(id)
        default: return nil
        }
    }
}

/// The type of the picture's bytes; nil when they are not a JPEG or a PNG that can be opened.
func foodPhotoContentType(_ data: Data) -> String? {
    let type: String
    if data.starts(with: [0xFF, 0xD8, 0xFF]) { type = "image/jpeg" }
    else if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) { type = "image/png" }
    else { return nil }
    guard let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0 else { return nil }
    return type
}

/// A picture decoded at display size: upright (its orientation applied), its long edge at most `maxPixel`, never enlarged.
/// Decodes at once, so call it off the main actor. nil when the bytes are not a picture.
public func foodThumbnail(_ data: Data, maxPixel: Int) -> CGImage? {
    guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = properties[kCGImagePropertyPixelWidth] as? Int, let height = properties[kCGImagePropertyPixelHeight] as? Int
    else { return nil }
    let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                    kCGImageSourceShouldCacheImmediately: true,
                                    kCGImageSourceThumbnailMaxPixelSize: min(maxPixel, max(width, height))]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
}
