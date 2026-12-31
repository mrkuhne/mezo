import Foundation
import Testing
@testable import BoopCore

struct AHetedObservationTests {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Budapest")!
        return c
    }

    /// `n` days from 2026-12-01 on: the first `hits` speak for the pattern, the rest against it.
    private func run(_ n: Int, hits: Int) -> [AHetedObsDay] {
        (0..<n).map { AHetedObsDay(date: String(format: "2026-12-%02d", $0 + 1), cause: true, effect: $0 < hits) }
    }

    @Test func aDaySpeaksOnlyWhenBothSidesAreKnown() {
        #expect(AHetedObsDay(date: "2026-12-14", cause: true, effect: true).supports == true)
        #expect(AHetedObsDay(date: "2026-12-14", cause: false, effect: false).supports == true)
        #expect(AHetedObsDay(date: "2026-12-14", cause: true, effect: false).supports == false)
        #expect(AHetedObsDay(date: "2026-12-14", cause: false, effect: true).supports == false)
        #expect(AHetedObsDay(date: "2026-12-14", cause: true).supports == nil)
        #expect(AHetedObsDay(date: "2026-12-14").supports == nil)
    }

    @Test func aGuessUntilThereAreEnoughDays() {
        let seven = AHetedObservation(need: 8, strong: true, days: run(7, hits: 7) + [AHetedObsDay(date: "2026-12-20", cause: true)])
        #expect(seven.collecting && !seven.weighed && seven.counted == 7 && seven.stage == .guess)
        let eight = AHetedObservation(need: 8, days: run(8, hits: 6))
        #expect(eight.weighed && !eight.collecting && eight.supporting == 6)
    }

    @Test func onlyTheServersTestMakesItReliable() {
        #expect(AHetedObservation(days: run(20, hits: 19)).stage == .forming)
        #expect(AHetedObservation(strong: true, days: run(20, hits: 15)).stage == .reliable)
    }

    @Test func aPatternReadFromHisEntriesCountsNoDays() {
        let o = AHetedObservation(basis: .notes, strong: true, days: run(20, hits: 20))
        #expect(o.stage == .guess && !o.collecting && !o.weighed && !o.hasDoors(beyond: nil))
        #expect(AHetedObservation(basis: .notes, reasoning: "Mert.").hasDoors(beyond: "Más."))
        #expect(!AHetedObservation(basis: .notes, reasoning: "Mert.").hasDoors(beyond: "Mert. "))   // the card already said it
    }

    @Test func daysBecomeMondayFirstWeeks() {
        // 2026-12-14 is a Monday
        let days = [AHetedObsDay(date: "2026-12-16", cause: true, effect: true),
                    AHetedObsDay(date: "2026-12-20", cause: false, effect: false),
                    AHetedObsDay(date: "2026-12-21", cause: true, effect: false),
                    AHetedObsDay(date: "nonsense")]
        let weeks = aHetedObsWeeks(days, calendar: Self.calendar)
        #expect(weeks.count == 2)
        #expect(weeks[0][2]?.date == "2026-12-16" && weeks[0][6]?.date == "2026-12-20" && weeks[0][0] == nil)
        #expect(weeks[1][0]?.date == "2026-12-21")
        #expect(aHetedObsWeeks([], calendar: Self.calendar).isEmpty)
    }

    @Test func aWeekWithoutDataStaysAsAGap() {
        // the week of 12-21 is empty, and the days arrive out of order
        let days = [AHetedObsDay(date: "2026-12-30", cause: true, effect: true), AHetedObsDay(date: "2026-12-16", cause: true, effect: true)]
        let weeks = aHetedObsWeeks(days, calendar: Self.calendar)
        #expect(weeks.count == 3 && weeks[1].allSatisfy { $0 == nil } && weeks[2][2]?.date == "2026-12-30")
    }

    @Test func aWeekHoldsAcrossTheYearAndTheClockChange() {
        // 2026-12-28 is a Monday; the clocks go back on Sunday 2026-10-25
        let newYear = aHetedObsWeeks([AHetedObsDay(date: "2026-12-31"), AHetedObsDay(date: "2027-01-01")], calendar: Self.calendar)
        #expect(newYear.count == 1 && newYear[0][3]?.date == "2026-12-31" && newYear[0][4]?.date == "2027-01-01")
        let clock = aHetedObsWeeks([AHetedObsDay(date: "2026-10-25"), AHetedObsDay(date: "2026-10-26"), AHetedObsDay(date: "2026-11-02")],
                                   calendar: Self.calendar)
        #expect(clock.count == 3 && clock[0][6]?.date == "2026-10-25" && clock[1][0]?.date == "2026-10-26" && clock[2][0]?.date == "2026-11-02")
    }

    /// Four days: 2 of 3 cause days and 0 of 1 other days showed the effect.
    private static let mixed = [AHetedObsDay(date: "2026-12-14", cause: true, effect: true),
                                AHetedObsDay(date: "2026-12-15", cause: true, effect: false),
                                AHetedObsDay(date: "2026-12-16", cause: false, effect: false),
                                AHetedObsDay(date: "2026-12-17", cause: true, effect: true),
                                AHetedObsDay(date: "2026-12-18", cause: true), AHetedObsDay(date: "2026-12-19")]

    @Test func compareCountsOnlyDaysKnownOnBothSides() {
        let o = AHetedObservation(need: 4, causeLabel: "Edzésnapon", otherLabel: "Pihenőnapon", days: Self.mixed)
        #expect(o.compare.map(\.label) == ["Edzésnapon", "Pihenőnapon"])
        #expect(o.compare.map(\.hit) == [2, 0] && o.compare.map(\.all) == [3, 1] && o.compare[1].fraction == 0)
        // nothing to compare with, or too few days: no bars
        #expect(AHetedObservation(need: 1, days: [Self.mixed[0]]).compare.isEmpty)
        #expect(AHetedObservation(need: 8, days: Self.mixed).compare.isEmpty)
    }

    /// `effect` says whether the CLAIMED effect showed, so a pattern that claims less of something reads the same way.
    @Test func aNegativePatternSpeaksThroughItsClaim() {
        // claim: late dinner → LESS sleep. Late dinner and less sleep: speaks for it.
        let o = AHetedObservation(need: 2, effectWord: "kevesebb alvás", causeLabel: "Késői vacsora után", otherLabel: "Korai vacsora után",
                                  days: [AHetedObsDay(date: "2026-12-14", cause: true, effect: true),
                                         AHetedObsDay(date: "2026-12-15", cause: false, effect: false)])
        #expect(o.supporting == 2 && o.compare.map(\.hit) == [1, 0])
    }

    @Test func aDayCountsOnceAndANonsenseDateNever() {
        let twice = AHetedObservation(need: 2, days: [Self.mixed[0], AHetedObsDay(date: "2026-12-14", cause: true, effect: false),
                                                      Self.mixed[2], AHetedObsDay(date: "2026-02-31", cause: true, effect: true),
                                                      AHetedObsDay(date: "x", cause: true, effect: true)])
        #expect(twice.days.map(\.date) == ["2026-12-14", "2026-12-16"])
        let drawn = aHetedObsWeeks(twice.days, calendar: Self.calendar).flatMap { $0 }.compactMap { $0 }
        #expect(drawn.filter { $0.supports == true }.count == twice.supporting && drawn.count == twice.counted)
    }

    @Test func anExampleIsMarkedByItsOwnDay() {
        func ex(_ d: String) -> AHetedObsExample { AHetedObsExample(date: d, lines: []) }
        let examples = [ex("2026-12-14"), ex("2026-12-15"), ex("2026-12-18"), ex("2026-12-14"), ex("2026-11-01")]
        let o = AHetedObservation(need: 4, days: Self.mixed, examples: examples)
        #expect(o.examples.map(\.date) == ["2026-12-14", "2026-12-15", "2026-12-18", "2026-11-01"])   // a date once
        #expect(o.examples.map { o.mark($0) } == [true, false, nil, nil])
        // too few days to say: no example is marked
        let few = AHetedObservation(need: 8, days: Self.mixed, examples: examples)
        #expect(few.examples.allSatisfy { few.mark($0) == nil })
    }

    @Test func daysThatAreAllTheSameAreThereButCompareNothing() {
        let same = (1...9).map { AHetedObsDay(date: String(format: "2026-12-%02d", $0), cause: nil, effect: $0 > 4) }
        let o = AHetedObservation(need: 8, paired: 9, days: same)
        #expect(o.counted == 0 && o.paired == 9 && o.flat && o.stage == .guess && !o.weighed)
        #expect(!AHetedObservation(need: 8, paired: 3, days: []).flat)
        #expect(AHetedObservation(need: 2, days: run(3, hits: 3)).paired == 3)   // an older answer without the number
    }

    @Test func oneDayIsNoTrend() {
        #expect(aHetedObsTrendWord([0.5, 0.625], days: 16) == "nem változik")
        #expect(aHetedObsTrendWord([0.5, 0.75], days: 16) == "erősödik")
    }

    @Test func wordsForDaysAndTrend() {
        #expect(aHetedObsDayLabel("2026-12-16", calendar: Self.calendar) == "dec. 16.")
        #expect(aHetedObsDayLabel("2026-12-16", weekday: true, calendar: Self.calendar) == "dec. 16., szerda")
        #expect(aHetedObsDayLabel("x", calendar: Self.calendar) == "x")
        #expect(aHetedObsTrendWord([0.4, nil, 0.6]) == "erősödik")
        #expect(aHetedObsTrendWord([0.6, 0.4]) == "gyengül")
        #expect(aHetedObsTrendWord([0.5, 0.55]) == "nem változik")
        #expect(aHetedObsTrendWord([0.5]) == nil)
    }

    @Test func sinceWhenAndWhichWayInOneSentence() {
        func line(_ n: Int, _ since: String?, _ trend: [Double?] = []) -> String? {
            aHetedObsSinceLine(AHetedObservation(days: run(n, hits: n), since: since, trend: trend), calendar: Self.calendar)
        }
        #expect(line(20, "2026-11-04", [0.4, 0.7]) == "Nov. 4. óta figyelem, és erősödik.")
        #expect(line(20, "2026-11-04", [0.5, 0.5]) == "Nov. 4. óta figyelem, és nem változik.")
        #expect(line(10, "2026-11-04") == "Nov. 4. óta figyelem.")
        #expect(line(3, "2026-11-04", [0.4, 0.7]) == "Nov. 4. óta figyelem.")   // too few days to say which way
        #expect(line(10, nil, [0.4, 0.7]) == nil && line(10, "x") == nil)
    }
}
