import Testing
@testable import Boop
@testable import BoopCore

/// What Ma's lead can open in place, and the sentence over it (`mezo-r36n9.642`, `mezo-r36n9.648`).
struct PMaAtlasCardTests {
    private let today = "2027-01-02"
    private func text(_ body: [String], on day: String = "2027-01-02") -> DayMessage {
        DayMessage(date: day, part: .midday, title: "Cím", lead: "Mondat.", body: body)
    }

    @Test func theMessageIsReadOnTheCardBeforeTheBrief() {
        #expect(maReadable(message: text(["Üzenet."]), brief: text(["Összkép."]), day: today)?.body == ["Üzenet."])
        #expect(maReadable(message: nil, brief: text(["Összkép."]), day: today)?.body == ["Összkép."])
    }

    @Test func emptyParagraphsAreNoText() {
        #expect(maReadable(message: nil, brief: nil, day: today) == nil)
        #expect(maReadable(message: text(["  \n"]), brief: nil, day: today) == nil)
        #expect(maReadable(message: text([" Egy. ", ""]), brief: nil, day: today)?.body == ["Egy."])
    }

    /// After midnight yesterday's brief is still on the screen; it is not today's reading.
    @Test func yesterdaysBriefIsNotTodaysReading() {
        #expect(maReadable(message: nil, brief: text(["Összkép."], on: "2027-01-01"), day: today) == nil)
    }

    @Test func theSentenceIsNeitherLongNorSaidTwice() {
        #expect(maLeadSentence("Mondat.", body: ["Más szöveg."]) == "Mondat.")
        #expect(maLeadSentence("Mondat.", body: ["Mondat. És tovább."]) == nil)
        #expect(maLeadSentence(String(repeating: "a", count: 101), body: []) == nil)
        #expect(maLeadSentence(" ", body: []) == nil)
        #expect(maLeadSentence(nil, body: []) == nil)
    }
}
