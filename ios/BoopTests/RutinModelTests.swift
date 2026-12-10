import Testing
import Foundation
@testable import Boop
import BoopCore

/// Final review (mezo-r36n9.317): the Rutin model never overwrites what it could not read.
@MainActor
struct RutinModelTests {
    /// I3: a resumed draft with chips picked, but the current profile failed to load → nothing is sent, so his
    /// allergies, notes and processed-food rule survive.
    @Test func noSensitivityWriteWhenTheProfileDidNotLoad() {
        var d = RutinDraft(); d.excluded = ["milk"]
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        #expect(m.sensitivity == nil)
        #expect(m.sensitivityToWrite == nil)
    }

    /// I1: changing meals in the wizard marks it, so a modify sends it.
    @Test func changingMealsMarksThem() {
        let m = RTModel(client: nil, body: nil, weights: nil, store: nil)
        #expect(!m.draft.mealsTouched)
        m.meals = 5
        #expect(m.draft.mealsTouched && m.draft.meals == 5)
    }

    // MARK: diet style (mezo-r36n9.339)

    @Test func styleStepOpensOnTheRecommendationAndSendsNothingUntilLeft() {
        var d = RutinDraft(); d.goal = .cut; d.gymDays = [0: 1, 2: 1, 4: 1]; d.gym = 3
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        #expect(m.macroStyle == "high_protein" && m.draft.macroStyle == nil)
        m.commitStyle()
        #expect(m.draft.macroStyle == "high_protein" && m.draft.proteinGkgX10 == 27 - 1)
    }

    @Test func pickingCustomKeepsItsOwnNumbersAndClampsTheFat() {
        let m = RTModel(client: nil, body: nil, weights: nil, store: nil)
        m.macroStyle = "custom"
        #expect(m.draft.fatPctX10 == 300 && m.draft.macroTouched == true)
        m.customFat = 0.9
        #expect(m.draft.fatPctX10 == 450)
        m.customProtein = 3.5
        #expect(m.draft.proteinGkgX10 == 26)
    }

    @Test func modifyLeavesTheStyleUntouchedUntilChanged() {
        var d = RutinDraft(); d.seasonId = "s1"; d.macroStyle = "keto"; d.proteinGkgX10 = 22
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        m.commitStyle()
        #expect(m.draft.serverDraft().rutin?.macroStyle == nil)
        m.macroStyle = "balanced"
        #expect(m.draft.serverDraft().rutin?.macroStyle == "balanced")
    }

    @Test func oldLowFatSettingShowsAsCustom() {
        var d = RutinDraft(); d.macroStyle = "low_fat"
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        #expect(m.styleCard == "custom" && rtStyleName("low_fat") == "Egyéni")
    }

    // MARK: Boop fills the missing recipes (mezo-r36n9.339)

    final class Asked: @unchecked Sendable { var messages: [String] = [] }
    nonisolated static func draft(_ name: String) -> WorkshopDraft { WorkshopDraft(name: name, category: "main", servings: 1, steps: [], lines: []) }
    static func recipe(_ slot: String, kcal: Double, c: Double) -> Recipe {
        Recipe(id: UUID(), name: "R", slot: slot, category: slot, servings: 1, tags: [], starred: false,
               macros: Macros(kcal: kcal, p: 30, c: c, f: (kcal - 120 - 4 * c) / 9), nova: 1, ingredients: [], steps: [],
               hasImage: false, allergens: [:])
    }
    static func filling(_ asked: Asked, fail: Bool = false) -> RTModel {
        let m = RTModel(client: nil, body: nil, weights: nil, store: nil)
        m.writeRecipe = { message in
            asked.messages.append(message)
            if fail { throw FoodFetchError.unavailable }
            return draft("D\(asked.messages.count)")
        }
        return m
    }

    @Test func fillAsksOnlyForShortMeals() async {
        let asked = Asked(), m = Self.filling(asked)
        m.macroStyle = "balanced"
        let fits = [Self.recipe("breakfast", kcal: 600, c: 70), Self.recipe("breakfast", kcal: 500, c: 60),
                    Self.recipe("lunch", kcal: 700, c: 80), Self.recipe("lunch", kcal: 700, c: 75),
                    Self.recipe("dinner", kcal: 700, c: 80), Self.recipe("dinner", kcal: 650, c: 72)]
        m.recipes = fits; fits.forEach { m.togglePick($0) }
        #expect(m.shortMeals.map(\.kind) == [4])
        await m.fill()
        #expect(asked.messages.count == 2 && asked.messages.allSatisfy { $0.contains("nasi") })
        #expect(asked.messages[1].contains("Legyen más, mint ez: D1"))
    }

    @Test func fillNeverExceedsSix() async {
        let asked = Asked(), m = Self.filling(asked)
        await m.fill()
        #expect(asked.messages.count == 6 && m.fillDrafts.count == 6 && m.fillState == .done)
    }

    @Test func fillRunsOncePerVisit() async {
        let asked = Asked(), m = Self.filling(asked)
        await m.fill(); await m.fill()
        #expect(asked.messages.count == 6)
    }

    @Test func failedFillIsQuietAndDoesNotRepeat() async {
        let asked = Asked(), m = Self.filling(asked, fail: true)
        await m.fill(); await m.fill()
        #expect(m.fillState == .failed && m.fillDrafts.isEmpty && asked.messages.count == 6)
    }

    @Test func keptRecipeIsAllowedAndDroppedIsGone() async {
        let asked = Asked(), m = Self.filling(asked)
        await m.fill()
        let keep = m.fillDrafts[0], drop = m.fillDrafts[1]
        let saved = Self.recipe("lunch", kcal: 600, c: 60)
        m.keepFilled(keep.id, saved: saved)
        m.dropFilled(drop.id)
        #expect(m.isPicked(saved) && m.fillDrafts.count == 4 && !m.fillDrafts.contains { $0.id == keep.id || $0.id == drop.id })
    }

    @Test func ketoDoesNotCountACarbHeavyRecipe() {
        let m = RTModel(client: nil, body: nil, weights: nil, store: nil)
        m.macroStyle = "keto"
        #expect(!m.fitsStyle(Self.recipe("lunch", kcal: 700, c: 80)))
        #expect(m.fitsStyle(Self.recipe("lunch", kcal: 700, c: 8)))
    }

    @Test func modifyOfAnOlderRutinOpensOnHisSavedStyleAndSendsNothing() {
        var d = RutinDraft(); d.seasonId = "s1"
        let m = RTModel(draft: d, client: nil, body: nil, weights: nil, store: nil)
        m.seedStyle(from: DietSettings(splitPreset: "keto", proteinGkgX10: 20))
        #expect(m.macroStyle == "keto" && m.styleCard == "keto")
        m.commitStyle()
        #expect(m.draft.serverDraft().rutin?.macroStyle == nil)
        m.seedStyle(from: DietSettings(splitPreset: "balanced"))
        #expect(m.macroStyle == "keto", "never overwrites what is already there")
        let fresh = RTModel(client: nil, body: nil, weights: nil, store: nil)
        fresh.seedStyle(from: DietSettings(splitPreset: "keto"))
        #expect(fresh.draft.macroStyle == nil, "a new Rutin opens on the recommendation")
    }
}
