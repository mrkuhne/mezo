import Foundation
import OpenAPIRuntime
import BoopAPI

/// One background AI draft on the server (mezo-r36n9.303): the phone submits a capture, gets the job at once, then
/// polls — or is told by a push — until it is ready. `clientRef` is the capture's own id, so a retried submit lands on
/// the same job.
public struct DraftJob: Equatable, Sendable {
    public enum Status: String, Sendable { case pending, ready, failed, consumed }
    public var id: UUID
    public var clientRef: UUID
    /// The day it is for, `yyyy-MM-dd`.
    public var date: String
    public var status: Status
    public var createdAt: Date
    public var draft: MealDraft?
    public var errorCode: String?

    public init(id: UUID, clientRef: UUID, date: String, status: Status, createdAt: Date, draft: MealDraft? = nil,
                errorCode: String? = nil) {
        self.id = id; self.clientRef = clientRef; self.date = date; self.status = status; self.createdAt = createdAt
        self.draft = draft; self.errorCode = errorCode
    }
}

/// The job calls behind the drafter — `FoodClient` in the app, a fake in tests.
public protocol DraftJobClient: Sendable {
    func submitDraftJob(clientRef: UUID, date: Date, text: String?, photo: Data?) async throws -> DraftJob
    func draftJob(id: UUID) async throws -> DraftJob
    func readyDraftJobs() async throws -> [DraftJob]
    func consumeDraftJob(id: UUID) async throws
}

extension FoodClient: DraftJobClient {
    public func submitDraftJob(clientRef: UUID, date: Date, text: String?, photo: Data?) async throws -> DraftJob {
        var parts: [Operations.submitMealDraftJob.Input.Body.multipartFormPayload] = [
            .date(.init(payload: .init(body: HTTPBody(ymd(date))))),
            .clientRef(.init(payload: .init(body: HTTPBody(clientRef.uuidString.lowercased()))))]
        if let text, !text.isEmpty { parts.append(.text(.init(payload: .init(body: HTTPBody(text))))) }
        if let photo { parts.append(Self.jpegPart(photo, name: "photo")) }
        return try await call {
            switch try await client.submitMealDraftJob(query: .init(pay: CreditPay.flag), body: .multipartForm(MultipartBody(parts))) {
            case .accepted(let ok): return Self.map(try ok.body.json)
            case .unauthorized: throw FoodFetchError.unauthorized
            case .badRequest: throw FoodFetchError.rejected
            // mezo-r36n9.458: Free's AI draft needs the priced tap (only once gating is on)
            case .code402: throw FoodFetchError.needsCredit
            case .serviceUnavailable: throw FoodFetchError.unavailable
            case .undocumented: throw FoodFetchError.server
            }
        }
    }

    public func draftJob(id: UUID) async throws -> DraftJob {
        try await call {
            switch try await client.getMealDraftJob(path: .init(id: id.uuidString.lowercased())) {
            case .ok(let ok): return Self.map(try ok.body.json)
            case .unauthorized: throw FoodFetchError.unauthorized
            case .notFound: throw FoodFetchError.notFound
            case .undocumented: throw FoodFetchError.server
            }
        }
    }

    public func readyDraftJobs() async throws -> [DraftJob] {
        try await call {
            switch try await client.listMealDraftJobs(query: .init(status: .ready)) {
            case .ok(let ok): return try ok.body.json.map(Self.map)
            case .unauthorized: throw FoodFetchError.unauthorized
            case .undocumented: throw FoodFetchError.server
            }
        }
    }

    public func consumeDraftJob(id: UUID) async throws {
        try await call {
            switch try await client.consumeMealDraftJob(path: .init(id: id.uuidString.lowercased())) {
            case .noContent: return
            case .unauthorized: throw FoodFetchError.unauthorized
            case .notFound: return // already gone: nothing left to hide
            case .undocumented: throw FoodFetchError.server
            }
        }
    }

    static func map(_ j: Components.Schemas.MealDraftJob) -> DraftJob {
        let date = j.date
        var draft: MealDraft?
        if let ai = j.draft?.value1 {
            draft = MealDraft(date: date, slot: ai.slot, title: ai.title, items: ai.items.map(Self.map), note: ai.note,
                              draftId: UUID(uuidString: ai.draftId))
        }
        return DraftJob(id: UUID(uuidString: j.id) ?? UUID(), clientRef: UUID(uuidString: j.clientRef) ?? UUID(),
                        date: date, status: DraftJob.Status(rawValue: j.status.rawValue) ?? .pending,
                        createdAt: j.createdAt, draft: draft, errorCode: j.errorCode)
    }
}

/// Submits a capture as a job and polls it (mezo-r36n9.303): first after 1.5 s, then every 3 s, for at most 60 s.
/// Past that it throws `.slow` and leaves the job running on the server — the next try with the same `clientRef` (the
/// outbox, or the app coming back) picks it up instead of buying a second draft. A failed job throws `.rejected`, so
/// the queue stops retrying it and the card offers „újra”.
public struct DraftJobRunner: Sendable {
    public static let firstPoll: Duration = .milliseconds(1500)
    public static let nextPoll: Duration = .seconds(3)
    public static let budget: Duration = .seconds(60)

    let jobs: any DraftJobClient
    let sleep: @Sendable (Duration) async throws -> Void

    public init(jobs: any DraftJobClient, sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.jobs = jobs; self.sleep = sleep
    }

    public func run(clientRef: UUID, date: Date, text: String?, photo: Data?) async throws -> MealDraft {
        var job = try await jobs.submitDraftJob(clientRef: clientRef, date: date, text: text, photo: photo)
        var waited: Duration = .zero
        var step = Self.firstPoll
        while true {
            switch job.status {
            case .ready, .consumed:
                guard let draft = job.draft else { throw FoodFetchError.server }
                return draft
            case .failed:
                throw job.errorCode == "MEAL_AI_LLM_UNAVAILABLE" ? FoodFetchError.unavailable : FoodFetchError.rejected
            case .pending:
                guard waited + step <= Self.budget else { throw FoodFetchError.slow }
                try await sleep(step)
                waited += step
                step = Self.nextPoll
                job = try await jobs.draftJob(id: job.id)
            }
        }
    }
}

extension Operations.submitMealDraftJob.Input.Body.multipartFormPayload: MultipartRawPartConvertible {
    init(raw: MultipartRawPart) { self = .undocumented(raw) }
}
