import Foundation

/// Why a technique video save failed, in the shape the sheet turns into one sentence (spec 2026-11-30 §5.7).
public enum TechniqueVideoError: Error, Equatable, Sendable { case offline, badLink, forbidden, notFound, unauthorized, server }

/// What the server answered for the catalog row after a save: the new truth for that row.
public struct TechniqueVideoItem: Equatable, Sendable {
    public let id: UUID
    public let videoURL: String?
    public let mediaEditable: Bool
    public init(id: UUID, videoURL: String?, mediaEditable: Bool) {
        self.id = id; self.videoURL = videoURL; self.mediaEditable = mediaEditable
    }
}

/// `PUT /api/train/exercises/{catalogId}/video` over the raw JSON caller (the generator filter stays as it is).
/// Online only: no outbox, no retry.
public struct TechniqueVideoClient: Sendable {
    let raw: RawJSONClient
    public init(raw: RawJSONClient) { self.raw = raw }

    /// `url == nil` removes the video. The body is always `{"videoUrl": …}` with an **explicit** null, never `{}`.
    public func setVideo(catalogId: UUID, url: String?) async throws(TechniqueVideoError) -> TechniqueVideoItem {
        let body = Self.body(url)
        let answer: (status: Int, body: Data)
        do {
            answer = try await raw.sendStatus(.put, "/api/train/exercises/\(catalogId.uuidString.lowercased())/video",
                                              operationID: "setExerciseVideo", body: body)
        } catch {
            throw error == .offline ? .offline : .server
        }
        switch answer.status {
        case 200..<300:
            struct Row: Decodable { let id: UUID; let videoUrl: String?; let mediaEditable: Bool? }
            guard let row = try? JSONDecoder().decode(Row.self, from: answer.body) else { throw .server }
            return TechniqueVideoItem(id: row.id, videoURL: row.videoUrl, mediaEditable: row.mediaEditable ?? false)
        case 400: throw .badLink
        case 401: throw .unauthorized
        case 403: throw .forbidden
        case 404: throw .notFound
        default: throw .server
        }
    }

    static func body(_ url: String?) -> Data {
        struct Body: Encodable {
            let videoUrl: String?
            func encode(to encoder: Encoder) throws {
                var c = encoder.container(keyedBy: CodingKeys.self)
                try c.encode(videoUrl, forKey: .videoUrl)          // Optional.encode writes null, never drops the key
            }
            enum CodingKeys: String, CodingKey { case videoUrl }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        return (try? encoder.encode(Body(videoUrl: url))) ?? Data(#"{"videoUrl":null}"#.utf8)
    }
}

extension TechniqueVideoClient {
    /// The save the video model calls.
    public var save: TechniqueVideoModel.Save {
        { id, url throws(TechniqueVideoError) in try await self.setVideo(catalogId: id, url: url) }
    }
}

extension PlanClient {
    /// The technique video save rides the same raw caller as the block builder.
    public var techniqueVideos: TechniqueVideoClient { TechniqueVideoClient(raw: raw) }
}
