import Foundation
import Observation

// Atlas's messages of the day, live (`mezo-r36n9.574`): the server's answer, kept on the phone for the account, so the
// last ones show at once and offline too.

/// The wire answer of `GET /api/proactive/daily-messages` (`getDailyMessages`), lenient: a part of the day this version
/// does not know is left out.
struct DailyMessagesWire: Codable, Equatable, Sendable {
    var date: String
    var messages: [Message]
    var days: [String]

    struct Message: Codable, Equatable, Sendable {
        var part: String
        var title: String
        var lead: String?
        var body: [String]?
    }

    var list: [DayMessage] {
        messages.compactMap { m in
            DayMessage.Part(rawValue: m.part).map {
                DayMessage(date: date, part: $0, title: m.title, lead: m.lead, body: m.body ?? [])
            }
        }
    }
}

public struct DayMessageClient: Sendable {
    let raw: RawJSONClient
    public init(raw: RawJSONClient) { self.raw = raw }

    /// `date` is `YYYY-MM-DD`.
    func day(_ date: String) async throws(PlanFetchError) -> DailyMessagesWire {
        try await raw.get("/api/proactive/daily-messages?date=\(date)", operationID: "getDailyMessages")
    }
}

@MainActor @Observable
public final class DayMessageStore {
    /// What is known of a day. „There is none" may be said only of a `ready` one.
    public enum DayState: Equatable, Sendable { case loading, ready, failed }

    public private(set) var messages: DayMessages
    private var states: [String: DayState] = [:]
    /// The last message he opened (`DayMessage.id`), kept with the account's other answers: another account on the same
    /// phone starts with its own.
    private var readId: String?
    @ObservationIgnored private var askedAt: [String: Date] = [:]
    /// The last question of each day: a slow answer to an earlier one never covers a newer message.
    @ObservationIgnored private var asks: [String: Int] = [:]
    @ObservationIgnored private let client: DayMessageClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar

    static let endpoint = "napi-uzenetek"
    static let readEndpoint = "napi-uzenet-olvasva"
    public static let maxAge: TimeInterval = 30 * 86_400
    /// A message of the live day can come any minute; a finished day hardly changes.
    public static let reaskToday: TimeInterval = 45
    public static let reaskPast: TimeInterval = 60 * 60

    public init(client: DayMessageClient?, cache: ServerCache?, messages: DayMessages = DayMessages(),
                clock: @escaping @Sendable () -> Date = { Date() }, calendar: Calendar = .current) {
        self.client = client; self.cache = cache; self.messages = messages; self.clock = clock; self.calendar = calendar
    }

    public func state(of date: String) -> DayState { states[date] ?? .loading }

    public func isNew(_ message: DayMessage) -> Bool { message.id != readId }

    public func markRead(_ message: DayMessage) async {
        guard readId != message.id else { return }
        readId = message.id
        try? await cache?.put(message.id, endpoint: Self.readEndpoint, date: "utolso")
    }

    /// Loads one day: the phone's copy first, then the server. `force` skips the re-ask pause.
    public func load(_ date: String, force: Bool = false) async {
        let now = clock()
        let pause = date == evadToday(now, calendar: calendar) ? Self.reaskToday : Self.reaskPast
        if !force, let last = askedAt[date], now.timeIntervalSince(last) < pause { return }
        askedAt[date] = now
        if state(of: date) != .ready, let cache {
            // what he read is known before the message shows, so an old one never flashes up as new
            if readId == nil {
                readId = await cache.get(String.self, endpoint: Self.readEndpoint, date: "utolso", maxAge: .infinity)?.value
            }
            if let kept = await cache.get(DailyMessagesWire.self, endpoint: Self.endpoint, date: date, maxAge: Self.maxAge),
               state(of: date) != .ready { take(kept.value, on: date, fresh: false) }
        }
        guard let client else { return }
        let ask = asks[date, default: 0] + 1
        asks[date] = ask
        do {
            let wire = try await client.day(date)
            guard asks[date] == ask else { return }
            take(wire, on: date, fresh: true)
            try? await cache?.put(wire, endpoint: Self.endpoint, date: date)
        } catch {
            // Offline or a failed read: what is shown stays, and the next visit asks again.
            guard asks[date] == ask else { return }
            askedAt[date] = nil
            if state(of: date) != .ready, !Task.isCancelled { states[date] = .failed }
        }
    }

    private func take(_ wire: DailyMessagesWire, on date: String, fresh: Bool) {
        messages.take(wire.list, on: date, days: Set(wire.days), fresh: fresh)
        states[date] = .ready
    }
}
