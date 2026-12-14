import Foundation

// Boop szakértői (mezo-r36n9.362) — lenient hand-written wires over `GET /api/character/szakertok[/today]`.
// Unknown card kinds are dropped, unknown experts draw Boop's own sky, missing optionals decode as nil.

private extension KeyedDecodingContainer {
    func str(_ k: Key) -> String? { (try? decodeIfPresent(String.self, forKey: k)) ?? nil }
    func int(_ k: Key) -> Int? { (try? decodeIfPresent(Int.self, forKey: k)) ?? nil }
    func bool(_ k: Key) -> Bool? { (try? decodeIfPresent(Bool.self, forKey: k)) ?? nil }
    func strings(_ k: Key) -> [String]? { (try? decodeIfPresent([String].self, forKey: k)) ?? nil }
    func bools(_ k: Key) -> [Bool]? { (try? decodeIfPresent([Bool].self, forKey: k)) ?? nil }
    func dbl(_ k: Key) -> Double? { (try? decodeIfPresent(Double.self, forKey: k)) ?? nil }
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
    /// „A kísérlet és a jóslat adatra vár” — no measured value has enough days yet (always the last card).
    case waiting = "WAITING"
    /// Monday only (mezo-r36n9.457): last week's weekly prediction closed and this week's new one, on one card.
    case weekly = "WEEKLY"
}

/// His answer to „Hasznos volt?” on a resolved weekly prediction.
public enum SzFeedback: String, Codable, Sendable { case up, down }

/// One half of the Monday `WEEKLY` card (`SzakertokWeeklyHalf`): last week's result or this week's prediction.
public struct SzWeeklyHalf: Codable, Equatable, Sendable {
    public var predictionId: String
    public var sentence: String?
    /// The threshold, „> 7”.
    public var value: String?
    /// „óra alvás · heti átlag”.
    public var metricLabel: String?
    /// Pending: „hétfő reggel kiderül”; resolved: „7,1 óra lett”.
    public var note: String?
    /// „múlt héten 6,9”.
    public var baseline: String?
    /// Resolved only: true = Bejött.
    public var hit: Bool?
    public var feedback: SzFeedback?
    public init(predictionId: String, sentence: String? = nil, value: String? = nil, metricLabel: String? = nil,
                note: String? = nil, baseline: String? = nil, hit: Bool? = nil, feedback: SzFeedback? = nil) {
        self.predictionId = predictionId; self.sentence = sentence; self.value = value; self.metricLabel = metricLabel
        self.note = note; self.baseline = baseline; self.hit = hit; self.feedback = feedback
    }
    enum Keys: String, CodingKey { case predictionId, sentence, value, metricLabel, note, baseline, hit, feedback }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.predictionId) else {
            throw DecodingError.dataCorruptedError(forKey: .predictionId, in: c, debugDescription: "half without id")
        }
        self.init(predictionId: id, sentence: c.str(.sentence), value: c.str(.value), metricLabel: c.str(.metricLabel),
                  note: c.str(.note), baseline: c.str(.baseline), hit: c.bool(.hit),
                  feedback: c.str(.feedback).flatMap(SzFeedback.init(rawValue:)))
    }
}

/// One measured value and on how many of the last 14 days it has data (`SzakertokDataMetric`).
public struct SzDataMetric: Codable, Equatable, Sendable, Identifiable {
    public var key: String
    /// „alvás”, „alvásminőség”, „energia”.
    public var label: String
    public var covered: Int
    public var id: String { key }
    public init(key: String, label: String, covered: Int) { self.key = key; self.label = label; self.covered = covered }
    enum Keys: String, CodingKey { case key, label, covered }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let key = c.str(.key) else {
            throw DecodingError.dataCorruptedError(forKey: .key, in: c, debugDescription: "metric without key")
        }
        self.init(key: key, label: c.str(.label) ?? key, covered: c.int(.covered) ?? 0)
    }

    /// „alvás: 14 napból 2, 4 kell” — the bar read as one sentence (VoiceOver).
    public func spoken(needed: Int) -> String { "\(label): 14 napból \(covered), \(needed) kell" }
}

/// How much data the experiments and predictions have to start from (`SzakertokDataStatus`).
public struct SzDataStatus: Codable, Equatable, Sendable {
    public var needed: Int
    public var waiting: Bool
    public var metrics: [SzDataMetric]
    public init(needed: Int, waiting: Bool, metrics: [SzDataMetric]) {
        self.needed = needed; self.waiting = waiting; self.metrics = metrics
    }
    enum Keys: String, CodingKey { case needed, waiting, metrics }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let needed = c.int(.needed) else {
            throw DecodingError.dataCorruptedError(forKey: .needed, in: c, debugDescription: "status without needed")
        }
        self.init(needed: needed, waiting: c.bool(.waiting) ?? false,
                  metrics: (try? c.decodeIfPresent(LenientList<SzDataMetric>.self, forKey: .metrics))??.items ?? [])
    }

    /// The most days any value has.
    public var best: Int { metrics.map(\.covered).max() ?? 0 }

    /// „Adatra vár: két hétből 4 nap kell, most 2.” — the calm line on the page.
    public var line: String { "Adatra vár: két hétből \(needed) nap kell, most \(best)." }
}

/// One day of an experiment's dots.
public enum SzDayState: String, Codable, Sendable {
    case done, missed, pending, future, open
}

/// The missing measurement of a tick card (`SzakertokAsk`): the day after the ticked day has no value for the
/// experiment's measured value, so the card asks for it with one tap (owner answer 2026-12-10).
public struct SzAskData: Codable, Equatable, Sendable {
    public enum Input: String, Codable, Sendable { case scale, hours }
    /// `sleep_quality`, `energy` or `sleep_avg`.
    public var metric: String
    /// The question, e.g. „Milyen volt az alvásod minősége?”
    public var label: String
    public var input: Input
    /// The day the value belongs to.
    public var day: String

    public init(metric: String, label: String, input: Input, day: String) {
        self.metric = metric; self.label = label; self.input = input; self.day = day
    }

    enum Keys: String, CodingKey { case metric, label, input, day }
    /// Throws when the ask is unreadable, so the card simply shows no extra row.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let metric = c.str(.metric), let label = c.str(.label) else {
            throw DecodingError.dataCorruptedError(forKey: .metric, in: c, debugDescription: "ask without metric or label")
        }
        self.init(metric: metric, label: label, input: c.str(.input).flatMap(Input.init(rawValue:)) ?? .scale,
                  day: c.str(.day) ?? "")
    }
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
    /// One extra line: a new prediction's deadline („Holnapután reggel kiderül.”) or a result's measured value („mért: 6,1 óra”).
    public var note: String?
    public var days: [SzDayState]?
    public var dayIndex: Int?
    public var totalDays: Int?
    public var recent: [Bool]?
    public var total: Int?
    public var hits: Int?
    public var verdict: String?
    public var canExtend: Bool?
    /// A tick card's extra one-tap row for the missing measurement; nil when the value is there.
    public var ask: SzAskData?
    /// A waiting card's per-value coverage.
    public var dataStatus: SzDataStatus?
    /// WAITING only: enough data — the first experiment and prediction arrive with the next morning job (`value` is the
    /// headline then). An older server leaves it out (false).
    public var ready: Bool
    /// WEEKLY only: last week's closed weekly prediction and this week's new one; `more` = other weekly ones this week.
    public var result: SzWeeklyHalf?
    public var prediction: SzWeeklyHalf?
    public var more: Int?

    public init(kind: SzKind, expertKey: String, answered: Bool = false, claimId: String? = nil, experimentId: String? = nil,
                predictionId: String? = nil, title: String? = nil, body: String? = nil, value: String? = nil,
                metricLabel: String? = nil, days: [SzDayState]? = nil, dayIndex: Int? = nil, totalDays: Int? = nil,
                recent: [Bool]? = nil, total: Int? = nil, hits: Int? = nil, verdict: String? = nil, canExtend: Bool? = nil,
                ask: SzAskData? = nil, note: String? = nil, dataStatus: SzDataStatus? = nil, ready: Bool = false,
                result: SzWeeklyHalf? = nil, prediction: SzWeeklyHalf? = nil, more: Int? = nil) {
        self.ready = ready; self.result = result; self.prediction = prediction; self.more = more
        self.kind = kind; self.expertKey = expertKey; self.answered = answered; self.claimId = claimId
        self.experimentId = experimentId; self.predictionId = predictionId; self.title = title; self.body = body
        self.value = value; self.metricLabel = metricLabel; self.days = days; self.dayIndex = dayIndex
        self.totalDays = totalDays; self.recent = recent; self.total = total; self.hits = hits
        self.verdict = verdict; self.canExtend = canExtend; self.ask = ask; self.note = note; self.dataStatus = dataStatus
    }

    public var expert: SzExpertKey { SzExpertKey(wire: expertKey) }
    public var id: String { "\(kind.rawValue)|\(claimId ?? experimentId ?? predictionId ?? expertKey)" }

    enum Keys: String, CodingKey {
        case kind, expertKey, answered, claimId, experimentId, predictionId, title, body, value, metricLabel, days
        case dayIndex, totalDays, recent, total, hits, verdict, canExtend, ask, note, dataStatus, ready
        case result, prediction, more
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
                  verdict: c.str(.verdict), canExtend: c.bool(.canExtend),
                  ask: (try? c.decodeIfPresent(SzAskData.self, forKey: .ask)) ?? nil, note: c.str(.note),
                  dataStatus: (try? c.decodeIfPresent(SzDataStatus.self, forKey: .dataStatus)) ?? nil,
                  ready: c.bool(.ready) ?? false,
                  result: (try? c.decodeIfPresent(SzWeeklyHalf.self, forKey: .result)) ?? nil,
                  prediction: (try? c.decodeIfPresent(SzWeeklyHalf.self, forKey: .prediction)) ?? nil,
                  more: c.int(.more))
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

/// An experiment as the page lists it (`SzakertokExperiment`).
public struct SzExperimentData: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var expertKey: String
    public var title: String
    public var hypothesis: String?
    public var askText: String?
    public var metricLabel: String?
    public var status: String?
    public var dayIndex: Int?
    public var totalDays: Int
    public var days: [SzDayState]
    public var verdict: String?
    public var outcome: String?
    public var decision: String?
    public var canExtend: Bool
    /// The measured mean on the Igen / Nem days of a closed experiment (nil when too few days were measured).
    public var yesMean: Double?
    public var noMean: Double?
    public var expert: SzExpertKey { SzExpertKey(wire: expertKey) }
    enum Keys: String, CodingKey {
        case id, expertKey, title, hypothesis, askText, metricLabel, status, dayIndex, totalDays, days, verdict, outcome
        case decision, canExtend, yesMean, noMean
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.id) else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "experiment without id")
        }
        self.id = id; expertKey = c.str(.expertKey) ?? "boop"; title = c.str(.title) ?? ""
        hypothesis = c.str(.hypothesis); askText = c.str(.askText)
        metricLabel = c.str(.metricLabel); status = c.str(.status); dayIndex = c.int(.dayIndex)
        totalDays = c.int(.totalDays) ?? 14
        days = (c.strings(.days) ?? []).map { SzDayState(rawValue: $0) ?? .future }
        verdict = c.str(.verdict); outcome = c.str(.outcome); decision = c.str(.decision)
        canExtend = c.bool(.canExtend) ?? false
        yesMean = c.dbl(.yesMean); noMean = c.dbl(.noMean)
    }
    public init(id: String, expertKey: String, title: String, totalDays: Int = 14, days: [SzDayState] = [],
                metricLabel: String? = nil, status: String? = nil, dayIndex: Int? = nil, verdict: String? = nil,
                outcome: String? = nil, decision: String? = nil, canExtend: Bool = false, yesMean: Double? = nil,
                noMean: Double? = nil) {
        self.yesMean = yesMean; self.noMean = noMean
        self.id = id; self.expertKey = expertKey; self.title = title; self.totalDays = totalDays; self.days = days
        self.metricLabel = metricLabel; self.status = status; self.dayIndex = dayIndex; self.verdict = verdict
        self.outcome = outcome; self.decision = decision; self.canExtend = canExtend
    }
}

/// One expert prediction as the page lists it (`SzakertokPrediction`): pending ones first, then the resolved ones.
public struct SzPredictionData: Codable, Equatable, Sendable, Identifiable {
    public enum Status: String, Codable, Sendable { case pending, hit, miss }
    public var id: String
    public var expertKey: String
    public var status: Status
    public var sentence: String?
    /// The threshold, „< 6,5”.
    public var value: String?
    /// What the threshold counts, „óra alvás”.
    public var metricLabel: String?
    /// Pending: when it turns out; resolved: what was measured.
    public var note: String?
    /// Boop's weekly prediction (mezo-r36n9.457) rather than an expert's daily one.
    public var weekly: Bool
    /// Weekly only: last week's value, „múlt héten 6,9”.
    public var baseline: String?
    /// Weekly, resolved only: his „Hasznos volt?” answer.
    public var feedback: SzFeedback?
    public var expert: SzExpertKey { SzExpertKey(wire: expertKey) }
    public init(id: String, expertKey: String, status: Status, sentence: String? = nil, value: String? = nil,
                metricLabel: String? = nil, note: String? = nil, weekly: Bool = false, baseline: String? = nil,
                feedback: SzFeedback? = nil) {
        self.id = id; self.expertKey = expertKey; self.status = status; self.sentence = sentence; self.value = value
        self.metricLabel = metricLabel; self.note = note; self.weekly = weekly; self.baseline = baseline
        self.feedback = feedback
    }
    enum Keys: String, CodingKey { case id, expertKey, status, sentence, value, metricLabel, note, weekly, baseline, feedback }
    /// Throws for a missing id or an unknown status, so the list reader drops the item.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        guard let id = c.str(.id), let status = c.str(.status).flatMap(Status.init(rawValue:)) else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "prediction without id or status")
        }
        self.init(id: id, expertKey: c.str(.expertKey) ?? "boop", status: status, sentence: c.str(.sentence),
                  value: c.str(.value), metricLabel: c.str(.metricLabel), note: c.str(.note),
                  weekly: c.bool(.weekly) ?? false, baseline: c.str(.baseline),
                  feedback: c.str(.feedback).flatMap(SzFeedback.init(rawValue:)))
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
    /// How much measured data the experiments and predictions have; nil from an older server.
    public var dataStatus: SzDataStatus?
    /// Pending predictions, then the last resolved ones; empty from an older server.
    public var predictions: [SzPredictionData]

    public init(available: Bool = false, experts: [String] = [], opinionCount: Int = 0, running: SzExperimentData? = nil,
                closed: [SzExperimentData] = [], records: [SzRecordData] = [], opinions: [SzOpinionData] = [],
                dataStatus: SzDataStatus? = nil, predictions: [SzPredictionData] = []) {
        self.predictions = predictions
        self.available = available; self.experts = experts; self.opinionCount = opinionCount; self.running = running
        self.closed = closed; self.records = records; self.opinions = opinions; self.dataStatus = dataStatus
    }

    enum Keys: String, CodingKey { case available, experts, opinionCount, running, closed, records, opinions, dataStatus, predictions }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        self.init(available: c.bool(.available) ?? false, experts: c.strings(.experts) ?? [],
                  opinionCount: c.int(.opinionCount) ?? 0,
                  running: (try? c.decodeIfPresent(SzExperimentData.self, forKey: .running)) ?? nil,
                  closed: (try? c.decodeIfPresent(LenientList<SzExperimentData>.self, forKey: .closed))??.items ?? [],
                  records: (try? c.decodeIfPresent(LenientList<SzRecordData>.self, forKey: .records))??.items ?? [],
                  opinions: (try? c.decodeIfPresent(LenientList<SzOpinionData>.self, forKey: .opinions))??.items ?? [],
                  dataStatus: (try? c.decodeIfPresent(SzDataStatus.self, forKey: .dataStatus)) ?? nil,
                  predictions: (try? c.decodeIfPresent(LenientList<SzPredictionData>.self, forKey: .predictions))??.items ?? [])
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

/// What he decides about an experiment: take an offer, drop it, keep or drop a finished one, extend a „kevés adat”.
public enum SzDecision: String, Codable, Sendable {
    case accept, dismiss, keep, drop, extend
}

/// `OutboxKind.szakertokAnswer`: one answer waiting for the net. `action` is `claim` (value = the feedback kind),
/// `tick` (ref = experiment, day = the ticked day, value `yes`/`no`), `measure` (ref = experiment, day = the ticked
/// day, value = the number) or `decide` (ref = experiment, value = a `SzDecision`).
public struct SzakertokAnswerPayload: Codable, Equatable, Sendable {
    public var action: String
    public var ref: String
    public var value: String
    public var day: String?
    public init(action: String, ref: String, value: String, day: String? = nil) {
        self.action = action; self.ref = ref; self.value = value; self.day = day
    }
}
