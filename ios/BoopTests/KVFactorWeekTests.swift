import Foundation
import Testing
import BoopCore
@testable import Boop

/// The factor page's day strip, shared by both looks (`mezo-r36n9.421.17`): which days, their numbers, the title and
/// the average — the old chart's own maths, moved into one place so the Porcelán strip cannot drift from it.
struct KVFactorWeekTests {
    private func factor(_ key: String, _ points: Double, max: Double = 10, sign: Int = 1) -> KVFactor {
        let json = "{\"key\":\"\(key)\",\"sign\":\(sign),\"points\":\(abs(points)),\"max\":\(max),\"valueText\":\"\",\"mealIds\":[]}"
        // swiftlint:disable:next force_try
        return KVFactor(try! JSONDecoder().decode(KajaContributor.self, from: Data(json.utf8)))
    }

    private let days = ["2026-12-10", "2026-12-11", "2026-12-12", "2026-12-13", "2026-12-14", "2026-12-15",
                        "2026-12-16", "2026-12-17"]

    @Test func everyDayGetsItsWeekdayLetterAndNumberAndOnlyDaysWithDataAValue() {
        let week: [String: [KVFactor]] = [
            "2026-12-16": [factor("fiber", 6)],
            "2026-12-17": [factor("fiber", 8), factor("water", 3)],
            "2026-12-15": [factor("water", 2)],          // fibre missing that day: no value
            "2026-12-14": [KVFactor(missing: "fiber")],  // listed without data: no value
        ]
        let rows = KVFactorWeek.rows(days: days, week: week, key: "fiber")
        #expect(rows.map(\.id) == days)
        #expect(rows.last?.label == "Cs")      // 2026-12-17 is a Thursday
        #expect(rows.last?.number == "17")
        #expect(rows[0].label == "Cs")         // 2026-12-10 too
        #expect(rows[3].label == "V")          // 2026-12-13 is a Sunday
        #expect(rows.map { $0.value?.points } == [nil, nil, nil, nil, nil, nil, 6, 8])
    }

    @Test func pointsAreSignedAndRoundedAndADayWithoutDataIsADash() {
        #expect(KVFactorWeek.text(factor("fiber", 5.6)) == "+6")
        #expect(KVFactorWeek.text(factor("sugar", 3.2, sign: -1)) == "−3")
        #expect(KVFactorWeek.text(factor("fiber", 0.2)) == "0")
        #expect(KVFactorWeek.text(nil) == "–")
    }

    @Test func theAverageCountsOnlyDaysWithDataAndReadsWithAComma() {
        let week: [String: [KVFactor]] = ["2026-12-16": [factor("fiber", 6)], "2026-12-17": [factor("fiber", 3)]]
        let rows = KVFactorWeek.rows(days: days, week: week, key: "fiber")
        let avg = KVFactorWeek.average(rows)
        #expect(avg == 4.5)
        #expect(KVFactorWeek.averageText(4.5) == "átlag +4,5")
        #expect(KVFactorWeek.averageText(-2) == "átlag −2,0")
        #expect(KVFactorWeek.averageText(0) == "átlag 0,0")
        #expect(KVFactorWeek.average(KVFactorWeek.rows(days: days, week: [:], key: "fiber")) == nil)
    }

    @Test func theTitleIsTheLastSevenDaysAtTheNewestWeekOtherwiseTheDates() {
        let rows = KVFactorWeek.rows(days: days, week: [:], key: "fiber")
        #expect(KVFactorWeek.rangeTitle(Array(rows.suffix(7)), newest: days.last) == "Az elmúlt 7 nap")
        let older = KVFactorWeek.rangeTitle(Array(rows.prefix(7)), newest: days.last)
        #expect(older.hasPrefix("dec. 10."))
        #expect(older.hasSuffix("dec. 16."))
        #expect(KVFactorWeek.rangeTitle([], newest: nil) == "Az elmúlt 7 nap")
    }

    @Test func theStripSpeaksEveryVisibleDay() {
        let week: [String: [KVFactor]] = ["2026-12-17": [factor("fiber", 8)]]
        let rows = Array(KVFactorWeek.rows(days: days, week: week, key: "fiber").suffix(2))
        #expect(KVFactorWeek.spoken(rows, title: "Az elmúlt 7 nap") == "Az elmúlt 7 nap: Sze 16: nincs adat, Cs 17: +8 pont")
    }
}

/// The goal editor's ruler in Porcelán: a step that fits the unit, a range around the goal.
struct PEtelGoalScaleTests {
    @Test func theStepFollowsTheUnit() {
        #expect(PEtelGoalScale.step(unit: "kcal", auto: 2200) == 10)
        #expect(PEtelGoalScale.step(unit: "l", auto: 2.5) == 0.1)
        #expect(PEtelGoalScale.step(unit: "g", auto: 5) == 0.1)     // salt
        #expect(PEtelGoalScale.step(unit: "g", auto: 30) == 1)      // fibre
    }

    @Test func theRangeHoldsTheGoalAndTheComputedValueWithRoomAbove() {
        let r = PEtelGoalScale.range(goal: 2400, auto: 2200, step: 10)
        #expect(r.lowerBound == 10)
        #expect(r.upperBound == 7200)
        #expect(r.contains(2400) && r.contains(2200))
        let salt = PEtelGoalScale.range(goal: 5, auto: 5, step: 0.1)
        #expect(salt.lowerBound == 0.1)
        #expect(abs(salt.upperBound - 15) < 0.0001)
    }

    @Test func aTypedNumberTakesACommaAndMustBePositive() {
        #expect(PEtelGoalScale.parse("2,5") == 2.5)
        #expect(PEtelGoalScale.parse(" 30 ") == 30)
        #expect(PEtelGoalScale.parse("0") == nil)
        #expect(PEtelGoalScale.parse("abc") == nil)
    }
}

/// The food search's results, shared by both looks (`mezo-r36n9.421.17`).
struct KajaSearchTests {
    private func recipe(_ name: String, p: Double, mins: Int?, starred: Bool = false) -> Recipe {
        Recipe(id: UUID(), name: name, category: "main", servings: 2, prepMins: mins, starred: starred,
               macros: Macros(kcal: 1000, p: p * 2, c: 80, f: 30))
    }
    private func food(_ name: String, protein: Double, onShelf: Bool) -> PantryRow {
        PantryRow(id: onShelf ? UUID() : nil, catalogId: UUID(), name: name, per: 100, unit: "g", kcal: 120, proteinG: protein,
                  carbsG: 4, fatG: 2, nova: 1, allergens: [:], onShelf: onShelf, category: "dairy")
    }
    private let usual = UsualMeal(key: "lunch:tojás", title: "Rántotta", slot: "lunch", count: 4, lastLoggedAt: Date(), kcal: 320)

    @Test func allShowsRecipesThenUsualsThenThePantryWithTheirLines() {
        let items = KajaSearch.items(mode: .all, filters: [], query: "", recipes: [recipe("Lencsefőzelék", p: 20, mins: 25)],
                                     usuals: [usual], pantry: [food("Túró", protein: 18, onShelf: true)])
        #expect(items.map(\.title) == ["Lencsefőzelék", "Rántotta", "Túró"])
        #expect(items[0].sub == "recept · 25 perc · adagonként")
        #expect(items[1].sub == "szokásos · 4×")
        #expect(items[2].sub == "kamra · 100 g-onként")
        #expect(items[0].macros.map(\.1) == [500, 20])
        #expect(KajaSearch.spoken(items[1]) == "Rántotta, szokásos · 4×, 320 kilokalória ")
    }

    @Test func filtersAndTheTypedTextNarrowTheList() {
        let recipes = [recipe("Gyors tál", p: 30, mins: 10, starred: true), recipe("Lassú leves", p: 10, mins: 60)]
        let pantry = [food("Túró", protein: 18, onShelf: true), food("Tofu", protein: 12, onShelf: false)]
        let quick = KajaSearch.items(mode: .all, filters: [.quick], query: "", recipes: recipes, usuals: [usual], pantry: pantry)
        #expect(quick.map(\.title) == ["Gyors tál"])
        let home = KajaSearch.items(mode: .all, filters: [.home], query: "", recipes: recipes, usuals: [usual], pantry: pantry)
        #expect(home.map(\.title) == ["Túró"])
        let protein = KajaSearch.items(mode: .all, filters: [.protein], query: "", recipes: recipes, usuals: [usual], pantry: pantry)
        #expect(protein.map(\.title) == ["Gyors tál", "Túró"])
        let typed = KajaSearch.items(mode: .pantry, filters: [], query: " tO", recipes: recipes, usuals: [usual], pantry: pantry)
        #expect(typed.map(\.title) == ["Tofu"])
    }

    @Test func theEmptyLineSaysWhy() {
        #expect(KajaSearch.emptyLine(failed: true, query: "x") == "Most nem érem el a listákat. Húzd le, vagy próbáld újra később.")
        #expect(KajaSearch.emptyLine(failed: false, query: "") == "Nincs találat ezekkel a szűrőkkel.")
        #expect(KajaSearch.emptyLine(failed: false, query: "zab") == "Nincs találat erre: „zab”.")
    }
}
