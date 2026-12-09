import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Edzés tab's pure pieces (`mezo-r36n9.288.6`). Invented values only.
@Suite struct EdzesFulBuilderTests {
    private func lane(_ state: String, label: String? = nil, time: String? = nil, minutes: Int? = nil,
                      layer: String = "GYM") -> SportLaneItem {
        SportLaneItem(layer: layer, label: label, time: time, durationMin: minutes, state: state)
    }

    private var overview: SportOverview {
        SportOverview(weekStart: "2026-12-07", weekEnd: "2026-12-13", today: "2026-12-10", days: [
            SportWeekDay(date: "2026-12-07", gym: [lane("DONE", label: "Felsőtest A")]),
            SportWeekDay(date: "2026-12-08", sport: [lane("DONE", layer: "SPORT")]),
            SportWeekDay(date: "2026-12-09", gym: [lane("PLANNED", label: "Alsótest A")]),
            SportWeekDay(date: "2026-12-10", gym: [lane("PLANNED", label: "Felsőtest B", time: "17:30")]),
            SportWeekDay(date: "2026-12-12", gym: [lane("PLANNED", label: "Alsótest B", time: "10:00", minutes: 58)]),
            SportWeekDay(date: "2026-12-13", gym: [lane("SKIPPED", label: "Extra")]),
        ])
    }

    @Test func weekRunsMondayToSundayWithMarks() {
        let w = EdzesFulBuild.week(selected: "2026-12-10", today: "2026-12-10", overview: overview, gymDone: [])
        #expect(w.map(\.date) == (7...13).map { String(format: "2026-12-%02d", $0) })
        #expect(w.map(\.letter) == ["H", "K", "Sze", "Cs", "P", "Szo", "V"])
        #expect(w[0].gym == .done)
        #expect(w[1].sport == .done && w[1].gym == .rest)
        #expect(w[2].gym == .missed)            // planned before today
        #expect(w[3].gym == .planned && w[3].isToday && w[3].isSelected)
        #expect(w[5].gym == .planned)
        #expect(w[6].gym == .rest)              // skipped is not a mark
        #expect(w[3].number == "10")
    }

    @Test func gymDoneFromTheWorkoutWinsOverTheOverview() {
        let w = EdzesFulBuild.week(selected: "2026-12-10", today: "2026-12-10", overview: overview, gymDone: ["2026-12-09"])
        #expect(w[2].gym == .done)
    }

    @Test func weekWithoutOverviewStillHasSevenDays() {
        let w = EdzesFulBuild.week(selected: "2026-12-02", today: "2026-12-10", overview: nil, gymDone: [])
        #expect(w.first?.date == "2026-11-30" && w.last?.date == "2026-12-06")
        #expect(w.allSatisfy { $0.gym == .rest && !$0.isToday })
    }

    @Test func otherDayOffersMovement_whenDayHasMovement() {
        let card = EdzesFulBuild.otherDay("2026-12-07", today: "2026-12-10", overview: overview, gymDone: [],
                                          movementDays: ["2026-12-07"])
        #expect(card.movement)
        #expect(card.title == "Felsőtest A")
    }

    @Test func otherDayOutsideWeekSaysMoved_whenInMovementDays() {
        let card = EdzesFulBuild.otherDay("2026-12-02", today: "2026-12-10", overview: overview, gymDone: [],
                                          movementDays: ["2026-12-02"])
        #expect(card.movement)
        #expect(card.line == "Ezen a napon mozogtál.")
    }

    @Test func futureDayNeverOffersMovement() {
        let card = EdzesFulBuild.otherDay("2026-12-12", today: "2026-12-10", overview: overview, gymDone: [],
                                          movementDays: ["2026-12-12"])
        #expect(!card.movement)
    }

    @Test func otherDayWithoutMovementUnchanged() {
        let old = EdzesFulBuild.otherDay("2026-12-09", today: "2026-12-10", overview: overview, gymDone: [])
        let new = EdzesFulBuild.otherDay("2026-12-09", today: "2026-12-10", overview: overview, gymDone: [], movementDays: [])
        #expect(old == new)
        #expect(!new.movement)
    }

    @Test func otherDayPastDoneMissedAndFuture() {
        let done = EdzesFulBuild.otherDay("2026-12-07", today: "2026-12-10", overview: overview, gymDone: [])
        #expect(done.kind == .past && done.title == "Felsőtest A" && done.primary == .none)
        let missed = EdzesFulBuild.otherDay("2026-12-09", today: "2026-12-10", overview: overview, gymDone: [])
        #expect(missed.title == "Alsótest A" && missed.line == "Kimaradt")
        let future = EdzesFulBuild.otherDay("2026-12-12", today: "2026-12-10", overview: overview, gymDone: [])
        #expect(future.kind == .future && future.line == "10:00 · 58 perc")
        let rest = EdzesFulBuild.otherDay("2026-12-11", today: "2026-12-10", overview: overview, gymDone: [])
        #expect(rest.title == "Pihenőnap" && rest.kind == .future)
        let sport = EdzesFulBuild.otherDay("2026-12-08", today: "2026-12-10", overview: overview, gymDone: [])
        #expect(sport.kind == .sport && sport.line == "Megvolt")
        #expect(done.label == "hétfő")
        let otherWeek = EdzesFulBuild.otherDay("2026-12-02", today: "2026-12-10", overview: overview, gymDone: [])
        #expect(otherWeek.title == "december 2., szerda" && otherWeek.kind == .past && otherWeek.title != "Pihenőnap")
    }

    @Test func dialLearnsThenJudges() {
        let learning = EdzesFulBuild.dial("Izom", value: 300, history: [0, 280, 0, 310])
        #expect(learning.status == .calibrating)
        let ok = EdzesFulBuild.dial("Izom", value: 330, history: [300, 280, 320, 300])
        #expect(ok.status == .optimal && ok.low == 240 && ok.high == 390)
        #expect(ok.top >= 390 && ok.top % 10 == 0)
        #expect(EdzesFulBuild.dial("Izom", value: 500, history: [300, 280, 320, 300]).status == .high)
        #expect(EdzesFulBuild.dial("Izom", value: 100, history: [300, 280, 320, 300]).status == .low)
    }

    @Test func dialsTakeTheCurrentWeekAndOnlyEarlierHistory() {
        let weeks = [SportLoadWeek(weekStart: "2026-11-16", sportLoad: 300, gymLoad: 400),
                     SportLoadWeek(weekStart: "2026-11-23", sportLoad: 320, gymLoad: 420),
                     SportLoadWeek(weekStart: "2026-12-07", sportLoad: 100, gymLoad: 900),
                     SportLoadWeek(weekStart: "2026-11-30", sportLoad: 310, gymLoad: 410),
                     SportLoadWeek(weekStart: "2026-11-09", sportLoad: 290, gymLoad: 380)]
        let d = EdzesFulBuild.loads(weeks, weekStart: "2026-12-07")
        #expect(d.map(\.title) == ["Kardió", "Izom"])
        #expect(d[0].value == 100 && d[0].status == .low)
        #expect(d[1].value == 900 && d[1].status == .high)
    }

    @Test func musclesGroupIntoEightWithTheSplit() {
        let body = SportBodyWeek(weekStart: "2026-12-07", muscles: [
            SportMuscleHeat(muscle: "chest", gymLoad: 120, sportLoad: 0, together: 1.0),
            SportMuscleHeat(muscle: "quads", gymLoad: 40, sportLoad: 60, together: 0.5),
            SportMuscleHeat(muscle: "hamstrings", gymLoad: 10, sportLoad: 30, together: 0.3),
            SportMuscleHeat(muscle: "triceps-long", gymLoad: 30, sportLoad: 0, together: 0.25),
            SportMuscleHeat(muscle: "something-else", gymLoad: 99, sportLoad: 0, together: 0.9),
        ])
        let m = EdzesFulBuild.muscles(body)
        #expect(m.map(\.name) == ["Mell", "Hát", "Váll", "Bicepsz", "Tricepsz", "Comb", "Far", "Törzs"])
        #expect(m[0].level == 1.0 && m[0].gymShare == 100 && m[0].sportShare == 0)
        #expect(m[5].level == 0.5 && m[5].gymShare == 36 && m[5].sportShare == 64)
        #expect(m[4].level == 0.25)
        #expect(m[1].level == 0 && m[1].gymShare == 0 && m[1].sportShare == 0)
        #expect(EdzesFulBuild.muscles(SportBodyWeek(weekStart: "2026-12-07")).isEmpty)
        #expect(EdzesFulBuild.muscles(nil).isEmpty)
    }

    @Test func headBadgeFactsAndFocus() {
        #expect(EdzesFulBuild.badge(currentWeek: 3, dayNumber: 2) == "3. hét · 2. nap")
        #expect(EdzesFulBuild.badge(currentWeek: 3, dayNumber: nil) == "3. hét")
        #expect(EdzesFulBuild.badge(currentWeek: nil, dayNumber: 2) == nil)
        let f = EdzesFulBuild.facts(time: "17:30", minutes: 62, exercises: 6)
        #expect(f.map(\.value) == ["17:30", "62 perc", "6"])
        #expect(EdzesFulBuild.facts(time: nil, minutes: nil, exercises: 0).isEmpty)
        #expect(EdzesFulBuild.focus(["chest", "lats", "chest", "side-delts", "biceps", "triceps", "core"])
                == "Mell, hát, váll, kar")
        #expect(EdzesFulBuild.focus([]) == nil)
    }

    @Test func datesInHungarian() {
        #expect(EdzesFulBuild.dateLine("2026-12-10") == "december 10., csütörtök")
        #expect(EdzesFulBuild.dayTitle("2026-12-10", today: "2026-12-10") == "Ma")
        #expect(EdzesFulBuild.dayTitle("2026-12-09", today: "2026-12-10") == "Tegnap")
        #expect(EdzesFulBuild.dayTitle("2026-12-11", today: "2026-12-10") == "Holnap")
        #expect(EdzesFulBuild.dayTitle("2026-12-07", today: "2026-12-10") == "Hétfő")
        #expect(EdzesFulBuild.weekDates(of: "2026-12-13").first == "2026-12-07")
    }
}
