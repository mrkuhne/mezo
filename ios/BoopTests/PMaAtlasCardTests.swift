import Testing
@testable import Boop
@testable import BoopCore

/// Ma's lead offers the reading only when there is more behind it than what it already says (`mezo-r36n9.642`).
struct PMaAtlasCardTests {
    private let today = "2027-01-02"
    private func text(_ body: [String], on day: String = "2027-01-02") -> DayMessage {
        DayMessage(date: day, part: .midday, title: "Cím", lead: "Mondat.", body: body)
    }
    private func more(_ message: DayMessage? = nil, review: Bool = false, brief: DayMessage? = nil) -> Bool {
        maHasMoreToRead(message: message, hasReview: review, brief: brief, day: today)
    }

    @Test func aTextBehindTheCardCanBeRead() {
        #expect(more(text(["Egy bekezdés."])))
        #expect(more(brief: text(["Egy bekezdés."])))
        #expect(more(review: true))
    }

    @Test func nothingBehindTheCardPromisesNothing() {
        #expect(!more())
        #expect(!more(text([])))
        #expect(!more(text(["  \n"])))
        #expect(!more(brief: text([])))
    }

    /// After midnight yesterday's brief is still on the screen, but the sheet opens on today.
    @Test func yesterdaysBriefIsNotTodaysReading() {
        #expect(!more(brief: text(["Egy bekezdés."], on: "2027-01-01")))
    }
}
