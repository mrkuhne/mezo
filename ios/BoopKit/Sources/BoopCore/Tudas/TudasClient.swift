import Foundation

/// The one client for what Boop knows (mezo-r36n9.319): facts, candidates, evidence, people, the portrait, use.
/// „A heted” (mezo-r36n9.320) builds on it — do not write a second one.
public struct TudasClient: Sendable {
    let raw: RawJSONClient
    public init(raw: RawJSONClient) { self.raw = raw }

    // MARK: Facts

    public func facts() async throws(PlanFetchError) -> [KnowledgeFact] {
        try await raw.get("/api/companion/fact", operationID: "listFacts", as: LenientList<KnowledgeFact>.self).items
    }

    private struct FactPatch: Encodable { let factText: String?; let includeInPrompt: Bool? }

    /// Only the given fields are sent (a nil field is left out of the body).
    public func updateFact(id: String, text: String? = nil, includeInPrompt: Bool? = nil) async throws(PlanFetchError) -> KnowledgeFact {
        try await raw.send(.patch, "/api/companion/fact/\(id)", operationID: "updateFact",
                           body: FactPatch(factText: text, includeInPrompt: includeInPrompt))
    }

    public func forgetFact(id: String) async throws(PlanFetchError) {
        _ = try await raw.sendRaw(.delete, "/api/companion/fact/\(id)", operationID: "forgetFact")
    }

    private struct VersionForget: Encodable { let text: String }

    /// Forgets one earlier wording of a fact (mezo-r36n9.485.32); the fact stays. The wording goes in the body.
    public func forgetFactVersion(id: String, text: String) async throws(PlanFetchError) {
        let body = try? JSONEncoder().encode(VersionForget(text: text))
        _ = try await raw.sendRaw(.post, "/api/companion/fact/\(id)/history/forget", operationID: "forgetFactVersion", body: body)
    }

    public func confirmFact(id: String) async throws(PlanFetchError) -> KnowledgeFact {
        try decodeFact(try await raw.sendRaw(.post, "/api/companion/fact/\(id)/confirm", operationID: "confirmFact"))
    }

    /// „Megint igaz”: an ended fact is current again (mezo-r36n9.485.25).
    public func reopenFact(id: String) async throws(PlanFetchError) -> KnowledgeFact {
        try decodeFact(try await raw.sendRaw(.post, "/api/companion/fact/\(id)/reopen", operationID: "reopenFact"))
    }

    /// „Megint igaz” on a fact Atlas let go about a person (mezo-r36n9.485.52).
    public func restorePersonFact(personID: String, factID: String) async throws(PlanFetchError) -> PersonFact {
        try await raw.send(.post, "/api/people/\(personID)/facts/\(factID)/restore", operationID: "restorePersonFact",
                           body: Optional<String>.none)
    }

    public func evidence(factID: String) async throws(PlanFetchError) -> [FactEvidenceItem] {
        try await raw.get("/api/companion/fact/\(factID)/evidence", operationID: "getFactEvidence",
                          as: LenientList<FactEvidenceItem>.self).items
    }

    public func factUsage(days: Int = 30) async throws(PlanFetchError) -> [FactUsage] {
        try await raw.get("/api/companion/fact/usage?days=\(days)", operationID: "getFactUsage",
                          as: LenientList<FactUsage>.self).items
    }

    public func portrait() async throws(PlanFetchError) -> KnowledgePortrait {
        try await raw.get("/api/companion/portrait", operationID: "getKnowledgePortrait")
    }

    // MARK: Candidates (used by „A heted”)

    public func candidates() async throws(PlanFetchError) -> [FactCandidate] {
        try await raw.get("/api/companion/fact/candidate", operationID: "listFactCandidates",
                          as: LenientList<FactCandidate>.self).items
    }

    private struct Decision: Encodable { let decision: String; let refinedText: String? }

    private func decide(_ id: String, _ d: Decision) async throws(PlanFetchError) -> FactCandidate {
        try await raw.send(.post, "/api/companion/fact/candidate/\(id)/decision", operationID: "decideFactCandidate", body: d)
    }

    @discardableResult
    public func acceptCandidate(id: String) async throws(PlanFetchError) -> FactCandidate {
        try await decide(id, Decision(decision: "accept", refinedText: nil))
    }

    /// „Mindkettő igaz”: learned, and the fact it names stays (mezo-r36n9.485.25).
    @discardableResult
    public func keepBothCandidate(id: String) async throws(PlanFetchError) -> FactCandidate {
        try await decide(id, Decision(decision: "keep_both", refinedText: nil))
    }

    @discardableResult
    public func rejectCandidate(id: String) async throws(PlanFetchError) -> FactCandidate {
        try await decide(id, Decision(decision: "reject", refinedText: nil))
    }

    @discardableResult
    public func refineCandidate(id: String, text: String) async throws(PlanFetchError) -> FactCandidate {
        try await decide(id, Decision(decision: "refine", refinedText: text))
    }

    // MARK: People

    private struct People: Decodable {
        let persons: [PersonSummary]
        enum Keys: String, CodingKey { case persons }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: Keys.self)
            persons = (try? c.decodeIfPresent(LenientList<PersonSummary>.self, forKey: .persons))??.items ?? []
        }
    }

    public func people() async throws(PlanFetchError) -> [PersonSummary] {
        try await raw.get("/api/people", operationID: "getPeopleBootstrap", as: People.self).persons
    }

    private struct PersonFactPatch: Encodable { let factText: String }

    public func updatePersonFact(personID: String, factID: String, text: String) async throws(PlanFetchError) -> PersonFact {
        try await raw.send(.patch, "/api/people/\(personID)/facts/\(factID)", operationID: "updatePersonFact",
                           body: PersonFactPatch(factText: text))
    }

    public func forgetPersonFact(personID: String, factID: String) async throws(PlanFetchError) {
        _ = try await raw.sendRaw(.delete, "/api/people/\(personID)/facts/\(factID)", operationID: "undoPersonFact")
    }

    private func decodeFact(_ data: Data) throws(PlanFetchError) -> KnowledgeFact {
        try raw.decodeBody(data)
    }
}
