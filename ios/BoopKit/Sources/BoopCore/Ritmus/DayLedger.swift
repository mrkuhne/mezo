import Foundation
import Observation
import OSLog

/// A check-in as the phone knows it: an answered slot of the day, pending until its outbox item is sent.
public struct LedgerCheckIn: Codable, Equatable, Identifiable, Sendable {
    /// The client ref of the write (server rows: any stable id).
    public var id: UUID
    public var slot: String
    public var capturedAt: Date
    /// Scale answers by item id (`energy`, `mood`, … `craving`, `day`); an absent key = not answered.
    public var values: [String: Int]
    public var pain: Bool?
    public var painRegions: [String]
    public var painIntensity: Int?
    public var cravingKinds: [String]
    public var askedItems: [String]
    public var quickExit: Bool
    public var note: String?
    public var pending: Bool
    /// What the watch said at the moment (spec §7.3): frozen on the phone at saving, or the server's for its rows.
    /// Absent in day files written before B3 Task 8 (decodes as nil).
    public var snapshot: CheckInSnapshotValue?

    public init(id: UUID, slot: String, capturedAt: Date, values: [String: Int], pain: Bool? = nil,
                painRegions: [String] = [], painIntensity: Int? = nil, cravingKinds: [String] = [],
                askedItems: [String] = [], quickExit: Bool = false, note: String? = nil, pending: Bool = false,
                snapshot: CheckInSnapshotValue? = nil) {
        self.id = id; self.slot = slot; self.capturedAt = capturedAt; self.values = values; self.pain = pain
        self.painRegions = painRegions; self.painIntensity = painIntensity; self.cravingKinds = cravingKinds
        self.askedItems = askedItems; self.quickExit = quickExit; self.note = note; self.pending = pending
        self.snapshot = snapshot
    }
}

/// The goal of the day (one per day). `removed` marks a removal still on its way, so the server's old goal stays hidden.
public struct LedgerGoal: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var text: String
    public var setAt: Date
    public var pending: Bool
    public var removed: Bool
    /// The server's focus id, when known (a goal fetched from the server); nil for a goal set on the phone (its
    /// removal then goes by `id`, the client ref). Absent in day files written before B3 Task 9.
    public var focusId: UUID?

    public init(id: UUID, text: String, setAt: Date, pending: Bool = false, removed: Bool = false, focusId: UUID? = nil) {
        self.id = id; self.text = text; self.setAt = setAt; self.pending = pending; self.removed = removed
        self.focusId = focusId
    }
}

/// The evening close (one per day).
public struct LedgerClose: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var capturedAt: Date
    public var eveningEnergy: Int?
    /// 1–5; nil only for a day closed on the web without a rating.
    public var dayRating: Int?
    public var goalText: String?
    /// `done` / `partial` / `no`.
    public var goalOutcome: String?
    public var journalId: UUID?
    public var pending: Bool
    /// Boop's own goals as seen at close (B2's `DayPlan.goals`, ticked from data). The fields below are absent in day
    /// files written before B3 Task 10 (decode as nil).
    public var planGoals: [PlanGoalPayload]?
    /// The evening's journal text as the server has it (a phone close finds it in `DayLedger.journal` by `journalId`).
    public var journalText: String?
    /// Boop's sentence about the day, when the server already has it.
    public var boopLine: String?
    /// Closed in the web app (the server's `source: web` — read from the legacy stores; may lack a rating).
    public var web: Bool?
    /// „A nap mérlege" 1–10 as given on this phone (mezo-r36n9.340); a server close has it in its `20:00` check-in.
    public var dayBalance: Int?

    public init(id: UUID, capturedAt: Date, eveningEnergy: Int?, dayRating: Int?, goalText: String? = nil,
                goalOutcome: String? = nil, journalId: UUID? = nil, pending: Bool = false, planGoals: [PlanGoalPayload]? = nil,
                journalText: String? = nil, boopLine: String? = nil, web: Bool? = nil, dayBalance: Int? = nil) {
        self.dayBalance = dayBalance
        self.id = id; self.capturedAt = capturedAt; self.eveningEnergy = eveningEnergy; self.dayRating = dayRating
        self.goalText = goalText; self.goalOutcome = goalOutcome; self.journalId = journalId; self.pending = pending
        self.planGoals = planGoals; self.journalText = journalText; self.boopLine = boopLine; self.web = web
    }
}

/// A journal line of the day; `text` is nil while a voice note waits for its transcript.
public struct LedgerJournal: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var capturedAt: Date
    public var text: String?
    public var pending: Bool

    public init(id: UUID, capturedAt: Date, text: String?, pending: Bool = false) {
        self.id = id; self.capturedAt = capturedAt; self.text = text; self.pending = pending
    }
}

/// A dot on the energy-of-the-day curve.
public struct CurvePoint: Equatable, Sendable {
    public let capturedAt: Date
    public let energy: Int
    /// Not on the server yet (drawn with a dashed ring).
    public let pending: Bool
}

/// Everything the phone knows about one local day (spec §7.1): the UI reads this first, so the curve and the summary
/// never wait for the network.
public struct DayLedger: Codable, Equatable, Sendable {
    public var date: String
    public var checkIns: [LedgerCheckIn]
    public var goal: LedgerGoal?
    public var close: LedgerClose?
    public var journal: [LedgerJournal]
    /// The day's cached check-in plans by slot id, so an offline check-in still has its question of the day.
    public var plans: [String: CheckInPlanLite]

    public init(date: String, checkIns: [LedgerCheckIn] = [], goal: LedgerGoal? = nil, close: LedgerClose? = nil,
                journal: [LedgerJournal] = [], plans: [String: CheckInPlanLite] = [:]) {
        self.date = date; self.checkIns = checkIns; self.goal = goal; self.close = close; self.journal = journal
        self.plans = plans
    }

    /// The goal to show (a pending removal hides it).
    public var currentGoal: LedgerGoal? { goal?.removed == true ? nil : goal }

    /// The owner's energy answers in capture order.
    public var curvePoints: [CurvePoint] {
        checkIns.compactMap { c in c.values["energy"].map { CurvePoint(capturedAt: c.capturedAt, energy: $0, pending: c.pending) } }
            .sorted { $0.capturedAt < $1.capturedAt }
    }

    /// The server's day (fetched at `fetchedAt`) merged in: anything still pending locally wins (check-ins by slot,
    /// journal lines by id, the goal and the close as a whole); a sent local entry the server day lacks stays only
    /// when it was captured after the fetch left (the fetch could not have seen it); everything else is the
    /// server's. The cached plans stay.
    ///
    /// One exception keeps the evening's line: while the server's close carries no journal text yet (its recording or
    /// relink is still on the way, or failed), the phone's link to the line — and the line — stay on the server's close.
    public func merged(with server: DayLedger, fetchedAt: Date) -> DayLedger {
        let serverSlots = Set(server.checkIns.map(\.slot))
        let serverJournalIds = Set(server.journal.map(\.id))
        let keptCheckIns = checkIns.filter { $0.pending || (!serverSlots.contains($0.slot) && $0.capturedAt > fetchedAt) }
        let keptSlots = Set(keptCheckIns.map(\.slot))
        var out = DayLedger(date: date)
        out.checkIns = (keptCheckIns + server.checkIns.filter { !keptSlots.contains($0.slot) })
            .sorted { $0.capturedAt < $1.capturedAt }
        out.goal = goal.map { $0.pending || (server.goal == nil && $0.setAt > fetchedAt) } == true ? goal : server.goal
        let keepLocalClose = close.map { $0.pending || (server.close == nil && $0.capturedAt > fetchedAt) } == true
        out.close = keepLocalClose ? close : server.close
        if !keepLocalClose, var fresh = server.close, fresh.journalId == nil, (fresh.journalText ?? "").isEmpty,
           let linked = close?.journalId {
            fresh.journalId = linked
            out.close = fresh
        }
        // The server's close carries only the 1–5 rating; „A nap mérlege" 1–10 lives in the evening check-in's `day`
        // (mezo-r36n9.340). Without it a later journal relink would resend the rating and move the balance.
        if !keepLocalClose, out.close?.dayBalance == nil, out.close?.web != true,
           let day = out.checkIns.last(where: { $0.slot == "20:00" })?.values["day"] {
            out.close?.dayBalance = day
        }
        let linkedJournal = (out.close?.journalText ?? "").isEmpty ? out.close?.journalId : nil
        let keptJournal = journal.filter {
            $0.pending || $0.id == linkedJournal || (!serverJournalIds.contains($0.id) && $0.capturedAt > fetchedAt)
        }
        let keptJournalIds = Set(keptJournal.map(\.id))
        out.journal = (server.journal.filter { !keptJournalIds.contains($0.id) } + keptJournal)
            .sorted { $0.capturedAt < $1.capturedAt }
        out.plans = plans.merging(server.plans) { _, fresh in fresh }
        return out
    }

    /// Like `merged(with:)`, but only the check-ins and the close come from the server: the goal and the journal stay as
    /// they are (a Napló fetch carries neither, so merging them would wipe the synced ones).
    func mergedCheckInsAndClose(with server: DayLedger, fetchedAt: Date) -> DayLedger {
        var out = merged(with: server, fetchedAt: fetchedAt)
        out.goal = goal
        out.journal = journal
        return out
    }

    /// Clears the pending flag of whatever carries this client ref.
    mutating func markSent(_ id: UUID) {
        for i in checkIns.indices where checkIns[i].id == id { checkIns[i].pending = false }
        for i in journal.indices where journal[i].id == id { journal[i].pending = false }
        if goal?.id == id { goal?.pending = false }
        if close?.id == id { close?.pending = false }
    }
}

/// The per-date ledgers, persisted as one JSON file per day in its directory (all loaded at start; an unreadable day
/// file is moved aside as `<date>.corrupt-<ts>.json`, never overwritten). Every capture writes here first (pending)
/// and throws when the disk write fails, so the capture flow can react; the outbox's delivery clears the flag, and
/// server days merge in by slot / client ref.
@MainActor @Observable
public final class LedgerStore {
    public private(set) var days: [String: DayLedger] = [:]
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let log = Logger(subsystem: "io.mrkuhne.boop", category: "ledger")

    public init(directory: URL) {
        self.directory = directory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        // Day files only: `yyyy-MM-dd.json` (aside copies carry a longer name).
        for file in files where file.pathExtension == "json" && file.deletingPathExtension().lastPathComponent.count == 10 {
            guard let data = try? Data(contentsOf: file) else { continue }
            if let day = try? JSONDecoder().decode(DayLedger.self, from: data) {
                days[day.date] = day
            } else {
                log.error("ledger day file unreadable, moved aside")
                RitmusFiles.moveAside(file, as: "\(file.deletingPathExtension().lastPathComponent).corrupt", stamp: Date())
            }
        }
    }

    /// Application Support/boop-ledger.
    public static func defaultDirectory() -> URL {
        URL.applicationSupportDirectory.appendingPathComponent("boop-ledger", isDirectory: true)
    }

    public func ledger(for date: String) -> DayLedger { days[date] ?? DayLedger(date: date) }

    /// A check-in replaces whatever its slot held that day (full replace, as on the server).
    public func saveCheckIn(_ checkIn: LedgerCheckIn, date: String) throws {
        try update(date) { day in
            day.checkIns.removeAll { $0.slot == checkIn.slot }
            day.checkIns.append(checkIn)
            day.checkIns.sort { $0.capturedAt < $1.capturedAt }
        }
    }

    /// Takes a slot's check-in back out (an evening close the phone could not keep is undone).
    public func removeCheckIn(slot: String, date: String) throws {
        try update(date) { $0.checkIns.removeAll { $0.slot == slot } }
    }

    public func setGoal(_ goal: LedgerGoal?, date: String) throws { try update(date) { $0.goal = goal } }

    public func setClose(_ close: LedgerClose?, date: String) throws { try update(date) { $0.close = close } }

    /// Adds a journal line, or replaces the one with the same id (e.g. a voice note getting its transcript).
    public func addJournal(_ entry: LedgerJournal, date: String) throws {
        try update(date) { day in
            if let i = day.journal.firstIndex(where: { $0.id == entry.id }) { day.journal[i] = entry }
            else { day.journal.append(entry) }
            day.journal.sort { $0.capturedAt < $1.capturedAt }
        }
    }

    /// Takes a journal line back out (a close the phone could not keep as a whole is undone).
    public func removeJournal(_ id: UUID, date: String) throws {
        try update(date) { $0.journal.removeAll { $0.id == id } }
    }

    // Background updates: nobody can react to a write failure here; it is logged and the state stays in memory.

    /// The most recent plan cached for `slot` on a day before `date` (the second fallback of the question set).
    public func lastCachedPlan(slot: String, before date: String) -> CheckInPlanLite? {
        days.keys.filter { $0 < date }.sorted(by: >).lazy.compactMap { self.days[$0]?.plans[slot] }
            .first { $0.items != nil }
    }

    public func cachePlans(_ plans: [CheckInPlanLite], date: String) {
        try? update(date) { day in for plan in plans { day.plans[plan.slot] = plan } }
    }

    public func markSent(_ id: UUID, date: String) { try? update(date) { $0.markSent(id) } }

    /// What a delivered item brings back to the day: a `voice` item's transcript lands on its journal line (by the item's
    /// id) or on the note of its check-in (by slot).
    public func applyDelivered(_ item: OutboxItem, body: Data?) {
        guard item.kind == .voice, let body, let text = RitmusPayload.decode(VoiceTranscript.self, from: body)?.text,
              let voice = RitmusPayload.decode(VoicePayload.self, from: item.payload) else { return }
        try? update(item.date) { day in
            switch voice.target {
            case .journal:
                if let i = day.journal.firstIndex(where: { $0.id == item.id }) { day.journal[i].text = text; day.journal[i].pending = false }
            case .checkInNote(let checkIn):
                if let i = day.checkIns.firstIndex(where: { $0.slot == checkIn.slot }) { day.checkIns[i].note = text }
            }
        }
    }

    /// `fetchedAt`: when the server fetch left (see `DayLedger.merged`).
    public func merge(server: DayLedger, fetchedAt: Date) {
        try? update(server.date) { day in day = day.merged(with: server, fetchedAt: fetchedAt) }
    }

    /// A server day that carries only check-ins and a close (the Napló list): the goal and journal already here stay.
    public func mergeCheckInsAndClose(server: DayLedger, fetchedAt: Date) {
        try? update(server.date) { day in day = day.mergedCheckInsAndClose(with: server, fetchedAt: fetchedAt) }
    }

    /// Applies the change in memory, then writes the day (throws when the write fails).
    private func update(_ date: String, _ change: (inout DayLedger) -> Void) throws {
        var day = ledger(for: date)
        change(&day)
        days[date] = day
        do {
            try RitmusFiles.write(try JSONEncoder().encode(day), to: directory.appendingPathComponent("\(date).json"))
        } catch {
            log.error("ledger write failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }
    }
}
