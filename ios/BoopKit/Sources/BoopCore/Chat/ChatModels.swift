import Foundation

// The chat of "Az egy AI" slice 1 (mezo-r36n9.18): what one conversation with Boop shows — the answer, what Boop looked
// up, what it remembered, what it knows about him that bears on the question, suggested next questions, his reaction.
// The wire types decode leniently (every field optional, enums as plain strings), so an answer from an older server, a
// web-era conversation or a value the server adds later never breaks the chat.

/// How Boop should answer: decide by itself, think it through, or answer fast.
public enum ChatMode: String, Codable, CaseIterable, Sendable {
    case adaptive, thinking, fast
}

/// His reaction to one answer.
public enum ChatReaction: String, Codable, Sendable, CaseIterable {
    case up, neutral, down
}

/// One look-up behind an answer ("Utánanézett").
public struct ChatSource: Equatable, Sendable, Codable {
    public let title: String
    public let why: String
    public let got: String
    /// The area the look-up belongs to (`sleep`, `food`, `training`, `calendar`, `body`, `plan`, `data`) — picks its icon.
    public let domain: String
    public let failed: Bool
    public init(title: String, why: String, got: String, domain: String, failed: Bool) {
        self.title = title; self.why = why; self.got = got; self.domain = domain; self.failed = failed
    }
}

/// One memory Boop worked from ("Emlékek").
public struct ChatMemory: Equatable, Identifiable, Sendable, Codable {
    public let id: String
    public let kind: String
    public let label: String
    public let gist: String
    public let occurredOn: String?
    /// 0–100.
    public let match: Int
    public let runId: String?
    public let resultId: String?
    public var hidden: Bool
    /// Whether the answer built on it (mezo-r36n9.371): true / false once the server's check is done, nil before
    /// (and on older answers) — optional so older saved conversations still load.
    public var used: Bool?
    public init(id: String, kind: String, label: String, gist: String, occurredOn: String?, match: Int,
                runId: String?, resultId: String?, hidden: Bool = false, used: Bool? = nil) {
        self.id = id; self.kind = kind; self.label = label; self.gist = gist; self.occurredOn = occurredOn
        self.match = match; self.runId = runId; self.resultId = resultId; self.hidden = hidden; self.used = used
    }
    /// „Nem ide illik” can be sent only for a memory the memory platform served (it has a run and a result).
    public var canHide: Bool { runId != nil && resultId != nil }
}

/// One bubble of a conversation.
public struct ChatMessage: Equatable, Identifiable, Sendable, Codable {
    public enum State: String, Equatable, Sendable, Codable {
        case shown
        /// Boop's answer arriving word by word.
        case streaming
        /// His question waits on the phone for the net.
        case queued
        /// The question did not go out, or the answer broke off: *Újra*.
        case failed
    }
    public let id: String
    public let mine: Bool
    public var text: String
    public var sources: [ChatSource]
    public var memories: [ChatMemory]
    public var facts: [String]
    /// Each fact's topic (`health`, `train`, `fuel`, `life`, or empty), parallel to `facts` (mezo-r36n9.360) —
    /// optional so older saved conversations still load.
    public var factTopics: [String]?
    /// The experts' short verdicts the answer drew on (decision #222, mezo-r36n9.321) — optional so older saved
    /// conversations still load.
    public var councilLines: [ChatCouncilLine]?
    public var followUps: [String]
    public var reaction: ChatReaction?
    public var degraded: Bool
    /// On an answer: the question it answers — what the turn memory ("Megjegyeztem") is asked about.
    public var turnUserMessageId: String?
    public var state: State
    /// On a question: the server ids of the photos sent with it (optional so older saved conversations still load).
    public var photoIds: [String]?
    /// On a question: the file sent with it (mezo-r36n9.314); a `local-file-` id until it is uploaded.
    public var file: ChatFileRef?
    /// The server's after-answer check of what the answer built on (mezo-r36n9.371): `pending`, `done`, `failed`,
    /// `skipped`, or nil on older answers.
    public var attribution: String?
    /// mezo-r36n9.458: why a failed question failed, when it is worth saying (the AI cost fuse); nil = the retry line.
    public var failureNote: String?
    /// Boop's action cards under the answer (mezo-r36n9.407) — optional so older saved conversations still load.
    public var actionCards: [ChatAction]?
    /// The smart model made this answer (mezo-r36n9.458, D7) — stored optional so older saved conversations still load.
    public var servedSmart: Bool?
    /// The tiny smart-model mark shows on this answer.
    public var smartModel: Bool { servedSmart ?? false }
    /// mezo-r36n9.458: a quick answer standing in for a deep one carries what „Mélyebben” costs (credit tenths).
    public var deeperPriceTenths: Int?
    public init(id: String, mine: Bool, text: String, sources: [ChatSource] = [], memories: [ChatMemory] = [],
                facts: [String] = [], factTopics: [String] = [], council: [ChatCouncilLine] = [], followUps: [String] = [],
                reaction: ChatReaction? = nil, degraded: Bool = false,
                turnUserMessageId: String? = nil, state: State = .shown, photoIds: [String] = [], file: ChatFileRef? = nil,
                attribution: String? = nil, actions: [ChatAction] = [], smartModel: Bool = false,
                deeperPriceTenths: Int? = nil) {
        actionCards = actions.isEmpty ? nil : actions
        servedSmart = smartModel ? true : nil
        self.deeperPriceTenths = deeperPriceTenths
        self.file = file; self.attribution = attribution
        self.id = id; self.mine = mine; self.text = text; self.sources = sources; self.memories = memories
        self.facts = facts; self.factTopics = factTopics.isEmpty ? nil : factTopics; self.councilLines = council.isEmpty ? nil : council; self.followUps = followUps; self.reaction = reaction; self.degraded = degraded
        self.turnUserMessageId = turnUserMessageId; self.state = state; self.photoIds = photoIds.isEmpty ? nil : photoIds
    }
    /// The cards this version can draw, in order.
    public var actions: [ChatAction] { (actionCards ?? []).filter { $0.kind != nil } }
    /// The photos sent with this question (empty when none).
    public var photos: [String] { photoIds ?? [] }
    /// The experts' verdicts behind this answer (empty when none).
    public var council: [ChatCouncilLine] { councilLines ?? [] }
    public var visibleMemories: [ChatMemory] { memories.filter { !$0.hidden } }
    /// An answer from before the check existed: shown as it always was (one list, today's caption).
    public var isLegacy: Bool { attribution == nil }
    /// The check is done: the memories split into „Erre építettem” and „Ezeket is megkaptam”.
    public var isAttributed: Bool { attribution == "done" }
    /// The check still runs: the app keeps asking for the answer.
    public var attributionPending: Bool { attribution == "pending" }
    /// „Erre építettem”: the memories the answer built on.
    public var builtOnMemories: [ChatMemory] { visibleMemories.filter { $0.used == true } }
    /// „Ezeket is megkaptam”: the memories Boop was given but did not build on (every one until the check is done).
    public var receivedMemories: [ChatMemory] { visibleMemories.filter { $0.used != true } }
    /// mezo-r36n9.388: while the check runs both bubbles show with the answer, a spinner standing for the count.
    public var countsPending: Bool { attributionPending }
    /// The „Tudom rólad” facts: counting while the check runs (which facts it will name is not known yet, so the
    /// bubble leaves again when none was used), then only the ones the answer used (or every one on an older answer).
    public var showsFacts: Bool { attributionPending || (!facts.isEmpty && (isAttributed || isLegacy)) }
    /// The „Emlékek” bubble: whenever Boop was given memories — counting while the check runs.
    public var showsMemories: Bool { !visibleMemories.isEmpty || memories.contains(where: \.hidden) }
    /// The „Emlékek” bubble's count: what the answer built on once the check is done, else every offered memory.
    public var memoryCount: Int { isAttributed ? builtOnMemories.count : visibleMemories.count }
}

/// One expert's short verdict behind an answer (decision #222): who says it and what.
public struct ChatCouncilLine: Equatable, Sendable, Codable {
    public let expert: String
    public let verdict: String
    public init(expert: String, verdict: String) { self.expert = expert; self.verdict = verdict }
}

/// One conversation in the list.
public struct ChatThread: Equatable, Identifiable, Sendable, Codable {
    public let id: String
    public var title: String
    /// The day's own conversation (one per day, not deletable).
    public let daily: Bool
    /// Started in the retired web app.
    public let web: Bool
    public var lastAt: Date
    public init(id: String, title: String, daily: Bool, web: Bool, lastAt: Date) {
        self.id = id; self.title = title; self.daily = daily; self.web = web; self.lastAt = lastAt
    }
}

// MARK: - Wire

/// `MessageResponse`, lenient.
struct ChatWireMessage: Decodable, Sendable {
    struct Tool: Decodable, Sendable { let name: String?; let why: String?; let outcome: String?; let failed: Bool? }
    struct Recalled: Decodable, Sendable {
        let occurredOn: String?; let kind: String?; let label: String?; let gist: String?; let similarity: Double?
        let retrievalRunId: String?; let retrievalResultId: String?; let memoryItemId: String?
        let used: Bool?
    }
    let id: String
    let role: String?
    let content: String?
    let tools: [Tool]?
    let recalled: [Recalled]?
    let followUps: [String]?
    let degraded: Bool?
    let turnUserMessageId: String?
    let photoIds: [String]?
    let attribution: String?
    struct File: Decodable, Sendable { let id: String; let name: String?; let pages: Int? }
    let file: File?
    let actions: [ChatWireAction]?
    let smartModel: Bool?
    let deeperPriceTenths: Int?
}

/// `ConversationResponse`, lenient.
struct ChatWireConversation: Decodable, Sendable {
    let id: String
    let title: String?
    let startedAt: Date?
    let lastMessageAt: Date?
    let channel: String?
    let daily: Bool?
}

enum ChatMapping {
    /// The Hungarian name and area of each look-up the server can make; anything else is „Adatok”.
    static let tools: [String: (title: String, domain: String)] = [
        "get_wearable": ("Alvás és pulzus", "sleep"), "get_recovery": ("Regeneráció", "sleep"),
        "get_fuel_log": ("Étkezés", "food"), "get_recipes": ("Receptek", "food"), "get_pantry": ("Kamra", "food"),
        "get_training_log": ("Edzésnapló", "training"), "get_training_plan": ("Edzésterv", "training"),
        "get_exercise_records": ("Csúcsok", "training"), "get_calendar": ("Naptár", "calendar"),
        "get_capacity": ("Napi terhelés", "calendar"), "get_weight_log": ("Testsúly", "body"),
        "get_weight_trend": ("Testsúly trend", "body"), "get_goal": ("Cél", "plan"), "get_season": ("Rutin", "plan"),
        "get_protocol": ("Protokoll", "plan"), "get_daily_practice": ("Napi gyakorlat", "plan"),
        "get_insights": ("Felismerések", "data"), "get_medication": ("Étrend-kiegészítők", "body"),
        "get_conversation_history": ("Korábbi beszélgetés", "data"), "read_fact_history": ("Korábbi változatok", "data"), "get_personal_context": ("Rólad", "data"),
        "get_life_goals": ("Életcélok", "plan"), "search_personal_memory": ("Emlékeim", "memory"),
    ]

    /// `get_wearable(days=7)` → `get_wearable`.
    static func toolKey(_ label: String) -> String {
        String(label.prefix { $0 != "(" }).trimmingCharacters(in: .whitespaces)
    }

    static func source(_ t: ChatWireMessage.Tool) -> ChatSource {
        let key = toolKey(t.name ?? "")
        let known = tools[key]
        return ChatSource(title: known?.title ?? "Adatok", why: t.why ?? "", got: t.outcome ?? "",
                          domain: known?.domain ?? "data", failed: t.failed ?? false)
    }

    static func message(_ w: ChatWireMessage) -> ChatMessage {
        let recalled = w.recalled ?? []
        let memories = recalled.enumerated().compactMap { i, r -> ChatMemory? in
            let kind = r.kind ?? ""
            guard kind != "knowledge_fact", kind != "person", kind != "council_claim" else { return nil }
            return ChatMemory(id: r.retrievalResultId ?? r.memoryItemId ?? "\(w.id)-\(i)", kind: kind,
                              label: r.label ?? "Emlék", gist: r.gist ?? "", occurredOn: r.occurredOn,
                              match: Int(((r.similarity ?? 0) * 100).rounded()),
                              runId: r.retrievalRunId, resultId: r.retrievalResultId, used: r.used)
        }
        let factItems = recalled.filter { $0.kind == "knowledge_fact" && $0.gist != nil }
        let facts = factItems.compactMap(\.gist)
        let factTopics = factItems.map { $0.label ?? "" }
        let council = recalled.filter { $0.kind == "council_claim" }.compactMap { r -> ChatCouncilLine? in
            guard let gist = r.gist, !gist.isEmpty else { return nil }
            return ChatCouncilLine(expert: r.label ?? "Szakértő", verdict: gist)
        }
        return ChatMessage(id: w.id, mine: w.role == "user", text: w.content ?? "",
                           sources: (w.tools ?? []).map(source), memories: memories, facts: facts, factTopics: factTopics, council: council,
                           followUps: Array((w.followUps ?? []).prefix(3)), degraded: w.degraded ?? false,
                           turnUserMessageId: w.turnUserMessageId, photoIds: Array((w.photoIds ?? []).prefix(4)),
                           file: w.file.map { ChatFileRef(id: $0.id, name: $0.name ?? "fájl", pages: $0.pages) },
                           attribution: w.attribution, actions: (w.actions ?? []).compactMap(\.action),
                           smartModel: w.smartModel ?? false, deeperPriceTenths: w.deeperPriceTenths)
    }

    static func thread(_ c: ChatWireConversation) -> ChatThread {
        let daily = c.daily ?? false
        return ChatThread(id: c.id, title: c.title ?? "Beszélgetés", daily: daily, web: c.channel != "boop",
                          lastAt: c.lastMessageAt ?? c.startedAt ?? .distantPast)
    }

    /// A new thread's title: the first 40 characters of its first question.
    static func threadTitle(_ question: String) -> String {
        let t = question.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.count <= 40 ? t : String(t.prefix(40)).trimmingCharacters(in: .whitespaces) + "…"
    }
}
