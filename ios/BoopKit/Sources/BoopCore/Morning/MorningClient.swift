import Foundation
import Observation
import OpenAPIRuntime
import BoopAPI

public enum MorningProblem: Equatable, Sendable {
    case offline, server
    /// The daily regeneration limit is used up (409 BOOP_REGENERATE_LIMIT_REACHED).
    case limit
    /// Nothing is planned to move (404 BOOP_NO_PLANNED_SESSION).
    case noSession
}

/// The Mai page's morning brief (Boop S3, mezo-r36n9.7): load, regenerate, move today's session, judge a pattern.
/// A 401 hands over to `onUnauthorized` (the app signs out); the previous brief stays on screen while a problem shows.
@MainActor @Observable
public final class MorningStore {
    public private(set) var brief: Brief?
    public private(set) var problem: MorningProblem?
    /// True while any load is in flight.
    public var loading: Bool { inFlight > 0 }
    /// True while a session move or undo is in flight (one at a time; the app's move paths check it).
    public private(set) var moving = false
    /// The brief date whose conflict the user chose to keep ("Marad így"); a new day starts fresh.
    public private(set) var keptConflictDate: String?
    /// The current brief's conflict was kept: its card hides everywhere for the rest of that day.
    public var conflictKept: Bool { keptConflictDate != nil && keptConflictDate == brief?.date }
    /// "Marad így": keep today's conflict as it is.
    public func keepConflict() { keptConflictDate = brief?.date }
    private var inFlight = 0

    @ObservationIgnored private let client: Client
    @ObservationIgnored private let cal: Calendar
    /// The day's last answer from the server, so the Ma page opens with it instead of a skeleton (mezo-r36n9.405).
    @ObservationIgnored private let cache: ServerCache?
    static let cacheEndpoint = "brief"
    @ObservationIgnored private var savedEpoch = 0
    /// Bumped by every call that replaces the brief; a response applies only while it is still the latest.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private let onUnauthorized: @MainActor () -> Void
    /// The time before the last move, for `undoMove` to restore locally.
    @ObservationIgnored private var movedFrom: String?
    /// Observations judged here. The server's cached brief may still carry one until it regenerates; it stays out
    /// locally (so it can never be decided twice) until a brief arrives without it.
    @ObservationIgnored private var decidedIds: Set<String> = []

    public init(client: Client, calendar: Calendar = .current, cache: ServerCache? = nil,
                onUnauthorized: @escaping @MainActor () -> Void) {
        // Dates on the wire are always Gregorian (a Buddhist/Japanese device calendar would send year 2569), in the device zone.
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = calendar.timeZone
        greg.locale = Locale(identifier: "en_US_POSIX")
        self.client = client; self.cal = greg; self.cache = cache; self.onUnauthorized = onUnauthorized
    }

    private enum Failure: Error { case unauthorized, offline, server, limit, noSession, badDate }

    private func ymd(_ date: Date) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Loads the brief of the device-local day. A day the server still calls "the future"
    /// (device zone ahead of Europe/Budapest around midnight) is retried once as yesterday.
    public func load(date: Date) async {
        generation += 1; let mine = generation
        inFlight += 1; defer { inFlight -= 1 }
        await showSaved(ymd(date), mine)
        do {
            let result: Brief
            do { result = try await fetch(.get, ymd(date)) }
            catch Failure.badDate {
                guard let y = cal.date(byAdding: .day, value: -1, to: date) else { throw Failure.server }
                result = try await fetch(.get, ymd(y))
            }
            guard mine == generation else { return }
            brief = accept(result); problem = nil; movedFrom = nil
        } catch { if mine == generation { fail(error) } }
    }

    /// This very day's saved brief, only while nothing is on screen. Another day's copy is never shown as today.
    private func showSaved(_ day: String, _ mine: Int) async {
        guard brief == nil, let cache,
              let saved = await cache.get(Components.Schemas.BoopBrief.self, endpoint: Self.cacheEndpoint, date: day,
                                          maxAge: 24 * 3600) else { return }
        guard mine == generation, brief == nil else { return }
        let restored = Brief(saved.value)
        if restored.date == day { brief = accept(restored) }
    }

    /// Keeps the server's answer for the next start; a failed write only means a skeleton then.
    /// An answer that was asked for before a move or a judgement (`asked`) is not saved: it would bring the old state back.
    private func keep(_ payload: Components.Schemas.BoopBrief, _ day: String, asked: Int) async -> Brief {
        guard asked == savedEpoch else { return Brief(payload) }
        try? await cache?.put(payload, endpoint: Self.cacheEndpoint, date: day)
        return Brief(payload)
    }

    /// One day's brief, fetched and handed back without becoming the store's own (`mezo-r36n9.159`): the Napló's
    /// close catch-up needs Boop's goals of THAT day.
    public func brief(for day: String) async throws -> Brief {
        try await fetch(.get, day)
    }

    public func regenerate() async {
        guard let day = brief?.date else { return }
        generation += 1; let mine = generation
        do {
            let result = try await fetch(.regenerate, day)
            guard mine == generation else { return }
            brief = accept(result); problem = nil; movedFrom = nil
        } catch { if mine == generation { fail(error) } }
    }

    public func moveSession(to time: String) async {
        guard let day = brief?.date else { return }
        moving = true; defer { moving = false }
        do {
            switch try await client.setSessionTime(body: .json(.init(date: day, time: time))) {
            case .ok(let ok):
                let stored = try ok.body.json
                let before = brief?.day.session?.time
                if movedFrom == nil { movedFrom = before }
                brief?.day.session?.time = stored.time
                problem = nil
                await reloadAfterMove(day)
            case .badRequest: throw Failure.server
            case .unauthorized: throw Failure.unauthorized
            case .notFound: throw Failure.noSession
            case .undocumented: throw Failure.server
            }
        } catch { fail(error) }
    }

    /// Back to the planned time.
    public func undoMove() async {
        guard let day = brief?.date else { return }
        moving = true; defer { moving = false }
        do {
            switch try await client.clearSessionTime(query: .init(date: day)) {
            case .noContent:
                let planned = brief?.day.session?.plannedTime ?? movedFrom
                brief?.day.session?.time = planned
                movedFrom = nil; problem = nil
                await reloadAfterMove(day)
            case .unauthorized: throw Failure.unauthorized
            default: throw Failure.server
            }
        } catch { fail(error) }
    }

    /// The server recomputes conflict, energy and session after a move (the time is part of the brief's input),
    /// so the brief is refetched. If that fails the local time update stays and the next load corrects it.
    private func reloadAfterMove(_ day: String) async {
        await dropSaved(day)   // it still says the old time
        generation += 1; let mine = generation
        do {
            let fresh = try await fetch(.get, day)
            if mine == generation { brief = accept(fresh) }
        } catch Failure.unauthorized { onUnauthorized() } catch {}
    }

    /// Judges a pattern shown in the brief: `true` confirms, `false` rejects. The observation leaves the list.
    public func decide(observation id: String, true confirmed: Bool) async {
        guard let uuid = UUID(uuidString: id) else { problem = .server; return }
        do {
            switch try await client.decidePattern(path: .init(patternId: uuid.uuidString.lowercased()),
                                                  body: .json(.init(decision: confirmed ? "confirm" : "reject"))) {
            case .ok:
                decidedIds.insert(id)
                // the saved copy still carries the card; without it the next start cannot offer it a second time
                if let day = brief?.date { await dropSaved(day) }
                brief?.day.observations.removeAll { $0.id == id }
                problem = nil
            case .unauthorized: throw Failure.unauthorized
            default: throw Failure.server
            }
        } catch { fail(error) }
    }

    /// A brief from the server minus the observations already judged here; a judged id the server no longer sends is
    /// forgotten (its decision has reached the brief).
    private func accept(_ fresh: Brief) -> Brief {
        guard !decidedIds.isEmpty else { return fresh }
        let sent = Set(fresh.day.observations.map(\.id))
        decidedIds.formIntersection(sent)
        var out = fresh
        out.day.observations.removeAll { decidedIds.contains($0.id) }
        return out
    }

    private enum Op { case get, regenerate }

    /// Forgets the saved copy because the owner just changed what it says.
    private func dropSaved(_ day: String) async {
        savedEpoch += 1
        await cache?.remove(endpoint: Self.cacheEndpoint, date: day)
    }

    private func fetch(_ op: Op, _ day: String) async throws -> Brief {
        let asked = savedEpoch
        do {
            switch op {
            case .get:
                switch try await client.getBoopBrief(query: .init(date: day)) {
                case .ok(let ok): return await keep(try ok.body.json, day, asked: asked)
                case .badRequest(let r): throw isDateError((try? r.body.json) ?? []) ? Failure.badDate : Failure.server
                case .unauthorized: throw Failure.unauthorized
                case .undocumented: throw Failure.server
                }
            case .regenerate:
                switch try await client.regenerateBoopBrief(query: .init(date: day)) {
                case .ok(let ok): return await keep(try ok.body.json, day, asked: asked)
                case .badRequest: throw Failure.server
                case .unauthorized: throw Failure.unauthorized
                case .conflict: throw Failure.limit
                // mezo-r36n9.458: the tier's refreshes are used up (the priced unlock comes with the credit screens)
                case .code402: throw Failure.limit
                case .undocumented: throw Failure.server
                }
            }
        } catch let f as Failure { throw f } catch { throw isNetworkFailure(error) ? Failure.offline : Failure.server }
    }

    private func isDateError(_ messages: [Components.Schemas.SystemMessage]) -> Bool {
        messages.contains { $0._type == .FIELD && $0.fieldName == "date" }
    }

    private func fail(_ error: Error) {
        switch error as? Failure {
        case .unauthorized?: onUnauthorized()
        case .offline?: problem = .offline
        case .limit?: problem = .limit
        case .noSession?: problem = .noSession
        default: problem = isNetworkFailure(error) ? .offline : .server
        }
    }
}
