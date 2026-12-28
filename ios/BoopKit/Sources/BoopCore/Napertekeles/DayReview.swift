import Foundation
import Observation

// „Boop a napról” (`mezo-r36n9.327`, spec `2026-12-09-boop-ai-megjelenes-design.md` §5.3, decisions #213, #217, #218):
// the server's evaluation of a finished day, read in the morning — a row in the Ma Boop card for yesterday, a card on
// every past Napló day. Only the prose and its highlights are used; the score fields of the answer are never decoded,
// so the app cannot show them by accident.

/// The wire answer of `GET /api/me/day/{date}/evaluation` (`getDayEvaluation`), lenient: unknown fields are ignored,
/// a missing list is empty.
public struct DayReviewWire: Codable, Equatable, Sendable {
    public var date: String
    public var state: String
    public var narrative: [String]
    public var highlights: [Highlight]

    public struct Highlight: Codable, Equatable, Sendable {
        public var kind: String
        public var label: String
        public init(kind: String, label: String) { self.kind = kind; self.label = label }
    }

    public init(date: String, state: String, narrative: [String] = [], highlights: [Highlight] = []) {
        self.date = date; self.state = state; self.narrative = narrative; self.highlights = highlights
    }

    enum CodingKeys: String, CodingKey { case date, state, narrative, highlights }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? ""
        state = try c.decodeIfPresent(String.self, forKey: .state) ?? ""
        narrative = (try? c.decodeIfPresent([String].self, forKey: .narrative)) ?? []
        highlights = (try? c.decodeIfPresent([Highlight].self, forKey: .highlights)) ?? []
    }
}

/// What the screens show: the day's text in at most two parts, and its highlights. Built only from a scored day
/// with prose; anything else is no text at all (nothing is drawn).
public struct DayReview: Codable, Equatable, Sendable, Identifiable {
    public var id: String { date }
    public enum Tone: String, Codable, Sendable { case good, watch, neutral }

    public struct Chip: Codable, Equatable, Sendable, Hashable {
        public let label: String
        public let tone: Tone
    }

    public let date: String
    /// The first paragraph: what went well (or the whole text when there is only one).
    public let good: String
    /// The second paragraph: the one thing for the next day; nil when the text has one paragraph.
    public let next: String?
    public let chips: [Chip]

    /// The row's one-line preview: the first sentence of the text.
    public var preview: String { DayReview.firstSentence(good) }

    /// The server text as the app shows it, or nil when there is nothing worth drawing.
    public init?(_ wire: DayReviewWire) {
        guard wire.state == "scored" else { return nil }
        let parts = wire.narrative.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            // an old day keeps the text it was written with, and the first ones still counted points (#213)
            .filter { !DayReview.mentionsPoints($0) }
        guard let first = parts.first else { return nil }
        date = wire.date
        good = first
        next = parts.count > 1 ? parts[1...].joined(separator: " ") : nil
        chips = wire.highlights.compactMap { h in
            let label = h.label.trimmingCharacters(in: .whitespacesAndNewlines)
            // The score is not shown in the app (#213): a highlight that still talks about points is dropped.
            guard !label.isEmpty, !DayReview.mentionsPoints(label) else { return nil }
            return Chip(label: label, tone: DayReview.tone(h.kind))
        }
    }

    /// win → good, key → watch (the day's key point, often what to change), pattern and anything new → neutral.
    static func tone(_ kind: String) -> Tone {
        switch kind {
        case "win": .good
        case "key": .watch
        default: .neutral
        }
    }

    /// Score talk only („81 pont”, „pontszám”, „alappont”, „két pontot”) — not „pontos”, „időpont”.
    static func mentionsPoints(_ text: String) -> Bool {
        text.range(of: #"(?i)(\b|\d)(alap)?pont(ot|ok|tal|szám\w*|ja|jai)?\b"#, options: .regularExpression) != nil
    }

    static func firstSentence(_ text: String) -> String {
        guard let end = text.firstIndex(where: { ".!?".contains($0) }) else { return text }
        return String(text[...end])
    }
}

/// The evaluation call, over the shared lenient JSON caller.
public struct DayReviewClient: Sendable {
    let raw: RawJSONClient
    public init(raw: RawJSONClient) { self.raw = raw }

    /// `date` is `YYYY-MM-DD`.
    public func evaluation(_ date: String) async throws(PlanFetchError) -> DayReviewWire {
        try await raw.get("/api/me/day/\(date)/evaluation", operationID: "getDayEvaluation")
    }
}

/// Day reviews by date, cache-first: a cached text shows at once (offline too), the fresh answer replaces it behind.
/// A day is asked again at most every `reaskAfter` seconds — a catch-up later in the day can change its text, and a
/// text the server could not write a moment ago (scored, empty prose: it self-heals on the next read) comes later.
@MainActor @Observable
public final class DayReviewStore {
    public private(set) var reviews: [String: DayReview] = [:]
    @ObservationIgnored private var askedAt: [String: Date] = [:]
    @ObservationIgnored private let client: DayReviewClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar

    static let endpoint = "naperteke"
    public static let maxAge: TimeInterval = 30 * 86_400
    public static let reaskAfter: TimeInterval = 10 * 60

    public init(client: DayReviewClient?, cache: ServerCache?,
                clock: @escaping @Sendable () -> Date = { Date() }, calendar: Calendar = .current) {
        self.client = client; self.cache = cache; self.clock = clock; self.calendar = calendar
    }

    /// Yesterday, in the phone's calendar.
    public var yesterday: String {
        let y = calendar.date(byAdding: .day, value: -1, to: clock()) ?? clock()
        return evadToday(y, calendar: calendar)
    }

    public func review(for date: String) -> DayReview? { reviews[date] }

    /// Loads one past day's text: the cache first, then the server. Today and future days have none. `force` skips
    /// the re-ask pause (the app coming back to the foreground).
    public func load(_ date: String, force: Bool = false) async {
        let now = clock()
        guard date < evadToday(now, calendar: calendar) else { return }
        if !force, let last = askedAt[date], now.timeIntervalSince(last) < Self.reaskAfter { return }
        askedAt[date] = now
        if reviews[date] == nil, let cached = await cache?.get(DayReview?.self, endpoint: Self.endpoint, date: date,
                                                                 maxAge: Self.maxAge) {
            reviews[date] = cached.value
        }
        guard let client else { return }
        do {
            let wire = try await client.evaluation(date)
            if let review = DayReview(wire) {
                reviews[date] = review
                try? await cache?.put(Optional(review), endpoint: Self.endpoint, date: date)
            } else if wire.state == "scored" {
                // The server could not write the prose just now: keep what is shown, ask again next time.
                askedAt[date] = nil
            } else {
                // The day has no text (any more): forget it here and in the cache.
                reviews[date] = nil
                try? await cache?.put(DayReview?.none, endpoint: Self.endpoint, date: date)
            }
        } catch {
            // Offline or a failed read: keep what the cache gave, and let a later screen visit ask again.
            askedAt[date] = nil
        }
    }
}
