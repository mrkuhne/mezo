import Foundation
import Observation

/// Everything the page is built from, cached as one value (`tudas/page`).
public struct TudasSnapshot: Codable, Equatable, Sendable {
    public var facts: [KnowledgeFact]
    public var people: [PersonSummary]
    public var portrait: KnowledgePortrait?
    public var usage: [FactUsage]
    public init(facts: [KnowledgeFact] = [], people: [PersonSummary] = [], portrait: KnowledgePortrait? = nil,
                usage: [FactUsage] = []) {
        self.facts = facts; self.people = people; self.portrait = portrait; self.usage = usage
    }
}

/// What the owner has just forgotten, for the toast's „Visszavonom”: a whole fact, or one earlier wording of one.
public enum TudasForgotten: Equatable, Hashable, Sendable {
    case fact(String)
    case wording(factID: String, text: String)
}

/// The „Mit tud rólam Boop” page state (mezo-r36n9.319): cache first, fresh behind; owner acts write online only.
/// Forgetting waits for the undo window: the fact is hidden at once, the DELETE goes out on `commitPendingForgets()`
/// (the toast ending, the page closing or the app leaving the foreground).
@MainActor @Observable
public final class TudasStore {
    public enum LoadState: Equatable, Sendable { case idle, loading, ready, failed, offline }

    public private(set) var page: TudasPage?
    public private(set) var state: LoadState = .idle
    public private(set) var evidence: [String: [FactEvidenceItem]] = [:]
    public private(set) var evidenceFailed: Set<String> = []

    @ObservationIgnored private var snapshot = TudasSnapshot()
    @ObservationIgnored private var pending: [String: PendingForget] = [:]
    /// Facts whose DELETE went out: a read the server answered earlier must not bring them back.
    @ObservationIgnored private var forgotten: Set<String> = []
    /// Earlier wordings waiting for the undo window, and those whose request went out (hidden from a stale read too).
    @ObservationIgnored private var pendingWordings: Set<TudasForgotten> = []
    @ObservationIgnored private var forgottenWordings: Set<TudasForgotten> = []
    /// Bumped by `clear()`: work started for the previous account never writes the cache.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private let client: TudasClient?
    @ObservationIgnored private let cache: ServerCache?
    @ObservationIgnored private let clock: @Sendable () -> Date

    struct PendingForget { let personID: String? }

    static let endpoint = "tudas"
    static let cacheKey = "page"
    public static let maxAge: TimeInterval = 30 * 86_400

    public init(client: TudasClient?, cache: ServerCache?, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.client = client; self.cache = cache; self.clock = clock
    }

    public var canWrite: Bool { client != nil && state != .offline }

    /// The cache at once, then facts + people + portrait + use together. A failed portrait or use read still builds
    /// the page (no picture / no use card); a failed facts read keeps the cache and marks the page offline or failed.
    public func load(force: Bool = false) async {
        if page == nil, let cached = await cache?.get(TudasSnapshot.self, endpoint: Self.endpoint, date: Self.cacheKey,
                                                       maxAge: Self.maxAge) {
            snapshot = cached.value
            rebuild()
        }
        guard let client else { if page == nil { state = .failed }; return }
        let started = generation
        if page == nil { state = .loading }
        async let factsR = Self.result { () async throws(PlanFetchError) in try await client.facts() }
        async let peopleR = Self.result { () async throws(PlanFetchError) in try await client.people() }
        async let portraitR = Self.result { () async throws(PlanFetchError) in try await client.portrait() }
        async let usageR = Self.result { () async throws(PlanFetchError) in try await client.factUsage() }
        let (f, p, pt, u) = await (factsR, peopleR, portraitR, usageR)
        guard started == generation else { return }
        switch f {
        case .success(let facts):
            snapshot.facts = Self.without(forgottenWordings, in: facts.filter { !forgotten.contains($0.id) })
            if case .success(var people) = p {
                Self.remove(forgotten, from: &people)
                snapshot.people = people
            }
            if case .success(let portrait) = pt { snapshot.portrait = portrait }
            if case .success(let usage) = u { snapshot.usage = usage }
            state = .ready
            rebuild()
            try? await cache?.put(snapshot, endpoint: Self.endpoint, date: Self.cacheKey)
        case .failure(let e):
            state = e == .offline ? .offline : .failed
        }
    }

    // MARK: Owner acts

    /// Corrects a fact's wording. Returns a Hungarian error line, or nil when saved.
    public func edit(factID: String, text: String) async -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return "Írj be valamit." }
        guard let client, canWrite else { return Self.offlineLine }
        do {
            let saved = try await client.updateFact(id: factID, text: t)
            replace(saved)
            return nil
        } catch { return Self.line(for: error) }
    }

    /// „Most ne használd” (false) / „Használd újra” (true).
    @discardableResult
    public func setUse(factID: String, _ use: Bool) async -> Bool {
        guard let client, canWrite else { return false }
        do { replace(try await client.updateFact(id: factID, includeInPrompt: use)); return true } catch { return false }
    }

    /// „Igaz, megerősítem” — optimistic; rolled back when the server refuses.
    @discardableResult
    public func confirm(factID: String) async -> Bool {
        guard let client, canWrite, let i = snapshot.facts.firstIndex(where: { $0.id == factID }) else { return false }
        let before = snapshot.facts[i]
        snapshot.facts[i].reinforcementCount += 1
        snapshot.facts[i].ownerConfirmedAt = clock()
        rebuild()
        do { replace(try await client.confirmFact(id: factID)); return true } catch {
            if let j = snapshot.facts.firstIndex(where: { $0.id == factID }) { snapshot.facts[j] = before }
            rebuild()
            return false
        }
    }

    /// „Megint igaz” on an ended fact. Returns a Hungarian error line, or nil when it is current again.
    public func reopen(factID: String, personID: String? = nil) async -> String? {
        guard let client, canWrite else { return Self.offlineLine }
        do {
            if let personID { restored(try await client.restorePersonFact(personID: personID, factID: factID), personID: personID) }
            else { replace(try await client.reopenFact(id: factID)) }
            return nil
        } catch {
            return switch error {
            case .conflict where personID != nil: "Ezt most is tudom, vagy közben elfelejtetted velem."
            case .conflict: "Ezt most is tudom rólad, egy másik tényként."
            case .offline, .notFound: Self.line(for: error)
            default: "Nem sikerült, próbáld újra."
            }
        }
    }

    public func editPersonFact(personID: String, factID: String, text: String) async -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return "Írj be valamit." }
        guard let client, canWrite else { return Self.offlineLine }
        do {
            let saved = try await client.updatePersonFact(personID: personID, factID: factID, text: t)
            if let p = snapshot.people.firstIndex(where: { $0.id == personID }),
               let f = snapshot.people[p].facts.firstIndex(where: { $0.id == factID }) {
                let before = snapshot.people[p].facts[f].text
                snapshot.people[p].facts[f] = saved
                for i in snapshot.people[p].letGoFacts.indices where snapshot.people[p].letGoFacts[i].replacedByText == before {
                    snapshot.people[p].letGoFacts[i].replacedByText = saved.text
                }
            }
            rebuild()
            return nil
        } catch { return Self.line(for: error) }
    }

    /// Hides the fact at once; nothing is sent until `commitPendingForgets()`.
    public func forget(factID: String, personID: String? = nil) {
        guard canWrite else { return }
        pending[factID] = PendingForget(personID: personID)
        rebuild()
    }

    public func undoForget(factID: String) {
        pending[factID] = nil
        rebuild()
    }

    /// „Felejtsd el” on a „Korábban” row (mezo-r36n9.485.32): only that wording goes, after the same undo window.
    public func forgetWording(factID: String, text: String) {
        guard canWrite else { return }
        pendingWordings.insert(.wording(factID: factID, text: text))
        rebuild()
    }

    public func undo(_ forgotten: TudasForgotten) {
        switch forgotten {
        case .fact(let id): undoForget(factID: id)
        case .wording: pendingWordings.remove(forgotten); rebuild()
        }
    }

    public var hasPendingForgets: Bool { !pending.isEmpty || !pendingWordings.isEmpty }

    /// Sends every waiting forget. A failed one comes back into view.
    public func commitPendingForgets() async {
        guard let client else { return }
        let waiting = pending
        let started = generation
        for (id, p) in waiting {
            do {
                if let pid = p.personID { try await client.forgetPersonFact(personID: pid, factID: id) }
                else { try await client.forgetFact(id: id) }
                drop(id)
            } catch PlanFetchError.notFound {
                drop(id)   // already gone on the server
            } catch {
                pending[id] = nil   // comes back into view
            }
        }
        for item in pendingWordings {
            guard case .wording(let id, let text) = item else { continue }
            do {
                try await client.forgetFactVersion(id: id, text: text)
                dropWording(item, factID: id, text: text)
            } catch PlanFetchError.notFound {
                dropWording(item, factID: id, text: text)   // already gone on the server
            } catch {
                pendingWordings.remove(item)   // comes back into view
            }
        }
        guard started == generation else { return }
        rebuild()
        try? await cache?.put(snapshot, endpoint: Self.endpoint, date: Self.cacheKey)
    }

    public func loadEvidence(factID: String) async {
        guard evidence[factID] == nil, let client else { return }
        evidenceFailed.remove(factID)
        do { evidence[factID] = try await client.evidence(factID: factID) } catch { evidenceFailed.insert(factID) }
    }

    public func clear() {
        generation += 1
        page = nil; state = .idle; evidence = [:]; evidenceFailed = []; snapshot = TudasSnapshot(); pending = [:]; forgotten = []
        pendingWordings = []; forgottenWordings = []
    }

    private static func without(_ wordings: Set<TudasForgotten>, in facts: [KnowledgeFact]) -> [KnowledgeFact] {
        guard !wordings.isEmpty else { return facts }
        return facts.map { f in
            var f = f
            f.history.removeAll { wordings.contains(.wording(factID: f.id, text: $0.text)) }
            return f
        }
    }

    private func dropWording(_ item: TudasForgotten, factID: String, text: String) {
        pendingWordings.remove(item)
        forgottenWordings.insert(item)
        for i in snapshot.facts.indices where snapshot.facts[i].id == factID { snapshot.facts[i].history.removeAll { $0.text == text } }
    }

    private func drop(_ id: String) {
        pending[id] = nil
        forgotten.insert(id)
        snapshot.facts.removeAll { $0.id == id }
        Self.remove([id], from: &snapshot.people)
    }

    /// A forgotten person fact is gone from both lists (what he knows now and what was let go) and from the „Most ezt
    /// tudom: …” line of what it had replaced.
    private static func remove(_ ids: Set<String>, from people: inout [PersonSummary]) {
        for i in people.indices {
            let gone = Set(people[i].facts.filter { ids.contains($0.id) }.map(\.text))
            for j in people[i].letGoFacts.indices {
                if let now = people[i].letGoFacts[j].replacedByText, gone.contains(now) { people[i].letGoFacts[j].replacedByText = nil }
            }
            people[i].facts.removeAll { ids.contains($0.id) }
            people[i].letGoFacts.removeAll { ids.contains($0.id) }
        }
    }

    // MARK: Internals

    private func replace(_ fact: KnowledgeFact) {
        if let i = snapshot.facts.firstIndex(where: { $0.id == fact.id }) { snapshot.facts[i] = fact } else { snapshot.facts.append(fact) }
        rebuild()
    }

    /// A let-go person fact counts again: back among the person's own, off the „Már nem érvényes” shelf.
    private func restored(_ fact: PersonFact, personID: String) {
        guard let p = snapshot.people.firstIndex(where: { $0.id == personID }) else { return }
        snapshot.people[p].letGoFacts.removeAll { $0.id == fact.id }
        snapshot.people[p].facts.removeAll { $0.id == fact.id }
        snapshot.people[p].facts.insert(fact, at: 0)
        rebuild()
    }

    private func rebuild() {
        let hidden = Set(pending.keys).union(forgotten)
        var people = snapshot.people
        Self.remove(hidden, from: &people)
        let facts = Self.without(pendingWordings.union(forgottenWordings), in: snapshot.facts.filter { !hidden.contains($0.id) })
        page = TudasShelves.build(facts: facts, people: people,
                                  portrait: snapshot.portrait, usage: snapshot.usage, now: clock())
    }

    public static let offlineLine = "Most nincs kapcsolat, később próbáld újra."

    static func line(for error: PlanFetchError) -> String {
        switch error {
        case .offline: offlineLine
        case .rejected: "Ezt így nem tudom elmenteni. Legfeljebb 500 betű lehet, és nem lehet üres."
        case .notFound: "Ez már nincs meg nálam."
        default: "Nem sikerült menteni, próbáld újra."
        }
    }

    private static func result<T: Sendable>(_ run: @Sendable () async throws(PlanFetchError) -> T) async -> Result<T, PlanFetchError> {
        do { return .success(try await run()) } catch { return .failure(error) }
    }
}
