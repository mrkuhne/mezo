import Foundation
import Testing
@testable import BoopCore

/// Submit → poll → draft (mezo-r36n9.303 Task 11), against a scripted job server.
struct DraftJobRunnerTests {
    actor FakeJobs: DraftJobClient {
        var statuses: [DraftJob.Status]
        var submits: [UUID] = []
        var polls = 0
        let job = UUID()
        init(_ statuses: [DraftJob.Status]) { self.statuses = statuses }

        private func current(_ ref: UUID) -> DraftJob {
            let status = statuses.isEmpty ? .pending : statuses.removeFirst()
            let draft = status == .ready ? MealDraft(date: "2026-12-08", slot: "lunch", title: nil, items: []) : nil
            return DraftJob(id: job, clientRef: ref, date: "2026-12-08", status: status, createdAt: .now, draft: draft,
                            errorCode: status == .failed ? "MEAL_AI_DRAFT_FAILED" : nil)
        }
        func submitDraftJob(clientRef: UUID, date: Date, text: String?, photo: Data?) async throws -> DraftJob {
            submits.append(clientRef); return current(clientRef)
        }
        func draftJob(id: UUID) async throws -> DraftJob { polls += 1; return current(submits.last!) }
        func readyDraftJobs() async throws -> [DraftJob] { [] }
        func consumeDraftJob(id: UUID) async throws {}
    }

    private func runner(_ jobs: FakeJobs) -> DraftJobRunner { DraftJobRunner(jobs: jobs, sleep: { _ in }) }

    @Test func submit_thenReady_returnsDraft() async throws {
        let jobs = FakeJobs([.pending, .pending, .ready])
        let draft = try await runner(jobs).run(clientRef: UUID(), date: .now, text: "leves", photo: nil)
        #expect(draft.slot == "lunch")
        #expect(await jobs.polls == 2)
    }

    @Test func lost202_retrySameClientRef() async throws {
        let jobs = FakeJobs([.ready, .ready])
        let ref = UUID()
        _ = try await runner(jobs).run(clientRef: ref, date: .now, text: "leves", photo: nil)
        _ = try await runner(jobs).run(clientRef: ref, date: .now, text: "leves", photo: nil)
        #expect(await jobs.submits == [ref, ref])
    }

    @Test func slowPoll_throwsSlowNotOffline() async {
        let jobs = FakeJobs([])
        await #expect(throws: FoodFetchError.slow) {
            try await runner(jobs).run(clientRef: UUID(), date: .now, text: "leves", photo: nil)
        }
        // 1.5 s + 19 × 3 s = 58.5 s of polling inside the 60 s budget.
        #expect(await jobs.polls == 20)
    }

    @Test func failedJob_isRejected_soTheQueueStops() async {
        let jobs = FakeJobs([.pending, .failed])
        await #expect(throws: FoodFetchError.rejected) {
            try await runner(jobs).run(clientRef: UUID(), date: .now, text: "leves", photo: nil)
        }
    }
}
