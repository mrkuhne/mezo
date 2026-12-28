import Testing
@testable import BoopCore

/// Atlas's messages of the day (`mezo-r36n9.574`): which one leads, and how the way back moves.
struct DayMessagesTests {
    private func m(_ date: String, _ part: DayMessage.Part) -> DayMessage {
        DayMessage(date: date, part: part, title: "\(date) \(part.rawValue)", body: ["szöveg"])
    }

    @Test func theLatestPartOfTheDayLeads() {
        let all = DayMessages([m("2026-12-28", .midday), m("2026-12-28", .morning)])
        #expect(all.lead(on: "2026-12-28")?.part == .midday)
        #expect(all.messages(on: "2026-12-28").map(\.part) == [.morning, .midday])
    }

    @Test func aDayWithoutAMessageHasNoLead() {
        #expect(DayMessages([m("2026-12-27", .evening)]).lead(on: "2026-12-28") == nil)
    }

    @Test func theWayBackSkipsEmptyDays() {
        let all = DayMessages([m("2026-12-09", .morning), m("2026-12-27", .morning)])
        #expect(all.day(before: "2026-12-28") == "2026-12-27")
        #expect(all.day(before: "2026-12-27") == "2026-12-09")
        #expect(all.day(before: "2026-12-09") == nil)
        #expect(all.day(after: "2026-12-09", today: "2026-12-28") == "2026-12-27")
    }

    @Test func theWayForwardEndsOnTodayEvenWithoutAMessage() {
        let all = DayMessages([m("2026-12-27", .morning)])
        #expect(all.day(after: "2026-12-27", today: "2026-12-28") == "2026-12-28")
        #expect(all.day(after: "2026-12-28", today: "2026-12-28") == nil)
    }

    /// The day the sheet was opened on is a stop too, message or not: the way back leads there again.
    @Test func theOpeningDayIsAStopInBothDirections() {
        let all = DayMessages([m("2026-12-20", .morning), m("2026-12-24", .midday)])
        #expect(all.day(after: "2026-12-20", today: "2026-12-28", opened: "2026-12-22") == "2026-12-22")
        #expect(all.day(before: "2026-12-24", opened: "2026-12-22") == "2026-12-22")
        #expect(all.day(before: "2026-12-22", opened: "2026-12-22") == "2026-12-20")
        #expect(all.day(after: "2026-12-22", today: "2026-12-28", opened: "2026-12-22") == "2026-12-24")
    }
}
