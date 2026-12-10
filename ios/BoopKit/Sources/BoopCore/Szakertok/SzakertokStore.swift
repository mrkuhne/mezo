import Foundation
import Observation

/// The state behind Ma's „Szakértők” row and the „Boop szakértői” page (mezo-r36n9.362): cache first, fresh behind;
/// an answer to an opinion shows at once, goes out online, and waits in the outbox when the net is away.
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

    /// Shows the answer at once and sends it. A refusal rolls it back with a line; no net, a fault or a signed-out
    /// token queues it in the outbox (it is kept, sent later); a 409 or 404 (retired / gone already) is not an error.
    public func answer(claimID: String, kind: SzAnswer) async {
        let before = (today: today, page: page, answer: answers[claimID])
        errorLine = nil
        applyOptimistic(claimID: claimID, kind: kind)
        guard let client else { await queue(claimID, kind, rollback: before); return }
        do {
            try await client.answerClaim(id: claimID, kind: kind.wire)
            await persist()
        } catch {
            switch error {
            case .offline, .unauthorized, .server:
                await queue(claimID, kind, rollback: before)
            case .conflict, .notFound:
                await persist()
            case .rejected, .dayWorkoutRunning:
                today = before.today; page = before.page; answers[claimID] = before.answer
                errorLine = "Ezt most nem tudtam elmenteni, próbáld újra."
            }
        }
    }

    public func clear() {
        generation += 1
        today = nil; page = nil; loadState = .idle; pageState = .idle; errorLine = nil; answers = [:]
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

    private func queue(_ claimID: String, _ kind: SzAnswer,
                       rollback before: (today: SzakertokToday?, page: SzakertokPageData?, answer: SzAnswer?)) async {
        guard let outbox else {
            today = before.today; page = before.page; answers[claimID] = before.answer
            errorLine = "Most nincs kapcsolat, később próbáld újra."
            return
        }
        let day = today?.day ?? Self.dayString(clock())
        let item = OutboxItem(kind: .szakertokAnswer, date: day, capturedAt: clock(),
                              payload: RitmusPayload.encode(SzakertokAnswerPayload(action: "claim", ref: claimID, value: kind.wire)))
        do {
            try await outbox.enqueue(item)
            await persist()
        } catch {
            today = before.today; page = before.page; answers[claimID] = before.answer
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
        for i in t.cards.indices {
            if let id = t.cards[i].claimId, answers[id] != nil { t.cards[i].answered = true }
        }
        return t
    }

    private func retiredRemoved(_ fresh: SzakertokPageData) -> SzakertokPageData {
        var p = fresh
        let retired = Set(answers.filter { $0.value == .nemIgaz }.keys)
        if !retired.isEmpty {
            p.opinions.removeAll { retired.contains($0.claimId) }
            p.opinionCount = max(0, p.opinionCount - (fresh.opinions.count - p.opinions.count))
        }
        return p
    }

    /// The local calendar day, `yyyy-MM-dd` (Gregorian, as on the wire).
    static func dayString(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }
}
