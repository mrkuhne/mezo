import Foundation

/// A tick or an untick made without the net (`OutboxKind.habitTick` / `.habitUntick`).
public struct HabitTickPayload: Codable, Equatable, Sendable {
    public var key: String
    public var day: String
    public init(key: String, day: String) { self.key = key; self.day = day }
}

/// Sends the queued ticks. 2xx → sent; no net → offline; 401 / 5xx → retry later; a 409 (the habit is derived, or the
/// day is closed) or a 404 (gone) → sent: nothing is left to do and the next refresh shows the truth; a 400 → failed.
public struct HabitSender: OutboxSender {
    let client: HabitClient

    public init(raw: RawJSONClient) { client = HabitClient(raw: raw) }

    public func send(_ item: OutboxItem) async -> OutboxSendResult {
        guard item.kind == .habitTick || item.kind == .habitUntick,
              let p = RitmusPayload.decode(HabitTickPayload.self, from: item.payload)
        else { return .failed("unreadable habit tick payload") }
        do throws(PlanFetchError) {
            if item.kind == .habitTick {
                try await client.check(key: p.key, date: p.day)
            } else {
                try await client.uncheck(key: p.key, date: p.day)
            }
            return .sent(nil)
        } catch {
            switch error {
            case .offline: return .offline
            case .unauthorized, .server: return .retryLater
            case .conflict, .notFound: return .sent(nil)
            case .rejected(let code): return .failed(code ?? "HTTP 400")
            case .dayWorkoutRunning: return .failed("unexpected")
            }
        }
    }
}
