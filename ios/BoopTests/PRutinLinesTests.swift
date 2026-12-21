import Foundation
import Testing
import BoopCore
@testable import Boop

/// Row 27 (`mezo-r36n9.421.32`): the Porcelán Rutin page's pure builders — the tiles' counts, the seven day marks, the
/// parts' lines.
@MainActor
struct PRutinLinesTests {
    private func adherence(train: (Int, Int)? = (3, 4)) -> EvadAdherence {
        EvadAdherence(foodInBand: 4, foodJudged: 5, sessionsDone: 4, sessionsPlanned: 6, nightsOk: 4, nightsJudged: 7,
                      excusedDays: 1, trainingDone: train?.0, trainingPlanned: train?.1, sportDone: 1, sportPlanned: 2)
    }

    @Test func countsEachPartFromTheServersWeek() {
        let a = adherence()
        #expect(PRutinLines.count(.edzes, a) == PRutinCount(done: 3, of: 4))
        #expect(PRutinLines.count(.etel, a) == PRutinCount(done: 4, of: 5))
        #expect(PRutinLines.count(.alvas, a) == PRutinCount(done: 4, of: 7))
        #expect(PRutinLines.count(.suly, a) == nil)
        #expect(PRutinLines.count(.etel, nil) == nil)
        #expect(PRutinCount(done: 3, of: 4).text == "3 / 4")
        #expect(PRutinCount(done: 4, of: 5).spoken("nap a kereten belül") == "nap a kereten belül: 4, összesen 5")
    }

    @Test func trainingFallsBackToEverySessionFromAnOlderServer() {
        #expect(PRutinLines.count(.edzes, adherence(train: nil)) == PRutinCount(done: 4, of: 6))
    }

    @Test func aPartWithNothingJudgedHasNoCount() {
        let a = EvadAdherence(foodInBand: 0, foodJudged: 0, sessionsDone: 0, sessionsPlanned: 0, nightsOk: 0,
                              nightsJudged: 0, excusedDays: 0)
        #expect(PRutinLines.count(.etel, a) == nil)
        #expect(PRutinLines.count(.edzes, a) == nil)
    }

    @Test func theSevenDaysEndYesterday() {
        #expect(PRutinLines.lastSeven(today: "2026-12-21")
                == ["2026-12-14", "2026-12-15", "2026-12-16", "2026-12-17", "2026-12-18", "2026-12-19", "2026-12-20"])
        #expect(PRutinLines.weekday("2026-12-21") == 0) // hétfő
        #expect(PRutinLines.weekday("2026-12-20") == 6) // vasárnap
    }

    @Test func marksFollowTheServersJudgement() {
        let dates = ["2026-12-14", "2026-12-15", "2026-12-16", "2026-12-17"]
        let days = [
            EvadAdherenceDay(date: "2026-12-14", judged: true, excused: false, excuse: nil, foodInBand: true,
                             sessionPlanned: true, sessionDone: true, sleepOk: false),
            EvadAdherenceDay(date: "2026-12-15", judged: true, excused: false, excuse: nil, foodInBand: false,
                             sessionPlanned: false, sleepOk: true),
            EvadAdherenceDay(date: "2026-12-16", judged: false, excused: true, excuse: "kimelo", sessionPlanned: true),
        ]
        #expect(PRutinLines.marks(.etel, dates: dates, days: days) == [.kept, .slipped, .excused, .open])
        #expect(PRutinLines.marks(.alvas, dates: dates, days: days) == [.slipped, .kept, .excused, .open])
        #expect(PRutinLines.marks(.edzes, dates: dates, days: days) == [.kept, .rest, .excused, .open])
        #expect(PRutinLines.spoken([.kept, .rest], dates: ["2026-12-14", "2026-12-15"]) == "hétfő megvolt, kedd pihenő")
    }

    @Test func trainingMarksCountGymAndRunNotSport() {
        func day(_ date: String, _ s: [EvadDaySession]) -> EvadAdherenceDay {
            EvadAdherenceDay(date: date, judged: true, excused: false, excuse: nil, sessionPlanned: !s.isEmpty, sessions: s)
        }
        let days = [
            day("2026-12-14", [EvadDaySession(kind: "sport", excused: false, done: true)]),
            day("2026-12-15", [EvadDaySession(kind: "gym", excused: false, done: true),
                               EvadDaySession(kind: "sport", excused: false, done: false)]),
            day("2026-12-16", [EvadDaySession(kind: "gym", excused: true, done: nil)]),
            day("2026-12-17", [EvadDaySession(kind: "run", excused: false, done: false)]),
        ]
        #expect(PRutinLines.marks(.edzes, dates: ["2026-12-14", "2026-12-15", "2026-12-16", "2026-12-17"], days: days)
                == [.rest, .kept, .excused, .slipped])
    }

    @Test func aMissedPlannedSessionSlips() {
        let d = EvadAdherenceDay(date: "2026-12-14", judged: true, excused: false, excuse: nil, sessionPlanned: true,
                                 sessionDone: false)
        #expect(PRutinLines.marks(.edzes, dates: ["2026-12-14"], days: [d]) == [.slipped])
    }

    @Test func partLines() {
        #expect(PRutinLines.perWeek(-0.43) == "−0,4 kg / hét")
        #expect(PRutinLines.perWeek(0.25) == "+0,3 kg / hét")
        #expect(PRutinLines.hm(486) == "8 ó 06")
        #expect(PRutinLines.slot(EvadSportSlot(dayOfWeek: 1, time: "19:00", durationMin: 90, sport: "volleyball"))
                == "kedd 19:00 · röplabda, 90 perc")
        #expect(PRutinLines.anchor("WAKE", "06:30") == "ébredés 06:30")
        #expect(PRutinLines.anchor("BED", "22:30") == "lefekvés 22:30")
        #expect(PRutinLines.anchor("WAKE", nil) == nil)
        #expect(PRutinLines.sportSymbol("volleyball") == "figure.volleyball")
        #expect(PRutinLines.sportSymbol("curling") == "sportscourt.fill")
    }

    @Test func insightsBelongToTheirPart() {
        #expect(PRutinPart.of(insight: "guard") == .edzes)
        #expect(PRutinPart.of(insight: "learned_expenditure") == .etel)
        #expect(PRutinPart.of(insight: "short_night_intake") == .alvas)
        #expect(PRutinPart.of(insight: "something_new") == nil)
    }

    @Test func upcomingAsTheOldRoomSaidIt() throws {
        let rows = try JSONDecoder().decode([EvadUpcoming].self, from: Data(
            #"[{"week":10,"kind":"deload","text":"x"},{"week":12,"kind":"end","text":"y"}]"#.utf8))
        #expect(rows.map(PRutinLines.upcoming) == ["A 10. hét könnyebb lesz", "A 12. héten vége a Rutinnak"])
    }

    @Test func oldPageWording() {
        #expect(PRutinLines.latest(kg: 81.6, daysAgo: 0) == "Ma mérve 81,6 kg")
        #expect(PRutinLines.latest(kg: 81.6, daysAgo: 3) == "3 napja mérve 81,6 kg")
        #expect(PRutinLines.sleepFraction(avgMin: 420, needMin: 480) == 0.875)
    }
}
