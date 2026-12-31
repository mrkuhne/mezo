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
        #expect(o.stage == .guess && !o.collecting && !o.weighed && !o.hasDoors)
        #expect(AHetedObservation(basis: .notes, reasoning: "Mert.").hasDoors)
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

    @Test func compareCountsOnlyDaysKnownOnBothSides() {
        let days = [AHetedObsDay(date: "2026-12-14", cause: true, effect: true),
                    AHetedObsDay(date: "2026-12-15", cause: true, effect: false),
                    AHetedObsDay(date: "2026-12-16", cause: false, effect: false),
                    AHetedObsDay(date: "2026-12-17", cause: true),
                    AHetedObsDay(date: "2026-12-18")]
        let rows = aHetedObsCompare(days, causeLabel: "Edzésnapon", otherLabel: "Pihenőnapon")
        #expect(rows.map(\.label) == ["Edzésnapon", "Pihenőnapon"])
        #expect(rows.map(\.hit) == [1, 0] && rows.map(\.all) == [2, 1] && rows[0].fraction == 0.5)
        #expect(aHetedObsCompare([days[0]], causeLabel: "Edzésnapon", otherLabel: "Pihenőnapon").isEmpty)   // nothing to compare with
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
        #expect(line(10, "2026-11-04", [0.4, 0.7]) == "Nov. 4. óta figyelem, és erősödik.")
        #expect(line(10, "2026-11-04", [0.5, 0.5]) == "Nov. 4. óta figyelem, és nem változik.")
        #expect(line(10, "2026-11-04") == "Nov. 4. óta figyelem.")
        #expect(line(3, "2026-11-04", [0.4, 0.7]) == "Nov. 4. óta figyelem.")   // too few days to say which way
        #expect(line(10, nil, [0.4, 0.7]) == nil && line(10, "x") == nil)
    }
}
