import Foundation
import Observation

/// mezo-r36n9.315: one hit of the chat search — a message found by its words or by its meaning, or a conversation
/// whose title matched (`messageId == nil`).
public struct ChatSearchHit: Identifiable, Equatable, Sendable, Decodable {
    public enum Kind: String, Sendable, Decodable { case word, meaning }
    public var conversationId: String
    public var conversationTitle: String?
    public var messageId: String?
    public var role: String?
    public var at: Date
    public var snippet: String
    /// [start, end) offsets of each match in `snippet`, in UTF-16 code units.
    public var highlights: [[Int]]
    public var kind: Kind

    public var id: String { (messageId ?? "c-" + conversationId) + kind.rawValue }

    public init(conversationId: String, conversationTitle: String?, messageId: String?, role: String? = nil,
                at: Date, snippet: String, highlights: [[Int]] = [], kind: Kind) {
        self.conversationId = conversationId; self.conversationTitle = conversationTitle; self.messageId = messageId
        self.role = role; self.at = at; self.snippet = snippet; self.highlights = highlights; self.kind = kind
    }

    /// The matches as ranges of `snippet`; offsets outside it are dropped.
    public var highlightRanges: [Range<String.Index>] {
        let count = snippet.utf16.count
        return highlights.compactMap { pair in
            guard pair.count == 2, pair[0] >= 0, pair[0] < pair[1], pair[1] <= count else { return nil }
            let from = String.Index(utf16Offset: pair[0], in: snippet)
            let to = String.Index(utf16Offset: pair[1], in: snippet)
            return from..<to
        }
    }
}

public struct ChatSearchResult: Equatable, Sendable, Decodable {
    public var hits: [ChatSearchHit]
    public var meaningSkipped: Bool
    public init(hits: [ChatSearchHit], meaningSkipped: Bool = false) { self.hits = hits; self.meaningSkipped = meaningSkipped }
}

/// What the drawer shows while he searches: debounced, at least two characters, and only the newest query's answer.
@MainActor @Observable
public final class ChatSearchModel {
    public enum Phase: Equatable, Sendable { case idle, searching, done, offline }

    public static let minLength = 2
    public static let maxLength = 200

    public private(set) var phase: Phase = .idle
    public private(set) var words: [ChatSearchHit] = []
    public private(set) var similar: [ChatSearchHit] = []
    public private(set) var meaningSkipped = false
    /// The trimmed query the shown results belong to.
    public private(set) var shownQuery = ""

    @ObservationIgnored private let search: @Sendable (String) async throws -> ChatSearchResult
    @ObservationIgnored private let debounce: Duration
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var task: Task<Void, Never>?

    public init(search: @escaping @Sendable (String) async throws -> ChatSearchResult, debounce: Duration = .milliseconds(300)) {
        self.search = search
        self.debounce = debounce
    }

    /// Whether the drawer should show results instead of its groups.
    public static func isActive(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).count >= minLength
    }

    /// Call on every keystroke.
    public func update(_ text: String) {
        var q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.utf16.count > Self.maxLength {   // the server takes 200 UTF-16 units; never cut an emoji
            var units = 0
            q = String(q.prefix { ch in units += ch.utf16.count; return units <= Self.maxLength })
        }
        generation += 1
        let mine = generation
        task?.cancel()
        guard q.count >= Self.minLength else {
            phase = .idle; words = []; similar = []; meaningSkipped = false; shownQuery = ""
            return
        }
        phase = .searching
        let wait = debounce
        let call = search
        task = Task { [weak self] in
            if wait > .zero { try? await Task.sleep(for: wait) }
            guard !Task.isCancelled else { return }
            let outcome: Result<ChatSearchResult, Error>
            do { outcome = .success(try await call(q)) } catch { outcome = .failure(error) }
            self?.finish(mine, q, outcome)
        }
    }

    /// Waits for the running search (tests).
    public func settle() async { await task?.value }

    private func finish(_ mine: Int, _ q: String, _ outcome: Result<ChatSearchResult, Error>) {
        guard mine == generation else { return }   // a newer query is on its way
        switch outcome {
        case .success(let result):
            words = result.hits.filter { $0.kind == .word }
            similar = result.hits.filter { $0.kind == .meaning }
            meaningSkipped = result.meaningSkipped
            shownQuery = q
            phase = .done
        case .failure:
            words = []; similar = []; shownQuery = q
            phase = .offline
        }
    }
}

extension ChatSearchModel {
    /// The query as a URL query value (`&`, `+`, `=`, `#` and `?` escaped too).
    nonisolated static func encode(_ q: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?#")
        return q.addingPercentEncoding(withAllowedCharacters: allowed) ?? q
    }
}
