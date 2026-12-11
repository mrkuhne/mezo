import Foundation
import Observation

/// What the Szokások surfaces keep between launches: the catalog, today's rows and the streaks, for one day.
public struct SzSnapshot: Codable, Equatable, Sendable {
    public var day: String
    public var catalog: SzCatalog
    public var rows: SzDay?
    public var streaks: [SzStreak]
    public init(day: String, catalog: SzCatalog, rows: SzDay?, streaks: [SzStreak]) {
        self.day = day; self.catalog = catalog; self.rows = rows; self.streaks = streaks
    }
}

/// The state behind Ma's Szokások card, the room and the habit page (mezo-r36n9.380): cache first, fresh behind; a
/// tick shows at once, goes out online, waits in the outbox without the net, and rolls back when the server refuses it.
@MainActor @Observable
public final class HabitStore {
    public enum Phase: Equatable, Sendable { case idle, cached, fresh, failed, offline }

    public private(set) var snapshot: SzSnapshot?
    public private(set) var chains: [SzChainView] = []
    public private(set) var phase: Phase = .idle
    /// A Hungarian line for the last refused tick; nil when everything is fine.
    public private(set) var errorLine: String?
    /// The habit ticked last in this run — „Most jön" follows its anchor.
    public private(set) var lastTicked: String?
    /// Yesterday's manual habits as the server holds them (the room's „Tegnap" toggle); empty until loaded.
    public private(set) var yesterday: [String: SzStatus] = [:]

    @ObservationIgnored private let client: HabitClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let outbox: Outbox?
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private var generation = 0

    static let endpoint = "szokasok/day"
    static let maxAge: TimeInterval = 2 * 86_400

    /// The one half-done wizard (nil in previews and tests that do not need it).
    public let drafts: HabitDraftStore?

    public init(client: HabitClient?, cache: ServerCache?, outbox: Outbox? = nil, drafts: HabitDraftStore? = nil,
                clock: @escaping @Sendable () -> Date = { Date() }) {
        self.client = client; self.cache = cache; self.outbox = outbox; self.drafts = drafts; self.clock = clock
    }

    /// Today's calendar day on the phone, `yyyy-MM-dd` — it moves at midnight even with the app open.
    public var todayKey: String { Self.dayString(clock()) }

    /// The shown rows are from an earlier day (the app stayed open past midnight): refresh before trusting a tick.
    public var isStale: Bool { snapshot.map { $0.day != todayKey } ?? false }

    public func chain(_ key: String) -> SzChainView? { chains.first { $0.key == key } }

    // MARK: Loading

    /// The cache at once, then the server. A failed read keeps what is shown.
    public func refresh() async {
        let day = todayKey
        if snapshot?.day != day, let cached = await cache?.get(SzSnapshot.self, endpoint: Self.endpoint, date: day,
                                                               maxAge: Self.maxAge) {
            apply(cached.value)
            phase = .cached
        }
        guard let client else { if snapshot == nil { phase = .failed }; return }
        let started = generation
        do {
            async let catalog = client.catalog()
            async let rows = client.day(day)
            async let streaks = client.streaks()
            let fresh = try await SzSnapshot(day: day, catalog: catalog, rows: rows, streaks: (try? await streaks) ?? [])
            guard started == generation else { return }
            apply(fresh)
            phase = .fresh
            try? await cache?.put(fresh, endpoint: Self.endpoint, date: day)
        } catch let error as PlanFetchError {
            guard started == generation else { return }
            phase = snapshot == nil ? (error == .offline ? .offline : .failed) : (error == .offline ? .offline : phase)
        } catch {
            guard started == generation else { return }
            if snapshot == nil { phase = .failed }
        }
    }

    // MARK: Ticks

    public func tick(_ key: String) async { await change(key, to: .done, kind: .habitTick) }
    public func untick(_ key: String) async { await change(key, to: .pending, kind: .habitUntick) }

    private func change(_ key: String, to status: SzStatus, kind: OutboxKind) async {
        errorLine = nil
        if isStale { await refresh() }
        guard let before = snapshot, before.day == todayKey else { return }
        let day = before.day
        setStatus(key, status)
        if status == .done { lastTicked = key }
        guard let client else { await queue(key: key, day: day, kind: kind, rollback: before); return }
        do throws(PlanFetchError) {
            if status == .done { try await client.check(key: key, date: day) } else { try await client.uncheck(key: key, date: day) }
            await persist()
        } catch {
            switch error {
            case .offline, .unauthorized, .server:
                await queue(key: key, day: day, kind: kind, rollback: before)
            case .notFound, .conflict, .rejected, .dayWorkoutRunning:
                restore(before)
                errorLine = "Ezt Boop magától méri, vagy a nap már lezárult — nem változtattam rajta."
            }
        }
    }

    private func queue(key: String, day: String, kind: OutboxKind, rollback: SzSnapshot) async {
        guard let outbox else {
            restore(rollback)
            errorLine = "Most nincs kapcsolat, később próbáld újra."
            return
        }
        let item = OutboxItem(kind: kind, date: day, capturedAt: clock(),
                              payload: RitmusPayload.encode(HabitTickPayload(key: key, day: day)))
        do {
            try await outbox.enqueue(item)
            await persist()
        } catch {
            restore(rollback)
            errorLine = "Nem sikerült elmenteni, próbáld újra."
        }
    }

    /// „Mennyire megy már magától" for one habit; nil without the net or for a habit the server does not know.
    public func formation(_ key: String) async -> SzFormation? {
        try? await client?.formation(key: key)
    }

    // MARK: Writing habits (needs the net)

    /// The wizard's „Vállalom": rests the chosen habit first when the chain is full, then creates (or, editing,
    /// updates) the habit, clears the draft and refreshes. Returns false with a Hungarian line when it did not go out.
    public func save(_ draft: HabitDraft) async -> Bool {
        errorLine = nil
        guard let client, let chain = chains.first(where: { $0.key == draft.chainKey }) else {
            errorLine = "Most nem tudom elmenteni — nincs kapcsolat."
            return false
        }
        do throws(PlanFetchError) {
            if let park = draft.parkDefId, draft.needsPark(chain: chain) {
                _ = try await client.updateDef(id: park, SzDefPatch(isActive: false))
            }
            if let id = draft.editingDefId {
                _ = try await client.updateDef(id: id, draft.patch())
            } else {
                _ = try await client.createDef(draft.createRequest(chain: chain))
            }
        } catch {
            errorLine = error == .offline ? "Most nincs net — a varázsló megőrzi, amit beírtál."
                                          : "Ezt most nem tudtam elmenteni, próbáld újra."
            return false
        }
        drafts?.clear()
        await refresh()
        return true
    }

    /// Any single change to a habit or a chain from the editors; refreshes after.
    public func apply(_ change: (HabitClient) async throws(PlanFetchError) -> Void) async -> Bool {
        errorLine = nil
        guard let client else { errorLine = "Most nem tudom elmenteni — nincs kapcsolat."; return false }
        do throws(PlanFetchError) {
            try await change(client)
        } catch {
            errorLine = error == .offline ? "Most nincs net, később próbáld újra." : "Ezt most nem tudtam elmenteni, próbáld újra."
            return false
        }
        await refresh()
        return true
    }

    // MARK: Yesterday

    public var yesterdayKey: String { Self.dayString(clock().addingTimeInterval(-86_400)) }

    /// Yesterday's rows, for a forgotten tick. A failed read leaves the toggle hidden.
    public func loadYesterday() async {
        guard let client else { return }
        let day = yesterdayKey
        guard let rows = try? await client.day(day) else { return }
        yesterday = Dictionary(rows.habits.filter { $0.mode != "DERIVED" }.map { ($0.key, $0.status) },
                               uniquingKeysWith: { a, _ in a })
    }

    /// Flips a manual habit of yesterday: missed / pending → done, done → back. A refusal rolls back.
    public func toggleYesterday(_ key: String) async {
        guard let client, let before = yesterday[key] else { return }
        errorLine = nil
        let day = yesterdayKey
        let tick = before != .done
        yesterday[key] = tick ? .done : .missed
        do throws(PlanFetchError) {
            if tick { try await client.check(key: key, date: day) } else { try await client.uncheck(key: key, date: day) }
        } catch {
            switch error {
            case .offline, .unauthorized, .server:
                if let outbox {
                    let item = OutboxItem(kind: tick ? .habitTick : .habitUntick, date: day, capturedAt: clock(),
                                          payload: RitmusPayload.encode(HabitTickPayload(key: key, day: day)))
                    if (try? await outbox.enqueue(item)) != nil { return }
                }
                yesterday[key] = before
                errorLine = "Most nincs kapcsolat, később próbáld újra."
            case .notFound, .conflict, .rejected, .dayWorkoutRunning:
                yesterday[key] = before
                errorLine = "A tegnapot már nem lehet módosítani."
            }
        }
    }

    public func clear() {
        generation += 1
        snapshot = nil; chains = []; phase = .idle; errorLine = nil; lastTicked = nil; yesterday = [:]
    }

    // MARK: Internals

    private func setStatus(_ key: String, _ status: SzStatus) {
        guard var s = snapshot else { return }
        var rows = s.rows ?? SzDay(date: s.day, habits: [])
        if let i = rows.habits.firstIndex(where: { $0.key == key }) {
            rows.habits[i].status = status
        } else if let def = s.catalog.chains.flatMap(\.defs).first(where: { $0.habitKey == key }) {
            rows.habits.append(SzHabit(id: def.id, key: key, chain: def.chainKey, position: def.position, title: def.title,
                                       mode: def.mode, status: status))
        }
        s.rows = rows
        apply(s)
    }

    private func restore(_ s: SzSnapshot) {
        apply(s)
        if lastTicked != nil, s.rows?.habits.first(where: { $0.key == lastTicked })?.status != .done { lastTicked = nil }
    }

    private func apply(_ s: SzSnapshot) {
        snapshot = s
        chains = HabitChains.build(catalog: s.catalog, day: s.rows, streaks: s.streaks)
    }

    private func persist() async {
        guard let s = snapshot else { return }
        try? await cache?.put(s, endpoint: Self.endpoint, date: s.day)
    }

    public nonisolated static func dayString(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }
}
