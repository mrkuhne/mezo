import Foundation
import Testing
@testable import BoopCore

/// „Ezt már látom rólad" (spec 2026-12-19-atlas-indulas §7): every finding at, under and over its floor, the ranking,
/// the fallback and the low-data state. Day 0 is Monday 2026-10-05.
struct IndulasInsightsTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Budapest")!; return c
    }()
    func day(_ i: Int) -> String {
        let start = cal.date(from: DateComponents(year: 2026, month: 10, day: 5))!
        let d = cal.date(byAdding: .day, value: i, to: start)!
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    func night(_ i: Int, _ minutes: Int, bed: Int = 23 * 60) -> IndulasNight { IndulasNight(day: day(i), minutes: minutes, bedMinute: bed) }
    func row(_ i: Int, steps: Int? = nil, hr: Int? = nil, trained: Bool = false) -> IndulasDayRow {
        IndulasDayRow(day: day(i), steps: steps, restingHr: hr, trained: trained)
    }
    /// Saturday and Sunday wake days are weekend nights (day 5, 6, 12, 13, …).
    func weekend(_ i: Int) -> Bool { i % 7 == 5 || i % 7 == 6 }
    func run(_ nights: [IndulasNight], _ days: [IndulasDayRow] = []) -> [IndulasFinding] {
        indulasFindings(nights: nights, days: days, calendar: cal)
    }

    // MARK: weekday vs weekend

    func weekNights(count: Int, weekday: Int, weekendMin: Int) -> [IndulasNight] {
        (0..<count).map { night($0, weekend($0) ? weekendMin : weekday) }
    }
    func weekdayWeekend(_ f: [IndulasFinding]) -> IndulasFinding? {
        f.first { if case .weekdayWeekend = $0 { true } else { false } }
    }

    @Test func weekendSleepOverItsFloor() {
        let f = weekdayWeekend(run(weekNights(count: 21, weekday: 400, weekendMin: 440)))
        #expect(f == .weekdayWeekend(weekdayMin: 400, weekendMin: 440, nights: 21))
    }
    @Test func weekendSleepAtItsFloor() {
        #expect(weekdayWeekend(run(weekNights(count: 21, weekday: 400, weekendMin: 420))) != nil)
        #expect(weekdayWeekend(run(weekNights(count: 21, weekday: 420, weekendMin: 400))) != nil)
    }
    @Test func weekendSleepUnderItsFloor() {
        #expect(weekdayWeekend(run(weekNights(count: 21, weekday: 400, weekendMin: 419))) == nil)
        // 9 weekday nights (days 0–4, 7–10) and 4 weekend ones: too few weekday nights
        let thin = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 13].map { night($0, weekend($0) ? 480 : 400) }
        #expect(weekdayWeekend(run(thin)) == nil)
    }

    // MARK: short sleep and next-day steps

    func shortSleep(short: Int, shortSteps: Int?, others: Int = 10, otherSteps: Int = 10_000) -> ([IndulasNight], [IndulasDayRow]) {
        let n = short + others
        let nights = (0..<n).map { night($0, $0 < short ? 340 : 450) }
        let days = (0..<n).map { row($0, steps: $0 < short ? shortSteps : otherSteps) }
        return (nights, days)
    }
    func shortSleepSteps(_ f: [IndulasFinding]) -> IndulasFinding? {
        f.first { if case .shortSleepSteps = $0 { true } else { false } }
    }

    @Test func shortSleepOverItsFloor() {
        let (n, d) = shortSleep(short: 10, shortSteps: 8_000)
        #expect(shortSleepSteps(run(n, d)) == .shortSleepSteps(limitMin: 360, shortSteps: 8_000, otherSteps: 10_000, shortNights: 10, otherNights: 10))
    }
    @Test func shortSleepAtItsFloor() {
        let (n, d) = shortSleep(short: 10, shortSteps: 9_000)
        #expect(shortSleepSteps(run(n, d)) != nil)
    }
    @Test func shortSleepUnderItsFloor() {
        let (n, d) = shortSleep(short: 10, shortSteps: 9_100)
        #expect(shortSleepSteps(run(n, d)) == nil)
        let (few, fewDays) = shortSleep(short: 7, shortSteps: 6_000)
        #expect(shortSleepSteps(run(few, fewDays)) == nil)
    }
    @Test func aNightWithoutStepsIsNotCountedAsZero() {
        // ten short nights, but only seven of their next days carry steps: under the floor, not „0 steps"
        var (n, d) = shortSleep(short: 10, shortSteps: 6_000)
        for i in 0..<3 { d[i] = row(i, steps: nil) }
        #expect(shortSleepSteps(run(n, d)) == nil)
    }

    // MARK: sleep after a training day

    func training(workouts: Int, after: Int, other: Int = 450) -> ([IndulasNight], [IndulasDayRow]) {
        let trainedDays = Set((0..<workouts).map { $0 * 2 })
        let nights = (1...(workouts * 2 + 2)).map { night($0, trainedDays.contains($0 - 1) ? after : other) }
        let days = (0...(workouts * 2 + 2)).map { row($0, trained: trainedDays.contains($0)) }
        return (nights, days)
    }
    func afterTraining(_ f: [IndulasFinding]) -> IndulasFinding? {
        f.first { if case .afterTraining = $0 { true } else { false } }
    }

    @Test func afterTrainingOverItsFloor() {
        let (n, d) = training(workouts: 6, after: 480)
        #expect(afterTraining(run(n, d)) == .afterTraining(afterMin: 480, otherMin: 450, workouts: 6))
    }
    @Test func afterTrainingAtItsFloor() {
        let (n, d) = training(workouts: 6, after: 465)
        #expect(afterTraining(run(n, d)) != nil)
    }
    @Test func afterTrainingUnderItsFloor() {
        let (n, d) = training(workouts: 6, after: 464)
        #expect(afterTraining(run(n, d)) == nil)
        let (few, fewDays) = training(workouts: 5, after: 500)
        #expect(afterTraining(run(few, fewDays)) == nil)
    }
    @Test func afterTrainingNeedsSixOtherNightsToo() {
        // six training days in a row, then one other night: one comparison night is no finding
        let nights = (1...7).map { night($0, $0 <= 6 ? 500 : 420) } + (8...14).map { night($0, 500) }
        let days = (0...14).map { row($0, trained: $0 <= 5 || $0 >= 7) }
        #expect(afterTraining(run(nights, days)) == nil)
    }

    // MARK: bedtime spread

    func spread(_ f: [IndulasFinding]) -> IndulasFinding? {
        f.first { if case .bedtimeSpread = $0 { true } else { false } }
    }

    @Test func bedtimesAroundMidnight() {
        let beds = [23 * 60 + 50, 20, 23 * 60 + 40, 10]
        let nights = (0..<14).map { night($0, 420, bed: beds[$0 % 4]) }
        guard case let .bedtimeSpread(spreadMin, usual, count)? = spread(run(nights)) else {
            Issue.record("no bedtime finding"); return
        }
        #expect(spreadMin <= 60)
        #expect(usual == 23 * 60 + 50 || usual == 0)
        #expect(count == 14)
    }
    @Test func bedtimeSpreadOverItsFloor() {
        let nights = (0..<20).map { night($0, 420, bed: (22 * 60 + ($0 % 5) * 30) % 1440) }   // 22:00 … 0:00
        guard case let .bedtimeSpread(spreadMin, usual, _)? = spread(run(nights)) else {
            Issue.record("no bedtime finding"); return
        }
        #expect(spreadMin == 120)
        #expect(usual == 23 * 60)
    }
    @Test func twoBedtimeClustersSayNothing() {
        // shift work: half the nights at 22:00, half at 4:00 — the circular mean lands on a time never used
        let nights = (0..<20).map { night($0, 420, bed: $0 % 2 == 0 ? 22 * 60 : 4 * 60) }
        #expect(spread(run(nights)) == nil)
    }
    @Test func aBedtimeSpreadOverFourHoursSaysNothing() {
        let nights = (0..<20).map { night($0, 420, bed: (21 * 60 + ($0 % 5) * 75) % 1440) }   // 21:00 … 2:00
        #expect(spread(run(nights)) == nil)
    }
    @Test func bedtimeSpreadUnderItsFloor() {
        let nights = (0..<13).map { night($0, 420, bed: 23 * 60) }
        #expect(spread(run(nights)) == nil)
    }

    // MARK: resting pulse

    func pulse(_ f: [IndulasFinding]) -> IndulasFinding? {
        f.first { if case .restingPulse = $0 { true } else { false } }
    }

    @Test func restingPulseOverItsFloor() {
        let days = (0..<60).map { row($0, hr: $0 < 30 ? 62 : 59) }
        guard case let .restingPulse(from, to, series, count)? = pulse(run([], days)) else {
            Issue.record("no pulse finding"); return
        }
        #expect(from == 62 && to == 59 && count == 60)
        #expect(series.count == 15 && series.first == 62 && series.last == 59)
    }
    @Test func restingPulseAtAndUnderItsFloor() {
        #expect(pulse(run([], (0..<60).map { row($0, hr: $0 < 30 ? 62 : 60) })) != nil)
        #expect(pulse(run([], (0..<60).map { row($0, hr: $0 < 30 ? 62 : 61) })) == nil)
        // nine readings in the first half only
        let thin = (0..<60).compactMap { i -> IndulasDayRow? in i < 30 && i >= 9 ? nil : row(i, hr: i < 30 ? 70 : 59) }
        #expect(pulse(run([], thin)) == nil)
    }

    // MARK: most active weekday

    func active(_ f: [IndulasFinding]) -> IndulasFinding? {
        f.first { if case .activeWeekday = $0 { true } else { false } }
    }

    @Test func activeWeekdayOverItsFloor() {
        let days = (0..<28).map { row($0, steps: $0 % 7 == 5 ? 11_000 : 8_000) }
        guard case let .activeWeekday(weekday, steps, mean)? = active(run([], days)) else {
            Issue.record("no weekday finding"); return
        }
        #expect(weekday == 6 && steps == 11_000 && mean == 8_429)
    }
    @Test func activeWeekdayUnderItsFloor() {
        #expect(active(run([], (0..<28).map { row($0, steps: $0 % 7 == 5 ? 9_000 : 8_000) })) == nil)
        // three Saturdays only
        #expect(active(run([], (0..<26).map { row($0, steps: $0 % 7 == 5 ? 11_000 : 8_000) })) == nil)
    }

    // MARK: fallback, low data, ranking

    @Test func fallbackOnlyWhenNothingElse() {
        let nights = (0..<7).map { night($0, 400) }
        let days = (0..<7).map { row($0, steps: 8_000) }
        #expect(run(nights, days) == [.averages(sleepMin: 400, steps: 8_000, nights: 7, days: 7)])
        let rich = weekNights(count: 21, weekday: 400, weekendMin: 460)
        #expect(!run(rich, (0..<21).map { row($0, steps: 8_000) }).contains { if case .averages = $0 { true } else { false } })
    }
    @Test func emptyUnderSevenNights() {
        #expect(run((0..<6).map { night($0, 400) }, (0..<6).map { row($0, steps: 8_000) }).isEmpty)
        #expect(run([], []).isEmpty)
    }
    @Test func ranksCrossAreaFirstAndKeepsThree() {
        let findings: [IndulasFinding] = [
            .bedtimeSpread(spreadMin: 110, usualMinute: 23 * 60, nights: 40),
            .weekdayWeekend(weekdayMin: 400, weekendMin: 480, nights: 40),          // 20 %
            .activeWeekday(weekday: 6, steps: 11_000, mean: 8_000),                  // 37.5 %
            .afterTraining(afterMin: 480, otherMin: 450, workouts: 8),                // cross-area, 6.7 %
            .shortSleepSteps(limitMin: 360, shortSteps: 7_000, otherSteps: 10_000, shortNights: 9, otherNights: 30),  // cross-area, 30 %
        ]
        let ranked = indulasRank(findings)
        #expect(ranked.count == 3)
        #expect(ranked[0] == findings[4])
        #expect(ranked[1] == findings[3])
        #expect(ranked[2] == findings[2])
    }
}
