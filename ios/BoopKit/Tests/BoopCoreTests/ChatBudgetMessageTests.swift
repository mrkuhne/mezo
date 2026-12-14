import Testing
@testable import BoopCore

/// mezo-r36n9.458 §4.5: a tripped AI cost fuse reads honestly in the chat, never as a generic error.
struct ChatBudgetMessageTests {
    @Test func theFuseStatusReadsAsTodayWasTooMuch() {
        #expect(ChatFailure.note(status: 429, code: nil) == "Ma túl sok volt; holnap újra megy.")
    }

    @Test func theFuseCodeInTheStreamReadsTheSame() {
        #expect(ChatFailure.note(status: nil, code: "LLM_BUDGET_EXHAUSTED") == "Ma túl sok volt; holnap újra megy.")
    }

    @Test func otherFailuresKeepTheRetryLine() {
        #expect(ChatFailure.note(status: 500, code: nil) == nil)
        #expect(ChatFailure.note(status: nil, code: "ERROR") == nil)
    }
}
