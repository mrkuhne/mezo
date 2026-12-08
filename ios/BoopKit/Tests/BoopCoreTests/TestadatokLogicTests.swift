import Foundation
import Testing
@testable import BoopCore

@Suite("Testadatok — the logic")
struct TestadatokLogicTests {
    static var base: EvadDraft {
        EvadDraft(title: "Őszi fogyás", trajectory: "cut", targetWeightKg: 82, ratePctPerWeek: 0.5, kgPerWeek: 0.4,
                  startDate: "2026-10-05", weeks: 12, gymDays: [0, 2, 4, 5], gymTime: "07:00",
                  sport: [EvadSportSlot(dayOfWeek: 1, time: "19:00", durationMin: 90, sport: "volleyball")],
                  sleepAnchor: EvadSleepAnchor(anchor: "WAKE", time: "06:30"), allowedRecipeIds: ["r1"],
                  block: EvadBlockChoice(source: "adopt", mesocycleId: "m1"))
    }

    // MARK: missing

    @Test func missingListsWhatIsEmptyAndNeverBodyFat() {
        #expect(tdMissing(profile: TDProfile(), hasGoal: false, sleep: nil) == [.sex, .height, .birthDate, .activity, .goal])
        let full = TDProfile(sex: "F", heightCm: 170, birthDate: "1992-01-02", bodyFatPct: nil, activityLevel: "DESK")
        #expect(tdMissing(profile: full, hasGoal: true, sleep: TDSleepGoal(isSet: true)).isEmpty)
        #expect(tdMissing(profile: full, hasGoal: false, sleep: nil) == [.goal])
    }

    // MARK: tempos

    @Test func tempoRatesAreExact() {
        #expect(TDTempo.allCases.map { $0.rate(trajectory: "cut") } == [0.25, 0.5, 0.75])
        #expect(TDTempo.allCases.map { $0.rate(trajectory: "bulk") } == [0.1, 0.25, 0.4])
        #expect(TDTempo.allCases.allSatisfy { $0.rate(trajectory: "maintain") == nil })
        #expect(TDTempo.allCases.map(\.name) == ["Kíméletes", "Közepes", "Gyors"])
    }

    // MARK: goal draft

    @Test func goalDraftChangesOnlyTheGoalFields() {
        let d = tdGoalDraft(base: Self.base, trajectory: "bulk", targetKg: 90, tempo: .gyors,
                            anchor: EvadSleepAnchor(anchor: "BED", time: "22:30"))
        #expect(d.trajectory == "bulk" && d.targetWeightKg == 90 && d.ratePctPerWeek == 0.4 && d.kgPerWeek == nil)
        #expect(d.sleepAnchor == EvadSleepAnchor(anchor: "BED", time: "22:30"))
        var back = d
        back.trajectory = Self.base.trajectory; back.targetWeightKg = Self.base.targetWeightKg
        back.ratePctPerWeek = Self.base.ratePctPerWeek; back.kgPerWeek = Self.base.kgPerWeek
        back.sleepAnchor = Self.base.sleepAnchor
        #expect(back == Self.base, "gym days, block, recipes, weeks, sport and title pass through untouched")
        #expect(d.gymDays == [0, 2, 4, 5] && d.block?.mesocycleId == "m1" && d.allowedRecipeIds == ["r1"] && d.weeks == 12)
    }

    @Test func maintainClearsTargetAndPace() {
        let d = tdGoalDraft(base: Self.base, trajectory: "maintain", targetKg: 90, tempo: .gyors, anchor: nil)
        #expect(d.trajectory == "maintain" && d.targetWeightKg == nil && d.ratePctPerWeek == nil && d.kgPerWeek == nil)
        #expect(d.sleepAnchor == Self.base.sleepAnchor, "no new anchor keeps his old one")
    }

    @Test func noTempoDefaultsToKozepes() {
        let d = tdGoalDraft(base: Self.base, trajectory: "cut", targetKg: 80, tempo: nil, anchor: nil)
        #expect(d.ratePctPerWeek == 0.5)
    }

    // MARK: words

    @Test func statusAndConfidenceWords() {
        #expect(["learning", "updated", "stable", "holding"].map(tdStatusWord) == ["Tanul", "Frissült", "Stabil", "Kitart"])
        #expect(["high", "medium", "low"].map(tdConfidenceWord) == ["Biztos", "Közepesen biztos", "Még tanulok"])
    }

    // MARK: day tiles

    static func week(_ statuses: [(String, Int?, String?)], from start: String = "2026-11-30") -> [TDIntakeDay] {
        let days = ["2026-11-30", "2026-12-01", "2026-12-02", "2026-12-03", "2026-12-04", "2026-12-05", "2026-12-06"]
        _ = start
        return zip(days, statuses).map { TDIntakeDay(date: $0, kcal: $1.1, status: $1.0, mark: $1.2) }
    }

    @Test func tilesMapKindsWeekdaysAndWeighIns() {
        let w = Self.week([("usable", 2100, nil), ("unlogged", nil, nil), ("suspicious", 640, nil),
                           ("marked_incomplete", 900, "incomplete"), ("confirmed_complete", 1200, "complete"),
                           ("usable", 2300, nil), ("usable", 2250, nil)])
        let t = tdDayTiles(week: w, weighIns: ["2026-11-30", "2026-12-04"], today: "2026-12-08")
        #expect(t.map(\.weekday) == ["H", "K", "Sze", "Cs", "P", "Szo", "V"])
        #expect(t.map(\.kind) == [.good, .unlogged, .suspicious, .markedIncomplete, .confirmedComplete, .good, .good])
        #expect(t.map(\.weighed) == [true, false, false, false, true, false, false])
        #expect(t[0].kcal == 2100 && t[1].kcal == nil)
        #expect(t.map(\.markable) == [true, false, true, true, true, true, true], "an unlogged day is never offered")
    }

    @Test func todayAndTheFutureAreNotMarkable() {
        let w = Self.week([("usable", 2100, nil), ("usable", 2100, nil), ("usable", 2100, nil), ("usable", 2100, nil),
                           ("usable", 2100, nil), ("usable", 2100, nil), ("usable", 2100, nil)])
        let t = tdDayTiles(week: w, weighIns: [], today: "2026-12-03")
        #expect(t.map(\.markable) == [true, true, true, false, false, false, false])
    }

    @Test func day57IsNotMarkableDay56Is() {
        let w = [TDIntakeDay(date: "2026-10-13", kcal: 2000, status: "usable"),    // today - 56
                 TDIntakeDay(date: "2026-10-12", kcal: 2000, status: "usable")]    // today - 57
        let t = tdDayTiles(week: w, weighIns: [], today: "2026-12-08")
        #expect(t.map(\.markable) == [true, false])
    }

    // MARK: gauge

    @Test func gaugeCollectsUntilTheFirstWeekExists() {
        #expect(tdGauge(week: nil, card: nil, usableLast28: 6) == .collecting(have: 6, need: 10))
        let card = TDWeeklyCard(weekStart: "2026-11-30", weekEnd: "2026-12-06", usableDays: 3, weighInDays: 2)
        #expect(tdGauge(week: nil, card: card, usableLast28: 4) == .collecting(have: 4, need: 10))
    }

    @Test func gaugeIsWeeklyOnceAWeekExists() {
        let w = TDWeek(weekStart: "2026-11-30", usableDays: 5, weighInDays: 1)
        #expect(tdGauge(week: w, card: nil, usableLast28: 20) == .weekly(goodDays: 5, needDays: 4, weighIns: 1, needWeighIns: 2))
        let card = TDWeeklyCard(weekStart: "2026-11-30", weekEnd: "2026-12-06", usableDays: 3, weighInDays: 2,
                                minUsableDays: 4, minWeighInDays: 2)
        #expect(tdGauge(week: w, card: card, usableLast28: 20) == .weekly(goodDays: 3, needDays: 4, weighIns: 2, needWeighIns: 2))
    }

    // MARK: headlines

    @Test func headlineHolding() {
        let c = TDWeeklyCard(weekStart: "2026-11-30", weekEnd: "2026-12-06", status: "holding", usableDays: 3)
        #expect(tdCardHeadline(c) == "Múlt héten 3 jó nap volt — az alap kitart")
    }

    @Test func headlineUpdatedUpAndDown() {
        let up = TDWeeklyCard(weekStart: "2026-11-30", weekEnd: "2026-12-06", status: "updated", stepKcal: 60)
        let down = TDWeeklyCard(weekStart: "2026-11-30", weekEnd: "2026-12-06", status: "updated", stepKcal: -45)
        #expect(tdCardHeadline(up) == "Az alapod 60 kcal-lal nőtt")
        #expect(tdCardHeadline(down) == "Az alapod 45 kcal-lal csökkent")
    }

    @Test func suspiciousLineNamesTheWeekday() {
        let c = TDWeeklyCard(weekStart: "2026-11-30", weekEnd: "2026-12-06",
                             excludedDays: [TDExcludedDay(date: "2026-12-01", kcal: 400, reason: "marked"),
                                            TDExcludedDay(date: "2026-12-01", kcal: 640, reason: "suspicious")])
        #expect(tdSuspiciousLine(c) == "Kedden szokatlanul keveset írtál fel. Hiányos volt?")
        let none = TDWeeklyCard(weekStart: "2026-11-30", weekEnd: "2026-12-06",
                                excludedDays: [TDExcludedDay(date: "2026-12-01", kcal: 400, reason: "marked")])
        #expect(tdSuspiciousLine(none) == nil)
    }
}
