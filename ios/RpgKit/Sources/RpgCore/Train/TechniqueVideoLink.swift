import Foundation

/// A technique video link the server accepts (spec 2026-11-30 §5.2): YouTube or Instagram, parsed from whatever the
/// user pasted and saved in one clean https form. Instagram's share links (`/share/…`) pass the server's pattern but
/// are redirects, not posts, so they are refused with their own sentence.
public struct TechniqueVideoLink: Equatable, Sendable {
    public enum Provider: Sendable {
        case youtube, instagram
        public var displayName: String { self == .youtube ? "YouTube" : "Instagram" }
    }
    public enum Kind: String, Sendable { case watch, shorts, reel, p, tv }

    public let provider: Provider
    public let kind: Kind
    public let id: String
    public let start: Int?

    public init(provider: Provider, kind: Kind, id: String, start: Int? = nil) {
        self.provider = provider; self.kind = kind; self.id = id; self.start = start
    }

    /// The saved form.
    public var url: URL {
        switch provider {
        case .youtube:
            let shorts = kind == .shorts
            let base = shorts ? "https://www.youtube.com/shorts/\(id)" : "https://www.youtube.com/watch?v=\(id)"
            return URL(string: start.map { base + (shorts ? "?" : "&") + "t=\($0)" } ?? base)!
        case .instagram:
            return URL(string: "https://www.instagram.com/\(kind.rawValue)/\(id)/")!
        }
    }

    public enum Parsed: Equatable, Sendable { case link(TechniqueVideoLink), share, unsupported }

    public static func parse(_ raw: String) -> Parsed {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let c = URLComponents(string: text), let scheme = c.scheme?.lowercased(),
              scheme == "https" || scheme == "http", let host = c.host?.lowercased() else { return .unsupported }
        let parts = c.path.split(separator: "/").map(String.init)
        func query(_ name: String) -> String? { c.queryItems?.first { $0.name == name }?.value }
        func valid(_ s: String?, _ pattern: String) -> String? {
            guard let s, s.range(of: "^\(pattern)$", options: .regularExpression) != nil else { return nil }
            return s
        }
        let ytId = "[A-Za-z0-9_-]{11}"
        switch host {
        case "youtu.be":
            let start = (query("t") ?? query("start")).flatMap(seconds)
            return valid(parts.first, ytId).map { .link(TechniqueVideoLink(provider: .youtube, kind: .watch, id: $0, start: start)) }
                ?? .unsupported
        case "youtube.com", "www.youtube.com", "m.youtube.com", "youtube-nocookie.com", "www.youtube-nocookie.com":
            let start = (query("t") ?? query("start")).flatMap(seconds)
            if parts.count == 1, parts[0] == "watch", let id = valid(query("v"), ytId) {
                return .link(TechniqueVideoLink(provider: .youtube, kind: .watch, id: id, start: start))
            }
            if parts.count >= 2, ["shorts", "embed", "live"].contains(parts[0]), let id = valid(parts[1], ytId) {
                return .link(TechniqueVideoLink(provider: .youtube, kind: parts[0] == "shorts" ? .shorts : .watch, id: id, start: start))
            }
            return .unsupported
        case "instagram.com", "www.instagram.com", "m.instagram.com":
            if parts.first == "share" { return .share }
            var rest = parts[...]
            if rest.count >= 3, valid(rest.first, "[A-Za-z0-9_.]+") != nil, kinds[rest[rest.startIndex + 1]] != nil {
                rest = rest.dropFirst()                                  // someone/reel/ID → reel/ID
            }
            guard rest.count >= 2, let kind = kinds[rest[rest.startIndex]],
                  let id = valid(rest[rest.startIndex + 1], "[A-Za-z0-9_-]{5,}") else { return .unsupported }
            return .link(TechniqueVideoLink(provider: .instagram, kind: kind, id: id))
        default:
            return .unsupported
        }
    }

    private static let kinds: [String: Kind] = ["reel": .reel, "reels": .reel, "p": .p, "tv": .tv]

    /// „90", „90s", „1m30s", „1h2m3s" → seconds; nothing for 0 or anything else.
    private static func seconds(_ t: String) -> Int? {
        if let n = Int(t) { return n > 0 ? n : nil }
        var total = 0, digits = ""
        for ch in t {
            if ch.isNumber { digits.append(ch); continue }
            guard let n = Int(digits), let unit = ["h": 3600, "m": 60, "s": 1][ch] else { return nil }
            total += n * unit; digits = ""
        }
        return digits.isEmpty && total > 0 ? total : nil
    }
}
