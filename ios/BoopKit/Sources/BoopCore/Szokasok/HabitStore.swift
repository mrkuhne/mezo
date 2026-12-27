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
    /// The day `yesterday` was read for.
    @ObservationIgnored private var yesterdayDay: String?

    @ObservationIgnored private let client: HabitClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let outbox: Outbox?
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private var generation = 0

    static let endpoint = "szokasok/day"
    static let maxAge: TimeInterval = 2 * 86_400

    /// The one half-done wizard (nil in previews and tests that do not need it).
    public let drafts: HabitDraftStore?
    /// His choices for the chain reminders, kept on the phone.
    public var reminders: SzReminderSettings { didSet { if reminders != oldValue { drafts?.saveReminders(reminders) } } }
    /// The Rutin's wake and bed times as the app last saw them (nil = not known; the reminders fall back to 06:30 / 22:30).
    public var wake: SzClock?
    public var bed: SzClock?
    /// The two reminder times as they ring now.
    public var reminderTimes: (morning: SzClock, evening: SzClock) {
        let t = HabitReminders.times(wake: wake, bed: bed)
        return (reminders.morningAt ?? t.morning, reminders.eveningAt ?? t.evening)
    }
    /// From when Ma leads with the evening chain: 18:00, or the evening reminder when that is earlier.
    public var eveningLead: DateComponents {
        let e = reminderTimes.evening
        return e.hour * 60 + e.minute < 18 * 60 ? DateComponents(hour: e.hour, minute: e.minute) : DateComponents(hour: 18, minute: 0)
    }

    public init(client: HabitClient?, cache: ServerCache?, outbox: Outbox? = nil, drafts: HabitDraftStore? = nil,
                clock: @escaping @Sendable () -> Date = { Date() }) {
        self.client = client; self.cache = cache; self.outbox = outbox; self.drafts = drafts; self.clock = clock
        self.reminders = drafts?.loadReminders() ?? SzReminderSettings()
        self.lancaidPending = drafts?.loadLancaid()
        self.builtInExperiments = drafts?.loadBuiltIn() ?? []
    }

    /// Szakértők experiments he kept into a chain; kept across launches.
    public private(set) var builtInExperiments: Set<String>

    public func markBuiltIn(_ experimentId: String) {
        guard builtInExperiments.insert(experimentId).inserted else { return }
        drafts?.saveBuiltIn(builtInExperiments)
    }

    /// How many of the unfinished Láncaid plan's new habits are still missing: a habit an earlier, partial run already
    /// created (same reading) or one he rests is not counted.
    public var lancaidRemaining: Int {
        guard let plan = lancaidPending else { return 0 }
        let present = Set(chains.flatMap(\.habits).filter(\.derived).map(\.metric)).union(restingMetrics)
        return (plan.morning + plan.evening).filter { $0.isNew && !present.contains($0.metric) }.count
    }

    /// The Rutin's chains that could not all be created yet (Ma shows „Fejezd be a láncaid").
    public private(set) var lancaidPending: LancaidPlan?
    /// A Láncaid run is in flight.
    public private(set) var lancaidRunning = false
    /// The last read did not come through: what is shown stays, but nothing is built on it.
    private var lastReadFailed = false

    /// Readings of habits he paused, in any chain — the Láncaid proposal never offers them again.
    public var restingMetrics: Set<String> {
        Set((snapshot?.catalog.chains ?? []).flatMap(\.defs).filter { !$0.isActive && $0.metric != "manual" }.map(\.metric))
    }

    /// Creates what the Rutin's „Láncaid" step accepted: a missing Reggeli/Esti chain first, then each new habit behind the
    /// ones already there. Safe to repeat — a habit whose reading is already in the chain is skipped. A failure keeps the plan
    /// pending; true when everything is in place.
    public func applyLancaid(_ plan: LancaidPlan) async -> Bool {
        guard !lancaidRunning else { return false }               // one run at a time (approve + „Befejezem")
        lancaidRunning = true
        defer { lancaidRunning = false }
        lancaidPending = plan; drafts?.saveLancaid(plan)
        guard let client else { return false }
        await refresh()                                          // never build on chains that were not loaded
        guard phase == .fresh, !lastReadFailed else { return false }
        do throws(PlanFetchError) {
            for (daypart, habits) in [("MORNING", plan.morning), ("EVENING", plan.evening)] where habits.contains(where: \.isNew) {
                let evening = daypart == "EVENING"
                let have = chains.first { $0.daypart == daypart }
                let chainKey: String
                if let have { chainKey = have.key }
                else { chainKey = try await client.createChain(title: evening ? "Esti lánc" : "Reggeli lánc", daypart: daypart).chainKey }
                let existing = have?.habits ?? []
                var position = have?.nextPosition ?? 1
                var room = HabitChains.cap - existing.count          // he may have filled the chain since the plan was made
                for h in habits {
                    guard room > 0, h.isNew, !restingMetrics.contains(h.metric),
                          !existing.contains(where: { $0.derived && $0.metric == h.metric }) else { continue }
                    let tick = SzDraftTick.derived(h.metric)
                    // no recipe, like the built-in habits: he wrote no „Miután …" and no celebration, and the server refuses
                    // a recipe or a link without them; the place in the chain says what comes after what
                    _ = try await client.createDef(SzDefCreate(chainKey: chainKey, title: h.title, mode: "DERIVED", metric: h.metric,
                                                               skillKey: tick.skill(evening: evening), xp: 10, position: position))
                    position += 1; room -= 1
                }
            }
        } catch {
            await refresh()
            return false
        }
        lancaidPending = nil; drafts?.saveLancaid(nil)
        await refresh()
        return true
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
        lastReadFailed = false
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
            lastReadFailed = true
            guard started == generation else { return }
            phase = snapshot == nil ? (error == .offline ? .offline : .failed) : (error == .offline ? .offline : phase)
        } catch {
            lastReadFailed = true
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
                errorLine = "Ezt Atlas magától méri, vagy a nap már lezárult — nem változtattam rajta."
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

    /// „Boop javasol": up to a few habit ideas from the AI. nil = it could not answer (offline, AI off or failed).
    public func suggest(chainKey: String?, hint: String? = nil) async -> [SzSuggestion]? {
        guard let client else { return nil }
        return try? await client.suggest(chainKey: chainKey, hint: hint)
    }

    // MARK: Writing habits (needs the net)

    @ObservationIgnored private var saving = false
    /// The last habit a wizard made, with the draft it came from.
    @ObservationIgnored private var lastMade: (draft: HabitDraft, defId: String)?

    /// The wizard opens clean: a line another action left behind is not its own.
    public func clearError() { errorLine = nil }

    /// The wizard's „Vállalom": creates (or, editing, updates) the habit, then rests the chosen one when the chain is
    /// full, clears the draft and refreshes. Returns false with a Hungarian line when the habit did not go out: then
    /// nothing was rested either. A habit that is in but could not get its place freed counts as saved (a second try
    /// would make it twice); the line says which one is still awake. One save at a time, whichever wizard asks; the
    /// same habit vowed again after it went in (he closed the wizard mid-save and resumed it) is already done.
    public func save(_ draft: HabitDraft, clearingDraft: Bool = true) async -> Bool {
        guard !saving else {
            errorLine = "Az előző mentés még tart, próbáld újra egy pillanat múlva."
            return false
        }
        saving = true
        defer { saving = false }
        errorLine = nil
        if let made = lastMade, made.draft == draft, chains.flatMap(\.habits).contains(where: { $0.defId == made.defId }) {
            if clearingDraft { forget(draft) }
            return true
        }
        guard let client else {
            errorLine = "Most nem tudom elmenteni — nincs kapcsolat."
            return false
        }
        if chains.first(where: { $0.key == draft.chainKey }) == nil { await refresh() }   // unloaded? read first
        do throws(PlanFetchError) {
            let chain: SzChainView
            if let have = chains.first(where: { $0.key == draft.chainKey })
                ?? chains.first(where: { $0.daypart == draft.chainKey && $0.isActive }) {
                chain = have
            } else if phase != .fresh {
                errorLine = "Most nem tudom elmenteni — nincs kapcsolat."
                return false
            } else if draft.chainKey == "MORNING" || draft.chainKey == "EVENING" {
                // no such chain yet (a first habit, or the evening one never built): make it, then add to it
                let evening = draft.chainKey == "EVENING"
                let made = try await client.createChain(title: evening ? "Esti lánc" : "Reggeli lánc", daypart: draft.chainKey)
                chain = SzChainView(key: made.chainKey, chainId: made.id, daypart: draft.chainKey, title: made.title,
                                    hue: evening ? .evening : .morning, isActive: true, habits: [], streak: nil)
            } else {
                errorLine = "Ez a lánc már nincs meg — válassz egy másikat."
                return false
            }
            if draft.anchor == nil, draft.editingDefId == nil || !draft.celebration.isEmpty {
                errorLine = "Válaszd ki azt is, mi után jön a szokás. Ez a második lépés."
                return false
            }
            if draft.needsPark(chain: chain), draft.parkDefId == nil {   // the chain loaded only now
                errorLine = "Ez a lánc tele van: válaszd ki, melyik szokás pihenjen."
                return false
            }
            if let id = draft.editingDefId {
                _ = try await client.updateDef(id: id, draft.patch())
            } else {
                let made = try await client.createDef(draft.createRequest(chain: chain))
                lastMade = (draft, made.id)
                if let park = draft.parkDefId, draft.needsPark(chain: chain) { await rest(park, in: chain, client) }
            }
        } catch {
            let kept = clearingDraft && draft.editingDefId == nil     // only then is it on the phone
            errorLine = error != .offline ? "Ezt most nem tudtam elmenteni, próbáld újra."
                : kept ? "Most nincs net — a varázsló megőrzi, amit beírtál." : "Most nincs net, később próbáld újra."
            await refresh()                                      // a chain made before the failure is seen next time
            return false
        }
        if clearingDraft { forget(draft) }
        await refresh()
        if clearingDraft { forget(draft) }                       // closed during the refresh: kept once more
        return true
    }

    /// Clears the half-done habit only when it is this one: he may have begun another since.
    private func forget(_ draft: HabitDraft) {
        if drafts?.load() == draft { drafts?.clear() }
    }

    private func rest(_ defId: String, in chain: SzChainView, _ client: HabitClient) async {
        do throws(PlanFetchError) {
            do throws(PlanFetchError) { _ = try await client.updateDef(id: defId, SzDefPatch(isActive: false)) }
            catch { _ = try await client.updateDef(id: defId, SzDefPatch(isActive: false)) }   // once more: safe to repeat
        } catch {
            let title = chain.habits.first { $0.defId == defId }?.title ?? "a kiválasztott szokás"
            errorLine = "Az új szokás megvan, de ezt most nem tudtam pihentetni: \(title). Így eggyel több szokás van a láncban."
        }
    }

    /// Any single change to a habit or a chain from the editors; refreshes after.
    public func apply(_ change: (HabitClient) async throws(PlanFetchError) -> Void) async -> Bool {
        errorLine = nil
        guard let client else { errorLine = "Most nem tudom elmenteni — nincs kapcsolat."; return false }
        do throws(PlanFetchError) {
            try await change(client)
        } catch {
            errorLine = error == .offline ? "Most nincs net, később próbáld újra." : "Ezt most nem tudtam elmenteni, próbáld újra."
            await refresh()                                      // a change that went half through shows as the server has it
            return false
        }
        await refresh()
        return true
    }

    /// Moves a running habit within its chain; the „Miután …" links follow.
    public func move(_ chain: SzChainView, from: Int, to: Int) async -> Bool {
        let r = ChainEdit.move(chain, from: from, to: to)
        return await apply { client throws(PlanFetchError) in
            try await client.reorder(chainId: chain.chainId, defIds: r.order)
            for l in r.links { try await Self.send(l, client) }
        }
    }

    /// Rests a habit for a while: out of the day, its past kept.
    public func rest(_ habit: SzHabitView, in chain: SzChainView) async -> Bool {
        await setActive(false, habit, ChainEdit.linksResting(habit, in: chain))
    }

    /// Brings a resting habit back to its old place. A full chain wakes nothing: another has to rest first.
    public func wake(_ habit: SzHabitView, in chain: SzChainView) async -> Bool {
        guard !chain.isFull else { return false }
        return await setActive(true, habit, ChainEdit.linksWaking(habit, in: chain))
    }

    /// What he asked for is the resting; a link that did not go through leaves a true sentence behind and is not an error.
    private func setActive(_ on: Bool, _ habit: SzHabitView, _ links: [SzLink]) async -> Bool {
        await apply { client throws(PlanFetchError) in
            _ = try await client.updateDef(id: habit.defId, SzDefPatch(isActive: on))
            for l in links { try? await Self.send(l, client) }
        }
    }

    private static func send(_ l: SzLink, _ client: HabitClient) async throws(PlanFetchError) {
        _ = try await client.updateDef(id: l.defId, SzDefPatch(anchorCopy: l.anchorCopy, anchorHabitKey: l.anchorHabitKey))
    }

    // MARK: Yesterday

    public var yesterdayKey: String { Self.dayString(clock().addingTimeInterval(-86_400)) }

    /// Yesterday's rows, for a forgotten tick. A failed read leaves the toggle hidden.
    public func loadYesterday() async {
        guard let client else { return }
        let day = yesterdayKey
        // The page stayed open past midnight: the shown rows are another day's, whatever the new read says.
        if yesterdayDay != day { yesterday = [:]; yesterdayDay = day }
        guard let rows = try? await client.day(day) else { return }
        // A read that was in flight across midnight answers for a day that is no longer yesterday: drop it.
        guard yesterdayDay == day else { return }
        yesterday = Dictionary(rows.habits.filter { $0.mode != "DERIVED" }.map { ($0.key, $0.status) },
                               uniquingKeysWith: { a, _ in a })
    }

    /// Flips a manual habit of yesterday: missed / pending → done, done → back. A refusal rolls back.
    public func toggleYesterday(_ key: String) async {
        let day = yesterdayKey
        // Never flip what he has not seen: after midnight a tap only brings the new yesterday.
        if yesterdayDay != day { await loadYesterday(); return }
        guard let client, let before = yesterday[key] else { return }
        errorLine = nil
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
        snapshot = nil; chains = []; phase = .idle; errorLine = nil; lastMade = nil; lastTicked = nil; yesterday = [:]; yesterdayDay = nil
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
