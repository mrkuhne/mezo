import Foundation
import Observation

/// Why a goal change did not go through: the call failed, or the preview he saw went stale and the numbers were
/// recomputed — `.stale` carries the new preview for the sheet to show (he confirms again).
public enum TDGoalError: Error, Equatable, Sendable {
    case failed(PlanFetchError)
    case stale(EvadPreview)
}

/// The Testadatok és célok page's data (Boop, `mezo-r36n9.288.29`).
///
/// **Cache-first, offline is an answer** (the Évad / Súly rule): every read is shown from the per-user `ServerCache`
/// at once and replaced by the fresh answer behind it; with no network the page keeps the last values with their age.
/// **Writes need the net and never half-apply**: a save that fails throws and leaves what is on screen as it was.
@MainActor @Observable
public final class TestadatokStore {
    public private(set) var profile: TDProfile?
    /// Today's kcal equation; nil without a goal or a profile.
    public private(set) var energy: TDDayEnergy?
    public private(set) var sleep: TDSleepGoal?
    public private(set) var history: TDHistory?
    /// The Monday card; nil when there is none or it is dismissed.
    public private(set) var card: TDWeeklyCard?
    public private(set) var explanation: TDExplanation?
    /// The active season (his goal lives in its draft); nil = none yet.
    public private(set) var season: EvadOverview?
    /// What is on screen came (partly) from the cache because the net was missing.
    public private(set) var offline = false
    /// Why the first read gave nothing at all (nil while anything is on screen).
    public private(set) var problem: PlanFetchError?
    public private(set) var loading = false
    /// The season read has succeeded live at least once (an answer, "none yet" included) — until then a missing
    /// `season` may only mean the read failed, so "no goal" must not be claimed.
    public private(set) var seasonKnown = false
    /// Why the last day-strip read gave nothing (the sheet / page says so).
    public private(set) var daysProblem: PlanFetchError?
    @ObservationIgnored private var age: TimeInterval?
    @ObservationIgnored private var primed = false
    @ObservationIgnored private var planned: String?
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    /// `saveProfile` refuses with `.rejected(profileIncomplete)` while the basics are missing — the UI opens the wizard.
    nonisolated public static let profileIncomplete = "PROFILE_INCOMPLETE"
    public static let maxAge: TimeInterval = 14 * 86_400
    static let key = "-"

    @ObservationIgnored private let client: TestadatokClient?
    @ObservationIgnored private let evad: EvadClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar

    public init(client: TestadatokClient?, evad: EvadClient?, cache: ServerCache?,
                clock: @escaping @Sendable () -> Date = { Date() }, calendar: Calendar = .current) {
        self.client = client; self.evad = evad; self.cache = cache; self.clock = clock; self.calendar = calendar
    }

    public var today: String { evadToday(clock(), calendar: calendar) }

    /// "3 órás adat" while cached values are on screen.
    public var ageText: String? { offline ? penzAgeText(age) : nil }

    /// He has an active season, so a goal exists.
    public var hasGoal: Bool { season != nil }

    // MARK: - Reading

    nonisolated static func attempt<T: Sendable>(_ op: @Sendable () async throws -> T) async -> Result<T, PlanFetchError> {
        do { return .success(try await op()) } catch { return .failure((error as? PlanFetchError) ?? .server) }
    }

    private func putCache<T: Codable & Sendable>(_ value: T, _ endpoint: String, _ date: String = key) async {
        try? await cache?.put(value, endpoint: "testadatok/\(endpoint)", date: date)
    }

    private func primeFromCache() async {
        guard let cache, !primed else { return }
        primed = true
        var ages: [TimeInterval] = []
        func hit<T: Codable & Sendable>(_ t: T.Type, _ e: String) async -> T? {
            guard let h = await cache.get(t, endpoint: "testadatok/\(e)", date: Self.key, maxAge: Self.maxAge) else { return nil }
            ages.append(h.age); return h.value
        }
        if profile == nil { profile = await hit(TDProfile.self, "profile") }
        if energy == nil { energy = await hit([TDDayEnergy].self, "energy")?.first }
        if sleep == nil { sleep = await hit(TDSleepGoal.self, "sleep") }
        if history == nil { history = await hit(TDHistory.self, "history") }
        if card == nil { card = await hit([TDWeeklyCard].self, "card")?.first }
        if explanation == nil { explanation = await hit([TDExplanation].self, "explanation")?.first }
        if season == nil { season = await hit([EvadOverview].self, "season")?.first }
        age = ages.max()
    }

    /// Shows the cached values at once, then replaces them with the fresh answers.
    /// A second call while a load runs waits for that one (it returns only when the data is in).
    public func load() async {
        if let running = loadTask { await running.value; return }
        let t = Task { await self.performLoad() }
        loadTask = t
        await t.value
        loadTask = nil
    }

    private func performLoad() async {
        guard let client else {
            if profile == nil { problem = .unauthorized }
            return
        }
        loading = true
        defer { loading = false }
        await primeFromCache()
        let date = today
        let evad = self.evad
        async let p = Self.attempt { try await client.profile() }
        async let e = Self.attempt { try await client.dayEnergy(date: date) }
        async let s = Self.attempt { try await client.sleepGoal() }
        async let h = Self.attempt { try await client.history() }
        async let c = Self.attempt { try await client.weeklyCard() }
        async let x = Self.attempt { try await client.explanation() }
        async let o = Self.attempt { () async throws -> EvadOverview? in
            do { return try await evad?.overview() } catch PlanFetchError.notFound { return nil }
        }
        let (rp, re, rs, rh, rc, rx, ro) = await (p, e, s, h, c, x, o)

        var sawOffline = false
        func note(_ f: PlanFetchError) { if f == .offline { sawOffline = true } }
        switch rp { case .success(let v): profile = v; await putCache(v, "profile"); case .failure(let f): note(f) }
        switch re { case .success(let v): energy = v; await putCache(v.map { [$0] } ?? [], "energy"); case .failure(let f): note(f) }
        switch rs { case .success(let v): sleep = v; await putCache(v, "sleep"); case .failure(let f): note(f) }
        switch rh { case .success(let v): history = v; await putCache(v, "history"); case .failure(let f): note(f) }
        switch rc { case .success(let v): card = v; await putCache(v.map { [$0] } ?? [], "card"); case .failure(let f): note(f) }
        switch rx { case .success(let v): explanation = v; await putCache(v.map { [$0] } ?? [], "explanation"); case .failure(let f): note(f) }
        if evad != nil {
            switch ro { case .success(let v): season = v; seasonKnown = true; await putCache(v.map { [$0] } ?? [], "season"); case .failure(let f): note(f) }
        }
        offline = sawOffline
        if !sawOffline { age = nil }
        if profile == nil {
            if case .failure(let f) = rp { problem = f }
        } else {
            problem = nil
        }
    }

    /// Only the profile — for a screen that needs its sex field before the Test page was ever opened.
    public func loadProfile() async {
        await primeFromCache()
        guard profile == nil, let client else { return }
        if case .success(let v) = await Self.attempt({ try await client.profile() }), profile == nil {
            profile = v
            await putCache(v, "profile")
        }
    }

    /// Only the Monday card — the Ma page's light read (it opens at launch; the full page load waits for the Test tab).
    public func loadCard() async {
        await primeFromCache()
        guard let client else { return }
        if case .success(let c) = await Self.attempt({ try await client.weeklyCard() }) {
            card = c
            await putCache(c.map { [$0] } ?? [], "card")
        }
    }

    /// Usable days (judged good, or marked complete) in the 28 days ending yesterday — the new learner's count toward
    /// the first learning (10). Nil when none of the four weeks could be read.
    /// The latest weekly estimate even when its card was dismissed — „A heted” still shows that week's learning.
    public func loadExplanation() async {
        if explanation == nil, let cache {
            explanation = await cache.get([TDExplanation].self, endpoint: "testadatok/explanation", date: Self.key, maxAge: Self.maxAge)?.value.first
        }
        guard let client else { return }
        if case .success(let x) = await Self.attempt({ try await client.explanation() }) {
            explanation = x; await putCache(x.map { [$0] } ?? [], "explanation")
        }
    }

    public func usableLast28() async -> Int? {
        var total = 0
        var read = false
        for back in [28, 21, 14, 7] {
            guard let start = tdAddDays(today, -back) else { continue }
            let d = await days(weekStart: start)
            if daysProblem == nil || !d.isEmpty { read = true }
            total += d.filter { $0.status == "usable" || $0.status == "confirmed_complete" }.count
        }
        return read ? total : nil
    }

    // MARK: - Body data

    /// Reads the profile fresh, lays the edit over it and PUTs the whole — nothing he did not touch is wiped. On any
    /// failure nothing changes on screen.
    public func saveProfile(_ edit: TDProfileEdit) async throws(PlanFetchError) {
        guard let client else { throw .unauthorized }
        let current = try await client.profile()
        let merged = current.merged(edit)
        // The server needs sex, height and birth date: without them route to the guided setup instead of a 400.
        guard merged.sex != nil, merged.heightCm != nil, merged.birthDate != nil else { throw .rejected(Self.profileIncomplete) }
        let saved = try await client.saveProfile(merged)
        profile = saved
        await putCache(saved, "profile")
        await refreshEnergy()
    }

    private func refreshEnergy() async {
        guard let client else { return }
        let date = today
        if case .success(let e) = await Self.attempt({ try await client.dayEnergy(date: date) }) {
            energy = e
            await putCache(e.map { [$0] } ?? [], "energy")
        }
    }

    // MARK: - The goal (through the season)

    /// The season's draft the goal editor starts from, read fresh from the server right now (never the snapshot of the
    /// last load or the cache — a stale one would overwrite newer training settings): the active season's own, else
    /// the server's first draft.
    public func baseDraft() async throws(PlanFetchError) -> EvadDraft {
        if let d = try await refreshSeason()?.season.draft { return d }
        guard let evad else { throw .unauthorized }
        return try await evad.firstDraft()
    }

    /// What each tempo would do, three previews in parallel. Maintain has no pace: one preview, under Közepes.
    public func tempoPreviews(trajectory: String, targetKg: Double?) async -> [TDTempo: Result<EvadPreview, PlanFetchError>] {
        let base: EvadDraft
        do { base = try await baseDraft() } catch {
            return Dictionary(uniqueKeysWithValues: TDTempo.allCases.map { ($0, .failure(error)) })
        }
        let id = season?.season.id
        let evad = self.evad
        let tempos: [TDTempo] = trajectory == "maintain" ? [.kozepes] : TDTempo.allCases
        func preview(_ t: TDTempo) async -> Result<EvadPreview, PlanFetchError> {
            let d = tdGoalDraft(base: base, trajectory: trajectory, targetKg: targetKg, tempo: t, anchor: nil)
            return await Self.attempt {
                guard let evad else { throw PlanFetchError.unauthorized }
                if let id { return try await evad.preview(id: id, d) }
                return try await evad.previewDraft(d)
            }
        }
        var out: [TDTempo: Result<EvadPreview, PlanFetchError>] = [:]
        await withTaskGroup(of: (TDTempo, Result<EvadPreview, PlanFetchError>).self) { group in
            for t in tempos { group.addTask { (t, await preview(t)) } }
            for await (t, r) in group { out[t] = r }
        }
        return out
    }

    private func fetchSeason() async throws(PlanFetchError) -> EvadOverview? {
        guard let evad else { throw .unauthorized }
        do throws(PlanFetchError) { return try await evad.overview() } catch .notFound { return nil }
    }

    /// Reads the season from the server and keeps it as what is on screen.
    private func refreshSeason() async throws(PlanFetchError) -> EvadOverview? {
        let fresh = try await fetchSeason()
        season = fresh
        seasonKnown = true
        return fresh
    }

    /// Saves the goal: the season is read fresh, `change` is laid over the server's CURRENT draft (so nothing else —
    /// training days, sport, block — is touched), then preview → apply; with no season, create + activate. A stale
    /// preview is re-previewed once and thrown as `.stale(newPreview)`; any other refusal comes as `.failed`.
    public func applyGoal(_ change: (EvadDraft) -> EvadDraft) async throws(TDGoalError) {
        guard let evad else { throw .failed(.unauthorized) }
        var stale: EvadPreview?
        do throws(PlanFetchError) {
            if let current = try await refreshSeason() {
                let id = current.season.id
                let draft = change(current.season.draft)
                let p = try await evad.preview(id: id, draft)
                do throws(PlanFetchError) {
                    _ = try await evad.apply(id: id, draft, fingerprint: p.fingerprint)
                } catch .conflict("SEASON_PREVIEW_STALE") {
                    stale = try await evad.preview(id: id, draft)
                }
            } else {
                // A season created by an earlier attempt whose activation failed is activated, never created twice.
                let id: String
                if let planned { id = planned } else {
                    let first = try await evad.firstDraft()
                    id = try await evad.create(change(first)).id
                    planned = id
                }
                _ = try await evad.activate(id: id)
                planned = nil
            }
            if stale == nil { _ = try await refreshSeason() }
        } catch {
            throw .failed(error)
        }
        if let stale { throw .stale(stale) }
        await putCache(season.map { [$0] } ?? [], "season")
        await refreshEnergy()
    }

    // MARK: - The week and its marks

    /// The days of the week starting `weekStart`, up to yesterday (the server never judges today or later). Offline it
    /// serves the last answer for that week.
    public func days(weekStart: String) async -> [TDIntakeDay] {
        guard let client else { return [] }
        let yesterday = tdAddDays(today, -1) ?? today
        let end = tdAddDays(weekStart, 6) ?? weekStart
        let to = min(end, yesterday)
        guard weekStart <= to else { daysProblem = nil; return [] }
        do throws(PlanFetchError) {
            let d = try await client.days(from: weekStart, to: to)
            daysProblem = nil
            await putCache(d, "days", weekStart)
            return d
        } catch {
            daysProblem = error
            if error == .offline,
               let hit = await cache?.get([TDIntakeDay].self, endpoint: "testadatok/days", date: weekStart, maxAge: Self.maxAge) {
                return hit.value
            }
            return []
        }
    }

    /// Marks a logged past day complete / incomplete, or clears the mark (`complete == nil`); then re-reads what the
    /// re-chain touched. Today and the future are refused here before any call.
    public func mark(_ date: String, complete: Bool?) async throws(PlanFetchError) -> TDMarkResult {
        guard let client else { throw .unauthorized }
        guard date < today else { throw .rejected("INTAKE_DAY_NOT_PAST") }
        let result: TDMarkResult
        if let complete { result = try await client.mark(date: date, complete: complete) }
        else { result = try await client.clearMark(date: date) }
        if let h = try? await client.history() { history = h; await putCache(h, "history") }
        if case .success(let c) = await Self.attempt({ try await client.weeklyCard() }) {
            card = c; await putCache(c.map { [$0] } ?? [], "card")
        }
        if case .success(let x) = await Self.attempt({ try await client.explanation() }) {
            explanation = x; await putCache(x.map { [$0] } ?? [], "explanation")
        }
        await refreshEnergy()
        return result
    }

    /// „Rendben": dismisses the Monday card on the server (cross-device); the card goes once the server says so.
    public func dismissCard() async {
        guard let client, let c = card else { return }
        do throws(PlanFetchError) {
            try await client.dismissCard(weekStart: c.weekStart)
            card = nil
        } catch .notFound {
            card = nil
        } catch {
            return
        }
        await putCache([TDWeeklyCard](), "card")
    }
}
