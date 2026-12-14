import Foundation
import Observation

/// The state behind Ma's „Szakértők” row and the „Boop szakértői” page (mezo-r36n9.362): cache first, fresh behind;
/// an answer to an opinion, the experiment tick, the missing measurement and a decision about an experiment show at
/// once, go out online, and wait in the outbox when the net is away.
@MainActor @Observable
public final class SzakertokStore {
    public enum LoadState: Equatable, Sendable { case idle, loading, ready, failed, offline }

    public private(set) var today: SzakertokToday?
    public private(set) var page: SzakertokPageData?
    public private(set) var loadState: LoadState = .idle
    public private(set) var pageState: LoadState = .idle
    /// A Hungarian line for the last refused answer; nil when everything is fine.
    public private(set) var errorLine: String?
    /// What he answered to each opinion in this run — the page's chips show it.
    public private(set) var answers: [String: SzAnswer] = [:]
    /// What he ticked in this run (experiment id → „Igen”), so a refresh keeps the dot while the answer is on its way.
    public private(set) var ticks: [String: Bool] = [:]
    /// The measurements he gave in this run (`experimentID|day`) — the card's extra row stays gone.
    public private(set) var measured: Set<String> = []
    /// What he decided about each experiment in this run.
    public private(set) var decisions: [String: SzDecision] = [:]
    /// His „Hasznos volt?” answers in this run (prediction id → up / down), kept over a refresh while on their way.
    public private(set) var feedbacks: [String: SzFeedback] = [:]

    @ObservationIgnored private let client: SzakertokClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let outbox: Outbox?
    @ObservationIgnored private let clock: @Sendable () -> Date
    /// Bumped by `clear()`: work started for the previous account never writes the cache.
    @ObservationIgnored private var generation = 0

    static let todayEndpoint = "szakertok/today"
    static let pageEndpoint = "szakertok/page"
    static let pageKey = "page"
    static let todayMaxAge: TimeInterval = 2 * 86_400
    static let pageMaxAge: TimeInterval = 30 * 86_400

    public init(client: SzakertokClient?, cache: ServerCache?, outbox: Outbox? = nil,
                clock: @escaping @Sendable () -> Date = { Date() }) {
        self.client = client; self.cache = cache; self.outbox = outbox; self.clock = clock
    }

    /// The row shows only when the server says the account has experts (premium, council ran) and there is a card.
    public var rowAvailable: Bool { today?.available == true && !(today?.cards.isEmpty ?? true) }

    // MARK: Loading

    /// The cache at once, then the server. A failed read keeps what is shown.
    public func load(force: Bool = false) async {
        let day = Self.dayString(clock())
        if today == nil, let cached = await cache?.get(SzakertokToday.self, endpoint: Self.todayEndpoint, date: day,
                                                        maxAge: Self.todayMaxAge) {
            today = cached.value
        }
        guard let client else { if today == nil { loadState = .failed }; return }
        let started = generation
        if today == nil { loadState = .loading }
        do {
            let fresh = try await client.today()
            guard started == generation else { return }
            today = merged(fresh)
            loadState = .ready
            try? await cache?.put(today, endpoint: Self.todayEndpoint, date: day)
        } catch {
            guard started == generation else { return }
            loadState = error == .offline ? .offline : .failed
        }
    }

    public func loadPage() async {
        if page == nil, let cached = await cache?.get(SzakertokPageData.self, endpoint: Self.pageEndpoint, date: Self.pageKey,
                                                       maxAge: Self.pageMaxAge) {
            page = cached.value
        }
        guard let client else { if page == nil { pageState = .failed }; return }
        let started = generation
        if page == nil { pageState = .loading }
        do {
            let fresh = try await client.page()
            guard started == generation else { return }
            page = retiredRemoved(fresh)
            pageState = .ready
            try? await cache?.put(page, endpoint: Self.pageEndpoint, date: Self.pageKey)
        } catch {
            guard started == generation else { return }
            pageState = error == .offline ? .offline : .failed
        }
    }

    // MARK: Answers

    /// A copy of everything an answer changes, to roll back to when the server refuses it.
    private struct Snapshot {
        let today: SzakertokToday?, page: SzakertokPageData?, answers: [String: SzAnswer]
        let ticks: [String: Bool], measured: Set<String>, decisions: [String: SzDecision]
        let feedbacks: [String: SzFeedback]
    }

    private var snapshot: Snapshot {
        Snapshot(today: today, page: page, answers: answers, ticks: ticks, measured: measured, decisions: decisions,
                 feedbacks: feedbacks)
    }

    private func restore(_ s: Snapshot) {
        today = s.today; page = s.page; answers = s.answers; ticks = s.ticks; measured = s.measured; decisions = s.decisions
        feedbacks = s.feedbacks
    }

    /// Shows the answer at once and sends it. A refusal rolls it back with a line; no net, a fault or a signed-out
    /// token queues it in the outbox (it is kept, sent later); a 409 or 404 (retired / gone already) is not an error.
    public func answer(claimID: String, kind: SzAnswer) async {
        let before = snapshot
        applyOptimistic(claimID: claimID, kind: kind)
        await submit(SzakertokAnswerPayload(action: "claim", ref: claimID, value: kind.wire), rollbackTo: before) { (client) async throws(PlanFetchError) in
            try await client.answerClaim(id: claimID, kind: kind.wire)
        }
    }

    /// „Igen” / „Nem” on the running experiment's tick card: yesterday's dot fills at once.
    public func tick(did: Bool) async {
        guard let card = today?.cards.first(where: { $0.kind == .tick }), let id = card.experimentId,
              let day = tickDay() else { return }
        let before = snapshot
        ticks[id] = did
        mutateCards { c in
            guard c.experimentId == id, c.kind == .tick else { return }
            c.answered = true
            if let i = c.dayIndex.map({ $0 - 1 }), let days = c.days, days.indices.contains(i) {
                c.days?[i] = did ? .done : .missed
            }
        }
        await submit(SzakertokAnswerPayload(action: "tick", ref: id, value: did ? "yes" : "no", day: day), rollbackTo: before) { (client) async throws(PlanFetchError) in
            try await client.tick(experimentID: id, day: day, did: did, value: nil)
        }
    }

    /// The one-tap row of a tick card: the measured value of the day after the ticked day. The row goes at once.
    public func measure(_ value: Double) async {
        guard let card = today?.cards.first(where: { $0.kind == .tick && $0.ask != nil }), let id = card.experimentId,
              let day = tickDay() else { return }
        let before = snapshot
        measured.insert("\(id)|\(day)")
        mutateCards { c in if c.experimentId == id, c.kind == .tick { c.ask = nil } }
        let number = value.rounded() == value ? String(Int(value)) : String(value)
        await submit(SzakertokAnswerPayload(action: "measure", ref: id, value: number, day: day), rollbackTo: before) { (client) async throws(PlanFetchError) in
            try await client.tick(experimentID: id, day: day, did: nil, value: value)
        }
    }

    /// Belevágok / Most nem on an offer, Megtartom / Elengedem / Még 7 nap on a result: the card shows „Rögzítve” at once.
    public func decide(experimentID: String, _ decision: SzDecision) async {
        let before = snapshot
        decisions[experimentID] = decision
        mutateCards { c in
            if c.experimentId == experimentID, c.kind == .experimentOffer || c.kind == .experimentResult { c.answered = true }
        }
        await submit(SzakertokAnswerPayload(action: "decide", ref: experimentID, value: decision.rawValue), rollbackTo: before) { (client) async throws(PlanFetchError) in
            try await client.decide(experimentID: experimentID, decision: decision)
        }
    }

    /// „Hasznos” / „Nem hasznos” on a closed weekly prediction (mezo-r36n9.457): the chip is marked at once on the Ma
    /// card and the page; changing his mind overwrites it. Offline it waits in the outbox; any older answer for the
    /// same prediction still waiting (or refused) is dropped first, so only the last one is ever sent.
    public func rate(predictionID: String, _ answer: SzFeedback) async {
        let before = snapshot
        feedbacks[predictionID] = answer
        applyFeedback(predictionID, answer)
        await dropQueuedFeedback(for: predictionID)
        await submit(SzakertokAnswerPayload(action: "feedback", ref: predictionID, value: answer.rawValue), rollbackTo: before) { (client) async throws(PlanFetchError) in
            try await client.rate(predictionID: predictionID, verdict: answer.rawValue)
        }
    }

    private func applyFeedback(_ id: String, _ answer: SzFeedback) {
        mutateCards { c in
            if c.kind == .weekly, c.result?.predictionId == id { c.result?.feedback = answer }
        }
        if var p = page, let i = p.predictions.firstIndex(where: { $0.id == id }) {
            p.predictions[i].feedback = answer
            page = p
        }
    }

    /// Sends one answer: online → straight to the server; no net / signed out / a fault → the outbox; a 409 / 404 is
    /// not an error; a refusal rolls back to the state before the tap.
    private func submit(_ payload: SzakertokAnswerPayload, rollbackTo rollback: Snapshot,
                        send: (SzakertokClient) async throws(PlanFetchError) -> Void) async {
        errorLine = nil
        guard let client else { await queue(payload, rollback: rollback); return }
        do {
            try await send(client)
            await persist()
        } catch {
            switch error {
            case .offline, .unauthorized, .server:
                await queue(payload, rollback: rollback)
            case .conflict, .notFound:
                await persist()
            case .rejected, .dayWorkoutRunning:
                restore(rollback)
                errorLine = "Ezt most nem tudtam elmenteni, próbáld újra."
            }
        }
    }

    public func clear() {
        generation += 1
        today = nil; page = nil; loadState = .idle; pageState = .idle; errorLine = nil; answers = [:]
        ticks = [:]; measured = []; decisions = [:]; feedbacks = [:]
    }

    // MARK: Internals

    private func applyOptimistic(claimID: String, kind: SzAnswer) {
        answers[claimID] = kind
        if var t = today, let i = t.cards.firstIndex(where: { $0.claimId == claimID }) {
            t.cards[i].answered = true
            today = t
        }
        if kind == .nemIgaz, var p = page, p.opinions.contains(where: { $0.claimId == claimID }) {
            p.opinions.removeAll { $0.claimId == claimID }
            p.opinionCount = max(0, p.opinionCount - 1)
            page = p
        }
    }

    private func mutateCards(_ change: (inout SzCardData) -> Void) {
        guard var t = today else { return }
        for i in t.cards.indices { change(&t.cards[i]) }
        today = t
    }

    /// The ticked day: the day before the server's day (the tick asks about „tegnap este”).
    private func tickDay() -> String? {
        guard let day = today?.day, let date = Self.parse(day) else { return nil }
        return Self.dayString(date.addingTimeInterval(-86_400))
    }

    /// A newer „Hasznos volt?” answer replaces any older one for the same prediction that is still waiting or was
    /// refused — whether the new one then goes out online or waits itself, a stale answer never follows it.
    private func dropQueuedFeedback(for ref: String) async {
        guard let outbox else { return }
        for old in await outbox.queue where old.kind == .szakertokAnswer {
            if let p = RitmusPayload.decode(SzakertokAnswerPayload.self, from: old.payload),
               p.action == "feedback", p.ref == ref {
                await outbox.remove(old.id)
            }
        }
    }

    private func queue(_ payload: SzakertokAnswerPayload, rollback: Snapshot) async {
        guard let outbox else {
            restore(rollback)
            errorLine = "Most nincs kapcsolat, később próbáld újra."
            return
        }
        let day = today?.day ?? Self.dayString(clock())
        let item = OutboxItem(kind: .szakertokAnswer, date: day, capturedAt: clock(), payload: RitmusPayload.encode(payload))
        do {
            try await outbox.enqueue(item)
            await persist()
        } catch {
            restore(rollback)
            errorLine = "Nem sikerült elmenteni, próbáld újra."
        }
    }

    private func persist() async {
        let day = Self.dayString(clock())
        if let today { try? await cache?.put(today, endpoint: Self.todayEndpoint, date: day) }
        if let page { try? await cache?.put(page, endpoint: Self.pageEndpoint, date: Self.pageKey) }
    }

    /// A fresh read keeps a card he answered in this run as answered (the answer may still be on its way).
    private func merged(_ fresh: SzakertokToday) -> SzakertokToday {
        var t = fresh
        let day = tickDayOf(t)
        for i in t.cards.indices {
            if let id = t.cards[i].claimId, answers[id] != nil { t.cards[i].answered = true }
            guard let exp = t.cards[i].experimentId else { continue }
            switch t.cards[i].kind {
            case .tick:
                if let did = ticks[exp] {
                    t.cards[i].answered = true
                    if let n = t.cards[i].dayIndex, n >= 1, t.cards[i].days?.indices.contains(n - 1) == true {
                        t.cards[i].days?[n - 1] = did ? .done : .missed
                    }
                }
                if let day, measured.contains("\(exp)|\(day)") { t.cards[i].ask = nil }
            case .experimentOffer, .experimentResult:
                if decisions[exp] != nil { t.cards[i].answered = true }
            default: break
            }
        }
        for i in t.cards.indices where t.cards[i].kind == .weekly {
            if let id = t.cards[i].result?.predictionId, let f = feedbacks[id] { t.cards[i].result?.feedback = f }
        }
        return t
    }

    private func tickDayOf(_ t: SzakertokToday) -> String? {
        guard let date = Self.parse(t.day) else { return nil }
        return Self.dayString(date.addingTimeInterval(-86_400))
    }

    private func retiredRemoved(_ fresh: SzakertokPageData) -> SzakertokPageData {
        var p = fresh
        for i in p.predictions.indices { if let f = feedbacks[p.predictions[i].id] { p.predictions[i].feedback = f } }
        let retired = Set(answers.filter { $0.value == .nemIgaz }.keys)
        if !retired.isEmpty {
            p.opinions.removeAll { retired.contains($0.claimId) }
            p.opinionCount = max(0, p.opinionCount - (fresh.opinions.count - p.opinions.count))
        }
        return p
    }

    static func parse(_ day: String) -> Date? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        // noon, so a 24-hour step never lands on the wrong day across a clock change
        return cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// The local calendar day, `yyyy-MM-dd` (Gregorian, as on the wire).
    static func dayString(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }
}
