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

    // MARK: what leads while he reads

    private func lead(_ m: DayMessage?, brief: DayMessage? = nil, reading: DayMessage? = nil, review: Bool = false) -> MaLead {
        maLead(message: m, brief: brief, reading: reading, hasReview: review, day: today)
    }

    @Test func theOpenTextStaysWhenANewerOneArrives() {
        let open = text(["Délben."])
        let evening = DayMessage(date: today, part: .evening, title: "Este", body: ["Este."])
        let l = lead(evening, reading: open)
        #expect(l.open && l.text == open && l.message == open && l.newerWaits)
        #expect(!lead(open, reading: open).newerWaits)
        #expect(lead(evening).text == evening)
    }

    /// The brief and the morning message share an id; they are still two texts.
    @Test func theMorningMessageWaitsBehindTheOpenBrief() {
        let brief = DayMessage(date: today, part: .morning, title: "Jó reggel", body: ["Összkép."])
        let morning = DayMessage(date: today, part: .morning, title: "Reggel", body: ["Üzenet."])
        #expect(!lead(nil, brief: brief, reading: brief).newerWaits)
        #expect(lead(morning, brief: brief, reading: brief).newerWaits)
    }

    @Test func aReviewLeadsAFinishedDayButNeverOverAnOpenText() {
        let m = text(["Délben."])
        #expect(lead(m, review: true) == MaLead(message: m, review: true))
        #expect(lead(m, reading: m, review: true).text == m)
        #expect(!lead(m, reading: m, review: true).review)
    }

    @Test func anotherDaysOpenTextDoesNotLead() {
        let l = lead(text(["Ma."]), reading: text(["Tegnap."], on: "2027-01-01"))
        #expect(!l.open && l.text?.body == ["Ma."])
    }
}
