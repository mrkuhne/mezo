import Foundation

// „A heted” (mezo-r36n9.320) — lenient wires over the server's weekly read models. Every field decodes leniently: an
// added or missing field never drops the week. Fact candidates come from `TudasClient` (mezo-r36n9.319), not here.

private extension KeyedDecodingContainer {
    func str(_ k: Key) -> String? { (try? decodeIfPresent(String.self, forKey: k)) ?? nil }
    func int(_ k: Key) -> Int? { (try? decodeIfPresent(Int.self, forKey: k)) ?? nil }
    func dbl(_ k: Key) -> Double? { (try? decodeIfPresent(Double.self, forKey: k)) ?? nil }
    func date(_ k: Key) -> Date? { TudasDate.parse(str(k)) }
    func strings(_ k: Key) -> [String] { ((try? decodeIfPresent([String].self, forKey: k)) ?? nil) ?? [] }
    func required(_ k: Key) throws -> String {
        guard let v = str(k), !v.isEmpty else { throw DecodingError.keyNotFound(k, .init(codingPath: [], debugDescription: "\(k)")) }
        return v
    }
}

/// The week's story (`MemoirResponse`): title + paragraphs (the server separates them with a blank line).
public struct AHetedMemoir: Codable, Equatable, Sendable {
    public let weekStart: String
    public let title: String
    public let paragraphs: [String]
    public init(weekStart: String, title: String, paragraphs: [String]) {
        self.weekStart = weekStart; self.title = title; self.paragraphs = paragraphs
    }
    enum Keys: String, CodingKey { case weekStart, title, body, paragraphs }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        weekStart = try c.required(.weekStart)
        title = c.str(.title) ?? ""
        let stored = c.strings(.paragraphs)
        paragraphs = stored.isEmpty ? Self.split(c.str(.body) ?? "") : stored
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(weekStart, forKey: .weekStart); try c.encode(title, forKey: .title); try c.encode(paragraphs, forKey: .paragraphs)
    }
    static func split(_ body: String) -> [String] {
        body.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

struct AHetedMemoirArchive: Decodable {
    let entries: [AHetedMemoir]
    enum Keys: String, CodingKey { case entries }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        entries = ((try? c.decodeIfPresent(LenientList<AHetedMemoir>.self, forKey: .entries)) ?? nil)?.items ?? []
    }
}

/// The weekly review's two lessons (`WeeklyReviewResponse.wentWell` / `.watchOut`).
public struct AHetedReview: Codable, Equatable, Sendable {
    public let weekStart: String
    public let wentWell: String?
    public let watchOut: String?
    public init(weekStart: String, wentWell: String?, watchOut: String?) {
        self.weekStart = weekStart; self.wentWell = wentWell; self.watchOut = watchOut
    }
    enum Keys: String, CodingKey { case weekStart, wentWell, watchOut }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        weekStart = try c.required(.weekStart)
        wentWell = c.str(.wentWell).flatMap { $0.isEmpty ? nil : $0 }
        watchOut = c.str(.watchOut).flatMap { $0.isEmpty ? nil : $0 }
    }
}

/// A pattern (`PatternResponse`) — only what the deck and the kept carousel show.
public struct AHetedPattern: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let mechanism: String?
    public let status: String
    public let categoryLabel: String?
    public let belief: Double?
    public let confidence: Double?
    public let hits: Int
    public let misses: Int
    public let evidence: [String]
    public let lastDetectedAt: Date?
    public init(id: String, title: String, mechanism: String? = nil, status: String, categoryLabel: String? = nil,
                belief: Double? = nil, confidence: Double? = nil, hits: Int = 0, misses: Int = 0,
                evidence: [String] = [], lastDetectedAt: Date? = nil) {
        self.id = id; self.title = title; self.mechanism = mechanism; self.status = status; self.categoryLabel = categoryLabel
        self.belief = belief; self.confidence = confidence; self.hits = hits; self.misses = misses
        self.evidence = evidence; self.lastDetectedAt = lastDetectedAt
    }
    enum Keys: String, CodingKey {
        case id, title, mechanism, status, categoryLabel, belief, confidence, evidenceHits, evidenceMisses, evidence, lastDetectedAt
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        id = try c.required(.id); title = c.str(.title) ?? ""; mechanism = c.str(.mechanism)
        status = c.str(.status) ?? ""; categoryLabel = c.str(.categoryLabel)
        belief = c.dbl(.belief); confidence = c.dbl(.confidence)
        hits = c.int(.evidenceHits) ?? 0; misses = c.int(.evidenceMisses) ?? 0
        evidence = c.strings(.evidence); lastDetectedAt = c.date(.lastDetectedAt)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(id, forKey: .id); try c.encode(title, forKey: .title); try c.encodeIfPresent(mechanism, forKey: .mechanism)
        try c.encode(status, forKey: .status); try c.encodeIfPresent(categoryLabel, forKey: .categoryLabel)
        try c.encodeIfPresent(belief, forKey: .belief); try c.encodeIfPresent(confidence, forKey: .confidence)
        try c.encode(hits, forKey: .evidenceHits); try c.encode(misses, forKey: .evidenceMisses)
        try c.encode(evidence, forKey: .evidence); try c.encodeIfPresent(TudasDate.format(lastDetectedAt), forKey: .lastDetectedAt)
    }
}

/// A life-event graph candidate (`GraphNodeResponse` with kind `LIFE_EVENT`).
public struct AHetedLifeEvent: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let kind: String
    public let title: String
    /// The event as one sentence he can answer; the title stays the short label (mezo-r36n9.606).
    public let cardSentence: String?
    public let summary: String?
    public let occurredOn: String?
    public let createdAt: Date?
    public init(id: String, kind: String = "LIFE_EVENT", title: String, cardSentence: String? = nil, summary: String? = nil,
                occurredOn: String? = nil, createdAt: Date? = nil) {
        self.id = id; self.kind = kind; self.title = title; self.cardSentence = cardSentence; self.summary = summary; self.occurredOn = occurredOn
        self.createdAt = createdAt
    }
    enum Keys: String, CodingKey { case id, kind, title, cardSentence, summary, occurredOn, createdAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        id = try c.required(.id); kind = c.str(.kind) ?? ""; title = c.str(.title) ?? ""
        cardSentence = c.str(.cardSentence).flatMap { $0.isEmpty ? nil : $0 }
        summary = c.str(.summary); occurredOn = c.str(.occurredOn); createdAt = c.date(.createdAt)
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(id, forKey: .id); try c.encode(kind, forKey: .kind); try c.encode(title, forKey: .title)
        try c.encodeIfPresent(cardSentence, forKey: .cardSentence)
        try c.encodeIfPresent(summary, forKey: .summary); try c.encodeIfPresent(occurredOn, forKey: .occurredOn)
        try c.encodeIfPresent(TudasDate.format(createdAt), forKey: .createdAt)
    }
}

/// The week in numbers (`MeWeekResponse`) — per day: the internal score (never shown, only picks the best / hardest
/// day) and whether a workout was done; per week: averages.
public struct AHetedMeWeek: Codable, Equatable, Sendable {
    public struct Day: Codable, Equatable, Sendable {
        public let date: String
        public let score: Int?
        public let workouts: Int
        public init(date: String, score: Int? = nil, workouts: Int = 0) { self.date = date; self.score = score; self.workouts = workouts }
    }
    public let days: [Day]
    public let avgSleepMin: Double?
    public let avgKcal: Double?
    public let checkinRatio: Double?
    public init(days: [Day], avgSleepMin: Double? = nil, avgKcal: Double? = nil, checkinRatio: Double? = nil) {
        self.days = days; self.avgSleepMin = avgSleepMin; self.avgKcal = avgKcal; self.checkinRatio = checkinRatio
    }
}

struct AHetedMeWeekWire: Decodable {
    struct Fact: Decodable { let label: String?; let value: String? }
    struct Dim: Decodable { let id: String?; let facts: [Fact]? }
    struct Day: Decodable { let date: String?; let score: Int?; let dimensions: [Dim]? }
    struct Weekly: Decodable { let avgSleepMin: Double?; let avgKcal: Double?; let checkinRatio: Double? }
    let days: [Day]?
    let weekly: Weekly?

    var model: AHetedMeWeek {
        AHetedMeWeek(days: (days ?? []).compactMap { d in
            guard let date = d.date else { return nil }
            return AHetedMeWeek.Day(date: date, score: d.score, workouts: Self.workouts(d.dimensions ?? []))
        }, avgSleepMin: weekly?.avgSleepMin, avgKcal: weekly?.avgKcal, checkinRatio: weekly?.checkinRatio)
    }

    /// The training dimension's fact „edzés: done / planned” — a rest day has none.
    static func workouts(_ dims: [Dim]) -> Int {
        guard let fact = dims.first(where: { $0.id == "training" })?.facts?.first(where: { $0.label == "edzés" }),
              let first = fact.value?.split(separator: "/").first else { return 0 }
        return Int(first.trimmingCharacters(in: .whitespaces)) ?? 0
    }
}

// MARK: The evidence behind one pattern

/// `PatternObservationResponse`, read leniently: a broken day or example is left out, never the whole page. The cache
/// keeps this shape.
struct AHetedObservationWire: Codable, Equatable, Sendable {
    struct Line: Codable, Equatable, Sendable { let icon: String?; let text: String }
    struct Example: Codable, Equatable, Sendable { let date: String; let lines: [Line] }

    let basis: String
    let need: Int
    let paired: Int
    let strong: Bool
    let effectWord: String?
    let causeLabel: String?
    let otherLabel: String?
    let days: [AHetedObsDay]
    let examples: [Example]
    let since: String?
    let trend: [Double?]
    let reasoning: String?
    let alternative: String?
    let method: [String]
    let missing: String?

    enum CodingKeys: String, CodingKey {
        case basis, need, paired, strong, effectWord, causeLabel, otherLabel, days, examples, since, trend, reasoning, alternative,
             method, missing
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func text(_ k: CodingKeys) -> String? { c.str(k).flatMap { $0.isEmpty ? nil : $0 } }
        basis = try c.required(.basis); need = c.int(.need) ?? 0; paired = c.int(.paired) ?? 0
        strong = ((try? c.decodeIfPresent(Bool.self, forKey: .strong)) ?? nil) ?? false
        effectWord = text(.effectWord); causeLabel = text(.causeLabel); otherLabel = text(.otherLabel)
        days = (try? c.decode(LenientList<AHetedObsDay>.self, forKey: .days))?.items ?? []
        examples = (try? c.decode(LenientList<Example>.self, forKey: .examples))?.items ?? []
        since = text(.since); trend = (try? c.decode([Double?].self, forKey: .trend)) ?? []
        reasoning = text(.reasoning); alternative = text(.alternative)
        method = c.strings(.method); missing = text(.missing)
    }

    var model: AHetedObservation {
        AHetedObservation(
            basis: basis == "days" ? .days : .notes, need: need, paired: paired, strong: strong, effectWord: effectWord ?? "",
            causeLabel: causeLabel ?? "", otherLabel: otherLabel ?? "", days: days,
            examples: examples.map { e in
                AHetedObsExample(date: e.date, lines: e.lines.map { .init(symbol: aHetedObsSymbol($0.icon), text: $0.text) })
            },
            since: since, trend: trend, reasoning: reasoning, alternative: alternative, method: method, missing: missing)
    }
}

/// The picture beside an example line; a kind this version does not know gets a plain mark.
func aHetedObsSymbol(_ icon: String?) -> String {
    switch icon {
    case "sleep": "bed.double.fill"
    case "training": "dumbbell.fill"
    case "food": "fork.knife"
    case "mind": "brain"
    case "body": "heart.fill"
    case "weight": "scalemass.fill"
    case "water": "drop.fill"
    case "steps": "figure.walk"
    case "habit": "checklist"
    case "text": "book.fill"
    case "calendar": "calendar"
    default: "sparkle"
    }
}
