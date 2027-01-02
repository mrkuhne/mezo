import Foundation
import Testing
@testable import BoopCore

/// „Másik napot csinálok ma" (mezo-r36n9.163): which of the week's training days he can do today instead.
struct OtherDayTests {
    let mon = UUID(), tue = UUID(), thu = UUID(), sat = UUID()

    var days: [BlockDay] {
        [BlockDay(id: mon, day: "Hét", type: "Push", muscle: "mell", exerciseCount: 5),
         BlockDay(id: tue, day: "Kedd", type: "Pull", muscle: "hát", exerciseCount: 5),
         BlockDay(id: UUID(), day: "Sze", type: "Láb", muscle: "comb", exerciseCount: 6),
         BlockDay(id: thu, day: "Csü", type: "Felsőtest", muscle: "váll", exerciseCount: 5),
         BlockDay(id: sat, day: "Szo", type: "Alsótest", muscle: "comb", exerciseCount: 5)]
    }

    @Test func theMissedDaysComeFirstNewestFirstThenTheLaterOnes() {
        let choices = otherDayChoices(days: days, todayIndex: 2, done: [])
        #expect(choices.map(\.id) == [tue, mon, thu, sat])
        #expect(choices.map(\.when) == [.missed, .missed, .later, .later])
        #expect(choices.first?.weekday == "Kedd")
        #expect(choices.first?.title == "Pull")
    }

    @Test func aDoneDayAndTodaysOwnDayAreNotOffered() {
        let choices = otherDayChoices(days: days, todayIndex: 2, done: [mon, thu])
        #expect(choices.map(\.id) == [tue, sat])
    }

    @Test func aDayWithoutAnIdCannotBeStartedSoItIsNotOffered() {
        let noId = [BlockDay(id: nil, day: "Kedd", type: "Pull", muscle: "hát", exerciseCount: 5)]
        #expect(otherDayChoices(days: noId, todayIndex: 2, done: []).isEmpty)
    }

    @Test func aDayWithNoExercisesIsARestDaySoItIsNotOffered() {
        let rest = [BlockDay(id: UUID(), day: "Kedd", type: "Pihenő", muscle: "regeneráció", exerciseCount: 0)]
        #expect(otherDayChoices(days: rest, todayIndex: 2, done: []).isEmpty)
    }

    @Test func theServersShortAndLongLabelsBothCount() {
        #expect(TrainWeekdays.index(of: "Ke") == 1)
        #expect(TrainWeekdays.index(of: "Kedd") == 1)
        #expect(TrainWeekdays.index(of: "Pén") == 4)
        #expect(TrainWeekdays.index(of: "Vas") == 6)
        #expect(TrainWeekdays.index(of: "") == nil)
    }

    @Test func aDateIsReadAsItsWeekdayMondayFirst() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Budapest")!
        #expect(TrainWeekdays.index(ofDate: "2026-11-25", calendar: cal) == 2) // a Wednesday
        #expect(TrainWeekdays.index(ofDate: "2026-11-29", calendar: cal) == 6) // a Sunday
        #expect(TrainWeekdays.index(ofDate: "nope", calendar: cal) == nil)
    }

    @Test func theWeeksDoneDaysAreTheTemplateDaysNotTheDates() {
        let week = (from: "2026-11-23", to: "2026-11-29")
        let history = [
            WorkoutHistoryDay(id: UUID(), templateSessionId: tue, date: "2026-11-25", status: .completed, origin: .meso, title: "Pull"),
            WorkoutHistoryDay(id: UUID(), templateSessionId: mon, date: "2026-11-23", status: .active, origin: .meso, title: "Push"),
            WorkoutHistoryDay(id: UUID(), templateSessionId: thu, date: "2026-11-19", status: .completed, origin: .meso, title: "Felsőtest"),
        ]
        let queued = [WorkoutAsPlannedPayload(templateSessionId: sat, date: "2026-11-28", startedAt: Date(), overrides: [])]
        #expect(weekDoneTemplates(history: history, week: week, queued: queued) == [tue, sat])
    }

    @Test func aWorkoutOfAnotherWeekdayIsAnotherDay() {
        let tuesday = TodayWorkout(templateSessionId: tue, dayLabel: "Kedd", title: "Pull")
        #expect(isAnotherDay(tuesday, todayIndex: 2))
        #expect(!isAnotherDay(tuesday, todayIndex: 1))
        #expect(!isAnotherDay(TodayWorkout(dayLabel: "Kedd"), todayIndex: 2))  // a rest day, nothing to start
        #expect(!isAnotherDay(TodayWorkout(templateSessionId: tue, title: "Pull"), todayIndex: 2))
    }

    @Test func theWeekdayIsSaidInFull() {
        #expect(TrainWeekdays.name(1) == "Kedd")
        #expect(TrainWeekdays.adjective(1) == "keddi")
        #expect(TrainWeekdays.adjective(0) == "hétfői")
    }

    // MARK: two alternating weeks (mezo-r36n9.593)

    private func alternating(currentWeek: Int) -> BlockPlan {
        let days = ["A", "B"].flatMap { w in days.map { d in
            BlockDay(id: w == "A" ? d.id : UUID(), day: d.day, type: "\(d.type) \(w)", muscle: d.muscle, exerciseCount: 5, weekVariant: w) } }
        return BlockPlan(id: UUID(), title: "Váltott", shortTitle: "V", status: "active", startDate: "2026-11-16", endDate: "2027-01-04",
                         weeks: 7, currentWeek: currentWeek, split: "x", style: "x", days: days)
    }

    @Test func onlyTheDaysOfTheWeekHeIsInAreOffered() {
        let b = alternating(currentWeek: 2)
        #expect(b.thisWeek.map(\.type) == ["Push B", "Pull B", "Láb B", "Felsőtest B", "Alsótest B"])
        #expect(otherDayChoices(days: b.thisWeek, todayIndex: 2, done: []).map(\.title) == ["Pull B", "Push B", "Felsőtest B", "Alsótest B"])
        #expect(b.nextWeek.first?.type == "Push A", "after the B week comes the A one")
    }

    /// The light week stands outside the rounds: it is nobody's turn.
    @Test func theWeeksLetterIsNamedExceptInTheLightWeek() {
        var b = alternating(currentWeek: 2)
        b.phaseCurve = [.mev, .mev, .mav, .mav, .mrv, .mrv, .deload]
        #expect(b.currentLetter == .b)
        b.currentWeek = 7
        #expect(b.currentLetter == nil)
    }

    /// After the light week there is no other: a rest day then names no workout that never comes (mezo-r36n9.623).
    @Test func nothingComesAfterTheLastWeek() {
        #expect(!alternating(currentWeek: 6).nextWeek.isEmpty)
        #expect(alternating(currentWeek: 7).nextWeek.isEmpty)
    }

    /// The server counts the week when he opens a workout, and the phone may keep an older copy: on Monday morning the
    /// calendar already says the next week.
    @Test func theWeekTurnsWithTheCalendarNotWithTheLastAnswer() {
        let monday = ISO8601DateFormatter().date(from: "2026-11-30T05:00:00Z")!
        let b = alternating(currentWeek: 2).on(monday)
        #expect(b.currentWeek == 3)
        #expect(b.currentLetter == .a)
        #expect(b.thisWeek.first?.type == "Push A")
        #expect(b.nextWeek.first?.type == "Push B")
        var paused = alternating(currentWeek: 2)
        paused.status = "paused"
        #expect(paused.on(monday) == paused, "a paused block stands in the week it stopped in")
        #expect(alternating(currentWeek: 2).on(monday.addingTimeInterval(90 * 86_400)).currentWeek == 7, "never past its last week")
    }

    @Test func aBlockWithOneKindOfWeekKeepsTheServersCount() {
        var b = alternating(currentWeek: 2)
        b.days = days
        #expect(b.on(ISO8601DateFormatter().date(from: "2026-11-30T05:00:00Z")!) == b)
    }

    @Test func aBlockWithOneKindOfWeekHasItsEveryDayInEachWeek() {
        let days = days
        let b = BlockPlan(id: UUID(), title: "x", shortTitle: "x", status: "active", startDate: "2026-11-16", endDate: "2027-01-10",
                          weeks: 8, currentWeek: 2, split: "x", style: "x", days: days)
        #expect(b.thisWeek == days)
        #expect(b.currentLetter == nil)
        #expect(b.nextWeek == days)
    }
}
