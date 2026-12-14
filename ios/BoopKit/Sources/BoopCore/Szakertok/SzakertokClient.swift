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

extension SzakertokClient {
    private struct Tick: Encodable {
        let did: Bool?
        let value: Double?
    }

    private struct Decision: Encodable { let decision: String }

    /// The daily tick of a running experiment: `PUT /api/character/szakertok/experiment/{id}/day/{date}`. `did` is
    /// „Igen” / „Nem” for that evening; `value` is the measured value of the day after (the missing-measurement row).
    /// Idempotent — the last answer for a day wins. At least one of the two.
    public func tick(experimentID: String, day: String, did: Bool?, value: Double?) async throws(PlanFetchError) {
        let body = (try? PlanJSON.encoder.encode(Tick(did: did, value: value))) ?? Data()
        _ = try await raw.sendRaw(.put, "/api/character/szakertok/experiment/\(experimentID)/day/\(day)",
                                  operationID: "tickSzakertokExperiment", body: body)
    }

    private struct PredictionFeedback: Encodable {
        let artifactKind = "prediction"
        let artifactId: String
        let verdict: String
    }

    /// „Hasznos” / „Nem hasznos” on a closed weekly prediction (mezo-r36n9.457): `PUT /api/companion/feedback`. An
    /// upsert — the last answer for a prediction wins; the next weekly generation reads it.
    public func rate(predictionID: String, verdict: String) async throws(PlanFetchError) {
        let body = (try? PlanJSON.encoder.encode(PredictionFeedback(artifactId: predictionID, verdict: verdict))) ?? Data()
        _ = try await raw.sendRaw(.put, "/api/companion/feedback", operationID: "putFeedback", body: body)
    }

    /// His decision about an experiment: `POST /api/character/szakertok/experiment/{id}/decision`.
    public func decide(experimentID: String, decision: SzDecision) async throws(PlanFetchError) {
        let body = (try? PlanJSON.encoder.encode(Decision(decision: decision.rawValue))) ?? Data()
        _ = try await raw.sendRaw(.post, "/api/character/szakertok/experiment/\(experimentID)/decision",
                                  operationID: "decideSzakertokExperiment", body: body)
    }
}

/// Sends the answers queued without the net (`OutboxKind.szakertokAnswer`, mezo-r36n9.362).
///
/// Status mapping (the outbox's vocabulary): 2xx → `.sent`; no connection → `.offline`; 401 and 5xx → `.retryLater`;
/// a 409 (the opinion is already retired, the experiment already decided or no longer running) or a 404 (it is gone)
/// → `.sent` — nothing is left to answer, so the item is not an error; any other refusal or an unreadable payload →
/// `.failed`. The tick PUT is idempotent, so a repeat after a lost answer is harmless.
public struct SzakertokSender: OutboxSender {
    let client: SzakertokClient

    public init(raw: RawJSONClient) { client = SzakertokClient(raw: raw) }

    public func send(_ item: OutboxItem) async -> OutboxSendResult {
        guard item.kind == .szakertokAnswer, let p = RitmusPayload.decode(SzakertokAnswerPayload.self, from: item.payload)
        else { return .failed("unreadable szakertokAnswer payload") }
        do throws(PlanFetchError) {
            switch p.action {
            case "claim":
                try await client.answerClaim(id: p.ref, kind: p.value)
            case "tick":
                guard let day = p.day, p.value == "yes" || p.value == "no" else { return .failed("unreadable tick payload") }
                try await client.tick(experimentID: p.ref, day: day, did: p.value == "yes", value: nil)
            case "measure":
                guard let day = p.day, let number = Double(p.value) else { return .failed("unreadable measure payload") }
                try await client.tick(experimentID: p.ref, day: day, did: nil, value: number)
            case "decide":
                guard let decision = SzDecision(rawValue: p.value) else { return .failed("unreadable decide payload") }
                try await client.decide(experimentID: p.ref, decision: decision)
            case "feedback":
                guard SzFeedback(rawValue: p.value) != nil else { return .failed("unreadable feedback payload") }
                try await client.rate(predictionID: p.ref, verdict: p.value)
            default:
                return .failed("unreadable szakertokAnswer payload")
            }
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
