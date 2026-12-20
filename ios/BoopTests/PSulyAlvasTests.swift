import Foundation
import Testing
import BoopCore
@testable import Boop

/// The Porcelán Súly and Alvás pages' pure builders (row 24 + 24b, `mezo-r36n9.421.16`): the weeks to the goal, the
/// trend's week-by-week step, the week page's days and numbers, the page's words, and the sleep week numbers.
/// 2026-12-20 is a Sunday; the week starts on Monday 2026-12-14.
@MainActor
struct PSulyAlvasTests {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2
        return c
    }()
    static let today = "2026-12-20"

    // MARK: PSulyGoalTime

    @Test func goalLineCountsWeeksToTheRutinsDateWhileItIsAhead() {
        let l = PSulyGoalTime.line(today: Self.today, paceWeeks: 10, target: "2027-01-30", targetKg: 82, calendar: Self.cal)
        #expect(l == PSulyGoalTime.Line(weeks: 6, date: "2027-01-30", targetKg: 82))
    }

    @Test func goalLineFallsBackToThePaceWhenTheDateIsPastOrMissing() {
        let past = PSulyGoalTime.line(today: Self.today, paceWeeks: 10, target: "2026-12-01", targetKg: 82, calendar: Self.cal)
        #expect(past == PSulyGoalTime.Line(weeks: 10, date: "2027-02-28", targetKg: 82))
        let none = PSulyGoalTime.line(today: Self.today, paceWeeks: 10, target: nil, targetKg: 82, calendar: Self.cal)
        #expect(none == past)
    }

    // MARK: PSulyCurveBuild.weeklySteps

    static func trend(from start: String, perDay: Double) -> SulyTrend {
        var pts: [SulyTrendPoint] = []
        var d = start, kg = 90.0
        while d <= today {
            pts.append(SulyTrendPoint(date: d, trendKg: kg))
            d = PSulyWeekBuild.add(1, to: d, calendar: cal); kg += perDay
        }
        return SulyTrend(ewmaSeries: pts, latestTrendKg: kg, weeklyRateKgPerWeek: perDay * 7, weeklyRatePctPerWeek: nil,
                         last4wRateKgPerWeek: perDay * 7, dataSufficiency: "full")
    }

    @Test func weeklyStepsAreTheTrendsChangePerWeekOldestFirst() {
        let steps = PSulyCurveBuild.weeklySteps(Self.trend(from: "2026-09-01", perDay: -0.05), today: Self.today,
                                                calendar: Self.cal, weeks: 3)
        #expect(steps.count == 3)
        for s in steps { #expect(abs((s ?? 0) + 0.35) < 0.0001) }
    }

    @Test func weeklyStepsAreNilBeforeTheTrendStarts() {
        let steps = PSulyCurveBuild.weeklySteps(Self.trend(from: "2026-12-10", perDay: -0.05), today: Self.today,
                                                calendar: Self.cal, weeks: 3)
        #expect(steps[0] == nil)
        #expect(steps[1] == nil)
        #expect(abs((steps[2] ?? 0) + 0.35) < 0.0001)
        #expect(PSulyCurveBuild.weeklySteps(nil, today: Self.today, calendar: Self.cal, weeks: 2) == [nil, nil])
    }

    // MARK: PSulyWeekBuild

    @Test func weekStartsAreMondaysThisWeekFirst() {
        #expect(PSulyWeekBuild.weekStarts(today: Self.today, calendar: Self.cal, count: 2) == ["2026-12-14", "2026-12-07"])
    }

    @Test func datesRoundTripWithoutAFormatter() {
        #expect(PSulyWeekBuild.date("2026-02-30", calendar: Self.cal).map { PSulyWeekBuild.ymd($0, calendar: Self.cal) } == "2026-03-02")
        #expect(PSulyWeekBuild.date("nem dátum", calendar: Self.cal) == nil)
        #expect(PSulyWeekBuild.add(12, to: "2026-12-25", calendar: Self.cal) == "2027-01-06")
        #expect(PSulyWeekBuild.add(-1, to: "2027-03-01", calendar: Self.cal) == "2027-02-28")
        #expect(PSulyWeekBuild.weekStarts(today: "2027-01-03", calendar: Self.cal, count: 1) == ["2026-12-28"])
    }

    @Test func rangeAndTitleNameTheWeek() {
        #expect(PSulyWeekBuild.range(start: "2026-12-14", calendar: Self.cal) == "dec. 14–20.")
        #expect(PSulyWeekBuild.range(start: "2026-12-28", calendar: Self.cal) == "dec. 28–jan. 3.")
        #expect(PSulyWeekBuild.title(index: 0, start: "2026-12-14", calendar: Self.cal) == "Ez a hét")
        #expect(PSulyWeekBuild.title(index: 1, start: "2026-12-07", calendar: Self.cal) == "Múlt hét")
        #expect(PSulyWeekBuild.title(index: 2, start: "2026-11-30", calendar: Self.cal) == "nov. 30–dec. 6.")
    }

    @Test func weekHoldsTheDaysUpToTodayWithTheirWeighInsNewestFirst() {
        let logs = [SulyLog(id: "a", date: "2026-12-14", kg: 84.6), SulyLog(id: "b", date: "2026-12-16", kg: 84.2),
                    SulyLog(id: "c", date: "2026-12-16", kg: 84.0, note: "este"), SulyLog(id: "d", date: "2026-12-09", kg: 85)]
        let w = PSulyWeekBuild.week(start: "2026-12-14", index: 0, today: "2026-12-16", logs: logs, energy: [:], calendar: Self.cal)
        #expect(w.days.map(\.date) == ["2026-12-14", "2026-12-15", "2026-12-16"])
        #expect(w.days.map(\.weekday) == ["Hétfő", "Kedd", "Szerda"])
        #expect(w.days[2].weight == 84.0)
        #expect(w.days[2].isToday)
        #expect(w.days[1].weight == nil)
    }

    @Test func summaryAveragesTheWeekAgainstTheWeekBefore() {
        let prev = PSulyWeekBuild.week(start: "2026-12-07", index: 1, today: Self.today,
                                       logs: [SulyLog(id: "p", date: "2026-12-08", kg: 85.0)], energy: [:], calendar: Self.cal)
        let energy = ["2026-12-14": PSulyDayEnergy(eaten: 2000, burned: 600, workout: 300, workouts: ["Edzés"]),
                      "2026-12-15": PSulyDayEnergy(eaten: 2200, burned: 400)]
        let w = PSulyWeekBuild.week(start: "2026-12-14", index: 0, today: Self.today,
                                    logs: [SulyLog(id: "a", date: "2026-12-14", kg: 84.6), SulyLog(id: "b", date: "2026-12-16", kg: 84.2)],
                                    energy: energy, calendar: Self.cal)
        let s = PSulyWeekBuild.summary(w, previous: prev)
        #expect(s.averageKg == 84.4)
        #expect(s.change == -0.6)
        #expect(s.weighIns == 2)
        #expect(s.eatenAverage == 2100)
        #expect(s.eatenDays == 2)
        #expect(s.burnedAverage == 500)
        #expect(s.workouts == 1)
        #expect(s.workoutKcal == 300)
        #expect(PSulyWeekBuild.summary(w, previous: nil).change == nil)
    }

    @Test func energyKeepsZeroesOutAndTheBurnFromHealth() {
        let e = PSulyWeekBuild.energy(eaten: 0, active: 400, movement: nil)
        #expect(e == PSulyDayEnergy(eaten: nil, burned: 400, workout: nil, workouts: []))
        #expect(PSulyWeekBuild.energy(eaten: nil, active: nil, movement: nil).burned == nil)
    }

    @Test func numbersAndChangeWords() {
        #expect(PSulyWeekBuild.kcal(2140) == "2\u{202F}140")
        #expect(PSulyWeekBuild.kcal(980) == "980")
        #expect(PSulyWeekBuild.changeText(-0.4) == "0,4 kg-mal kevesebb, mint előtte")
        #expect(PSulyWeekBuild.changeText(0.3) == "0,3 kg-mal több, mint előtte")
        #expect(PSulyWeekBuild.changeText(0.01) == "ugyanannyi, mint előtte")
        #expect(PSulyWeekBuild.changeText(nil) == nil)
    }

    // MARK: PSulyText

    @Test func pageWords() {
        #expect(PSulyText.when(0) == "Ma mérve")
        #expect(PSulyText.when(1) == "Tegnap mérve")
        #expect(PSulyText.when(3) == "3 napja mérve")
        #expect(PSulyText.direction(nil) == "a trendhez még kevés a mérés")
        #expect(PSulyText.direction(-0.3) == "a trend tovább csúszik lefelé")
        #expect(PSulyText.direction(0.01) == "a trend áll")
        #expect(PSulyText.planned(rate: -0.3, plan: -0.4) == "terv 0,4")
        #expect(PSulyText.planned(rate: 0.2, plan: -0.4) == "terv 0,4 lefelé")
        #expect(PSulyText.planned(rate: -0.3, plan: nil) == nil)
    }

    @Test func weeksLeftOnlyWhileTheTrendMovesTowardsTheGoal() {
        #expect(PSulyText.weeksLeft(left: 2.0, rate: -0.3) == 7)
        #expect(PSulyText.weeksLeft(left: 2.0, rate: 0.3) == nil)
        #expect(PSulyText.weeksLeft(left: 2.0, rate: 0) == nil)
    }

    @Test func explainersNameTheRutinAndAtlas() {
        let all = PSulyText.rule.body + PSulyText.body.body
        #expect(all.contains("Rutin"))
        #expect(!all.contains("Boop"))
        #expect(!all.lowercased().contains("évad"))
        #expect(PSulyText.blocks(PSulyText.rule.body).count == 4)
    }

    // MARK: Alvás

    @Test func deepTrendComparesTodayWithTheDaysBefore() {
        #expect(PAlvasPage.deepTrend(60, week: [50, 50, 60]) == 1)
        #expect(PAlvasPage.deepTrend(40, week: [50, 50, 40]) == -1)
        #expect(PAlvasPage.deepTrend(50, week: [50, 50, 50]) == 0)
        #expect(PAlvasPage.deepTrend(nil, week: [50, 50]) == 0)
    }

    @Test func weekNumbersAverageTheKnownNights() {
        let n = PAlvasPage.weekNumbers([nil, 40, 60])
        #expect(n?.average == 50)
        #expect(n?.best == 60)
        #expect(n?.today == 60)
        #expect(PAlvasPage.weekNumbers([nil, nil]) == nil)
        #expect(PAlvasPage.weekSpoken([nil]) == "Mélyalvás, 7 nap: nincs adat")
        #expect(PAlvasPage.weekSpoken([40, 60]).contains("ma 60 perc, az átlag fölött"))
    }

    @Test func historyWeeksReachTheOldestNightAndUseLastNightsLength() {
        let nights = [NightMinutes(date: "2026-12-19", minutes: 420), NightMinutes(date: "2026-12-10", minutes: 400)]
        let deep: [Int?] = [nil, nil, nil, nil, nil, 48, 55]
        let ws = PAlvasHistoryBuild.weeks(nights: nights, deep: deep, today: Self.today, lastNight: 450, calendar: Self.cal)
        #expect(ws.map(\.start) == ["2026-12-14", "2026-12-07"])
        let now = ws[0]
        #expect(now.nights.count == 7)
        #expect(now.nights.last?.minutes == 450)
        #expect(now.nights.last?.deep == 55)
        #expect(now.nights.last?.isToday == true)
        #expect(now.nights[5].deep == 48)
        #expect(now.average == 435)
        #expect(now.best?.date == Self.today)
        #expect(ws[1].nights.first { $0.date == "2026-12-10" }?.minutes == 400)
        #expect(PAlvasHistoryBuild.spoken(now.nights.last!) == "Vasárnap, ma, \(sulyShortDate(Self.today)), 7ó 30p alvás, 55 perc mély alvás")
    }

    @Test func historyWithoutNightsStillShowsThisWeek() {
        let ws = PAlvasHistoryBuild.weeks(nights: [], deep: [], today: Self.today, calendar: Self.cal)
        #expect(ws.count == 1)
        #expect(ws[0].average == nil)
    }
}
