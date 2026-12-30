import Foundation
import Testing
import BoopCore
@testable import Boop

/// „Csak ami számít" on the Porcelán Étel page (owner, 2026-12-19): of the goals only what asks for attention, of the
/// factors the two that gave the most and the two that took the most.
struct KajaFocusTests {
    private func goal(_ key: String, _ value: Double?, of target: Double, limit: Bool = false) -> KVGoal {
        let json = "{\"key\":\"\(key)\",\"group\":\"\(limit ? "LIMIT" : "TARGET")\",\"unit\":\"g\","
            + (value.map { "\"value\":\($0)," } ?? "") + "\"target\":\(target),\"autoTarget\":\(target),\"own\":false}"
        // swiftlint:disable:next force_try
        return KVGoal(try! JSONDecoder().decode(KajaGoal.self, from: Data(json.utf8)))
    }
    private func factor(_ key: String, _ points: Double, max: Double = 12) -> KVFactor {
        let json = "{\"key\":\"\(key)\",\"sign\":\(points < 0 ? -1 : 1),\"points\":\(abs(points)),\"max\":\(max),\"valueText\":\"\",\"mealIds\":[]}"
        // swiftlint:disable:next force_try
        return KVFactor(try! JSONDecoder().decode(KajaContributor.self, from: Data(json.utf8)))
    }

    // MARK: goals

    @Test func aLimitHeRanPastAlwaysAsksForAttentionAndComesFirst() {
        let f = KajaFocus.goals([goal("fiber", 5, of: 35), goal("salt", 5.6, of: 5, limit: true), goal("sugar", 41, of: 60, limit: true)],
                                isToday: false, nowHour: nil)
        #expect(f.shown.map(\.key) == ["salt", "fiber"])
        #expect(f.fine == 1)
        #expect(f.hidden == 0)
    }

    @Test func inTheMorningATargetIsNotBehindYet() {
        // 09:00 — the first quarter of the day asks for nothing
        let f = KajaFocus.goals([goal("fiber", 2, of: 35), goal("water", 0.2, of: 2.5)], isToday: true, nowHour: 9)
        #expect(f.shown.isEmpty)
        #expect(f.fine == 2)
    }

    @Test func byTheEveningATargetFarFromItsGoalIsBehindAndTheFurthestLeads() {
        let f = KajaFocus.goals([goal("fiber", 29, of: 35), goal("water", 1.2, of: 2.5), goal("creatine", 5, of: 20)],
                                isToday: true, nowHour: 20)
        #expect(f.shown.map(\.key) == ["creatine", "water"])
        #expect(f.fine == 1)
    }

    @Test func atMostThreeShowTheRestAreCounted() {
        let goals = [goal("a", 6, of: 5, limit: true), goal("b", 7, of: 5, limit: true), goal("c", 1, of: 10), goal("d", 2, of: 10),
                     goal("e", 10, of: 10)]
        let f = KajaFocus.goals(goals, isToday: false, nowHour: nil)
        #expect(f.shown.map(\.key) == ["b", "a", "c"])
        #expect(f.hidden == 1)
        #expect(f.fine == 1)
    }

    @Test func aGoalWithNoDataOrNoTargetIsLeftOut() {
        let f = KajaFocus.goals([goal("fiber", nil, of: 35), goal("water", 1, of: 0)], isToday: false, nowHour: nil)
        #expect(f.shown.isEmpty)
        #expect(f.fine == 0)
        #expect(f.total == 0)
    }

    @Test func theFootSaysWhatTheCardDoesNotShow() {
        #expect(KajaFocus.Goals(shown: [], hidden: 0, fine: 6, total: 6).state == "Mind a 6 cél rendben")
        #expect(KajaFocus.Goals(shown: [goal("a", 1, of: 9)], hidden: 0, fine: 5, total: 6).state == "1 figyelmet kér, 5 rendben")
        #expect(KajaFocus.Goals(shown: [goal("a", 1, of: 9)], hidden: 2, fine: 3, total: 6).state == "3 figyelmet kér, 3 rendben")
        #expect(KajaFocus.Goals(shown: [goal("a", 1, of: 9)], hidden: 0, fine: 0, total: 1).state == "1 figyelmet kér")
        #expect(KajaFocus.Goals(shown: [], hidden: 0, fine: 0, total: 0).state == "Ehhez a naphoz még nincs adat")
    }

    @Test func aLimitExactlyAtItsGoalIsFine() {
        let f = KajaFocus.goals([goal("salt", 5, of: 5, limit: true)], isToday: false, nowHour: nil)
        #expect(f.shown.isEmpty)
        #expect(f.fine == 1)
    }

    @Test func theDayShareRunsFromSevenToNineInTheEvening() {
        #expect(KajaFocus.dayShare(isToday: true, nowHour: 6) == 0)
        #expect(KajaFocus.dayShare(isToday: true, nowHour: 7) == 0)
        #expect(KajaFocus.dayShare(isToday: true, nowHour: 14) == 0.5)
        #expect(KajaFocus.dayShare(isToday: true, nowHour: 21) == 1)
        #expect(KajaFocus.dayShare(isToday: true, nowHour: 23.5) == 1)
        #expect(KajaFocus.dayShare(isToday: false, nowHour: nil) == 1)
        // 10:30 is the first moment a target can be behind: a quarter of the day, so under 18.75 % counts
        #expect(KajaFocus.goals([goal("fiber", 6, of: 35)], isToday: true, nowHour: 10.4).shown.isEmpty)
        #expect(KajaFocus.goals([goal("fiber", 6, of: 35)], isToday: true, nowHour: 10.5).shown.map(\.key) == ["fiber"])
    }

    @Test func theArticleFollowsTheSpokenNumber() {
        #expect(KajaFocus.article(1) == "az")
        #expect(KajaFocus.article(5) == "az")
        #expect(KajaFocus.article(6) == "a")
        #expect(KajaFocus.article(10) == "a")
        #expect(KajaFocus.article(15) == "a")
        #expect(KajaFocus.article(50) == "az")
        #expect(KajaFocus.Goals(shown: [], hidden: 0, fine: 5, total: 5).state == "Mind az 5 cél rendben")
        #expect(KajaFocus.Goals(shown: [goal("a", 1, of: 9)], hidden: 2, fine: 0, total: 3).state == "3 figyelmet kér")
    }

    // MARK: the meal shelf

    @Test func thePlusAsksForTheNextHourTodayAndNoonOnAPastDay() {
        #expect(PEtelMealShelf.addHour(isToday: true, nowHour: 11.4) == 12)
        #expect(PEtelMealShelf.addHour(isToday: true, nowHour: 23.9) == 24)
        #expect(PEtelMealShelf.addHour(isToday: true, nowHour: nil) == 13)
        #expect(PEtelMealShelf.addHour(isToday: false, nowHour: nil) == 12)
    }

    // MARK: factors

    @Test func theTwoThatGaveTheMostAndTheTwoThatTookTheMost() {
        let all = [factor("protein", 12), factor("fiber", 8), factor("unprocessed", 11), factor("salt", -3), factor("sugar", -1),
                   factor("upf", -6), KVFactor(missing: "omega3")]
        let f = KajaFocus.factors(all)
        #expect(f.gave.map(\.key) == ["protein", "unprocessed"])
        #expect(f.took.map(\.key) == ["upf", "salt"])
    }

    @Test func nothingTookAnythingMeansAnEmptySecondGroup() {
        let f = KajaFocus.factors([factor("protein", 12), factor("fiber", 0), KVFactor(missing: "salt")])
        #expect(f.gave.map(\.key) == ["protein"])
        #expect(f.took.isEmpty)
    }
}
