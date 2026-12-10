import Foundation

/// The one client for Boop szakértői (mezo-r36n9.362): the Ma feed, the page, and the answers to an opinion.
public struct SzakertokClient: Sendable {
    let raw: RawJSONClient
    public init(raw: RawJSONClient) { self.raw = raw }

    public func today() async throws(PlanFetchError) -> SzakertokToday {
        try await raw.get("/api/character/szakertok/today", operationID: "getSzakertokToday")
    }

    public func page() async throws(PlanFetchError) -> SzakertokPageData {
        try await raw.get("/api/character/szakertok", operationID: "getSzakertokPage")
    }

    private struct Feedback: Encodable { let kind: String }

    /// „Így van” / „Már nem igaz” / „Nem tudom” on one opinion: `POST /api/character/claim/{id}/feedback`.
    public func answerClaim(id: String, kind: String) async throws(PlanFetchError) {
        let body = (try? PlanJSON.encoder.encode(Feedback(kind: kind))) ?? Data()
        _ = try await raw.sendRaw(.post, "/api/character/claim/\(id)/feedback", operationID: "submitCharacterClaimFeedback", body: body)
    }
}

/// Sends the answers queued without the net (`OutboxKind.szakertokAnswer`, mezo-r36n9.362).
///
/// Status mapping (the outbox's vocabulary): 2xx → `.sent`; no connection → `.offline`; 401 and 5xx → `.retryLater`;
/// a 409 (the opinion is already retired) or a 404 (it is gone) → `.sent` — nothing is left to answer, so the item is
/// not an error; any other refusal or an unreadable payload → `.failed`.
public struct SzakertokSender: OutboxSender {
    let client: SzakertokClient

    public init(raw: RawJSONClient) { client = SzakertokClient(raw: raw) }

    public func send(_ item: OutboxItem) async -> OutboxSendResult {
        guard item.kind == .szakertokAnswer, let p = RitmusPayload.decode(SzakertokAnswerPayload.self, from: item.payload),
              p.action == "claim"
        else { return .failed("unreadable szakertokAnswer payload") }
        do throws(PlanFetchError) {
            try await client.answerClaim(id: p.ref, kind: p.value)
            return .sent(nil)
        } catch {
            switch error {
            case .offline: return .offline
            case .unauthorized, .server: return .retryLater
            case .conflict, .notFound: return .sent(nil)
            case .rejected(let code): return .failed(code ?? "HTTP 400")
            case .dayWorkoutRunning: return .failed("TRAIN_DAY_WORKOUT_RUNNING")
            }
        }
    }
}
