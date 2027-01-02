import Foundation

// What Boop knows about the owner (mezo-r36n9.319) — lenient hand-written wires over the companion and people
// operations. Shared with „A heted” (mezo-r36n9.320): one client, written once (notes `tudas-client.md`).

enum TudasDate {
    nonisolated(unsafe) private static let withFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f
    }()
    nonisolated(unsafe) private static let plain = ISO8601DateFormatter()
    static func parse(_ s: String?) -> Date? {
        guard let s, !s.isEmpty else { return nil }
        return withFraction.date(from: s) ?? plain.date(from: s)
    }
    static func format(_ d: Date?) -> String? { d.map { withFraction.string(from: $0) } }
}

private extension KeyedDecodingContainer {
    func str(_ k: Key) -> String? { (try? decodeIfPresent(String.self, forKey: k)) ?? nil }
    func int(_ k: Key) -> Int? { (try? decodeIfPresent(Int.self, forKey: k)) ?? nil }
    func bool(_ k: Key) -> Bool? { (try? decodeIfPresent(Bool.self, forKey: k)) ?? nil }
    func date(_ k: Key) -> Date? { TudasDate.parse(str(k)) }
}

/// One earlier version of a fact (Atlas 3.3 / mezo-r36n9.485.11): its old wording, when it was current (`from`,
/// `until`, day strings, either may be missing) and how it stopped being the current one (`how`: replaced, corrected,
/// refined, edited, closed, expired, merged; any other word is kept and read as „megváltozott”).
public struct FactHistoryEntry: Codable, Equatable, Sendable {
    public var text: String
    public var from: String?
    public var until: String?
    public var how: String?

    public init(text: String, from: String? = nil, until: String? = nil, how: String? = nil) {
        self.text = text; self.from = from; self.until = until; self.how = how
    }

    enum Keys: String, CodingKey { case text, from, until, how }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        func str(_ k: Keys) -> String? { ((try? c.decodeIfPresent(String.self, forKey: k)) ?? nil).flatMap { $0.isEmpty ? nil : $0 } }
        self.init(text: str(.text) ?? "", from: str(.from), until: str(.until), how: str(.how))
    }
}

/// A confirmed fact (`KnowledgeFactResponse`).
public struct KnowledgeFact: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var text: String
    public var category: String
    public var source: String
    public var includeInPrompt: Bool
    public var reinforcementCount: Int
    public var mutedReason: String?
    public var createdAt: Date?
    public var lastReinforcedAt: Date?
    public var patternTitle: String?
    public var ownerConfirmedAt: Date?
    /// Atlas 2.3 (mezo-r36n9.485.7): "auto" = Boop learned it by itself, "remember" = he asked („jegyezd meg”).
    public var autoLearned: String?
    /// Atlas 3.3 (mezo-r36n9.485.11), all absent while the server's switch is off: when the fact's validity began and
    /// ended (day strings), whether it is over (`ended == true` = history, not current), how it ended (`closed` |
    /// `expired`), and the EARLIER versions, newest first (never the current text).
    public var validFrom: String?
    public var validTo: String?
    public var ended: Bool?
    public var endedHow: String?
    public var history: [FactHistoryEntry]
    /// „Megint igaz” may be tapped on this ended fact (mezo-r36n9.485.25); nil when the server says nothing.
    public var canReopen: Bool?

    public init(id: String, text: String, category: String, source: String, includeInPrompt: Bool = true,
                reinforcementCount: Int = 0, mutedReason: String? = nil, createdAt: Date? = nil,
                lastReinforcedAt: Date? = nil, patternTitle: String? = nil, ownerConfirmedAt: Date? = nil,
                autoLearned: String? = nil, validFrom: String? = nil, validTo: String? = nil, ended: Bool? = nil,
                endedHow: String? = nil, history: [FactHistoryEntry] = [], canReopen: Bool? = nil) {
        self.validFrom = validFrom; self.validTo = validTo; self.ended = ended; self.endedHow = endedHow
        self.history = history; self.canReopen = canReopen
        self.id = id; self.text = text; self.category = category; self.source = source
        self.includeInPrompt = includeInPrompt; self.reinforcementCount = reinforcementCount
        self.mutedReason = mutedReason; self.createdAt = createdAt; self.lastReinforcedAt = lastReinforcedAt
        self.patternTitle = patternTitle; self.ownerConfirmedAt = ownerConfirmedAt; self.autoLearned = autoLearned
    }

    enum Keys: String, CodingKey {
        case id, factText, text, category, source, includeInPrompt, reinforcementCount, mutedReason, createdAt
        case lastReinforcedAt, patternTitle, ownerConfirmedAt, autoLearned
        case validFrom, validTo, ended, endedHow, history, canReopen
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.id) else { throw DecodingError.keyNotFound(Keys.id, .init(codingPath: [], debugDescription: "id")) }
        // the history is read leniently: a malformed list is no history, never a failed fact
        let history = (((try? c.decodeIfPresent([FactHistoryEntry].self, forKey: .history)) ?? nil) ?? []).filter { !$0.text.isEmpty }
        self.init(id: id, text: c.str(.factText) ?? c.str(.text) ?? "", category: c.str(.category) ?? "life",
                  source: c.str(.source) ?? "", includeInPrompt: c.bool(.includeInPrompt) ?? true,
                  reinforcementCount: c.int(.reinforcementCount) ?? 0, mutedReason: c.str(.mutedReason),
                  createdAt: c.date(.createdAt), lastReinforcedAt: c.date(.lastReinforcedAt),
                  patternTitle: c.str(.patternTitle), ownerConfirmedAt: c.date(.ownerConfirmedAt),
                  autoLearned: c.str(.autoLearned), validFrom: c.str(.validFrom), validTo: c.str(.validTo),
                  ended: c.bool(.ended), endedHow: c.str(.endedHow), history: history, canReopen: c.bool(.canReopen))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(id, forKey: .id); try c.encode(text, forKey: .factText); try c.encode(category, forKey: .category)
        try c.encode(source, forKey: .source); try c.encode(includeInPrompt, forKey: .includeInPrompt)
        try c.encode(reinforcementCount, forKey: .reinforcementCount)
        try c.encodeIfPresent(mutedReason, forKey: .mutedReason)
        try c.encodeIfPresent(TudasDate.format(createdAt), forKey: .createdAt)
        try c.encodeIfPresent(TudasDate.format(lastReinforcedAt), forKey: .lastReinforcedAt)
        try c.encodeIfPresent(patternTitle, forKey: .patternTitle)
        try c.encodeIfPresent(TudasDate.format(ownerConfirmedAt), forKey: .ownerConfirmedAt)
        try c.encodeIfPresent(autoLearned, forKey: .autoLearned)
        try c.encodeIfPresent(validFrom, forKey: .validFrom); try c.encodeIfPresent(validTo, forKey: .validTo)
        try c.encodeIfPresent(ended, forKey: .ended); try c.encodeIfPresent(endedHow, forKey: .endedHow)
        if !history.isEmpty { try c.encode(history, forKey: .history) }
        try c.encodeIfPresent(canReopen, forKey: .canReopen)
    }
}

/// A pending candidate (`FactCandidateResponse`) — used by „A heted”, not shown on the knowledge page.
public struct FactCandidate: Decodable, Identifiable, Equatable, Sendable {
    public let id: String
    public let text: String
    public let category: String
    public let source: String
    public let evidence: String?
    public let weekStart: String?
    public let createdAt: Date?
    public let derivedFromMessageId: String?
    /// The fact accepting this one would replace („Ezt váltja: …”, Atlas 1.2 / mezo-r36n9.485.20); nil when none.
    public let replacesText: String?
    /// The server's whole line about the fact this one acts on (Atlas 2.2 / mezo-r36n9.485.6); nil when none.
    public let relationLine: String?
    /// `source == "merge"`: the current texts of the facts „Igen” would replace with this one; else empty.
    public let mergeSources: [String]
    /// „Mindkettő igaz” may be answered (mezo-r36n9.485.25); false when the server says nothing.
    public let canKeepBoth: Bool

    enum Keys: String, CodingKey {
        case id, candidateText, category, source, evidence, weekStart, createdAt, derivedFromMessageId, replacesText, relationLine, mergeSources
        case canKeepBoth
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.id) else { throw DecodingError.keyNotFound(Keys.id, .init(codingPath: [], debugDescription: "id")) }
        self.id = id; text = c.str(.candidateText) ?? ""; category = c.str(.category) ?? "life"; source = c.str(.source) ?? ""
        evidence = c.str(.evidence); weekStart = c.str(.weekStart); createdAt = c.date(.createdAt)
        derivedFromMessageId = c.str(.derivedFromMessageId)
        replacesText = c.str(.replacesText).flatMap { $0.isEmpty ? nil : $0 }
        relationLine = c.str(.relationLine).flatMap { $0.isEmpty ? nil : $0 }
        mergeSources = ((try? c.decodeIfPresent([String].self, forKey: .mergeSources)) ?? nil) ?? []
        canKeepBoth = c.bool(.canKeepBoth) ?? false
    }
}

/// One evidence item behind a fact (`ObservationEvidenceItem`): `record` (a source row) or `tag` (a short label).
public struct FactEvidenceItem: Codable, Equatable, Sendable {
    public let type: String
    public let source: String?
    public let date: String?
    public let time: String?
    public let quote: String?
    public let fields: [String: String]?
    public let text: String?

    public init(type: String, source: String? = nil, date: String? = nil, time: String? = nil, quote: String? = nil,
                fields: [String: String]? = nil, text: String? = nil) {
        self.type = type; self.source = source; self.date = date; self.time = time; self.quote = quote
        self.fields = fields; self.text = text
    }
    enum Keys: String, CodingKey { case type, source, date, time, quote, fields, text }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(type: c.str(.type) ?? "tag", source: c.str(.source), date: c.str(.date), time: c.str(.time),
                  quote: c.str(.quote), fields: (try? c.decodeIfPresent([String: String].self, forKey: .fields)) ?? nil,
                  text: c.str(.text))
    }
}

/// A fact about a person (`PersonFactResponse`).
public struct PersonFact: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var personId: String
    public var text: String
    public var active: Bool
    public var includeInPrompt: Bool
    public var createdAt: Date?
    /// On a let-go fact (mezo-r36n9.485.52): when and why Atlas let it go, and the sentence that stands in its place now.
    public var retiredAt: Date?
    public var retiredHow: String?
    public var replacedByText: String?

    public init(id: String, personId: String, text: String, active: Bool = true, includeInPrompt: Bool = true, createdAt: Date? = nil,
                retiredAt: Date? = nil, retiredHow: String? = nil, replacedByText: String? = nil) {
        self.id = id; self.personId = personId; self.text = text; self.active = active
        self.includeInPrompt = includeInPrompt; self.createdAt = createdAt
        self.retiredAt = retiredAt; self.retiredHow = retiredHow; self.replacedByText = replacedByText
    }
    enum Keys: String, CodingKey { case id, personId, factText, active, includeInPrompt, createdAt, retiredAt, retiredHow, replacedByText }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.id) else { throw DecodingError.keyNotFound(Keys.id, .init(codingPath: [], debugDescription: "id")) }
        self.init(id: id, personId: c.str(.personId) ?? "", text: c.str(.factText) ?? "", active: c.bool(.active) ?? true,
                  includeInPrompt: c.bool(.includeInPrompt) ?? true, createdAt: c.date(.createdAt), retiredAt: c.date(.retiredAt),
                  retiredHow: c.str(.retiredHow), replacedByText: c.str(.replacedByText).flatMap { $0.isEmpty ? nil : $0 })
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encodeIfPresent(TudasDate.format(retiredAt), forKey: .retiredAt)
        try c.encodeIfPresent(retiredHow, forKey: .retiredHow); try c.encodeIfPresent(replacedByText, forKey: .replacedByText)
        try c.encode(id, forKey: .id); try c.encode(personId, forKey: .personId); try c.encode(text, forKey: .factText)
        try c.encode(active, forKey: .active); try c.encode(includeInPrompt, forKey: .includeInPrompt)
        try c.encodeIfPresent(TudasDate.format(createdAt), forKey: .createdAt)
    }
}

/// A person the owner told Boop about (`PersonResponse`, only what the page needs).
public struct PersonSummary: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var initial: String
    public var relationshipHu: String?
    public var facts: [PersonFact]
    /// What Atlas let go about them and can bring back (mezo-r36n9.485.52); empty while the server's switch is off.
    public var letGoFacts: [PersonFact]

    public init(id: String, name: String, initial: String? = nil, relationshipHu: String? = nil, facts: [PersonFact] = [],
                letGoFacts: [PersonFact] = []) {
        self.letGoFacts = letGoFacts
        self.id = id; self.name = name; self.initial = initial ?? String(name.prefix(1)).uppercased()
        self.relationshipHu = relationshipHu; self.facts = facts
    }
    enum Keys: String, CodingKey { case id, name, initial, relationshipHu, facts, letGoFacts }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.id) else { throw DecodingError.keyNotFound(Keys.id, .init(codingPath: [], debugDescription: "id")) }
        let name = c.str(.name) ?? ""
        self.init(id: id, name: name, initial: c.str(.initial), relationshipHu: c.str(.relationshipHu),
                  facts: (try? c.decodeIfPresent(LenientList<PersonFact>.self, forKey: .facts))??.items ?? [],
                  letGoFacts: (try? c.decodeIfPresent(LenientList<PersonFact>.self, forKey: .letGoFacts))??.items ?? [])
    }
}

/// „Így ismerlek” and the shelf groups (`GET /api/companion/portrait`).
public struct KnowledgePortrait: Codable, Equatable, Sendable {
    public struct Group: Codable, Equatable, Sendable {
        public let topic: String
        public let name: String
        public let art: String
        public let factIds: [String]
        public init(topic: String, name: String, art: String, factIds: [String]) {
            self.topic = topic; self.name = name; self.art = art; self.factIds = factIds
        }
    }
    public let text: String?
    public let groups: [Group]
    public let generatedAt: Date?

    public init(text: String?, groups: [Group] = [], generatedAt: Date? = nil) {
        self.text = text; self.groups = groups; self.generatedAt = generatedAt
    }
    enum Keys: String, CodingKey { case text, groups, generatedAt }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        let t = c.str(.text)?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.init(text: (t?.isEmpty ?? true) ? nil : t,
                  groups: (try? c.decodeIfPresent(LenientList<Group>.self, forKey: .groups))??.items ?? [],
                  generatedAt: c.date(.generatedAt))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encodeIfPresent(text, forKey: .text); try c.encode(groups, forKey: .groups)
        try c.encodeIfPresent(TudasDate.format(generatedAt), forKey: .generatedAt)
    }
}

/// Where and how often a fact was used in the last days (`GET /api/companion/fact/usage`).
public struct FactUsage: Codable, Equatable, Sendable {
    public struct Recent: Codable, Equatable, Sendable {
        public let date: String
        public let place: String
        public let question: String?
        public init(date: String, place: String, question: String? = nil) { self.date = date; self.place = place; self.question = question }
    }
    public let factId: String
    public let total: Int
    public let places: [String: Int]
    public let lastUsedAt: Date?
    public let recent: [Recent]

    public init(factId: String, total: Int, places: [String: Int], lastUsedAt: Date? = nil, recent: [Recent] = []) {
        self.factId = factId; self.total = total; self.places = places; self.lastUsedAt = lastUsedAt; self.recent = recent
    }
    enum Keys: String, CodingKey { case factId, total, places, lastUsedAt, recent }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(factId: c.str(.factId) ?? "", total: c.int(.total) ?? 0,
                  places: ((try? c.decodeIfPresent([String: Int].self, forKey: .places)) ?? nil) ?? [:],
                  lastUsedAt: c.date(.lastUsedAt),
                  recent: (try? c.decodeIfPresent(LenientList<Recent>.self, forKey: .recent))??.items ?? [])
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Keys.self)
        try c.encode(factId, forKey: .factId); try c.encode(total, forKey: .total); try c.encode(places, forKey: .places)
        try c.encodeIfPresent(TudasDate.format(lastUsedAt), forKey: .lastUsedAt); try c.encode(recent, forKey: .recent)
    }
}

/// Decodes the elements that decode and skips the rest — one bad row never empties a list.
struct LenientList<T: Decodable>: Decodable {
    let items: [T]
    /// Succeeds on any element without reading it, so a bad element is stepped over, never re-read forever.
    private struct Skip: Decodable { init(from decoder: Decoder) throws {} }
    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var out: [T] = []
        while !c.isAtEnd {
            if let v = try? c.decode(T.self) { out.append(v) } else { _ = try? c.decode(Skip.self) }
        }
        items = out
    }
}
