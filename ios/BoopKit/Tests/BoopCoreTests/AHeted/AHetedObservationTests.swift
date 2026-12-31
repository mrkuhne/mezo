import Foundation
import Testing
@testable import BoopCore

struct AHetedObservationTests {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Budapest")!
        return c
    }

    @Test func stageFollowsTheCheckedOccasions() {
        #expect(AHetedObservation(hits: 4, misses: 1).stage == .guess)                    // 5 of the 6 needed
        #expect(AHetedObservation(hits: 4, misses: 2).stage == .forming)                  // 0.67
        #expect(AHetedObservation(hits: 6, misses: 2).stage == .reliable)                 // 0.75
        #expect(AHetedObservation(hits: 6, misses: 2, belief: 0.5).stage == .forming)     // Atlas's own belief wins
        #expect(AHetedObservation(hits: 0, misses: 0).collecting)
    }

    @Test func theCardAloneGivesABarePage() {
        let ask = AHetedAsk(id: "p1", kind: .pattern, eyebrow: "Alvás", title: "T", hits: 2, misses: 1, evidence: ["Egy sor."])
        let o = AHetedObservation(ask: ask)
        #expect(o.tested == 3 && o.days.isEmpty && o.compare.isEmpty && o.reasoning == "Egy sor.")
        #expect(o.hasDoors)
        #expect(!AHetedObservation(ask: AHetedAsk(id: "p2", kind: .pattern, eyebrow: "", title: "T")).hasDoors)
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
        #expect(aHetedObsWeeks(days, last: 1, calendar: Self.calendar).first?[0]?.date == "2026-12-21")
    }

    @Test func compareCountsOnlyDaysKnownOnBothSides() {
        let days = [AHetedObsDay(date: "2026-12-14", cause: true, effect: true),
                    AHetedObsDay(date: "2026-12-15", cause: true, effect: false),
                    AHetedObsDay(date: "2026-12-16", cause: false, effect: false),
                    AHetedObsDay(date: "2026-12-17", cause: true),
                    AHetedObsDay(date: "2026-12-18")]
        let c = aHetedObsCounts(days)
        #expect(c.causeHit == 1 && c.causeAll == 2 && c.otherHit == 0 && c.otherAll == 1)
        let rows = aHetedObsCompare(days, causeLabel: "Edzésnapon")
        #expect(rows.map(\.value) == ["1 / 2", "0 / 1"] && rows[0].fraction == 0.5)
        #expect(aHetedObsCompare([days[0]], causeLabel: "Edzésnapon").isEmpty)   // no other day to compare with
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
}
