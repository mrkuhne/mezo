import Foundation
import Observation

// Every mezociklus he made, on the phone (mezo-r36n9.177, spec 2026-11-26-boop-mezociklus-kezeles-design.md):
// the running one, the planned ones, the closed ones and the reusable templates, as display cards; the lifecycle
// actions (start, activate, rerun, restart, save to template, close); and the closed run's report. The grouping is
// pure (`mezoCards`), the model owns loading (cache first, fresh behind) and one action at a time.

public struct MezoDayPeek: Equatable, Sendable {
    public let name: String
    public let focus: String
    public let exerciseCount: Int
    /// What the day works, exercise by exercise: picks the day's picture (`TrainScene`).
    public var loads: [TrainScene.Load] = []
    public var scene: String { TrainScene.workout(loads, name: focus) }
}

public enum MezoStart: Equatable, Sendable {
    case today
    /// yyyy-MM-dd, a Monday ahead.
    case monday(String)
}

public struct MezoCard: Identifiable, Equatable, Sendable {
    /// `paused`: the current run, stopped by him (mezo-r36n9.288.28) — `MezoGroups.running` holds it too.
    public enum Kind: Equatable, Sendable { case running, paused, planned, closed, template }

    /// Unique across kinds (a template and a run never share it).
    public let id: String
    public let kind: Kind
    public let title: String
    /// „okt. 13-tól” (running / planned), „júl. 7. – aug. 17.” (closed), empty for a template.
    public let dateText: String
    public let split: String?
    public let weeks: Int
    public private(set) var currentWeek: Int
    /// The weekly load shape, 0…1, from the phase curve.
    public let loads: [Double]
    /// The phase names in his words (Alap / Építés / Csúcs / Pihenőhét).
    public let phases: [String]
    /// Working sets per muscle over the whole week, relative to the most-worked muscle (0…1).
    public var heat: [String: Double]
    public let runCount: Int
    public let hasReport: Bool
    /// Share of planned sessions done (0…1), once the closed run's report is loaded.
    public var adherence: Double?
    public let templateId: String?
    public let blockId: String?
    public var days: [MezoDayPeek]
    /// yyyy-MM-dd; nil for a template.
    public var startDate: String? = nil
    /// yyyy-MM-dd the run was paused and the meso-week it stopped in; nil unless `paused`.
    public var pausedOn: String? = nil
    public var pausedWeek: Int? = nil
    /// yyyy-MM-dd the run ends (the day after its last day); nil for a template.
    public var endDate: String? = nil
    /// A–B weeks (mezo-r36n9.593): each week's own days; empty for a one-week block. `days` and `heat` are then the week
    /// he is in, or A.
    public var weekDays: [BlockWeek: [MezoDayPeek]] = [:]
    /// The week he is in; nil before the start, after the end, in the light week and in a template.
    public var currentLetter: BlockWeek? {
        guard !weekDays.isEmpty, kind == .running || kind == .paused else { return nil }
        return letter(of: pausedWeek ?? currentWeek)
    }

    /// The card as it stands on `today`: a running one with two alternating weeks is in the calendar's week, whatever the
    /// server last counted (see `BlockPlan.on`).
    func on(_ today: Date) -> MezoCard {
        guard kind == .running, !weekDays.isEmpty, let startDate else { return self }
        var c = self
        c.currentWeek = BlockDraft.startedWeek(from: startDate, weeks: weeks, today: today)
        return c.only(c.currentLetter ?? .a)
    }

    /// When a tap on „Indítás" can start it: two alternating weeks are calendar weeks, so they begin on a Monday.
    /// `today` is yyyy-MM-dd.
    public func starts(today: String) -> MezoStart {
        guard !weekDays.isEmpty, let monday = mezoMondayFrom(today), monday != today else { return .today }
        guard kind == .planned, let start = startDate.map({ String($0.prefix(10)) }) else { return .monday(monday) }
        return start <= today ? .today : .monday(start)
    }

    /// A week's letter as he reads it; the light week stands outside the rounds and has none.
    public func letter(of week: Int) -> BlockWeek? {
        weekDays.isEmpty || phases.indices.contains(week - 1) && phases[week - 1] == "Pihenőhét" ? nil : .of(week)
    }

    /// The card as one of its two weeks shows it.
    public func only(_ week: BlockWeek?) -> MezoCard {
        guard let week, let list = weekDays[week] else { return self }
        var c = self
        c.days = list
        c.heat = mezoHeat(list.flatMap { $0.loads.map { (muscle: $0.muscle, sets: $0.sets) } })
        return c
    }

    fileprivate func splitting(_ letters: [String?]) -> MezoCard {
        guard letters.contains(where: { $0 != nil }), letters.count == days.count else { return self }
        var c = self
        for w in BlockWeek.allCases { c.weekDays[w] = zip(days, letters).filter { $0.1 == w.rawValue }.map(\.0) }
        return c.only(c.currentLetter ?? .a)
    }
}

/// What the Mezociklus home leads with (mezo-r36n9.288.28, spec 2026-12-08 §5).
public enum MezoHomeState: Equatable, Sendable {
    case running(MezoCard)
    /// `days`: how long it has been paused; 14 or more is a long pause.
    case paused(MezoCard, days: Int)
    case plannedOnly(MezoCard)
    case empty

    public static let longPauseDays = 14
}

/// The home's state from the groups: the current run (running or paused) first, else the next planned run.
public func mezoHomeState(_ g: MezoGroups, today: Date) -> MezoHomeState {
    if let r = g.running {
        if r.kind == .paused { return .paused(r, days: mezoDaysSince(r.pausedOn, today: today)) }
        return .running(r)
    }
    if let next = g.upcoming.first { return .plannedOnly(next) }
    return .empty
}

/// Whole days from `iso` (yyyy-MM-dd) to `today` in Budapest; 0 when unknown or in the future.
public func mezoDaysSince(_ iso: String?, today: Date) -> Int {
    guard let iso else { return 0 }
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
    let f = DateFormatter()
    f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
    guard let d = f.date(from: String(iso.prefix(10))) else { return 0 }
    return max(0, cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: today)).day ?? 0)
}

/// The Monday on or after `iso` (both yyyy-MM-dd); nil for something that is not a day.
func mezoMondayFrom(_ iso: String) -> String? {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
    let f = DateFormatter()
    f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
    guard let day = f.date(from: iso) else { return nil }
    let ahead = (9 - cal.component(.weekday, from: day)) % 7   // 1 = Sunday, 2 = Monday
    return cal.date(byAdding: .day, value: ahead, to: day).map(f.string(from:))
}

public struct MezoGroups: Equatable, Sendable {
    public var running: MezoCard?
    public var upcoming: [MezoCard]
    public var closed: [MezoCard]
    public var templates: [MezoCard]

    func on(_ today: Date) -> MezoGroups {
        var g = self
        g.running = running?.on(today)
        return g
    }

    public static let empty = MezoGroups(running: nil, upcoming: [], closed: [], templates: [])
    public var isEmpty: Bool { running == nil && upcoming.isEmpty && closed.isEmpty && templates.isEmpty }
}

// MARK: - the pure grouping

public func mezoCards(blocks: [WireBlock], templates: [WireTemplate]) -> MezoGroups {
    let running = blocks.first { $0.status == "active" }.map { card(block: $0, kind: .running) }
        ?? blocks.first { $0.status == "paused" }.map { card(block: $0, kind: .paused) }
    let upcoming = blocks.filter { $0.status == "planned" }
        .sorted { ($0.startDate ?? "") < ($1.startDate ?? "") }
        .map { card(block: $0, kind: .planned) }
    let closed = blocks.filter { $0.status == "archived" }
        .sorted { ($0.closedAt ?? $0.endDate ?? "") > ($1.closedAt ?? $1.endDate ?? "") }
        .map { card(block: $0, kind: .closed) }
    let cards = templates.compactMap { t -> MezoCard? in
        guard let id = t.id else { return nil }
        let days = (t.json["days"]?.array ?? []).map { d in
            (name: d["day"]?.string ?? "", focus: d["type"]?.string ?? "",
             sets: (d["exercises"]?.array ?? []).map { (muscle: $0["muscle"]?.string ?? "", sets: $0["workingSets"]?.int ?? 0) })
        }
        return MezoCard(id: "t:\(id)", kind: .template, title: t.title ?? "", dateText: "", split: t.split,
                        weeks: t.weeks, currentWeek: 0, loads: mezoLoads(t.phaseCurve), phases: mezoPhases(t.phaseCurve),
                        heat: mezoHeat(days.flatMap(\.sets)), runCount: t.runCount, hasReport: false, adherence: nil,
                        templateId: id, blockId: nil,
                        days: days.map { MezoDayPeek(name: $0.name, focus: $0.focus, exerciseCount: $0.sets.count,
                                                     loads: $0.sets.map { .init(muscle: $0.muscle, sets: $0.sets) }) })
            .splitting((t.json["days"]?.array ?? []).map { $0["weekVariant"]?.string })
    }
    return MezoGroups(running: running, upcoming: upcoming, closed: closed, templates: cards)
}

private func card(block b: WireBlock, kind: MezoCard.Kind) -> MezoCard {
    let days = b.days ?? []
    let date: String = switch kind {
    case .closed: mezoRangeText(b.startDate, b.endDate)
    default: b.startDate.map(mezoFromText) ?? ""
    }
    return MezoCard(id: "b:\(b.id)", kind: kind, title: b.title, dateText: date, split: b.split, weeks: b.weeks,
                    currentWeek: b.currentWeek, loads: mezoLoads(b.phaseCurve), phases: mezoPhases(b.phaseCurve),
                    heat: mezoHeat(days.flatMap { $0.exercises.map { (muscle: $0.muscle, sets: $0.workingSets) } }),
                    runCount: 0, hasReport: b.hasReport ?? false, adherence: nil, templateId: b.templateId, blockId: b.id,
                    days: days.map { MezoDayPeek(name: $0.day, focus: $0.type, exerciseCount: $0.exercises.count,
                                                 loads: $0.exercises.map { .init(muscle: $0.muscle, sets: $0.workingSets) }) },
                    startDate: b.startDate, pausedOn: b.pausedOn, pausedWeek: b.pausedWeek, endDate: b.endDate)
        .splitting(days.map(\.weekVariant))
}

func mezoLoads(_ curve: [String]) -> [Double] {
    curve.map { switch $0 { case "MEV": 0.45; case "MAV": 0.72; case "MRV": 1.0; case "Deload": 0.3; default: 0.5 } }
}

func mezoPhases(_ curve: [String]) -> [String] {
    curve.map { switch $0 { case "MEV": "Alap"; case "MAV": "Építés"; case "MRV": "Csúcs"; case "Deload": "Pihenőhét"; default: "" } }
}

func mezoHeat(_ rows: [(muscle: String, sets: Int)]) -> [String: Double] {
    var sum: [String: Int] = [:]
    for r in rows where !r.muscle.isEmpty { sum[r.muscle, default: 0] += r.sets }
    guard let top = sum.values.max(), top > 0 else { return [:] }
    return sum.mapValues { Double($0) / Double(top) }
}

private let mezoMonths = ["jan.", "febr.", "márc.", "ápr.", "máj.", "jún.", "júl.", "aug.", "szept.", "okt.", "nov.", "dec."]

private func mezoParts(_ iso: String) -> (month: Int, day: Int)? {
    let p = iso.prefix(10).split(separator: "-")
    guard p.count == 3, let m = Int(p[1]), let d = Int(p[2]), (1...12).contains(m) else { return nil }
    return (m, d)
}

/// „okt. 13-tól”, „márc. 5-től” — the -tól/-től follows how the number is said.
public func mezoFromText(_ iso: String) -> String {
    guard let (m, d) = mezoParts(iso) else { return "" }
    let back: Bool = {
        let last = d % 10
        if last == 0 { return d != 10 } // tíz → től; húsz, harminc → tól
        return [3, 6, 8].contains(last)
    }()
    return "\(mezoMonths[m - 1]) \(d)-\(back ? "tól" : "től")"
}

/// „júl. 7. – aug. 17.”
public func mezoRangeText(_ start: String?, _ end: String?) -> String {
    func one(_ iso: String?) -> String? { iso.flatMap(mezoParts).map { "\(mezoMonths[$0.month - 1]) \($0.day)." } }
    switch (one(start), one(end)) {
    case let (s?, e?): return "\(s) – \(e)"
    case let (s?, nil): return s
    default: return ""
    }
}

// MARK: - the model

@Observable @MainActor
public final class MezociklusokModel {
    public enum Phase: Equatable { case loading, ready, failed(PlanFetchError) }

    struct Snapshot: Codable, Sendable { var blocks: [WireBlock]; var templates: [WireTemplate] }
    static let cacheEndpoint = "train/mezociklusok"
    static let cacheKey = "-"
    static let cacheMaxAge: TimeInterval = 30 * 86_400
    static let reportLimit = 8

    public private(set) var phase: Phase = .loading
    /// The running block turns to its other week with the calendar, also while the list is an older one.
    public var groups: MezoGroups { listed.on(clock()) }
    private var listed: MezoGroups = .empty
    /// The cached copy's age while the server cannot be reached; nil when the list is fresh.
    public private(set) var ageText: String?
    public private(set) var busy = false
    /// Why the last action did not happen, in his words.
    public private(set) var lastError: String?
    /// Loaded reports of closed runs, by block id.
    public private(set) var reports: [String: WireReport] = [:]

    public var offline: Bool { ageText != nil }

    @ObservationIgnored private let client: PlanClient
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let clock: () -> Date
    @ObservationIgnored private var closedButNotStarted: String?
    /// When the list last came fresh from the server: a later failed refresh shows the kept list with this age.
    @ObservationIgnored private var freshAt: Date?

    public init(client: PlanClient, cache: ServerCache?, clock: @escaping () -> Date = Date.init) {
        self.client = client
        self.cache = cache
        self.clock = clock
    }

    /// The cached list first (so the page is never blank), then the server's; offline keeps the copy with its age.
    public func load() async {
        if phase != .ready, let hit = await cache?.get(Snapshot.self, endpoint: Self.cacheEndpoint, date: Self.cacheKey,
                                                       maxAge: Self.cacheMaxAge) {
            apply(hit.value)
            phase = .ready
            ageText = YearPlanModel.ageText(hit.age)
        }
        do {
            let blocks = try await client.allBlocks()
            let templates = try await client.templates()
            let snap = Snapshot(blocks: blocks, templates: templates)
            apply(snap)
            ageText = nil
            freshAt = clock()
            phase = .ready
            try? await cache?.put(snap, endpoint: Self.cacheEndpoint, date: Self.cacheKey)
            await loadReports()
        } catch {
            if phase != .ready {
                phase = .failed(error)
            } else if ageText == nil, let freshAt {
                // A refresh after a good load failed: keep the list, but say how old it is and lock the actions.
                ageText = YearPlanModel.ageText(max(0, clock().timeIntervalSince(freshAt)))
            }
        }
    }

    private func apply(_ snap: Snapshot) {
        var g = mezoCards(blocks: snap.blocks, templates: snap.templates)
        for i in g.closed.indices { g.closed[i].adherence = adherence(reports[g.closed[i].blockId ?? ""]) }
        listed = g
    }

    private func adherence(_ r: WireReport?) -> Double? {
        r?.adherence?.completionPct.map { Double($0) / 100 }
    }

    private func loadReports() async {
        let ids = groups.closed.filter(\.hasReport).prefix(Self.reportLimit).compactMap(\.blockId)
            .filter { reports[$0] == nil }
        guard !ids.isEmpty else { return }
        let client = client
        let loaded = await withTaskGroup(of: (String, WireReport?).self) { group in
            for id in ids { group.addTask { (id, try? await client.report(id: id)) } }
            var out: [String: WireReport] = [:]
            for await (id, r) in group { if let r { out[id] = r } }
            return out
        }
        reports.merge(loaded) { _, new in new }
        for i in listed.closed.indices { listed.closed[i].adherence = adherence(reports[listed.closed[i].blockId ?? ""]) }
    }

    // MARK: actions — one at a time; a tap while one runs is ignored

    private var today: String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        let c = cal.dateComponents([.year, .month, .day], from: clock())
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private func act<T>(_ op: () async throws(PlanFetchError) -> T) async -> T? {
        guard !busy else { return nil }
        busy = true
        lastError = nil
        closedButNotStarted = nil
        defer { busy = false }
        do {
            let result = try await op()
            await load()
            return result
        } catch {
            lastError = closedButNotStarted.map { "A(z) „\($0)” lezárult, de az új nem indult el. " } .map { $0 + Self.message(error) }
                ?? Self.message(error)
            await load()
            return nil
        }
    }

    /// Closes the running one first (so it keeps its report), then runs `start`. When the start fails after the
    /// close, the error says the old one is already closed.
    private func replacingRunning(_ start: () async throws(PlanFetchError) -> WireBlock) async throws(PlanFetchError) -> WireBlock {
        guard let running = groups.running, let id = running.blockId else { return try await start() }
        _ = try await client.closeBlock(id: id, selfEval: nil)
        do throws(PlanFetchError) {
            return try await start()
        } catch {
            closedButNotStarted = running.title
            throw error
        }
    }

    public func starts(_ card: MezoCard) -> MezoStart { card.starts(today: today) }

    public func start(template: MezoCard) async -> WireBlock? {
        guard let id = template.templateId else { return nil }
        let day = today
        return await act { () throws(PlanFetchError) -> WireBlock in
            if case .monday(let monday) = template.starts(today: day) {
                return try await client.startTemplate(id: id, startDate: monday, status: "planned")
            }
            return try await replacingRunning { () throws(PlanFetchError) -> WireBlock in
                try await client.startTemplate(id: id, startDate: day, status: "active")
            }
        }
    }

    public func activate(planned: MezoCard) async -> WireBlock? {
        guard let id = planned.blockId else { return nil }
        return await act { () throws(PlanFetchError) -> WireBlock in
            try await replacingRunning { () throws(PlanFetchError) -> WireBlock in try await client.activate(id: id) }
        }
    }

    public func rerun(closed: MezoCard) async -> WireBlock? {
        guard let id = closed.blockId else { return nil }
        let day = today
        return await act { () throws(PlanFetchError) -> WireBlock in
            if case .monday(let monday) = closed.starts(today: day) {
                return try await client.startTemplate(id: try await client.rerun(id: id), startDate: monday, status: "planned")
            }
            return try await replacingRunning { () throws(PlanFetchError) -> WireBlock in
                let templateId = try await client.rerun(id: id)
                return try await client.startTemplate(id: templateId, startDate: day, status: "active")
            }
        }
    }

    public func restart(running: MezoCard, updateTemplate: Bool) async -> WireBlock? {
        guard let id = running.blockId else { return nil }
        return await act { () throws(PlanFetchError) -> WireBlock in
            try await client.restart(id: id, updateTemplate: updateTemplate)
        }
    }

    public func saveToTemplate(running: MezoCard) async -> Bool {
        guard let id = running.blockId else { return false }
        return await act { () throws(PlanFetchError) -> String in try await client.saveToTemplate(id: id) } != nil
    }

    public func close(running: MezoCard, selfEval: String?) async -> WireBlock? {
        guard let id = running.blockId else { return nil }
        let note = selfEval?.trimmingCharacters(in: .whitespacesAndNewlines)
        return await act { () throws(PlanFetchError) -> WireBlock in
            try await client.closeBlock(id: id, selfEval: (note?.isEmpty ?? true) ? nil : note)
        }
    }

    /// Pauses the running run (mezo-r36n9.288.28): instant, the home offers an undo (`resume` the same day).
    public func pause(running: MezoCard) async -> WireBlock? {
        guard let id = running.blockId else { return nil }
        return await act { () throws(PlanFetchError) -> WireBlock in try await client.pause(id: id) }
    }

    /// Resumes the paused run in the week it stopped in; the same day as the pause it is the undo.
    public func resume(paused: MezoCard) async -> WireBlock? {
        guard let id = paused.blockId else { return nil }
        return await act { () throws(PlanFetchError) -> WireBlock in try await client.resume(id: id) }
    }

    /// Deletes a run (any state) or a template; logged workouts and records stay.
    public func delete(_ card: MezoCard) async -> Bool {
        if card.kind == .template {
            guard let id = card.templateId else { return false }
            return await act { () throws(PlanFetchError) -> Bool in try await client.deleteTemplate(id: id); return true } != nil
        }
        guard let id = card.blockId else { return false }
        return await act { () throws(PlanFetchError) -> Bool in try await client.deleteBlock(id: id); return true } != nil
    }

    /// The end date a resume today would give (yyyy-MM-dd): whole weeks so today falls in the week it stopped in —
    /// the server's rule, shown in the confirmation before he taps.
    public nonisolated static func resumeEnd(paused: MezoCard, today: Date) -> String? {
        guard let start = paused.startDate, let end = paused.endDate, let week = paused.pausedWeek else { return nil }
        let since = mezoDaysSince(start, today: today)
        let shift = max(0, since / 7 + 1 - week) * 7
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        let f = DateFormatter()
        f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let e = f.date(from: String(end.prefix(10))), let moved = cal.date(byAdding: .day, value: shift, to: e) else { return nil }
        return f.string(from: moved)
    }

    /// Where a planned run moves on resume — the server's rule: only when it starts before the resumed run's new end,
    /// and then it starts exactly at that end (yyyy-MM-dd); nil when it stays put.
    public nonisolated static func resumedPlannedStart(newEnd: String, planned: MezoCard) -> String? {
        guard let start = planned.startDate else { return nil }
        return String(start.prefix(10)) < String(newEnd.prefix(10)) ? String(newEnd.prefix(10)) : nil
    }

    /// Where the running one stands, for the restart sheet. `done` (workouts done) only when it can be counted from
    /// logged data — the list does not carry it, so it is nil rather than a guess.
    public nonisolated static func restartStats(running: MezoCard) -> (week: Int, of: Int, done: Int?) {
        (running.currentWeek, running.weeks, nil)
    }

    /// The planned ones a restart today throws away: the server discards a planned run (with no logged session) that
    /// starts after today and before the restarted run's end — the new run lands on its weeks.
    public nonisolated static func restartDrops(running: MezoCard, upcoming: [MezoCard], today: Date) -> [MezoCard] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        let start = cal.startOfDay(for: today)
        guard let end = cal.date(byAdding: .day, value: running.weeks * 7, to: start) else { return [] }
        let f = DateFormatter()
        f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return upcoming.filter { c in
            guard c.kind == .planned, let d = c.startDate.flatMap(f.date(from:)) else { return false }
            return d > start && d < end
        }
    }

    public nonisolated static func message(_ error: PlanFetchError) -> String {
        switch error {
        case .offline: "Most nem érem el a szervert — próbáld újra, ha van net."
        case .unauthorized: "Lejárt a bejelentkezésed. Lépj be újra."
        case .notFound: "Ezt a mezociklust már nem találom."
        case .conflict("SEASON_REQUIRED"): "Mezociklust csak futó Rutinban indíthatsz. A Ma oldalon építhetsz egyet."
        case .conflict("TRAIN_MESO_NOT_ACTIVE"): "Ez a mezociklus közben már nem fut, ezért nem változott."
        case .conflict("TRAIN_MESO_NOT_PAUSED"): "Ez a mezociklus már fut, nincs mit folytatni."
        case .conflict("TRAIN_MESO_WEEKS_OVERLAP"): "Így belecsúszna a következő tervezett mezociklusodba."
        case .rejected("TRAIN_MESO_WEEKS_INVALID"): "A már elkezdett heteket nem lehet levágni, a könnyített hét pedig csak előtted álló hét lehet."
        case .rejected("TRAIN_DAY_NAME_INVALID"): "A nap neve 1 és 40 karakter között legyen."
        case .conflict: "Ez közben megváltozott, ezért nem történt semmi."
        case .rejected: "A szerver ezt így nem fogadta el."
        case .dayWorkoutRunning: "Most fut egy edzésed — fejezd be előbb."
        case .server: "Valami elakadt a szerveren. Próbáld újra kicsit később."
        }
    }
}

// MARK: - the report

@Observable @MainActor
public final class MezoReportModel {
    public enum AIState: Equatable, Sendable { case pending, ready(String), off, failed }
    public enum Phase: Equatable { case loading, ready, failed(PlanFetchError) }

    public private(set) var phase: Phase = .loading
    public private(set) var report: WireReport?
    public var aiState: AIState { report.map(Self.aiState(of:)) ?? .pending }

    @ObservationIgnored private let client: PlanClient
    @ObservationIgnored private let interval: Duration
    @ObservationIgnored private var poll: Task<Void, Never>?

    public init(client: PlanClient, interval: Duration = .seconds(10)) {
        self.client = client
        self.interval = interval
    }

    public nonisolated static func aiState(of r: WireReport) -> AIState {
        if r.aiEvalEnabled == false { return .off }
        switch r.aiEvalStatus {
        case "ready": return r.aiEval.map { .ready($0) } ?? .off
        case "pending": return .pending
        case "failed": return .failed
        default: return .off
        }
    }

    /// Reads the report; while Boop's evaluation is pending it re-reads every `interval` until it is not.
    public func load(blockId: String) async {
        poll?.cancel()
        do {
            report = try await client.report(id: blockId)
            phase = .ready
        } catch {
            if report == nil { phase = .failed(error) }
            return
        }
        guard aiState == .pending else { return }
        let client = client, interval = interval
        poll = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                if Task.isCancelled { return }
                guard let fresh = try? await client.report(id: blockId) else { continue }
                guard let self else { return }
                self.report = fresh
                if Self.aiState(of: fresh) != .pending { return }
            }
        }
    }

    public func stop() {
        poll?.cancel()
        poll = nil
    }
}

// MARK: - the long-pause wall card (spec 2026-12-08 §7.6)

public enum MezoWallID {
    public static let longPause = "edzes-hosszu-szunet"
}

/// One Ma wall card once the current run has been paused for `MezoHomeState.longPauseDays` or more; no push (spec §12).
/// `groups` comes from the Mezociklus list's saved copy (`MezociklusokModel.cachedGroups`), so the wall makes no
/// call of its own; nil (never opened) says nothing.
public func mezoLongPauseWallCandidates(_ groups: MezoGroups?, now: Date) -> [WallCandidate] {
    guard let groups, case .paused(let card, let days) = mezoHomeState(groups, today: now),
          days >= MezoHomeState.longPauseDays else { return [] }
    return [WallCandidate(
        id: MezoWallID.longPause, role: .improves, kind: .keszulj, area: WallSources.edzes, rank: 0.4,
        text: "\(hungarianArticle(card.title)) *\(card.title)* \(days) napja szünetel",
        sub: "Ha készen állsz, a megállt hét elejéről folytatod.",
        primary: "Megnézem", settled: "Szünetelő mezociklus megnézve",
        why: "Két hete áll a mezociklusod. Nem sürgetlek, csak szólok, hogy egy koppintással folytathatod, és a vége annyival kitolódik.")]
}

extension MezociklusokModel {
    /// The list's saved copy only, no network — for readers outside the room (the Ma wall).
    public static func cachedGroups(_ cache: ServerCache?) async -> MezoGroups? {
        guard let hit = await cache?.get(Snapshot.self, endpoint: cacheEndpoint, date: cacheKey, maxAge: cacheMaxAge)
        else { return nil }
        return mezoCards(blocks: hit.value.blocks, templates: hit.value.templates)
    }
}
