import Testing
@testable import BoopCore

private func slot(_ d: Int, _ t: String, _ m: Int = 120, _ sport: String = "volleyball", kind: String = "training", place: String? = nil) -> SportSlot {
    SportSlot(id: "\(sport)\(d)\(t)", dayOfWeek: d, time: t, durationMin: m, kind: kind, location: place, sport: sport)
}
private func plan(_ s: SportSlot...) -> SportPlan { SportPlan.cards(s)[0] }
private func gym(_ days: [Int], _ t: String = "07:00", _ m: Int = 70) -> [SportPlanGym] { days.map { SportPlanGym(dayOfWeek: $0, time: t, durationMin: m) } }

@Suite struct SportPlanTests {
    @Test func cardsGroupBySportInWeekOrder() {
        let c = SportPlan.cards([slot(4, "18:00"), slot(2, "06:30", 45, "running"), slot(0, "18:00")])
        #expect(c.map(\.sport) == ["volleyball", "running"])
        #expect(c[0].days.map(\.dayOfWeek) == [0, 4])
        #expect(!c[0].perDay)
    }

    @Test func savingLeavesEveryOtherSportAsItWas() {
        let run = slot(2, "06:30", 45, "running", place: "Sziget")
        var p = plan(slot(0, "18:00"), slot(4, "18:00"))
        p.setAll { $0.time = "19:00" }
        let out = p.written(into: [slot(0, "18:00"), run, slot(4, "18:00")])
        #expect(out.filter { $0.sport == "running" } == [run])
        #expect(out.filter { $0.sport == "volleyball" }.map(\.time) == ["19:00", "19:00"])
    }

    @Test func aNewDayTakesTheCommonValues() {
        var p = plan(slot(0, "18:00", place: "Sportcsarnok"), slot(1, "18:00", place: "Sportcsarnok"), slot(3, "20:00"))
        #expect(p.perDay)
        p.toggle(4)
        let friday = p.days.first { $0.dayOfWeek == 4 }
        #expect(friday?.time == "18:00" && friday?.place == "Sportcsarnok")
        p.level()
        #expect(!p.perDay && Set(p.days.map(\.time)) == ["18:00"])
    }

    @Test func twoSlotsOfOneSportOnADayNeverBecomeOne() {
        var p = plan(slot(5, "10:00"), slot(5, "18:00"))
        #expect(p.twiceADay && p.perDay)
        p.level()
        #expect(p.days.map(\.time) == ["10:00", "18:00"] && p.perDay)
        #expect(p.written(into: [slot(5, "10:00"), slot(5, "18:00")]).count == 2)
        p.days[1].time = "10:00"
        #expect(sportPlanClash(p, others: [], gym: []) == .sameStart(day: 5, time: "10:00", with: .volleyball))
        // same terms, two rows: still its own row each
        #expect(plan(slot(5, "10:00"), slot(5, "10:00")).perDay)
    }

    @Test func theSameStartOfAnotherSportBlocksAnOverlapOnlyWarns() {
        let p = plan(slot(0, "18:00"), slot(3, "18:00"))
        let same = sportPlanClash(p, others: [slot(0, "17:30", 60, "running"), slot(3, "18:00", 60, "swim")], gym: [])
        #expect(same == .sameStart(day: 3, time: "18:00", with: .swim) && same?.blocks == true)
        let over = sportPlanClash(p, others: [], gym: gym([3], "17:30"))
        #expect(over == .overlap(day: 3, with: "kondi") && over?.blocks == false)
        #expect(sportPlanClash(p, others: [slot(0, "20:00", 60, "running")], gym: gym([0])) == nil)
    }

    @Test func aSessionPastMidnightMeetsTheNextDay() {
        let p = plan(slot(6, "23:00", 120))
        #expect(sportPlanClash(p, others: [slot(0, "00:30", 30, "running")], gym: []) == .overlap(day: 6, with: SportKind.running.inSentence))
    }

    @Test func theRestCountsTheNextMorning() {
        let r = sportPlanRest(plan(slot(0, "20:00")), gym: gym([0, 1]))
        #expect(r?.day == 0 && r?.minutes == 9 * 60)
        let sunday = sportPlanRest(plan(slot(6, "20:00")), gym: gym([0]))
        #expect(sunday?.day == 6 && sunday?.minutes == 9 * 60)
        #expect(sportPlanRest(plan(slot(3, "18:00")), gym: gym([0])) == nil)
    }

    @Test func theGymAndAnEventMeetTheSportsToo() {
        #expect(sportGymClash(gym([0], "17:30"), slots: [slot(0, "18:00")]) == .overlap(day: 0, with: SportKind.volleyball.inSentence))
        let e = SportEvent(id: "", date: "2026-12-10", time: "18:00", durationMin: 60, kind: "match", sport: "running")   // a Thursday
        #expect(sportEventClash(e, slots: [slot(3, "18:00")], gym: [])?.blocks == true)
        #expect(sportEventClash(e, slots: [slot(4, "18:00")], gym: gym([3])) == nil)
    }

    @Test func theEndIsNotHeldBackInTheEvening() {
        #expect(sportEndTime("21:30", after: 42) == "22:12")
        #expect(sportEndTime("23:30", after: 60) == "00:30")
    }
}
