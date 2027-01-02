import Foundation

/// A pattern verdict as the server takes it (`PatternDecisionRequest`): Igaz → confirm, Figyeljük → monitor,
/// Nem rólam szól → reject.
public enum AHetedPatternDecision: String, Sendable { case confirm, monitor, reject }

/// „A heted” reads and decisions (mezo-r36n9.320). Fact candidates go through `TudasClient`.
public struct AHetedClient: Sendable {
    let raw: RawJSONClient
    public init(raw: RawJSONClient) { self.raw = raw }

    /// Every stored week story, newest first.
    public func memoirs() async throws(PlanFetchError) -> [AHetedMemoir] {
        try await raw.get("/api/proactive/memoir/archive", operationID: "getMemoirArchive", as: AHetedMemoirArchive.self).entries
    }

    /// The reviewed week's lessons; nil when the review was not written (404).
    public func review(monday: String) async throws(PlanFetchError) -> AHetedReview? {
        do {
            return try await raw.get("/api/proactive/weekly-review/\(monday)", operationID: "getWeeklyReview")
        } catch .notFound { return nil }
    }

    public func patterns() async throws(PlanFetchError) -> [AHetedPattern] {
        try await raw.get("/api/companion/pattern", operationID: "listPatterns", as: LenientList<AHetedPattern>.self).items
    }

    /// Everything behind one pattern („Mire alapozom”), counted day by day on the server.
    func observation(pattern id: String) async throws(PlanFetchError) -> AHetedObservationWire {
        try await raw.get("/api/companion/pattern/\(id)/observation", operationID: "getPatternObservation")
    }

    private struct PatternDecision: Encodable { let decision: String }

    public func decide(pattern id: String, _ d: AHetedPatternDecision) async throws(PlanFetchError) {
        let body: Data
        do { body = try PlanJSON.encoder.encode(PatternDecision(decision: d.rawValue)) } catch { throw .server }
        _ = try await raw.sendRaw(.post, "/api/companion/pattern/\(id)/decision", operationID: "decidePattern", body: body)
    }

    /// The month's consolidation text (`start` = yyyy-MM-01); nil when there is none (404).
    public func monthSummary(start: String) async throws(PlanFetchError) -> String? {
        struct Wire: Decodable { let text: String? }
        do {
            let w: Wire = try await raw.get("/api/companion/memory/period-summary?granularity=month&start=\(start)",
                                            operationID: "getPeriodSummary")
            return w.text.flatMap { $0.isEmpty ? nil : $0 }
        } catch .notFound { return nil }
    }

    /// Undecided life-event candidates (season rows are not asked here).
    public func lifeEvents() async throws(PlanFetchError) -> [AHetedLifeEvent] {
        try await raw.get("/api/companion/graph/node/candidate", operationID: "listGraphCandidates",
                          as: LenientList<AHetedLifeEvent>.self).items.filter { $0.kind == "LIFE_EVENT" }
    }

    private struct GraphDecision: Encodable { let decision: String; let refinedTitle: String? }

    /// Igen = accept, Nem = reject, Pontosítom = accept with the edited title.
    public func decide(lifeEvent id: String, accept: Bool, refinedTitle: String?) async throws(PlanFetchError) {
        let body: Data
        do {
            body = try PlanJSON.encoder.encode(GraphDecision(decision: accept ? "accept" : "reject",
                                                             refinedTitle: accept ? refinedTitle : nil))
        } catch { throw .server }
        _ = try await raw.sendRaw(.post, "/api/companion/graph/node/\(id)/decision", operationID: "decideGraphCandidate", body: body)
    }

    public func meWeek(monday: String) async throws(PlanFetchError) -> AHetedMeWeek {
        try await raw.get("/api/me/week/\(monday)", operationID: "getMeWeek", as: AHetedMeWeekWire.self).model
    }
}
