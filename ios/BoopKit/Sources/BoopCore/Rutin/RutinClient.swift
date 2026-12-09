import Foundation

/// The Rutin wizard's two server calls (`mezo-r36n9.317`) over the lenient JSON caller. `preview` saves nothing;
/// `approve` is the only write, one transaction on the server, and runs only on his „Jóváhagyom".
public struct RutinClient: Sendable {
    let raw: RawJSONClient

    public init(raw: RawJSONClient) { self.raw = raw }

    /// The numbers of a draft: a new Rutin (`seasonId` nil) or a change to the running one.
    public func preview(_ draft: EvadDraft, seasonId: String? = nil) async throws(PlanFetchError) -> EvadPreview {
        if let seasonId {
            return try await raw.send(.post, "/api/seasons/\(seasonId)/preview", operationID: "previewSeason", body: draft)
        }
        return try await raw.send(.post, "/api/seasons/draft/preview", operationID: "previewSeasonDraft", body: draft)
    }

    public func approve(_ body: RutinApproveBody) async throws(PlanFetchError) -> EvadSeason {
        try await raw.send(.post, "/api/seasons/rutin", operationID: "approveRutin", body: body)
    }

    /// Approve with one retry on a stale preview: a modify whose fingerprint went stale re-previews once and sends
    /// again with the fresh fingerprint. Any other failure is thrown as it is (the caller keeps the draft).
    public func approveFresh(_ body: RutinApproveBody) async throws(PlanFetchError) -> EvadSeason {
        do {
            return try await approve(body)
        } catch {
            guard case .conflict(let code) = error, code == "SEASON_PREVIEW_STALE", let id = body.seasonId else { throw error }
            var again = body
            again.fingerprint = try await preview(body.draft, seasonId: id).fingerprint
            return try await approve(again)
        }
    }
}
