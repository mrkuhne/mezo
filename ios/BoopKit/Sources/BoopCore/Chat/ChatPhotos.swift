import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Boop chat 1b (mezo-r36n9.313): what happens to a photo before it goes to Boop — decoded upright, its long edge at
/// most `maxPixel`, re-encoded as a JPEG with no metadata (so no location leaves the phone). Off the main actor.
public enum ChatPhotoPrep {
    public static let maxPixel = 2048
    public static let quality = 0.8
    /// At most this many photos ride one question.
    public static let maxPerQuestion = 4

    /// nil when the bytes are not a picture.
    public static func jpeg(_ data: Data, maxPixel: Int = maxPixel, quality: Double = quality) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              CGImageSourceGetCount(source) > 0 else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }
}

/// The bytes of chat photos by id: in memory, and in a folder on the phone, because a photo never changes under its
/// id. Just-sent photos are put here under their new id at once, so the bubble never downloads what it sent.
public final class ChatPhotoCache: @unchecked Sendable {
    private let memory = NSCache<NSString, NSData>()
    private let directory: URL?
    private let fetch: @Sendable (String) async throws -> Data

    /// `maxBytes` (mezo-r36n9.347): the folder is trimmed to this size at start, oldest files first. nil keeps all.
    public init(directory: URL?, folder: String = "chat-photos", maxBytes: Int? = nil,
                fetch: @escaping @Sendable (String) async throws -> Data) {
        self.directory = directory?.appendingPathComponent(folder, isDirectory: true)
        self.fetch = fetch
        memory.totalCostLimit = 40 << 20
        if let dir = self.directory { try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) }
        if let maxBytes { trim(toBytes: maxBytes) }
    }

    /// Deletes the oldest files (by modification date) until the folder fits `toBytes`.
    func trim(toBytes cap: Int) {
        guard let directory else { return }
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys) else { return }
        var entries = urls.compactMap { url -> (url: URL, size: Int, date: Date)? in
            guard let v = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            return (url, v.fileSize ?? 0, v.contentModificationDate ?? .distantPast)
        }
        var total = entries.reduce(0) { $0 + $1.size }
        entries.sort { $0.date < $1.date }
        for e in entries where total > cap {
            try? FileManager.default.removeItem(at: e.url)
            total -= e.size
        }
    }

    /// What is already on the phone (no network).
    public func cached(_ id: String) -> Data? {
        if let hit = memory.object(forKey: id as NSString) { return hit as Data }
        guard let file = file(id), let data = try? Data(contentsOf: file) else { return nil }
        memory.setObject(data as NSData, forKey: id as NSString, cost: data.count)
        return data
    }

    public func put(_ data: Data, for id: String) {
        memory.setObject(data as NSData, forKey: id as NSString, cost: data.count)
        if let file = file(id) { try? data.write(to: file, options: .atomic) }
    }

    public func remove(_ id: String) {
        memory.removeObject(forKey: id as NSString)
        if let file = file(id) { try? FileManager.default.removeItem(at: file) }
    }

    /// From the phone, else from the server (and kept).
    public func load(_ id: String) async throws -> Data {
        if let hit = cached(id) { return hit }
        // our own keys exist only on this phone
        guard !id.hasPrefix("local-") else { throw CocoaError(.fileNoSuchFile) }
        let data = try await fetch(id)
        put(data, for: id)
        return data
    }

    private func file(_ id: String) -> URL? {
        // ids are server UUIDs or our own "local-…" keys; anything else never touches the disk
        guard let directory, id.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else { return nil }
        return directory.appendingPathComponent(id)
    }
}
