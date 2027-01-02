import Foundation
import Observation

/// The planned session a log is for: its own day, start and length (`mezo-r36n9.640`).
public struct SportLogDay: Equatable, Sendable {
    public var date: String
    public var time: String?
    public var minutes: Int?
    public var kind: SportKind
    public init(date: String, time: String? = nil, minutes: Int? = nil, kind: SportKind) {
        self.date = date; self.time = time; self.minutes = minutes; self.kind = kind
    }
}

/// The Sport area's data (`mezo-r36n9.203`): **cache first** — the last week on the phone shows at once, the fresh read
/// replaces it behind; with no net the cached week stays with its age; a fault is shown only when there is nothing to
/// show. A log is queued on the phone (`OutboxKind.sportSession`) and shown as done at once (`noteLogged`); a skip and
/// its undo go straight to the server and the week is read again.
@MainActor @Observable
public final class SportStore {
    /// The week as the server last said it.
    public private(set) var overview: SportOverview?
    /// How old the week on screen is when it came from the cache; nil for a fresh read.
    public private(set) var age: TimeInterval?
    public private(set) var offline = false
    public private(set) var problem: PlanFetchError?
    public private(set) var loading = false
    /// Logs queued on the phone that the server's week does not show yet.
    public private(set) var pending: [SportSessionPayload] = []
    /// The effort of the last log — the sheet's default (spec §5.6).
    public private(set) var lastRpe: Int = 6

    public static let maxAge: TimeInterval = 14 * 86_400
    static let endpoint = "sport/overview"
    static let rpeEndpoint = "sport/last-rpe"
    static let key = "-"

    /// The Hét tab's weekly rhythm, events and six-week load (`mezo-r36n9.204`); a write there re-reads the week.
    public let schedule: SportScheduleStore
    /// The Napló tab's sessions (`mezo-r36n9.205`); a correction or delete re-reads the week, the load and the body.
    public let journal: SportJournalStore
    /// The Test tab's muscle heat, shoulder and rest gaps (`mezo-r36n9.205`).
    public let bodyWeek: SportBodyStore

    @ObservationIgnored let client: SportClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private var reloadAgain = false
    @ObservationIgnored private var primed = false

    public init(client: SportClient?, cache: ServerCache?) {
        self.client = client; self.cache = cache
        schedule = SportScheduleStore(client: client, cache: cache)
        journal = SportJournalStore(client: client, cache: cache)
        bodyWeek = SportBodyStore(client: client, cache: cache)
        schedule.changed = { [weak self] in await self?.load(force: true) }
        schedule.today = { [weak self] in self?.overview?.today }
        journal.today = { [weak self] in self?.overview?.today ?? sportPhoneToday() }
        journal.changed = { [weak self] in
            guard let self else { return }
            await load(force: true); await schedule.load(force: true); await bodyWeek.load(force: true)
        }
    }

    // MARK: - What the room and the ring read

    /// The week with what the phone knows on top: a queued log shows as done on its own day at once, as the planned sport
    /// it fulfils or as a row of its own.
    public var week: SportOverview? {
        guard var o = overview else { return nil }
        for log in pending where !Self.shows(log, in: o) {
            // A plan whose own sport was logged that day is that log's, whatever order they were queued in.
            let logged = Set(pending.filter { $0.date == log.date }.map { $0.sport.lowercased() })
            if log.date == o.today { Self.add(log, logged: logged, to: &o) } else { Self.addPast(log, logged: logged, to: &o) }
        }
        return o
    }

    /// The plan a log stands for, by the server's rule (`mezo-r36n9.581`): its own sport's, or another's it was played
    /// instead of, so within two hours of its start. A walk fulfils only a planned walk (`mezo-r36n9.547`).
    private static func fulfils(_ log: SportSessionPayload, sport: String?, time: String?, logged: Set<String>) -> Bool {
        if sameSport(log.sport, sport) { return true }
        if let sport, logged.contains(sport.lowercased()) { return false }
        if sameSport(log.sport, SportKind.walking.rawValue) || sameSport(sport, SportKind.walking.rawValue) { return false }
        guard let a = minuteOfDay(log.time), let b = minuteOfDay(time) else { return true }
        return abs(a - b) <= 120
    }

    private static func sameSport(_ a: String?, _ b: String?) -> Bool { a?.lowercased() == b?.lowercased() }

    private static func minuteOfDay(_ clock: String?) -> Int? {
        let p = (clock ?? "").split(separator: ":").compactMap { Int($0) }
        return p.count >= 2 ? p[0] * 60 + p[1] : nil
    }

    /// The server's week already holds this very log.
    private static func shows(_ log: SportSessionPayload, in o: SportOverview) -> Bool {
        let day = o.days.first { $0.date == log.date }
        return day?.sport.contains { $0.done && sameSport($0.sport, log.sport) && minuteOfDay($0.time) == minuteOfDay(log.time) } == true
    }

    private static func add(_ log: SportSessionPayload, logged: Set<String>, to o: inout SportOverview) {
        let load = Int((log.rpe * Double(log.durationMinutes)).rounded())
        let tonight = o.tonight
        let standsForTonight = tonight.map { $0.moment != "DONE" && fulfils(log, sport: $0.sport, time: $0.time, logged: logged) }
            ?? (log.sport != SportKind.walking.rawValue)
        // An unplanned walk is no training: it waits for the server's read.
        guard standsForTonight || log.sport != SportKind.walking.rawValue else { return }
        var wasSkipped = false
        if standsForTonight {
            var t = tonight ?? SportTonight(sport: log.sport, time: log.time, durationMin: log.durationMinutes, moment: "DONE")
            wasSkipped = t.moment == "SKIPPED"
            t.moment = "DONE"; t.skip = nil; t.startsInMinutes = nil
            t.session = SportLoggedSession(id: "pending", sport: log.sport, durationMin: log.durationMinutes, rpe: log.rpe,
                                           load: load, kcal: log.kcalOverride, setsPlayed: log.setsPlayed,
                                           shoulderStrain: log.shoulderStrain)
            o.tonight = t
        }
        if let i = o.days.firstIndex(where: { $0.date == o.today }) { place(log, load: load, logged: logged, in: &o.days[i]) }
        if var c = o.weekCount { c.done += 1; if wasSkipped { c.planned = max(c.planned, c.done) }; o.weekCount = c }
    }

    /// A log of another day of this week: tonight stays as it is.
    private static func addPast(_ log: SportSessionPayload, logged: Set<String>, to o: inout SportOverview) {
        guard let i = o.days.firstIndex(where: { $0.date == log.date }) else { return }
        let plan = o.days[i].sport.first { !$0.done && fulfils(log, sport: $0.sport, time: $0.time, logged: logged) }
        // An unplanned walk is no training: it waits for the server's read.
        guard plan != nil || log.sport != SportKind.walking.rawValue else { return }
        place(log, load: Int((log.rpe * Double(log.durationMinutes)).rounded()), logged: logged, in: &o.days[i])
        if var c = o.weekCount { c.done += 1; if plan?.state == "SKIPPED" { c.planned = max(c.planned, c.done) }; o.weekCount = c }
    }

    private static func place(_ log: SportSessionPayload, load: Int, logged: Set<String>, in day: inout SportWeekDay) {
        if let j = day.sport.firstIndex(where: { !$0.done && fulfils(log, sport: $0.sport, time: $0.time, logged: logged) }) {
            day.sport[j].state = "DONE"; day.sport[j].load = load; day.sport[j].skipId = nil
        } else {
            day.sport.append(SportLaneItem(layer: "SPORT", sport: log.sport, time: log.time, durationMin: log.durationMinutes,
                                           state: "DONE", load: load, planned: false))
            day.sport.sort { (minuteOfDay($0.time) ?? .max) < (minuteOfDay($1.time) ?? .max) }
        }
    }

    public var ring: (display: String, level: Double?) { sportRing(week?.weekCount) }

    /// "5 órás adat" while a cached week is on screen.
    public var ageText: String? { offline ? penzAgeText(age) : nil }

    // MARK: - Reading

    /// Reads the week. Without `force` it reads once — and again while the last attempt found no net or a fault.
    public func load(force: Bool = false) async {
        guard let client else {
            if overview == nil { problem = .unauthorized }
            return
        }
        await primeFromCache()
        let retryable = problem == nil || problem == .offline || problem == .server
        guard force || age != nil || (overview == nil && retryable) || offline else { return }
        if loading {
            if force { reloadAgain = true }
            return
        }
        loading = true
        do throws(PlanFetchError) {
            let fresh = try await client.overview()
            overview = fresh; age = nil; offline = false; problem = nil
            // The server has caught up with a queued log once its week holds it (or that week is over).
            pending.removeAll { log in Self.shows(log, in: fresh) || !fresh.days.contains { $0.date == log.date } }
            if let rpe = fresh.tonight?.session?.rpe { remember(rpe: Int(rpe.rounded())) }
            try? await cache?.put(fresh, endpoint: Self.endpoint, date: Self.key)
        } catch {
            if overview == nil {
                problem = error
            } else if error == .offline {
                offline = true
            }
            // A fault with a week on screen keeps it; the age stays honest.
        }
        loading = false
        if reloadAgain {
            reloadAgain = false
            await load(force: true)
        }
    }

    /// The cached week (and the last effort) before the first read, so the room opens at once.
    private func primeFromCache() async {
        guard !primed else { return }
        primed = true
        if let hit = await cache?.get(Int.self, endpoint: Self.rpeEndpoint, date: Self.key, maxAge: 365 * 86_400) {
            lastRpe = hit.value
        }
        guard overview == nil, let hit = await cache?.get(SportOverview.self, endpoint: Self.endpoint, date: Self.key, maxAge: Self.maxAge)
        else { return }
        overview = hit.value; age = hit.age
    }

    // MARK: - Writing

    /// A log was queued on the phone (the outbox sends it): today's sport shows as done at once.
    public func noteLogged(_ payload: SportSessionPayload) {
        pending.append(payload)
        remember(rpe: Int(payload.rpe.rounded()))
    }

    /// A log reached the server (`mezo-r36n9.581`): the week, the load, the body and the sessions are read again.
    public func delivered() async {
        await load(force: true); await schedule.load(force: true); await bodyWeek.load(force: true); await journal.load(force: true)
    }

    private func remember(rpe: Int) {
        guard (1...10).contains(rpe) else { return }
        lastRpe = rpe
        let cache = self.cache
        Task { try? await cache?.put(rpe, endpoint: Self.rpeEndpoint, date: Self.key) }
    }

    /// Skips today's sport, then reads the week again.
    public func skip(_ reason: SportSkipReason) async throws(PlanFetchError) {
        guard let client, let o = week, let t = o.tonight else { throw .server }
        let r = try await client.skip(date: o.today, time: t.time, reason: reason)
        // Shown at once; the read below brings the server's own picture.
        if var shown = overview, var tonight = shown.tonight {
            tonight.moment = "SKIPPED"
            tonight.skip = SportSkipInfo(id: r.id, reason: r.reasonCategory, freePass: r.freePass, serious: r.serious)
            shown.tonight = tonight
            overview = shown
        }
        await load(force: true)
    }

    /// Takes today's skip back, then reads the week again.
    public func undoSkip() async throws(PlanFetchError) {
        guard let client, let id = overview?.tonight?.skip?.id else { throw .server }
        try await client.undoSkip(id: id)
        if var shown = overview, var tonight = shown.tonight {
            tonight.moment = "BEFORE"; tonight.skip = nil
            shown.tonight = tonight
            overview = shown
        }
        await load(force: true)
    }

    #if DEBUG
    /// Simulator review: a fixed week without any network.
    public func debugShow(_ o: SportOverview?, problem: PlanFetchError? = nil, offline: Bool = false, age: TimeInterval? = nil) {
        overview = o; self.problem = problem; self.offline = offline; self.age = age; primed = true
    }
    #endif
}
