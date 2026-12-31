import Foundation
import Testing
import BoopCore
import BoopDesign
@testable import Boop

/// Átépítés 5 · A heted (`mezo-r36n9.421.23`): the pure choices the Porcelán page shares with the old one.
@MainActor struct PAHetedTests {
    /// Owner 2026-12-19, „Mehet, kék”: the area wears Napló's blue and Napló's skin.
    @Test func wearsNaploBlue() {
        #expect(PAHeted.hue == .sky)
        #expect(PAHeted.tab == .naplo)
    }

    /// The day-mark rule: complete / usable = 1, incomplete = 0, otherwise still to mark; always 7 days.
    @Test func dayMarksFollowTheWeek() {
        let monday = "2026-12-07"
        let days = [
            TDIntakeDay(date: "2026-12-07", kcal: 2100, status: "usable"),
            TDIntakeDay(date: "2026-12-08", kcal: 1300, status: "marked_incomplete", mark: "incomplete"),
            TDIntakeDay(date: "2026-12-09", kcal: 2200, status: "confirmed_complete", mark: "complete"),
            TDIntakeDay(date: "2026-12-10", kcal: 980, status: "suspicious"),
            TDIntakeDay(date: "2026-12-14", kcal: 2000, status: "usable"),   // next week: ignored
        ]
        #expect(aHetedDayMarks(monday: monday, days: days) == [1, 0, 1, nil, nil, nil, nil])
        #expect(aHetedDayMarks(monday: monday, days: []).count == 7)
    }

    /// The stamp's words keep the old page's meaning per kind.
    @Test func stampWords() {
        #expect(PAHetedStamp.words(.yes, .pattern).text == "Igaz — beépítem")
        #expect(PAHetedStamp.words(.yes, .fact).text == "Megjegyeztem")
        #expect(PAHetedStamp.words(.no, .pattern).text == "Nem rólad szól")
        #expect(PAHetedStamp.words(.no, .fact).text == "Elfelejtettem")
        #expect(PAHetedStamp.words(.yes, .fact, merge: true).text == "Összevontam")
        #expect(PAHetedStamp.words(.no, .fact, merge: true).text == "Külön hagyom őket")
        #expect(PAHetedStamp.words(.refined("x"), .fact, merge: true).text == "Pontosítva megjegyeztem")
        #expect(PAHetedStamp.words(.watch, .pattern).good == nil)
    }
}
