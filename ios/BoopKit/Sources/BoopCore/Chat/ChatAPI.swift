import Foundation
import HTTPTypes

/// Every chat call the app makes besides the streamed answer, as replaceable closures (tests and previews script them).
/// The real ones (`ChatAPI.live`) decode by hand over `RawJSONClient`, leniently.
public struct ChatAPI: Sendable {
    public var threads: @Sendable () async throws -> [ChatThread]
    /// A Boop conversation: `title == nil` is the day's own one, a title makes a separate thread.
    public var create: @Sendable (_ title: String?) async throws -> ChatThread
    public var messages: @Sendable (_ threadId: String) async throws -> [ChatMessage]
    /// Sync answer (the fallback when the stream cannot start).
    public var send: @Sendable (_ threadId: String, _ text: String, _ mode: ChatMode) async throws -> ChatMessage
    public var rename: @Sendable (_ threadId: String, _ title: String) async throws -> Void
    /// Throws `PlanFetchError.conflict` for the day's own conversation.
    public var delete: @Sendable (_ threadId: String) async throws -> Void
    public var forgetLearned: @Sendable (_ threadId: String) async throws -> Void
    public var reactions: @Sendable (_ messageIds: [String]) async throws -> [String: ChatReaction]
    /// `nil` clears the reaction.
    public var react: @Sendable (_ messageId: String, _ reaction: ChatReaction?) async throws -> Void
    /// „Nem ide illik” (`irrelevant`) or its undo (`useful`).
    public var memoryFeedback: @Sendable (_ runId: String, _ resultId: String, _ irrelevant: Bool) async throws -> Void
    public var turnMemory: @Sendable (_ threadId: String, _ userMessageId: String) async throws -> TurnMemory
    /// Returns the fact an accepted candidate became (what *Visszavonom* forgets).
    public var decideCandidate: @Sendable (_ candidateId: String, _ decision: TurnMemory.Decision) async throws -> String?
    /// *Visszavonom* on a „Megjegyeztem” chip.
    public var undoLearned: @Sendable (_ item: TurnMemory.Item) async throws -> Void
    /// „Megint igaz” on a „Már nem érvényes” note (mezo-r36n9.485.52).
    public var restoreLetGo: @Sendable (_ item: TurnMemory.Item) async throws -> Void = { _ in }
    public var preferences: @Sendable () async throws -> ChatPreferences
    /// Up to three ready questions for an empty conversation (the server builds them from the day).
    public var readyQuestions: @Sendable () async throws -> [String] = { [] }
    public var savePreferences: @Sendable (_ preferences: ChatPreferences) async throws -> Void
    /// Uploads one prepared photo (a downscaled JPEG) to a conversation; returns its server id.
    public var uploadPhoto: @Sendable (_ threadId: String, _ jpeg: Data) async throws -> String = { _, _ in throw PlanFetchError.server }
    /// The bytes of one chat photo (never changes under its id).
    public var photo: @Sendable (_ photoId: String) async throws -> Data = { _ in throw PlanFetchError.notFound }
    /// mezo-r36n9.314: uploads one file to a conversation; returns its server reference (with the page count).
    public var uploadFile: @Sendable (_ threadId: String, _ file: ChatPickedFile) async throws -> ChatFileRef = { _, _ in throw PlanFetchError.server }
    /// The bytes of one chat file (never changes under its id).
    public var file: @Sendable (_ fileId: String) async throws -> Data = { _ in throw PlanFetchError.notFound }
    /// mezo-r36n9.329: deletes an upload no question carried (a dropped question); a sent one is refused server-side.
    public var deleteUpload: @Sendable (_ id: String, _ isFile: Bool) async throws -> Void = { _, _ in }
    /// mezo-r36n9.315: words + meaning over every conversation.
    public var search: @Sendable (_ query: String) async throws -> ChatSearchResult = { _ in throw PlanFetchError.server }
    /// mezo-r36n9.407: the taps on an action card; each returns the card as it is now. `edited` = as he changed it.
    public var confirmAction: @Sendable (_ id: String, _ edited: ChatActionPayload?) async throws -> ChatAction = { _, _ in throw PlanFetchError.server }
    public var undoAction: @Sendable (_ id: String) async throws -> ChatAction = { _ in throw PlanFetchError.server }
    public var dismissAction: @Sendable (_ id: String) async throws -> ChatAction = { _ in throw PlanFetchError.server }
    /// mezo-r36n9.458 „Mélyebben”: one credit re-answers a quick answer on the smart model. A refusal throws `CreditDenial`.
    public var deepen: @Sendable (_ threadId: String, _ messageId: String) async throws -> ChatMessage = { _, _ in throw PlanFetchError.server }
    /// The no-stream path with the question's photos and file (mezo-r36n9.329: the plain `send` dropped them).
    public var sendWith: (@Sendable (_ threadId: String, _ text: String, _ mode: ChatMode, _ photoIds: [String], _ fileId: String?) async throws -> ChatMessage)?

    public init(threads: @escaping @Sendable () async throws -> [ChatThread],
                create: @escaping @Sendable (String?) async throws -> ChatThread,
                messages: @escaping @Sendable (String) async throws -> [ChatMessage],
                send: @escaping @Sendable (String, String, ChatMode) async throws -> ChatMessage,
                rename: @escaping @Sendable (String, String) async throws -> Void = { _, _ in },
                delete: @escaping @Sendable (String) async throws -> Void = { _ in },
                forgetLearned: @escaping @Sendable (String) async throws -> Void = { _ in },
                reactions: @escaping @Sendable ([String]) async throws -> [String: ChatReaction] = { _ in [:] },
                react: @escaping @Sendable (String, ChatReaction?) async throws -> Void = { _, _ in },
                memoryFeedback: @escaping @Sendable (String, String, Bool) async throws -> Void = { _, _, _ in },
                turnMemory: @escaping @Sendable (String, String) async throws -> TurnMemory = { _, _ in TurnMemory() },
                decideCandidate: @escaping @Sendable (String, TurnMemory.Decision) async throws -> String? = { _, _ in nil },
                undoLearned: @escaping @Sendable (TurnMemory.Item) async throws -> Void = { _ in },
                preferences: @escaping @Sendable () async throws -> ChatPreferences = { ChatPreferences() },
                savePreferences: @escaping @Sendable (ChatPreferences) async throws -> Void = { _ in }) {
        self.threads = threads; self.create = create; self.messages = messages; self.send = send
        self.rename = rename; self.delete = delete; self.forgetLearned = forgetLearned; self.reactions = reactions
        self.react = react; self.memoryFeedback = memoryFeedback; self.turnMemory = turnMemory
        self.decideCandidate = decideCandidate; self.undoLearned = undoLearned; self.preferences = preferences; self.savePreferences = savePreferences
    }
}

extension ChatAPI {
    /// The same API with fixed ready questions (previews, tests).
    public func withQuestions(_ questions: [String]) -> ChatAPI {
        var api = self
        api.readyQuestions = { questions }
        return api
    }

    /// The same API with the ready questions read from the server's day context.
    func withReadyQuestions(_ raw: RawJSONClient) -> ChatAPI {
        var api = self
        api.readyQuestions = {
            struct Wire: Decodable { let questions: [String]? }
            let data = try await raw.sendRaw(.get, "/api/companion/day-context", operationID: "getDayContext")
            return Array(((try? ChatJSON.decoder.decode(Wire.self, from: data))?.questions ?? []).prefix(3))
        }
        return api
    }
}

/// Why a tap on a „Megjegyezném" / „Megjegyeztem" note did not go through, in his words.
public enum TurnMemoryProblem: Equatable, Sendable {
    case offline, failed
    /// „Megint igaz” refused: he knows better already, so trying again would not help (mezo-r36n9.485.52).
    case settled

    static func of(_ error: Error) -> TurnMemoryProblem {
        if case .offline = error as? PlanFetchError { .offline } else { .failed }
    }

    static func ofRestore(_ error: Error) -> TurnMemoryProblem {
        switch error as? PlanFetchError {
        case .conflict, .notFound: .settled
        default: .of(error)
        }
    }

    public var words: String {
        switch self {
        case .offline: "Nincs net. Amint visszajön, próbáld újra."
        case .failed: "Ez most nem sikerült. Próbáld újra."
        case .settled: "Ezt most is tudom, vagy közben elfelejtetted velem."
        }
    }
}

/// What one question taught Boop (the chips under an answer).
public struct TurnMemory: Equatable, Sendable {
    public struct Item: Equatable, Sendable, Identifiable {
        public let id: String
        public let text: String
        /// A learned fact about a person (undone on the person's facts) …
        public var personId: String?
        /// … or the knowledge fact an accepted candidate became (undone by forgetting that fact).
        public var factId: String?
        /// On a proposal: the fact accepting it would replace („Ezt váltja: …”, Atlas 1.2 / mezo-r36n9.485.20).
        public var replaces: String?
        /// On a proposal: the server's whole line about the fact it acts on („Ezt váltja / pontosítja / zárja le: …”,
        /// Atlas 2.2 / mezo-r36n9.485.6); shown instead of `replaces` when present.
        public var relationLine: String?
        /// On a proposal: „Mindkettő igaz” may be answered too (mezo-r36n9.485.25).
        public var canKeepBoth: Bool
        public init(id: String, text: String, personId: String? = nil, factId: String? = nil, replaces: String? = nil,
                    relationLine: String? = nil, canKeepBoth: Bool = false) {
            self.id = id; self.text = text; self.personId = personId; self.factId = factId; self.replaces = replaces
            self.relationLine = relationLine; self.canKeepBoth = canKeepBoth
        }
        /// The grey line under a proposal: the server's line, else the 1.2 „Ezt váltja: …”.
        public var note: String? { proposalNote(relationLine: relationLine, replaces: replaces) }
    }
    /// His answer to a proposal: „Igen”, „Ne”, or „Mindkettő igaz” (learned, and the fact it names stays).
    public enum Decision: String, Equatable, Sendable { case accept, reject, keepBoth = "keep_both" }
    /// „Megjegyeztem”.
    public var learned: [Item] = []
    /// „Megjegyezném” — Igen / Ne.
    public var proposed: [Item] = []
    /// „Elfelejtettem”.
    public var forgotten: [Item] = []
    /// „Már nem érvényes”: what the question made Atlas let go about a person (mezo-r36n9.485.52) …
    public var letGo: [Item] = []
    /// … and what he brought back with „Megint igaz”: said, with nothing left to tap.
    public var restored: [Item] = []
    public init(learned: [Item] = [], proposed: [Item] = [], forgotten: [Item] = [], letGo: [Item] = []) {
        self.learned = learned; self.proposed = proposed; self.forgotten = forgotten; self.letGo = letGo
    }
    public var isEmpty: Bool { learned.isEmpty && proposed.isEmpty && forgotten.isEmpty && letGo.isEmpty && restored.isEmpty }

    /// One owner-fact candidate of the turn as the server lists it (undecided, or decided with a live fact).
    public struct Candidate: Equatable, Sendable {
        public let id: String
        public let text: String
        public let decided: Bool
        public let factId: String?
        public let replaces: String?
        public let relationLine: String?
        public let canKeepBoth: Bool
        public init(id: String, text: String, decided: Bool, factId: String?, replaces: String? = nil,
                    relationLine: String? = nil, canKeepBoth: Bool = false) {
            self.id = id; self.text = text; self.decided = decided; self.factId = factId; self.replaces = replaces
            self.relationLine = relationLine; self.canKeepBoth = canKeepBoth
        }
    }

    /// Splits the server's candidates: a decided one with a live fact — accepted by the owner, or (Atlas 2.3) learned
    /// by Boop itself or because he asked („jegyezd meg”) — is „Megjegyeztem”, undone by forgetting that fact; an
    /// undecided one is „Megjegyezném” (Igen / Ne).
    public static func from(learned: [Item], candidates: [Candidate], forgotten: [Item], letGo: [Item] = []) -> TurnMemory {
        var memory = TurnMemory(learned: learned, proposed: [], forgotten: forgotten, letGo: letGo)
        for c in candidates {
            if c.decided {
                guard let fact = c.factId else { continue }
                memory.learned.append(Item(id: c.id, text: c.text, factId: fact))
            } else {
                memory.proposed.append(Item(id: c.id, text: c.text, replaces: c.replaces, relationLine: c.relationLine,
                                            canKeepBoth: c.canKeepBoth))
            }
        }
        return memory
    }
}

/// Boop's settings that shape the chat.
public struct ChatPreferences: Equatable, Sendable {
    public enum Personality: String, CaseIterable, Sendable { case `default`, supportive, factual, data, strict }
    public var personality: Personality = .default
    public var stepsOpen = false
    public var followUps = true
    // carried through unchanged (the PUT replaces the whole row)
    public var aboutMe = ""
    public var customInstructions = ""
    public var useLearnedProfile = true
    public init(personality: Personality = .default, stepsOpen: Bool = false, followUps: Bool = true) {
        self.personality = personality; self.stepsOpen = stepsOpen; self.followUps = followUps
    }
}

extension ChatAPI {
    /// The real server, over the app's raw JSON caller.
    public static func live(_ raw: RawJSONClient) -> ChatAPI {
        var api = liveCalls(raw).withReadyQuestions(raw).withActions(raw)
        api.restoreLetGo = { item in
            guard let person = item.personId else { return }
            _ = try await raw.sendRaw(.post, "/api/people/\(person)/facts/\(item.id)/restore", operationID: "restorePersonFact")
        }
        api.deepen = { thread, message in
            let answer = try await raw.sendStatus(.post, "/api/companion/conversation/\(thread)/messages/\(message)/deepen",
                                                  operationID: "deepenMessage", body: nil)
            switch answer.status {
            case 200..<300: return ChatMapping.message(try ChatWireIO.decode(answer.body, ChatWireMessage.self))
            case 402:
                if let d = try? PlanJSON.decoder.decode(CreditDenial.self, from: answer.body) { throw d }
                throw PlanFetchError.server
            case 401: throw PlanFetchError.unauthorized
            case 404: throw PlanFetchError.notFound
            default: throw PlanFetchError.server
            }
        }
        return api
    }

    private static func liveCalls(_ raw: RawJSONClient) -> ChatAPI {
        let base = "/api/companion"
        var api = ChatAPI(
            threads: {
                let list: [ChatWireConversation] = try ChatWireIO.decode(try await raw.sendRaw(.get, "\(base)/conversation", operationID: "listConversations"))
                return list.map(ChatMapping.thread)
            },
            create: { title in
                struct Create: Encodable { let channel = "boop"; let title: String? }
                let made: ChatWireConversation = try ChatWireIO.decode(try await raw.sendRaw(.post, "\(base)/conversation",
                    operationID: "createConversation", body: try ChatWireIO.body(Create(title: title))))
                return ChatMapping.thread(made)
            },
            messages: { id in
                let list: [ChatWireMessage] = try ChatWireIO.decode(try await raw.sendRaw(.get, "\(base)/conversation/\(id)/messages", operationID: "listMessages"))
                return list.map(ChatMapping.message)
            },
            send: { id, text, mode in
                let wire: ChatWireMessage = try ChatWireIO.decode(try await raw.sendRaw(.post, "\(base)/conversation/\(id)/message",
                    operationID: "sendMessage", body: try ChatWireIO.body(ChatSendBody(content: text, mode: mode.rawValue))))
                return ChatMapping.message(wire)
            },
            rename: { id, title in
                struct Rename: Encodable { let title: String }
                _ = try await raw.sendRaw(.patch, "\(base)/conversation/\(id)", operationID: "renameConversation", body: try ChatWireIO.body(Rename(title: title)))
            },
            delete: { id in
                _ = try await raw.sendRaw(.delete, "\(base)/conversation/\(id)", operationID: "deleteConversation")
            },
            forgetLearned: { id in
                _ = try await raw.sendRaw(.post, "\(base)/conversation/\(id)/forget-learned", operationID: "forgetLearned")
            },
            reactions: { ids in
                guard !ids.isEmpty else { return [:] }
                struct Verdict: Decodable { let artifactId: String?; let verdict: String? }
                let list: [Verdict] = try ChatWireIO.decode(try await raw.sendRaw(.get,
                    "\(base)/feedback?kind=chat_message&ids=\(ids.joined(separator: ","))", operationID: "listFeedback"))
                var out: [String: ChatReaction] = [:]
                for v in list { if let id = v.artifactId, let r = v.verdict.flatMap(ChatReaction.init(rawValue:)) { out[id] = r } }
                return out
            },
            react: { id, reaction in
                if let reaction {
                    struct Put: Encodable { let artifactKind = "chat_message"; let artifactId: String; let verdict: String }
                    _ = try await raw.sendRaw(.put, "\(base)/feedback", operationID: "putFeedback",
                                              body: try ChatWireIO.body(Put(artifactId: id, verdict: reaction.rawValue)))
                } else {
                    _ = try await raw.sendRaw(.delete, "\(base)/feedback/chat_message/\(id)", operationID: "deleteFeedback")
                }
            },
            memoryFeedback: { runId, resultId, irrelevant in
                struct Put: Encodable { let action: String }
                _ = try await raw.sendRaw(.put, "\(base)/memory/retrieval/\(runId)/result/\(resultId)/feedback",
                    operationID: "putMemoryRetrievalFeedback", body: try ChatWireIO.body(Put(action: irrelevant ? "irrelevant" : "useful")))
            },
            turnMemory: { id, messageId in
                struct Fact: Decodable { let id: String?; let personId: String?; let personName: String?; let text: String? }
                struct Candidate: Decodable {
                    let id: String?; let candidateText: String?; let replacesText: String?; let relationLine: String?
                    let userDecision: String?; let promotedFactId: String?; let refinedText: String?
                    let canKeepBoth: Bool?
                }
                struct Item: Decodable { let refId: String?; let text: String? }
                struct Wire: Decodable { let learned: [Fact]?; let proposed: [Candidate]?; let forgotten: [Item]?; let letGo: [Fact]? }
                let w: Wire = try ChatWireIO.decode(try await raw.sendRaw(.get, "\(base)/conversation/\(id)/turn-memory?messageId=\(messageId)",
                                                              operationID: "getTurnMemory"))
                func item(_ f: Fact) -> TurnMemory.Item? {
                    guard let id = f.id, let t = f.text else { return nil }
                    return TurnMemory.Item(id: id, text: f.personName.map { "\($0): \(t)" } ?? t, personId: f.personId)
                }
                return TurnMemory.from(learned: (w.learned ?? []).compactMap(item),
                    candidates: (w.proposed ?? []).compactMap { c in
                        guard let id = c.id, let t = c.candidateText else { return nil }
                        return TurnMemory.Candidate(id: id, text: c.refinedText ?? t, decided: c.userDecision != nil,
                                                    factId: c.promotedFactId,
                                                    replaces: c.replacesText.flatMap { $0.isEmpty ? nil : $0 },
                                                    relationLine: c.relationLine.flatMap { $0.isEmpty ? nil : $0 },
                                                    canKeepBoth: c.canKeepBoth == true) },
                    forgotten: (w.forgotten ?? []).compactMap { i in i.text.map { TurnMemory.Item(id: i.refId ?? $0, text: $0) } },
                    letGo: (w.letGo ?? []).compactMap(item))
            },
            decideCandidate: { id, decision in
                struct Decide: Encodable { let decision: String }
                struct Decided: Decodable { let promotedFactId: String? }
                let data = try await raw.sendRaw(.post, "\(base)/fact/candidate/\(id)/decision", operationID: "decideFactCandidate",
                                                 body: try ChatWireIO.body(Decide(decision: decision.rawValue)))
                return (try? ChatJSON.decoder.decode(Decided.self, from: data))?.promotedFactId
            },
            undoLearned: { item in
                if let person = item.personId {
                    _ = try await raw.sendRaw(.delete, "/api/people/\(person)/facts/\(item.id)", operationID: "undoPersonFact")
                } else if let fact = item.factId {
                    _ = try await raw.sendRaw(.delete, "\(base)/fact/\(fact)", operationID: "forgetFact")
                }
            },
            preferences: {
                struct Wire: Decodable {
                    let aboutMe: String?; let customInstructions: String?; let useLearnedProfile: Bool?
                    let personality: String?; let stepsOpen: Bool?; let followUps: Bool?
                }
                let w: Wire = try ChatWireIO.decode(try await raw.sendRaw(.get, "\(base)/preferences", operationID: "getCompanionPreferences"))
                var p = ChatPreferences(personality: w.personality.flatMap(ChatPreferences.Personality.init(rawValue:)) ?? .default,
                                        stepsOpen: w.stepsOpen ?? false, followUps: w.followUps ?? true)
                p.aboutMe = w.aboutMe ?? ""; p.customInstructions = w.customInstructions ?? ""
                p.useLearnedProfile = w.useLearnedProfile ?? true
                return p
            },
            savePreferences: { p in
                struct Put: Encodable {
                    let aboutMe: String; let customInstructions: String; let useLearnedProfile: Bool
                    let personality: String; let stepsOpen: Bool; let followUps: Bool
                }
                _ = try await raw.sendRaw(.put, "\(base)/preferences", operationID: "updateCompanionPreferences",
                    body: try ChatWireIO.body(Put(aboutMe: p.aboutMe, customInstructions: p.customInstructions,
                                       useLearnedProfile: p.useLearnedProfile, personality: p.personality.rawValue,
                                       stepsOpen: p.stepsOpen, followUps: p.followUps)))
            })
        api.uploadPhoto = { id, jpeg in
            let boundary = "boop-\(UUID().uuidString)"
            var body = Data()
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"photo.jpg\"\r\n".utf8))
            body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
            body.append(jpeg)
            body.append(Data("\r\n--\(boundary)--\r\n".utf8))
            struct Made: Decodable { let photoId: String? }
            let made: Made = try ChatWireIO.decode(try await raw.sendRaw(.post, "\(base)/conversation/\(id)/photo",
                operationID: "uploadChatPhoto", body: body, contentType: "multipart/form-data; boundary=\(boundary)"))
            guard let photoId = made.photoId else { throw PlanFetchError.server }
            return photoId
        }
        api.sendWith = { id, text, mode, photoIds, fileId in
            let wire: ChatWireMessage = try ChatWireIO.decode(try await raw.sendRaw(.post, "\(base)/conversation/\(id)/message",
                operationID: "sendMessage", body: try ChatWireIO.body(ChatSendBody(content: text, mode: mode.rawValue,
                    photoIds: photoIds.isEmpty ? nil : photoIds, fileId: fileId))))
            return ChatMapping.message(wire)
        }
        api.search = { q in
            try ChatJSON.decoder.decode(ChatSearchResult.self, from: try await raw.sendRaw(.get,
                "\(base)/search?q=\(ChatSearchModel.encode(q))", operationID: "searchConversations"))
        }
        api.uploadFile = { id, file in
            let boundary = "boop-\(UUID().uuidString)"
            let safeName = file.name.replacingOccurrences(of: "\"", with: "'").replacingOccurrences(of: "\r", with: "")
                .replacingOccurrences(of: "\n", with: "")
            var body = Data()
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(safeName)\"\r\n".utf8))
            body.append(Data("Content-Type: \(file.kind.mimeType)\r\n\r\n".utf8))
            body.append(file.data)
            body.append(Data("\r\n--\(boundary)--\r\n".utf8))
            struct Made: Decodable { let fileId: String?; let name: String?; let pages: Int? }
            let made: Made = try ChatWireIO.decode(try await raw.sendRaw(.post, "\(base)/conversation/\(id)/file",
                operationID: "uploadChatFile", body: body, contentType: "multipart/form-data; boundary=\(boundary)"))
            guard let fileId = made.fileId else { throw PlanFetchError.server }
            return ChatFileRef(id: fileId, name: made.name ?? file.name, pages: made.pages)
        }
        api.file = { fileId in
            try await raw.sendRaw(.get, "\(base)/file/\(fileId)", operationID: "getChatFile", accept: "*/*")
        }
        api.deleteUpload = { id, isFile in
            _ = try await raw.sendRaw(.delete, isFile ? "\(base)/file/\(id)" : "\(base)/photo/\(id)/upload",
                operationID: isFile ? "deleteChatFile" : "deleteChatPhotoUpload")
        }
        api.photo = { photoId in
            try await raw.sendRaw(.get, "\(base)/photo/\(photoId)", operationID: "getChatPhoto", accept: "image/*")
        }
        return api
    }
}

private enum ChatWireIO {
    static func decode<T: Decodable>(_ data: Data, _: T.Type = T.self) throws -> T {
        do { return try ChatJSON.decoder.decode(T.self, from: data) } catch { throw PlanFetchError.server }
    }
    static func body(_ value: some Encodable) throws -> Data {
        do { return try JSONEncoder().encode(value) } catch { throw PlanFetchError.server }
    }
}
