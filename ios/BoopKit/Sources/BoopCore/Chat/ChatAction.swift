import Foundation

// Boop's action cards in the chat (mezo-r36n9.407): the answer arrives with a prepared thing to do, his tap writes it.
// The payload is the server's, read leniently by key: an unknown card type or field never breaks the chat.

/// One value of a card's payload.
public enum ChatActionValue: Equatable, Sendable, Codable {
    case string(String), number(Double), bool(Bool), list([ChatActionValue]), object([String: ChatActionValue]), null

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let l = try? c.decode([ChatActionValue].self) { self = .list(l) }
        else { self = .object(try c.decode([String: ChatActionValue].self)) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        // a whole number goes out without a fraction, as it came
        case .number(let n): if n == n.rounded(), abs(n) < 1e15 { try c.encode(Int64(n)) } else { try c.encode(n) }
        case .bool(let b): try c.encode(b)
        case .list(let l): try c.encode(l)
        case .object(let o): try c.encode(o)
        case .null: try c.encodeNil()
        }
    }

    public var text: String? { if case .string(let s) = self { s } else { nil } }
    public var number: Double? { if case .number(let n) = self { n } else { nil } }
    public var object: [String: ChatActionValue]? { if case .object(let o) = self { o } else { nil } }
    public var list: [ChatActionValue]? { if case .list(let l) = self { l } else { nil } }
}

public typealias ChatActionPayload = [String: ChatActionValue]

/// One action card under an answer.
public struct ChatAction: Equatable, Identifiable, Sendable, Codable {
    /// The card types this version can draw; a newer server's other ones stay hidden.
    public enum Kind: String, Sendable, CaseIterable {
        case water, weight, journal, checkin, meal, recovery
        case habit, experiment, recipe, menu, rutin
        case tick, sport, pantry, supplement, fix, remove
        case sportEvent = "sport_event", foodSettings = "food_settings"
        case dayClose = "day_close", moveWorkout = "move_workout", workoutTime = "workout_time"
        case skipWorkout = "skip_workout", skipMeal = "skip_meal", openScreen = "open_screen"
        case customWorkout = "custom_workout", questions

        /// What the card's write moves on the pages (`DayChanges`), exhaustive like `OutboxKind.dayKinds`. A correction
        /// or a removal can be of any log.
        public var dayKinds: Set<DayKind> {
            switch self {
            case .water: [.water]
            case .weight: [.weight]
            case .journal: [.journal]
            case .checkin: [.checkIn]
            case .meal, .skipMeal, .recipe, .pantry, .foodSettings: [.meal]
            case .menu: [.plan, .meal]
            case .recovery: [.plan, .movement, .meal]
            case .habit: [.habit]
            // also an item of the shopping list
            case .tick: [.habit, .supplement, .plan]
            case .experiment: [.plan]
            case .sport: [.movement]
            case .supplement: [.supplement]
            case .fix, .remove: [.meal, .water, .supplement, .weight, .sleep, .checkIn, .movement, .journal, .habit]
            case .sportEvent, .moveWorkout, .workoutTime, .skipWorkout, .customWorkout: [.plan, .movement]
            case .dayClose: [.dayClose]
            // a door, a question, and the guided flow that refreshes its own
            case .openScreen, .questions, .rutin: []
            }
        }
    }
    public enum Status: String, Sendable {
        case pending, done, undone, dismissed, superseded, expired
    }

    public let id: String
    public let type: String
    public var rawStatus: String
    public var payload: ChatActionPayload
    /// Why it expired, in words.
    public var reason: String?
    public var expiresAt: Date?
    public var undoUntil: Date?

    public init(id: String, type: String, status: String, payload: ChatActionPayload, reason: String? = nil,
                expiresAt: Date? = nil, undoUntil: Date? = nil) {
        self.id = id; self.type = type; rawStatus = status; self.payload = payload
        self.reason = reason; self.expiresAt = expiresAt; self.undoUntil = undoUntil
    }

    public var kind: Kind? { Kind(rawValue: type) }

    /// The state to show now: an untapped card past its time reads as expired without asking the server. nil = unknown.
    public func status(at now: Date) -> Status? {
        guard let s = Status(rawValue: rawStatus) else { return nil }
        if s == .pending || s == .dismissed, let expiresAt, expiresAt <= now { return .expired }
        return s
    }

    public func canUndo(at now: Date) -> Bool {
        status(at: now) == .done && undoUntil.map { $0 > now } == true
    }

    /// The day the card writes to, `yyyy-MM-dd`.
    public var date: String? { payload["date"]?.text ?? payload["startDate"]?.text ?? payload["fromDate"]?.text }
}

/// `ChatAction` on the wire, lenient.
struct ChatWireAction: Decodable, Sendable {
    let id: String?
    let type: String?
    let status: String?
    let payload: ChatActionPayload?
    let reason: String?
    let expiresAt: Date?
    let undoUntil: Date?

    var action: ChatAction? {
        guard let id, let type, let status else { return nil }
        return ChatAction(id: id, type: type, status: status, payload: payload ?? [:], reason: reason,
                          expiresAt: expiresAt, undoUntil: undoUntil)
    }
}

/// Why the last tap on a card did nothing.
public enum ChatActionProblem: Equatable, Sendable {
    case offline
    case failed
    /// The server refused it for a reason he can read (an undo of something changed elsewhere since, or too late).
    case refused(String)

    /// The server's answer names a code; these are its words.
    static func of(_ error: Error) -> ChatActionProblem {
        switch error as? PlanFetchError {
        case .offline: .offline
        case .conflict("CHAT_ACTION_CHANGED"): .refused("Ezt közben máshol módosítottad, ezért nem vonom vissza innen.")
        case .conflict("CHAT_ACTION_SUPPLEMENT_THERE"): .refused("Ebben a napszakban már benne van a napodban. Válassz másikat.")
        case .conflict("CHAT_ACTION_NOTHING_CHANGES"): .refused("Ez most is így van, nincs mit átírni.")
        case .conflict("CHAT_ACTION_UNDO_EXPIRED"): .refused("Ezt már nem tudom visszavonni innen.")
        case .conflict("CAPACITY_DAY_STARTED"), .dayWorkoutRunning: .refused("Az edzés már elkezdődött, ezért így marad.")
        case .conflict("TRAIN_SKIP_CAPACITY_OWNED"): .refused("Ez egy elfogadott átrendezés része, ott tudod visszavonni.")
        case .rejected: .refused("Ezzel az értékkel nem tudom beírni. Nézd át, és módosíts rajta.")
        default: .failed
        }
    }
}

extension ChatAPI {
    /// The same API with the card calls on the real server.
    func withActions(_ raw: RawJSONClient) -> ChatAPI {
        @Sendable func call(_ id: String, _ step: String, _ operation: String, body: Data? = nil) async throws -> ChatAction {
            let data = try await raw.sendRaw(.post, "/api/companion/actions/\(id)/\(step)", operationID: operation, body: body)
            guard let action = (try? ChatJSON.decoder.decode(ChatWireAction.self, from: data))?.action else { throw PlanFetchError.server }
            return action
        }
        struct Confirm: Encodable { let payload: ChatActionPayload }
        var api = self
        api.confirmAction = { id, edited in
            try await call(id, "confirm", "confirmChatAction", body: try edited.map { try JSONEncoder().encode(Confirm(payload: $0)) })
        }
        api.undoAction = { try await call($0, "undo", "undoChatAction") }
        api.dismissAction = { try await call($0, "dismiss", "dismissChatAction") }
        return api
    }
}
