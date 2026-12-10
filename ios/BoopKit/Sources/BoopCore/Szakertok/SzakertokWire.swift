import Foundation

// Boop szakértői (mezo-r36n9.362) — lenient hand-written wires over `GET /api/character/szakertok[/today]`.
// Unknown card kinds are dropped, unknown experts draw Boop's own sky, missing optionals decode as nil.

private extension KeyedDecodingContainer {
    func str(_ k: Key) -> String? { (try? decodeIfPresent(String.self, forKey: k)) ?? nil }
    func int(_ k: Key) -> Int? { (try? decodeIfPresent(Int.self, forKey: k)) ?? nil }
    func bool(_ k: Key) -> Bool? { (try? decodeIfPresent(Bool.self, forKey: k)) ?? nil }
    func strings(_ k: Key) -> [String]? { (try? decodeIfPresent([String].self, forKey: k)) ?? nil }
    func bools(_ k: Key) -> [Bool]? { (try? decodeIfPresent([Bool].self, forKey: k)) ?? nil }
}

/// The experts Boop names. `boop` is Boop's own voice (the quiet fallback, an unknown key).
public enum SzExpertKey: String, CaseIterable, Sendable, Codable, Identifiable {
    public var id: String { rawValue }
    case edzo, szomnologus, taplalkozo, pszichologus, doki, drill, antropologus, boop

    public init(wire: String?) { self = wire.flatMap(SzExpertKey.init(rawValue:)) ?? .boop }
}

/// What a card is. Kinds of later slices are decoded already; the app draws the ones it knows.
public enum SzKind: String, Codable, Sendable {
    case tick = "TICK", experimentResult = "EXPERIMENT_RESULT", predictionResult = "PREDICTION_RESULT"
    case experimentOffer = "EXPERIMENT_OFFER", predictionNew = "PREDICTION_NEW", confirm = "CONFIRM", record = "RECORD"
}

/// One day of an experiment's dots.
public enum SzDayState: String, Codable, Sendable {
    case done, missed, pending, future, open
}

/// One card of the Ma row (`SzakertokCard`).
public struct SzCardData: Codable, Equatable, Sendable, Identifiable {
    public var kind: SzKind
    public var expertKey: String
    /// The owner already answered it today (flipped at once when he taps, kept in the cache).
    public var answered: Bool
    public var claimId: String?
    public var experimentId: String?
    public var predictionId: String?
    public var title: String?
    public var body: String?
    public var value: String?
    public var metricLabel: String?
    public var days: [SzDayState]?
    public var dayIndex: Int?
    public var totalDays: Int?
    public var recent: [Bool]?
    public var total: Int?
    public var hits: Int?
    public var verdict: String?
    public var canExtend: Bool?

    public init(kind: SzKind, expertKey: String, answered: Bool = false, claimId: String? = nil, experimentId: String? = nil,
                predictionId: String? = nil, title: String? = nil, body: String? = nil, value: String? = nil,
                metricLabel: String? = nil, days: [SzDayState]? = nil, dayIndex: Int? = nil, totalDays: Int? = nil,
                recent: [Bool]? = nil, total: Int? = nil, hits: Int? = nil, verdict: String? = nil, canExtend: Bool? = nil) {
        self.kind = kind; self.expertKey = expertKey; self.answered = answered; self.claimId = claimId
        self.experimentId = experimentId; self.predictionId = predictionId; self.title = title; self.body = body
        self.value = value; self.metricLabel = metricLabel; self.days = days; self.dayIndex = dayIndex
        self.totalDays = totalDays; self.recent = recent; self.total = total; self.hits = hits
        self.verdict = verdict; self.canExtend = canExtend
    }

    public var expert: SzExpertKey { SzExpertKey(wire: expertKey) }
    public var id: String { "\(kind.rawValue)|\(claimId ?? experimentId ?? predictionId ?? expertKey)" }

    enum Keys: String, CodingKey {
        case kind, expertKey, answered, claimId, experimentId, predictionId, title, body, value, metricLabel, days
        case dayIndex, totalDays, recent, total, hits, verdict, canExtend
    }

    /// Throws for a kind this build does not know, so the list reader drops the card.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let kind = c.str(.kind).flatMap(SzKind.init(rawValue:)) else {
            throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "unknown card kind")
        }
        self.init(kind: kind, expertKey: c.str(.expertKey) ?? "boop", answered: c.bool(.answered) ?? false,
                  claimId: c.str(.claimId), experimentId: c.str(.experimentId), predictionId: c.str(.predictionId),
                  title: c.str(.title), body: c.str(.body), value: c.str(.value), metricLabel: c.str(.metricLabel),
                  days: c.strings(.days)?.map { SzDayState(rawValue: $0) ?? .future }, dayIndex: c.int(.dayIndex),
                  totalDays: c.int(.totalDays), recent: c.bools(.recent), total: c.int(.total), hits: c.int(.hits),
                  verdict: c.str(.verdict), canExtend: c.bool(.canExtend))
    }
}

/// `GET /api/character/szakertok/today`.
public struct SzakertokToday: Codable, Equatable, Sendable {
    public var available: Bool
    public var day: String
    public var cards: [SzCardData]

    public init(available: Bool, day: String, cards: [SzCardData]) {
        self.available = available; self.day = day; self.cards = cards
    }

    enum Keys: String, CodingKey { case available, day, cards }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(available: c.bool(.available) ?? false, day: c.str(.day) ?? "",
                  cards: (try? c.decodeIfPresent(LenientList<SzCardData>.self, forKey: .cards))??.items ?? [])
    }
}

/// An expert's opinion about the owner (`SzakertokOpinion`).
public struct SzOpinionData: Codable, Equatable, Sendable, Identifiable {
    public var claimId: String
    public var expertKey: String
    public var text: String
    public var id: String { claimId }
    public var expert: SzExpertKey { SzExpertKey(wire: expertKey) }
    public init(claimId: String, expertKey: String, text: String) {
        self.claimId = claimId; self.expertKey = expertKey; self.text = text
    }
    enum Keys: String, CodingKey { case claimId, expertKey, text }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.claimId), let text = c.str(.text) else {
            throw DecodingError.dataCorruptedError(forKey: .claimId, in: c, debugDescription: "opinion without id or text")
        }
        self.init(claimId: id, expertKey: c.str(.expertKey) ?? "boop", text: text)
    }
}

/// One expert's prediction record (`SzakertokRecord`); the percentage only exists from 10 resolved predictions.
public struct SzRecordData: Codable, Equatable, Sendable, Identifiable {
    public var expertKey: String
    public var total: Int
    public var hits: Int
    public var percent: Int?
    public var recent: [Bool]
    public var id: String { expertKey }
    public var expert: SzExpertKey { SzExpertKey(wire: expertKey) }
    public init(expertKey: String, total: Int, hits: Int, percent: Int? = nil, recent: [Bool] = []) {
        self.expertKey = expertKey; self.total = total; self.hits = hits; self.percent = percent; self.recent = recent
    }
    enum Keys: String, CodingKey { case expertKey, total, hits, percent, recent }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(expertKey: c.str(.expertKey) ?? "boop", total: c.int(.total) ?? 0, hits: c.int(.hits) ?? 0,
                  percent: c.int(.percent), recent: c.bools(.recent) ?? [])
    }
}

/// An experiment as the page lists it (`SzakertokExperiment`) — filled from S2 on.
public struct SzExperimentData: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var expertKey: String
    public var title: String
    public var metricLabel: String?
    public var status: String?
    public var dayIndex: Int?
    public var totalDays: Int
    public var days: [SzDayState]
    public var verdict: String?
    public var decision: String?
    public var expert: SzExpertKey { SzExpertKey(wire: expertKey) }
    enum Keys: String, CodingKey { case id, expertKey, title, metricLabel, status, dayIndex, totalDays, days, verdict, decision }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.id) else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "experiment without id")
        }
        self.id = id; expertKey = c.str(.expertKey) ?? "boop"; title = c.str(.title) ?? ""
        metricLabel = c.str(.metricLabel); status = c.str(.status); dayIndex = c.int(.dayIndex)
        totalDays = c.int(.totalDays) ?? 14
        days = (c.strings(.days) ?? []).map { SzDayState(rawValue: $0) ?? .future }
        verdict = c.str(.verdict); decision = c.str(.decision)
    }
}

/// `GET /api/character/szakertok` — the „Boop szakértői” page.
public struct SzakertokPageData: Codable, Equatable, Sendable {
    public var available: Bool
    public var experts: [String]
    public var opinionCount: Int
    public var running: SzExperimentData?
    public var closed: [SzExperimentData]
    public var records: [SzRecordData]
    public var opinions: [SzOpinionData]

    public init(available: Bool = false, experts: [String] = [], opinionCount: Int = 0, running: SzExperimentData? = nil,
                closed: [SzExperimentData] = [], records: [SzRecordData] = [], opinions: [SzOpinionData] = []) {
        self.available = available; self.experts = experts; self.opinionCount = opinionCount; self.running = running
        self.closed = closed; self.records = records; self.opinions = opinions
    }

    enum Keys: String, CodingKey { case available, experts, opinionCount, running, closed, records, opinions }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(available: c.bool(.available) ?? false, experts: c.strings(.experts) ?? [],
                  opinionCount: c.int(.opinionCount) ?? 0,
                  running: (try? c.decodeIfPresent(SzExperimentData.self, forKey: .running)) ?? nil,
                  closed: (try? c.decodeIfPresent(LenientList<SzExperimentData>.self, forKey: .closed))??.items ?? [],
                  records: (try? c.decodeIfPresent(LenientList<SzRecordData>.self, forKey: .records))??.items ?? [],
                  opinions: (try? c.decodeIfPresent(LenientList<SzOpinionData>.self, forKey: .opinions))??.items ?? [])
    }
}

/// The three answers to an opinion.
public enum SzAnswer: String, Codable, Sendable {
    case talal, nemIgaz, nemTudom
    /// The server's feedback kind.
    public var wire: String {
        switch self { case .talal: "TALAL"; case .nemIgaz: "NEM_IGAZ"; case .nemTudom: "NEM_TUDOM" }
    }
}

/// `OutboxKind.szakertokAnswer`: one answer waiting for the net. `action` is `claim` (S1); S2 adds `tick` and `decide`.
public struct SzakertokAnswerPayload: Codable, Equatable, Sendable {
    public var action: String
    public var ref: String
    public var value: String
    public var day: String?
    public init(action: String, ref: String, value: String, day: String? = nil) {
        self.action = action; self.ref = ref; self.value = value; self.day = day
    }
}
