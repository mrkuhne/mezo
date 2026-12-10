import Foundation

/// What the check-in summary reads besides the day (mezo-r36n9.340 spec §5.4): today's training readiness and Boop's
/// live hypotheses. Hand-written lenient JSON (`RawJSONClient`) so a state or status the server adds later never
/// breaks the summary; the cards simply skip what they do not know.
public struct CheckinExtrasClient: Sendable {
    let raw: RawJSONClient

    public init(raw: RawJSONClient) { self.raw = raw }

    public func readiness() async throws(PlanFetchError) -> ReadinessLite {
        try await raw.get("/api/train/readiness/today", operationID: "getTodayReadiness")
    }

    /// `LIGHTEN` or `KEEP` — the training's own choice; the summary only offers it.
    public func choose(_ choice: String) async throws(PlanFetchError) -> ReadinessLite {
        try await raw.send(.post, "/api/train/readiness/today", operationID: "chooseTodayReadiness",
                           body: ["choice": choice])
    }

    public func patterns() async throws(PlanFetchError) -> [PatternLite] {
        try await raw.get("/api/companion/pattern", operationID: "listPatterns")
    }
}

/// The summary's server extras for one day; a failed part is empty, never an error.
public struct SummaryExtras: Equatable, Sendable {
    public var readiness: ReadinessLite?
    public var proposals: [KapacitasProposal]
    public var patterns: [PatternLite]
    public init(readiness: ReadinessLite? = nil, proposals: [KapacitasProposal] = [], patterns: [PatternLite] = []) {
        self.readiness = readiness; self.proposals = proposals; self.patterns = patterns
    }
}
